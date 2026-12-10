import { Webhook } from 'npm:standardwebhooks@1.0.0'
import { createClient } from 'npm:@supabase/supabase-js@2'

const encoder = new TextEncoder()
const blockedUntilPattern = /^LOGIN_TEMPORARILY_BLOCKED_UNTIL:(\d{13})$/

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { 'content-type': 'application/json; charset=utf-8', 'cache-control': 'no-store' },
  })
}

async function readBodyLimited(request: Request, maxBytes: number): Promise<string> {
  const reader = request.body?.getReader()
  if (!reader) return ''
  const chunks: Uint8Array[] = []
  let total = 0
  while (true) {
    const { done, value } = await reader.read()
    if (done) break
    total += value.byteLength
    if (total > maxBytes) {
      await reader.cancel()
      throw new RangeError('payload_too_large')
    }
    chunks.push(value)
  }
  const bytes = new Uint8Array(total)
  let offset = 0
  for (const chunk of chunks) {
    bytes.set(chunk, offset)
    offset += chunk.byteLength
  }
  return new TextDecoder().decode(bytes)
}

async function accountDigest(userId: string, secret: string): Promise<string> {
  const key = await crypto.subtle.importKey(
    'raw', encoder.encode(secret), { name: 'HMAC', hash: 'SHA-256' }, false, ['sign'],
  )
  const signature = await crypto.subtle.sign('HMAC', key, encoder.encode(userId.toLowerCase()))
  return Array.from(new Uint8Array(signature), (b) => b.toString(16).padStart(2, '0')).join('')
}

Deno.serve(async (request) => {
  if (request.method !== 'POST') return json({ error: 'method_not_allowed' }, 405)
  const contentLength = Number(request.headers.get('content-length') ?? 0)
  if (contentLength > 20_000) return json({ error: 'payload_too_large' }, 413)

  const hookSecret = Deno.env.get('PASSWORD_HOOK_SECRET')
  const hmacSecret = Deno.env.get('LOGIN_GUARD_HMAC_SECRET')
  const supabaseUrl = Deno.env.get('SUPABASE_URL')
  const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')
  if (!hookSecret || !hmacSecret || hmacSecret.length < 32 ||
      !supabaseUrl || !serviceRoleKey) {
    return json({ error: 'temporarily_unavailable' }, 503)
  }

  let bodyText: string
  let event: { user_id?: unknown; valid?: unknown }
  let eventId: string
  try {
    bodyText = await readBodyLimited(request, 20_000)
    const webhook = new Webhook(hookSecret.replace(/^v1,whsec_/, ''))
    event = webhook.verify(bodyText, Object.fromEntries(request.headers)) as typeof event
    eventId = request.headers.get('webhook-id') ?? ''
  } catch (_) {
    if (_ instanceof RangeError) return json({ error: 'payload_too_large' }, 413)
    return json({ error: 'invalid_hook_signature' }, 401)
  }

  if (typeof event.user_id !== 'string' ||
      !/^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(event.user_id) ||
      typeof event.valid !== 'boolean' || eventId.length < 1 || eventId.length > 200) {
    return json({ error: 'invalid_hook_payload' }, 400)
  }

  try {
    const digest = await accountDigest(event.user_id, hmacSecret)
    const admin = createClient(supabaseUrl, serviceRoleKey, {
      auth: { autoRefreshToken: false, persistSession: false },
    })
    const { data, error } = await admin.rpc('process_password_verification_attempt', {
      p_account_hmac: digest,
      p_valid: event.valid,
      p_event_id: eventId,
    })
    if (error || !data || !['continue', 'reject'].includes(data.decision)) {
      // Never fail open when the authoritative lock state is unavailable.
      return json({ error: 'temporarily_unavailable' }, 503)
    }
    if (data.decision === 'reject' &&
        typeof data.message === 'string' && !blockedUntilPattern.test(data.message)) {
      return json({ error: 'temporarily_unavailable' }, 503)
    }
    return json(data)
  } catch (_) {
    return json({ error: 'temporarily_unavailable' }, 503)
  }
})

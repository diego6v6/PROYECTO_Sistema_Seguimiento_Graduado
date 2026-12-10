
-- Protección contra intentos de inicio de sesión.
-- Aplicar después de ejecutar 03_security_hardening.sql.
-- Únicamente la función Edge Hook firmada de verificación de contraseñas
-- puede invocar la función RPC pública.

create schema if not exists private;
revoke all on schema private from public, anon, authenticated, service_role;

create table if not exists private.login_guard_state (
  account_hmac text primary key check (account_hmac ~ '^[0-9a-f]{64}$'),
  failed_attempts smallint not null default 0 check (failed_attempts between 0 and 3),
  locked_until timestamptz,
  updated_at timestamptz not null default clock_timestamp()
);

create table if not exists private.login_guard_events (
  event_id text primary key check (length(event_id) between 1 and 200),
  account_hmac text not null check (account_hmac ~ '^[0-9a-f]{64}$'),
  result jsonb not null,
  processed_at timestamptz not null default clock_timestamp()
);

create index if not exists login_guard_events_processed_at_idx
  on private.login_guard_events(processed_at);

alter table private.login_guard_state enable row level security;
alter table private.login_guard_events enable row level security;

revoke all on private.login_guard_state, private.login_guard_events
  from public, anon, authenticated, service_role;

create or replace function private.read_login_guard(p_account_hmac text)
returns table (failed_attempts smallint, locked_until timestamptz)
language sql security definer set search_path = ''
as $$
  select s.failed_attempts, s.locked_until
  from private.login_guard_state s
  where s.account_hmac = p_account_hmac;
$$;

create or replace function private.record_login_failure(
  p_account_hmac text,
  p_now timestamptz
)
returns smallint
language plpgsql security definer set search_path = ''
as $$
declare
  v_failures smallint;
begin
  update private.login_guard_state
  set failed_attempts = least(failed_attempts + 1, 3), updated_at = p_now
  where account_hmac = p_account_hmac
  returning failed_attempts into v_failures;
  return v_failures;
end;
$$;

create or replace function private.reset_login_failures(
  p_account_hmac text,
  p_now timestamptz
)
returns void
language sql security definer set search_path = ''
as $$
  update private.login_guard_state
  set failed_attempts = 0, locked_until = null, updated_at = p_now
  where account_hmac = p_account_hmac;
$$;

revoke all on function private.read_login_guard(text) from public, anon, authenticated, service_role;
revoke all on function private.record_login_failure(text, timestamptz) from public, anon, authenticated, service_role;
revoke all on function private.reset_login_failures(text, timestamptz) from public, anon, authenticated, service_role;

create or replace function public.process_password_verification_attempt(
  p_account_hmac text,
  p_valid boolean,
  p_event_id text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_now timestamptz := clock_timestamp();
  v_failures smallint;
  v_locked_until timestamptz;
  v_result jsonb;
begin
  if p_account_hmac is null or p_account_hmac !~ '^[0-9a-f]{64}$'
     or p_valid is null or p_event_id is null
     or length(p_event_id) < 1 or length(p_event_id) > 200 then
    raise exception 'Datos de autenticación del hook no válidos' using errcode = '22023';
  end if;

  -- Serializar todos los eventos de una misma cuenta,
  -- incluidos los intentos de inicio de sesión simultáneos.
  perform pg_advisory_xact_lock(hashtextextended(p_account_hmac, 0));

  select e.result into v_result
  from private.login_guard_events e where e.event_id = p_event_id;

  if found then
    if (select e.account_hmac from private.login_guard_events e where e.event_id = p_event_id)
       <> p_account_hmac then
      raise exception 'El evento del hook de autenticación no coincide' using errcode = '22023';
    end if;
    return v_result;
  end if;

  insert into private.login_guard_state(account_hmac)
  values (p_account_hmac) on conflict (account_hmac) do nothing;

  perform 1 from private.login_guard_state s
  where s.account_hmac = p_account_hmac
  for update;

  select g.failed_attempts, g.locked_until
  into v_failures, v_locked_until
  from private.read_login_guard(p_account_hmac) g;

  if v_locked_until is not null and v_locked_until > v_now then
    v_result := jsonb_build_object(
      'decision', 'reject',
      'message', 'LOGIN_TEMPORARILY_BLOCKED_UNTIL:' ||
        floor(extract(epoch from v_locked_until) * 1000)::bigint,
      'should_logout_user', false
    );

  elsif p_valid then
    perform private.reset_login_failures(p_account_hmac, v_now);
    v_result := jsonb_build_object('decision', 'continue');

  else
    if v_locked_until is not null then
      perform private.reset_login_failures(p_account_hmac, v_now);
    end if;

    v_failures := private.record_login_failure(p_account_hmac, v_now);

    if v_failures >= 3 then
      v_locked_until := v_now + interval '5 minutes';

      update private.login_guard_state
      set locked_until = v_locked_until, updated_at = v_now
      where account_hmac = p_account_hmac;

      v_result := jsonb_build_object(
        'decision', 'reject',
        'message', 'LOGIN_TEMPORARILY_BLOCKED_UNTIL:' ||
          floor(extract(epoch from v_locked_until) * 1000)::bigint,
        'should_logout_user', false
      );
    else
      v_result := jsonb_build_object('decision', 'continue');
    end if;
  end if;

  insert into private.login_guard_events(event_id, account_hmac, result)
  values (p_event_id, p_account_hmac, v_result);

  return v_result;
end;
$$;

revoke all on function public.process_password_verification_attempt(text, boolean, text)
  from public, anon, authenticated;

grant execute on function public.process_password_verification_attempt(text, boolean, text)
  to service_role;

comment on function public.process_password_verification_attempt(text, boolean, text) is
  'Función RPC de acceso restringido, invocada únicamente por la Edge Function del Auth Hook firmado de verificación de contraseñas.';

-- Los rechazos del hook son intencionalmente genéricos,
-- excepto por el indicador de expiración del bloqueo legible por máquina,
-- que la aplicación interpreta para mostrar una cuenta regresiva
-- sincronizada con el tiempo del servidor.

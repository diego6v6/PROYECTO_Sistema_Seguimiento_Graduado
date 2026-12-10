import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/servicio_autenticacion.dart';

class SetNewPasswordScreen extends StatefulWidget {
  const SetNewPasswordScreen({super.key, required this.onReturnToLogin});

  final Future<void> Function() onReturnToLogin;

  @override
  State<SetNewPasswordScreen> createState() => _SetNewPasswordScreenState();
}

class _SetNewPasswordScreenState extends State<SetNewPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _busy = false;
  bool _updated = false;
  bool _obscure = true;
  String? _message;

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  String? _validatePassword(String? value) {
    final password = value ?? '';
    if (password.length < 12) return 'Usa al menos 12 caracteres.';
    if (!RegExp(r'[A-Z]').hasMatch(password) ||
        !RegExp(r'[a-z]').hasMatch(password) ||
        !RegExp(r'\d').hasMatch(password) ||
        !RegExp(r'[^A-Za-z0-9]').hasMatch(password)) {
      return 'Incluye mayúscula, minúscula, número y símbolo.';
    }
    return null;
  }

  Future<void> _update() async {
    if (_busy || !_formKey.currentState!.validate()) return;
    if (Supabase.instance.client.auth.currentSession == null) {
      setState(() => _message = 'El enlace expiró. Solicita uno nuevo.');
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await AuthService(Supabase.instance.client)
          .updatePassword(_passwordController.text);
      if (mounted) setState(() => _updated = true);
    } on AuthException {
      if (mounted) {
        setState(() => _message =
            'No se pudo actualizar la contraseña. El enlace podría haber expirado; solicita uno nuevo.');
      }
    } catch (_) {
      if (mounted) {
        setState(() => _message =
            'No se pudo actualizar la contraseña. Inténtalo nuevamente.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Crear nueva contraseña')),
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: _updated ? _success(context) : _form(context),
                ),
              ),
            ),
          ),
        ),
      );

  Widget _form(BuildContext context) => Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Elige una contraseña nueva para tu cuenta.'),
            const SizedBox(height: 20),
            TextFormField(
              controller: _passwordController,
              obscureText: _obscure,
              maxLength: 128,
              autofillHints: const [AutofillHints.newPassword],
              decoration: InputDecoration(
                labelText: 'Nueva contraseña',
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  onPressed: () => setState(() => _obscure = !_obscure),
                  icon:
                      Icon(_obscure ? Icons.visibility : Icons.visibility_off),
                ),
              ),
              validator: _validatePassword,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _confirmController,
              obscureText: _obscure,
              maxLength: 128,
              decoration: const InputDecoration(
                labelText: 'Confirmar contraseña',
                border: OutlineInputBorder(),
              ),
              validator: (value) => value == _passwordController.text
                  ? null
                  : 'Las contraseñas no coinciden.',
            ),
            if (_message != null) ...[
              const SizedBox(height: 8),
              Text(_message!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _busy ? null : _update,
              child: _busy
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Actualizar contraseña'),
            ),
            TextButton(
              onPressed: _busy ? null : widget.onReturnToLogin,
              child: const Text('Volver al inicio de sesión'),
            ),
          ],
        ),
      );

  Widget _success(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.check_circle_outline, size: 52),
          const SizedBox(height: 16),
          Text(
            'La contraseña se actualizó correctamente. Por seguridad, vuelve a iniciar sesión.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyLarge,
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: widget.onReturnToLogin,
            child: const Text('Ir a iniciar sesión'),
          ),
        ],
      );
}

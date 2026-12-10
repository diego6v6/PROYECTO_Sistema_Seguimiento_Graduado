import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../services/servicio_autenticacion.dart';
import '../services/servicio_bloqueo_inicio_sesion.dart';
import 'pantalla_recuperar_contrasena.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.allowRegistration = true});

  final bool allowRegistration;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();

  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _register = false;
  bool _busy = false;
  bool _obscurePassword = true;

  String? _message;
  final _lockService = LoginLockDisplayService();
  Timer? _lockTimer;
  DateTime? _lockUntil;
  int _secondsRemaining = 0;
  int _lockLookupId = 0;

  @override
  void initState() {
    super.initState();
    _refreshLock();
  }

  @override
  void dispose() {
    _lockTimer?.cancel();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _refreshLock() async {
    final lookupId = ++_lockLookupId;
    final email = _emailController.text.trim();
    if (email.isEmpty) {
      _lockTimer?.cancel();
      if (mounted)
        setState(() {
          _lockUntil = null;
          _secondsRemaining = 0;
        });
      return;
    }
    final until = await _lockService.readLock(email);
    if (!mounted || lookupId != _lockLookupId) return;
    _startCountdown(until);
  }

  void _startCountdown(DateTime? until) {
    _lockTimer?.cancel();
    if (until == null) {
      setState(() {
        _lockUntil = null;
        _secondsRemaining = 0;
      });
      return;
    }
    void tick() {
      if (!mounted) return;
      final remaining = until.difference(DateTime.now()).inSeconds;
      setState(() {
        _lockUntil = remaining > 0 ? until : null;
        _secondsRemaining = remaining > 0 ? remaining : 0;
      });
      if (remaining <= 0) {
        _lockTimer?.cancel();
        _lockService.clear(_emailController.text);
      }
    }

    tick();
    if (until.isAfter(DateTime.now())) {
      _lockTimer = Timer.periodic(const Duration(seconds: 1), (_) => tick());
    }
  }

  Future<void> _recordSignInFailure(AuthException exception) async {
    final email = _emailController.text.trim();
    final marker = RegExp(r'LOGIN_TEMPORARILY_BLOCKED_UNTIL:(\d{13})')
        .firstMatch(exception.message);
    DateTime? serverLockUntil;
    if (marker != null) {
      final milliseconds = int.tryParse(marker.group(1)!);
      if (milliseconds != null) {
        serverLockUntil = DateTime.fromMillisecondsSinceEpoch(milliseconds);
      }
    }

    if (serverLockUntil != null) {
      final until = await _lockService.recordFailedAttempt(
        email,
        serverLockUntil: serverLockUntil,
      );
      if (mounted) _startCountdown(until);
      return;
    }

    if (exception.statusCode == '400' || exception.statusCode == '401') {
      final until = await _lockService.recordFailedAttempt(email);
      if (mounted && until != null) _startCountdown(until);
    }
  }

  String get _remainingLabel {
    final minutes = (_secondsRemaining ~/ 60).toString().padLeft(2, '0');
    final seconds = (_secondsRemaining % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _busy = true;
      _message = null;
    });

    try {
      final service = AuthService(
        Supabase.instance.client,
      );

      if (_register) {
        final msg = await service.signUp(
          email: _emailController.text.trim(),
          password: _passwordController.text,
        );

        if (mounted) {
          setState(() {
            _message = msg;
          });
        }
      } else {
        await service.signIn(
          email: _emailController.text.trim(),
          password: _passwordController.text,
        );
        await _lockService.clear(_emailController.text);
      }
    } on AuthException catch (exception) {
      if (!_register) await _recordSignInFailure(exception);
      if (mounted) {
        setState(() {
          _message =
              'No se pudo completar la autenticación. Verifica tus datos e inténtalo nuevamente.';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _message =
              'Ocurrió un error al procesar la solicitud. Inténtalo nuevamente.';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  void _toggleRegister() {
    setState(() {
      _register = !_register;
      _message = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      backgroundColor: const Color(0xFFF4F7FB),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(
              horizontal: 24,
              vertical: 40,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: 440,
              ),
              child: Container(
                padding: const EdgeInsets.all(32),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.08),
                      blurRadius: 30,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // =====================================================
                      // LOGO
                      // =====================================================

                      Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          color: colors.primary.withOpacity(0.10),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.school_outlined,
                          size: 42,
                          color: colors.primary,
                        ),
                      ),

                      const SizedBox(height: 20),

                      Text(
                        'Seguimiento al Graduado',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 25,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF172033),
                        ),
                      ),

                      const SizedBox(height: 8),

                      const Text(
                        'Ingeniería Informática',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 15,
                          color: Color(0xFF667085),
                        ),
                      ),

                      const SizedBox(height: 32),

                      // =====================================================
                      // CORREO
                      // =====================================================

                      const Text(
                        'Correo electrónico',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF344054),
                        ),
                      ),

                      const SizedBox(height: 8),

                      TextFormField(
                        controller: _emailController,
                        onChanged: (_) => _refreshLock(),
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          hintText: 'usuario@gmail.com',
                          prefixIcon: const Icon(
                            Icons.email_outlined,
                          ),
                          filled: true,
                          fillColor: const Color(0xFFF8FAFC),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide.none,
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(
                              color: Color(0xFFE4E7EC),
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide(
                              color: colors.primary,
                              width: 2,
                            ),
                          ),
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Ingresa tu correo electrónico';
                          }

                          if (!value.contains('@')) {
                            return 'Ingresa un correo válido';
                          }

                          return null;
                        },
                      ),

                      const SizedBox(height: 18),

                      // =====================================================
                      // CONTRASEÑA
                      // =====================================================

                      const Text(
                        'Contraseña',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF344054),
                        ),
                      ),

                      const SizedBox(height: 8),

                      TextFormField(
                        controller: _passwordController,
                        obscureText: _obscurePassword,
                        textInputAction: TextInputAction.done,
                        onFieldSubmitted: (_) {
                          if (!_busy) {
                            _submit();
                          }
                        },
                        decoration: InputDecoration(
                          hintText: '********',
                          prefixIcon: const Icon(
                            Icons.lock_outline,
                          ),
                          suffixIcon: IconButton(
                            onPressed: () {
                              setState(() {
                                _obscurePassword = !_obscurePassword;
                              });
                            },
                            icon: Icon(
                              _obscurePassword
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                            ),
                          ),
                          filled: true,
                          fillColor: const Color(0xFFF8FAFC),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide.none,
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(
                              color: Color(0xFFE4E7EC),
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide(
                              color: colors.primary,
                              width: 2,
                            ),
                          ),
                        ),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Ingresa tu contraseña';
                          }

                          if (_register && value.length < 12) {
                            return 'Usa al menos 12 caracteres';
                          }

                          if (_register &&
                              (!RegExp(r'[A-Z]').hasMatch(value) ||
                                  !RegExp(r'[a-z]').hasMatch(value) ||
                                  !RegExp(r'\d').hasMatch(value) ||
                                  !RegExp(r'[^A-Za-z0-9]').hasMatch(value))) {
                            return 'Incluye mayúscula, minúscula, número y símbolo';
                          }

                          return null;
                        },
                      ),

                      // =====================================================
                      // MENSAJE DE ERROR / INFORMACIÓN
                      // =====================================================

                      if (!_register) ...[
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: _busy
                                ? null
                                : () => Navigator.of(context).push(
                                      MaterialPageRoute<void>(
                                        builder: (_) =>
                                            const RecoverPasswordScreen(),
                                      ),
                                    ),
                            child: const Text('¿Olvidaste tu contraseña?'),
                          ),
                        ),
                      ],
                      if (_lockUntil != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          'Se alcanzó el límite de intentos. Vuelve a intentar en $_remainingLabel.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: colors.error,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                      if (_message != null) ...[
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: colors.error.withOpacity(0.08),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.info_outline,
                                size: 20,
                                color: colors.error,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _message!,
                                  style: TextStyle(
                                    color: colors.error,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],

                      const SizedBox(height: 24),

                      // =====================================================
                      // BOTÓN LOGIN
                      // =====================================================

                      SizedBox(
                        height: 52,
                        child: FilledButton(
                          onPressed: _busy || (!_register && _lockUntil != null)
                              ? null
                              : _submit,
                          style: FilledButton.styleFrom(
                            backgroundColor: colors.primary,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          child: _busy
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : Text(
                                  _register ? 'Registrarme' : 'Iniciar sesión',
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                        ),
                      ),

                      const SizedBox(height: 10),

                      // =====================================================
                      // REGISTRO
                      // =====================================================

                      if (widget.allowRegistration)
                        TextButton(
                          onPressed: _busy ? null : _toggleRegister,
                          child: Text(
                            _register
                                ? 'Ya tengo una cuenta'
                                : 'Crear una cuenta',
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

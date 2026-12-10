import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../auth/servicio_roles.dart';
import '../../screens/pantalla_inicio_sesion.dart';
import '../../screens/pantalla_nueva_contrasena.dart';
import '../../screens/inicio_super_admin_movil.dart';
import '../screens/inicio_graduado.dart';

class MobileAccessGate extends StatefulWidget {
  const MobileAccessGate({super.key});

  @override
  State<MobileAccessGate> createState() => _MobileAccessGateState();
}

class _MobileAccessGateState extends State<MobileAccessGate> {
  static const _recoveryPreferenceKey = 'auth_password_recovery_pending';

  late final SupabaseClient _client;
  late final RoleService _roles;
  late final StreamSubscription<AuthState> _subscription;
  late final Timer _roleRefreshTimer;

  bool _loading = true;
  bool _passwordRecovery = false;
  bool _recoveryEventSeen = false;
  bool _rejectingInvalidSession = false;
  String? _error;
  String? _role;
  int _resolutionId = 0;

  @override
  void initState() {
    super.initState();
    _client = Supabase.instance.client;
    _roles = RoleService(_client);
    _subscription = _client.auth.onAuthStateChange.listen(_handleAuthState);
    _roleRefreshTimer = Timer.periodic(
      const Duration(minutes: 1),
      (_) => _resolveSession(showLoading: false),
    );
    _restoreRecoveryState();
    _resolveSession();
  }

  Future<void> _restoreRecoveryState() async {
    final preferences = await SharedPreferences.getInstance();
    final pending = preferences.getBool(_recoveryPreferenceKey) ?? false;
    if (!mounted || _recoveryEventSeen || !pending) return;
    setState(() => _passwordRecovery = true);
  }

  void _handleAuthState(AuthState state) {
    if (state.event == AuthChangeEvent.passwordRecovery) {
      _recoveryEventSeen = true;
      _setPasswordRecovery(true);
      return;
    }
    if (state.event == AuthChangeEvent.signedOut) {
      _recoveryEventSeen = true;
      _setPasswordRecovery(false);
      // Keep the role-rejection flow intact while its signOut event is being
      // delivered; otherwise it could race with the denial message.
      if (_rejectingInvalidSession) return;
    }
    // Revalidate initial/restored sessions, sign-ins, and token refreshes.
    _resolveSession();
  }

  Future<void> _setPasswordRecovery(bool pending) async {
    final preferences = await SharedPreferences.getInstance();
    if (pending) {
      await preferences.setBool(_recoveryPreferenceKey, true);
    } else {
      await preferences.remove(_recoveryPreferenceKey);
    }
    if (mounted) setState(() => _passwordRecovery = pending);
  }

  Future<void> _resolveSession({bool showLoading = true}) async {
    final resolutionId = ++_resolutionId;
    if (!mounted) return;

    if (_client.auth.currentSession == null) {
      setState(() {
        _loading = false;
        _error = null;
        _role = null;
      });
      return;
    }

    if (showLoading) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    try {
      final role = await _roles.currentRole();
      if (!mounted || resolutionId != _resolutionId) return;

      if (role != 'GRADUADO' && role != 'SUPER_ADMIN') {
        _rejectingInvalidSession = true;
        if (mounted) {
          setState(() {
            _loading = true;
            _role = null;
          });
        }
        await _client.auth.signOut();
        if (!mounted || resolutionId != _resolutionId) return;
        setState(() {
          _rejectingInvalidSession = false;
          _loading = false;
          _role = null;
          _error = 'Esta aplicación Android está destinada a cuentas GRADUADO.';
        });
        return;
      }

      setState(() {
        _role = role;
        _loading = false;
        _error = null;
      });
    } catch (_) {
      if (!mounted || resolutionId != _resolutionId) return;
      _rejectingInvalidSession = true;
      setState(() {
        _loading = true;
        _role = null;
        _error = null;
      });
      try {
        await _client.auth.signOut();
      } catch (_) {
        // The protected home remains unavailable even if sign-out fails.
      }
      if (!mounted || resolutionId != _resolutionId) return;
      setState(() {
        _rejectingInvalidSession = false;
        _loading = false;
        _role = null;
        _error =
            'No se pudo validar el rol de la cuenta. Inicia sesión nuevamente.';
      });
    }
  }

  Future<void> _returnToLogin() async {
    _rejectingInvalidSession = true;
    try {
      await _client.auth.signOut();
    } finally {
      if (mounted) {
        setState(() {
          _rejectingInvalidSession = false;
          _error = null;
          _loading = false;
          _role = null;
        });
      }
    }
  }

  @override
  void dispose() {
    _roleRefreshTimer.cancel();
    _subscription.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_passwordRecovery) {
      return SetNewPasswordScreen(onReturnToLogin: _returnToLogin);
    }
    if (_loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    if (_error != null) {
      return _GraduateAccessMessage(
        message: _error!,
        onReturn: _returnToLogin,
      );
    }
    if (_client.auth.currentSession == null) {
      return const LoginScreen(allowRegistration: false);
    }
    if (_role == 'SUPER_ADMIN') {
      return const SuperAdminMobileHomeScreen();
    }
    return const GraduateHomeScreen();
  }
}

class _GraduateAccessMessage extends StatelessWidget {
  const _GraduateAccessMessage({required this.message, required this.onReturn});

  final String message;
  final Future<void> Function() onReturn;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.lock_outline, size: 52),
                const SizedBox(height: 16),
                Text(message, textAlign: TextAlign.center),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: onReturn,
                  child: const Text('Volver al inicio de sesión'),
                ),
              ],
            ),
          ),
        ),
      );
}

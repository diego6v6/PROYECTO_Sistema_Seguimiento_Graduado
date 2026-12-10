import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../auth/servicio_roles.dart';
import 'admin/pantalla_panel_administracion.dart';
import 'pantalla_inicio.dart';
import 'pantalla_inicio_sesion.dart';
import 'pantalla_nueva_contrasena.dart';

class AuthGate extends StatefulWidget {
  const AuthGate({super.key, this.dashboardRoute = false});
  final bool dashboardRoute;
  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  late final SupabaseClient _client;
  late final RoleService _roles;
  late final bool _dashboardRoute;
  late final Timer _roleRefreshTimer;
  bool _loading = true;
  String? _role;
  String? _error;
  int _resolutionId = 0;
  bool _passwordRecovery = false;
  bool _recoveryEventSeen = false;
  late final StreamSubscription<AuthState> _subscription;

  @override
  void initState() {
    super.initState();
    _client = Supabase.instance.client;
    _roles = RoleService(_client);
    _dashboardRoute = widget.dashboardRoute;
    _subscription = _client.auth.onAuthStateChange.listen(_handleAuthState);
    _roleRefreshTimer = Timer.periodic(
      const Duration(minutes: 1),
      (_) => _resolve(showLoading: false),
    );
    _restoreRecoveryState();
    _resolve();
  }

  static const _recoveryPreferenceKey = 'auth_password_recovery_pending';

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
    } else if (state.event == AuthChangeEvent.signedOut) {
      _recoveryEventSeen = true;
      _setPasswordRecovery(false);
    }
    _resolve();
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

  Future<void> _leavePasswordRecovery() async {
    await _client.auth.signOut();
  }

  Future<void> _resolve({bool showLoading = true}) async {
    final resolutionId = ++_resolutionId;
    if (!mounted) return;
    if (_client.auth.currentSession == null) {
      setState(() {
        _role = null;
        _error = null;
        _loading = false;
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
      if (mounted &&
          resolutionId == _resolutionId &&
          _client.auth.currentSession != null) {
        setState(() {
          _role = role;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted && resolutionId == _resolutionId) {
        setState(() {
          _error = 'No se pudo validar tu acceso. Inicia sesión nuevamente.';
          _role = null;
          _loading = false;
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
      return SetNewPasswordScreen(onReturnToLogin: _leavePasswordRecovery);
    }
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_client.auth.currentSession == null) return const LoginScreen();
    if (_error != null) {
      return _AccessMessage(
          message: _error!, onExit: () => _client.auth.signOut());
    }
    final role = _role!;
    if (_dashboardRoute && !_roles.isAdmin(role)) {
      return _AccessMessage(
          message: 'Tu cuenta no tiene acceso al área administrativa.',
          onExit: () =>
              Navigator.of(context).pushNamedAndRemoveUntil('/', (_) => false));
    }
    if (_roles.isAdmin(role)) return const AdminDashboardScreen();
    if (!kIsWeb) return const HomeScreen();
    return const HomeScreen();
  }
}

class _AccessMessage extends StatelessWidget {
  const _AccessMessage({required this.message, required this.onExit});
  final String message;
  final VoidCallback onExit;
  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
            child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.lock_outline, size: 52),
                  const SizedBox(height: 16),
                  Text(message, textAlign: TextAlign.center),
                  const SizedBox(height: 16),
                  FilledButton(onPressed: onExit, child: const Text('Volver')),
                ]))),
      );
}

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/configuracion_aplicacion.dart';
import '../controllers/controlador_preferencias.dart';
import '../screens/pantalla_ajustes.dart';
import '../screens/pantalla_configuracion_requerida.dart';
import '../screens/pantalla_sobre_adaptacion.dart';
import 'auth/acceso_graduado.dart';

class MobileApp extends StatelessWidget {
  const MobileApp({super.key});

  @override
  Widget build(BuildContext context) {
    final preferences = context.watch<PreferencesController>();
    final config = context.watch<AppConfig>();

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Seguimiento al Graduado',
      themeMode: preferences.themeMode,
      theme: ThemeData(
        colorSchemeSeed: Colors.indigo,
        useMaterial3: true,
        brightness: Brightness.light,
      ),
      darkTheme: ThemeData(
        colorSchemeSeed: Colors.indigo,
        useMaterial3: true,
        brightness: Brightness.dark,
      ),
      routes: {
        '/password-recovery': (_) => const MobileAccessGate(),
        '/settings': (_) => const SettingsScreen(),
        '/about': (_) => const AboutAdaptationScreen(),
      },
      home: config.hasSupabaseConfig
          ? const MobileAccessGate()
          : const SetupRequiredScreen(),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_web_plugins/url_strategy.dart';

import 'app.dart';
import 'config/inicializador_aplicacion.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  usePathUrlStrategy();

  final dependencies = await initializeAppDependencies();

  runApp(
    provideAppDependencies(
      dependencies: dependencies,
      child: const ProyectoFinalApp(),
    ),
  );
}

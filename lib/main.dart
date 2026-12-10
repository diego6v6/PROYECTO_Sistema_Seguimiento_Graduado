import 'package:flutter/material.dart';

import 'config/inicializador_aplicacion.dart';
import 'graduado/app_graduado.dart';

Future<void> main() async {
  final dependencies = await initializeAppDependencies();

  runApp(
    provideAppDependencies(
      dependencies: dependencies,
      child: const MobileApp(),
    ),
  );
}

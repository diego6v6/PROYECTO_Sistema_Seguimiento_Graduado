import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../controllers/controlador_preferencias.dart';
import '../services/servicio_preferencias.dart';
import 'configuracion_aplicacion.dart';

class AppDependencies {
  const AppDependencies({
    required this.config,
    required this.preferencesController,
  });

  final AppConfig config;
  final PreferencesController preferencesController;
}

Future<AppDependencies> initializeAppDependencies() async {
  WidgetsFlutterBinding.ensureInitialized();

  final config = AppConfig.fromEnvironment();
  final sharedPreferences = await SharedPreferences.getInstance();
  final preferencesController =
      PreferencesController(PreferencesService(sharedPreferences));

  if (config.hasSupabaseConfig) {
    await Supabase.initialize(
      url: config.supabaseUrl,
      publishableKey: config.supabaseKey,
    );
  }

  return AppDependencies(
    config: config,
    preferencesController: preferencesController,
  );
}

Widget provideAppDependencies({
  required AppDependencies dependencies,
  required Widget child,
}) =>
    MultiProvider(
      providers: [
        Provider<AppConfig>.value(value: dependencies.config),
        ChangeNotifierProvider<PreferencesController>.value(
          value: dependencies.preferencesController,
        ),
      ],
      child: child,
    );

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'pantalla_ajustes.dart';
import 'pantalla_encuestas.dart';
import 'pantalla_historial.dart';
import 'pantalla_perfil.dart';
import 'pantalla_recomendaciones.dart';

class SuperAdminMobileHomeScreen extends StatelessWidget {
  const SuperAdminMobileHomeScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Seguimiento al Graduado'),
          actions: [
            IconButton(
              tooltip: 'Preferencias',
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
              ),
              icon: const Icon(Icons.settings_outlined),
            ),
            IconButton(
              tooltip: 'Preferencias',
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const SettingsScreen(),
                ),
              ),
              icon: const Icon(Icons.settings_outlined),
            ),
            IconButton(
              tooltip: 'Cerrar sesión',
              onPressed: () => Supabase.instance.client.auth.signOut(),
              icon: const Icon(Icons.logout),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text('Mi espacio',
                style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: 8),
            const Text(
              'Consulta encuestas y utiliza las funciones disponibles en la aplicación móvil.',
            ),
            const SizedBox(height: 20),
            const _MobileHomeItem(
              title: 'Encuestas',
              subtitle: 'Consulta, responde y crea encuestas.',
              icon: Icons.assignment_outlined,
              destination: SurveysScreen(),
            ),
            const _MobileHomeItem(
              title: 'Mi perfil',
              subtitle: 'Consulta y actualiza tus datos.',
              icon: Icons.person_outline,
              destination: ProfileScreen(),
            ),
            const _MobileHomeItem(
              title: 'Historial',
              subtitle: 'Revisa tus encuestas respondidas.',
              icon: Icons.history,
              destination: HistoryScreen(),
            ),
            const _MobileHomeItem(
              title: 'Recomendaciones',
              subtitle: 'Consulta las recomendaciones disponibles.',
              icon: Icons.lightbulb_outline,
              destination: RecommendationsScreen(),
            ),
          ],
        ),
      );
}

class _MobileHomeItem extends StatelessWidget {
  const _MobileHomeItem({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.destination,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Widget destination;

  @override
  Widget build(BuildContext context) => Card(
        margin: const EdgeInsets.only(bottom: 12),
        child: ListTile(
          leading: Icon(icon),
          title: Text(title),
          subtitle: Text(subtitle),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => destination),
          ),
        ),
      );
}

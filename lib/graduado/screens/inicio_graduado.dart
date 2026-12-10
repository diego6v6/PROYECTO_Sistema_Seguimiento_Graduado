import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../screens/pantalla_historial.dart';
import '../../screens/pantalla_perfil.dart';
import '../../screens/pantalla_recomendaciones.dart';
import '../../screens/pantalla_ajustes.dart';
import 'encuestas_graduado.dart';

class GraduateHomeScreen extends StatelessWidget {
  const GraduateHomeScreen({super.key});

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
              'Consulta tu perfil y participa en el seguimiento a graduados.',
            ),
            const SizedBox(height: 20),
            const _HomeItem(
              'Mi perfil',
              'Consulta y actualiza tus datos.',
              Icons.person_outline,
              ProfileScreen(),
            ),
            const _HomeItem(
              'Encuestas',
              'Consulta encuestas disponibles.',
              Icons.assignment_outlined,
              GraduateSurveysScreen(),
            ),
            const _HomeItem(
              'Responder encuesta',
              'Completa una encuesta disponible.',
              Icons.edit_note_outlined,
              GraduateSurveysScreen(),
            ),
            const _HomeItem(
              'Historial',
              'Revisa tus encuestas respondidas.',
              Icons.history,
              HistoryScreen(),
            ),
            const _HomeItem(
              'Recomendaciones',
              'Envía sugerencias y consulta su estado.',
              Icons.lightbulb_outline,
              RecommendationsScreen(),
            ),
          ],
        ),
      );
}

class _HomeItem extends StatelessWidget {
  const _HomeItem(this.title, this.subtitle, this.icon, this.destination);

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
            MaterialPageRoute(builder: (_) => destination),
          ),
        ),
      );
}

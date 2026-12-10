import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../auth/servicio_roles.dart';
import '../../screens/pantalla_responder_encuesta.dart';

class GraduateSurveysScreen extends StatefulWidget {
  const GraduateSurveysScreen({super.key});

  @override
  State<GraduateSurveysScreen> createState() => _GraduateSurveysScreenState();
}

class _GraduateSurveysScreenState extends State<GraduateSurveysScreen> {
  final SupabaseClient _supabase = Supabase.instance.client;
  List<Map<String, dynamic>> _surveys = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadSurveys();
  }

  Future<void> _loadSurveys() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      if (_supabase.auth.currentSession == null) {
        throw StateError('La sesión no está activa.');
      }
      final role = await RoleService(_supabase).currentRole();
      if (role != 'GRADUADO') {
        throw StateError('Esta vista está reservada a graduados.');
      }

      final today = DateTime.now().toIso8601String().substring(0, 10);
      final rows = await _supabase
          .from('encuestas')
          .select('id, titulo, descripcion, fecha_inicio, fecha_fin, estado')
          .eq('estado', true)
          .or('fecha_inicio.is.null,fecha_inicio.lte.$today')
          .or('fecha_fin.is.null,fecha_fin.gte.$today')
          .order('created_at', ascending: false);

      if (!mounted) return;
      setState(() {
        _surveys = List<Map<String, dynamic>>.from(rows);
        _loading = false;
      });
    } on AuthException {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'La sesión expiró. Inicia sesión nuevamente.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'No se pudieron cargar las encuestas disponibles.';
      });
    }
  }

  void _openSurvey(Map<String, dynamic> survey) {
    final id = survey['id']?.toString();
    if (id == null || id.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('La encuesta no tiene un identificador válido.')),
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AnswerSurveyScreen(encuestaId: id),
      ),
    );
  }

  String _formatDate(dynamic value) {
    if (value == null) return 'Sin fecha';
    final text = value.toString();
    if (text.length < 10) return text;
    final parts = text.substring(0, 10).split('-');
    if (parts.length != 3) return text;
    return '${parts[2]}/${parts[1]}/${parts[0]}';
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Encuestas disponibles'),
          actions: [
            IconButton(
              tooltip: 'Actualizar',
              onPressed: _loading ? null : _loadSurveys,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? _ErrorState(message: _error!, onRetry: _loadSurveys)
                : RefreshIndicator(
                    onRefresh: _loadSurveys,
                    child: _surveys.isEmpty
                        ? ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            children: const [
                              SizedBox(height: 120),
                              Icon(Icons.assignment_outlined, size: 56),
                              SizedBox(height: 12),
                              Center(child: Text('No hay encuestas disponibles.')),
                            ],
                          )
                        : ListView.builder(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.all(20),
                            itemCount: _surveys.length,
                            itemBuilder: (context, index) {
                              final survey = _surveys[index];
                              return Card(
                                margin: const EdgeInsets.only(bottom: 14),
                                child: ListTile(
                                  leading: const Icon(Icons.assignment_outlined),
                                  title: Text(
                                    survey['titulo']?.toString() ?? 'Sin título',
                                  ),
                                  subtitle: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      if ((survey['descripcion']?.toString() ?? '')
                                          .isNotEmpty) ...[
                                        const SizedBox(height: 6),
                                        Text(survey['descripcion'].toString()),
                                      ],
                                      const SizedBox(height: 6),
                                      Text(
                                        '${_formatDate(survey['fecha_inicio'])} – '
                                        '${_formatDate(survey['fecha_fin'])}',
                                      ),
                                    ],
                                  ),
                                  trailing: const Icon(Icons.chevron_right),
                                  onTap: () => _openSurvey(survey),
                                ),
                              );
                            },
                          ),
                  ),
      );
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});

  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off_outlined, size: 48),
              const SizedBox(height: 12),
              Text(message, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: const Text('Reintentar'),
              ),
            ],
          ),
        ),
      );
}

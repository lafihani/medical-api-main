import 'package:flutter/material.dart';
import '../models/patient_model.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/clinova_ui.dart';

class PatientDetailScreen extends StatefulWidget {
  final int patientId;

  const PatientDetailScreen({super.key, required this.patientId});

  @override
  State<PatientDetailScreen> createState() => _PatientDetailScreenState();
}

class _PatientDetailScreenState extends State<PatientDetailScreen> {
  PatientModel? _patient;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadPatient();
  }

  Future<void> _loadPatient() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final p = await ApiService.getPatient(widget.patientId);
      if (!mounted) return;
      setState(() {
        _patient = p;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Erreur réseau';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    if (_error != null || _patient == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Détail patient')),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(_error ?? 'Patient non trouvé', style: TextStyle(color: Colors.red.shade700)),
              const SizedBox(height: 16),
              FilledButton(onPressed: _loadPatient, child: const Text('Réessayer')),
            ],
          ),
        ),
      );
    }

    final p = _patient!;
    return Scaffold(
      appBar: AppBar(title: Text(p.displayName)),
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(gradient: AppTheme.pageBackgroundGradient),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClinovaSurfaceCard(
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 34,
                      backgroundColor: AppTheme.primaryLight,
                      child: Icon(Icons.person_rounded, size: 36, color: AppTheme.primary),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            p.displayName,
                            style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 4),
                          Text('${p.age} ans • ${p.gender}', style: TextStyle(color: AppTheme.textMuted)),
                          if (p.user?.email != null) Text(p.user!.email, style: const TextStyle(fontSize: 13)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (p.medicalHistory != null && p.medicalHistory!.isNotEmpty) ...[
                const SizedBox(height: 20),
                Text('Antécédents', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                ClinovaSurfaceCard(child: Text(p.medicalHistory!, style: const TextStyle(height: 1.45))),
              ],
              if (p.operations != null && p.operations!.isNotEmpty) ...[
                const SizedBox(height: 20),
                Text('Opérations (${p.operations!.length})', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                ...(p.operations!.map<Widget>((o) {
                  final op = o as Map<String, dynamic>;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: ClinovaSurfaceCard(
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                      child: ListTile(
                        title: Text(op['operation_type']?.toString() ?? 'Opération', style: const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text(op['notes']?.toString() ?? ''),
                      ),
                    ),
                  );
                })),
              ],
              if (p.healthIndicators != null && p.healthIndicators!.isNotEmpty) ...[
                const SizedBox(height: 20),
                Text('Indicateurs de santé (${p.healthIndicators!.length})', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                ...(p.healthIndicators!.map<Widget>((h) {
                  final ind = h as Map<String, dynamic>;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: ClinovaSurfaceCard(
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                      child: ListTile(
                        title: Text(ind['indicator_type']?.toString() ?? 'Indicateur'),
                        subtitle: Text('Valeur: ${ind['value']} • ${ind['recorded_at']}'),
                      ),
                    ),
                  );
                })),
              ],
              if (p.alerts != null && p.alerts!.isNotEmpty) ...[
                const SizedBox(height: 20),
                Text('Alertes (${p.alerts!.length})', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                ...(p.alerts!.map<Widget>((a) {
                  final alert = a as Map<String, dynamic>;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Container(
                      decoration: BoxDecoration(
                        color: AppTheme.accentLight.withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(AppTheme.radius),
                        border: Border.all(color: AppTheme.accent.withValues(alpha: 0.35)),
                        boxShadow: AppTheme.cardShadow,
                      ),
                      child: ListTile(
                        leading: Icon(Icons.warning_amber_rounded, color: AppTheme.accent),
                        title: Text(alert['alert_type']?.toString() ?? 'Alerte', style: const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text(alert['message']?.toString() ?? ''),
                      ),
                    ),
                  );
                })),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

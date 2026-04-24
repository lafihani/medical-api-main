import 'package:flutter/material.dart';
import 'package:flutter_gen/gen_l10n/app_localizations.dart';
import '../models/patient_model.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/clinova_ui.dart';
import 'login_screen.dart';
import 'patient_detail_screen.dart';
import 'patient_home_screen.dart';

class PatientsListScreen extends StatefulWidget {
  /// Si vrai (patient sans dossier puis création côté web) : passage auto à l’accueil dès qu’un dossier existe.
  final bool autoOpenSinglePatient;

  const PatientsListScreen({super.key, this.autoOpenSinglePatient = false});

  @override
  State<PatientsListScreen> createState() => _PatientsListScreenState();
}

class _PatientsListScreenState extends State<PatientsListScreen> with WidgetsBindingObserver {
  List<PatientModel> _patients = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadPatients();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _loadPatients();
    }
  }

  Future<void> _loadPatients() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await ApiService.getPatients();
      if (!mounted) return;
      if (widget.autoOpenSinglePatient && list.isNotEmpty) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => PatientHomeScreen(patientId: list.first.id)),
        );
        return;
      }
      setState(() {
        _patients = list;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (e.statusCode == 401) {
        ApiService.setToken(null);
        if (!mounted) return;
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const LoginScreen()),
          (_) => false,
        );
        return;
      }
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

  Future<void> _logout() async {
    await ApiService.logout();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(AppLocalizations.of(context)!.appTitle),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _loading ? null : _loadPatients,
            tooltip: 'Actualiser',
          ),
          IconButton(
            icon: const Icon(Icons.logout_rounded),
            onPressed: _logout,
            tooltip: AppLocalizations.of(context)!.logout,
          ),
        ],
      ),
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(gradient: AppTheme.pageBackgroundGradient),
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: ClinovaSurfaceCard(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(_error!, textAlign: TextAlign.center, style: TextStyle(color: Colors.red.shade800)),
                            const SizedBox(height: 16),
                            FilledButton(onPressed: _loadPatients, child: const Text('Réessayer')),
                          ],
                        ),
                      ),
                    ),
                  )
                : _patients.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: ClinovaSurfaceCard(
                            child: Text(
                              AppLocalizations.of(context)!.noPatientDossier,
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.bodyLarge?.copyWith(height: 1.45, color: AppTheme.textMuted),
                            ),
                          ),
                        ),
                      )
                    : RefreshIndicator(
                        color: AppTheme.primary,
                        onRefresh: _loadPatients,
                        child: ListView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                          itemCount: _patients.length,
                          itemBuilder: (context, index) {
                            final p = _patients[index];
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(AppTheme.radius),
                                  onTap: () => Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => PatientDetailScreen(patientId: p.id),
                                    ),
                                  ),
                                  child: ClinovaSurfaceCard(
                                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                                    child: ListTile(
                                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                                      leading: CircleAvatar(
                                        backgroundColor: AppTheme.primaryLight,
                                        child: Icon(Icons.person_rounded, color: AppTheme.primary),
                                      ),
                                      title: Text(p.displayName, style: const TextStyle(fontWeight: FontWeight.w700)),
                                      subtitle: Text(p.subtitle, style: const TextStyle(fontSize: 13)),
                                      trailing: Icon(Icons.chevron_right_rounded, color: AppTheme.textMuted),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
      ),
    );
  }
}

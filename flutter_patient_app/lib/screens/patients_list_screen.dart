import 'package:flutter/material.dart';
import 'package:flutter_gen/gen_l10n/app_localizations.dart';
import '../models/patient_model.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/clinova_ui.dart';
import '../config/app_assets.dart';
import 'login_screen.dart';
import 'patient_detail_screen.dart';
import 'patient_home_screen.dart';

class PatientsListScreen extends StatefulWidget {
  /// Si vrai (patient sans dossier puis création côté web) : passage auto à l’accueil dès qu’un dossier existe.
  final bool autoOpenSinglePatient;

  /// Accueil infirmier/médecin : pas de bouton déconnexion ici (déjà dans l’en-tête global).
  final bool embedInStaffHome;

  /// Synchronisé avec l’onglet actif de l’accueil staff + [staffHomeRefreshNonce].
  final bool staffTabActive;
  final int staffHomeRefreshNonce;

  const PatientsListScreen({
    super.key,
    this.autoOpenSinglePatient = false,
    this.embedInStaffHome = false,
    this.staffTabActive = false,
    this.staffHomeRefreshNonce = 0,
  });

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

  @override
  void didUpdateWidget(PatientsListScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.embedInStaffHome &&
        widget.staffTabActive &&
        widget.staffHomeRefreshNonce != oldWidget.staffHomeRefreshNonce) {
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
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(gradient: AppTheme.pageBackgroundGradient),
        child: SafeArea(
          child: RefreshIndicator(
            color: AppTheme.primary,
            onRefresh: _loadPatients,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              children: [
                ClinovaPageHeader(
                  title: 'Patients',
                  subtitle: 'Liste complète des dossiers patients',
                  icon: Icons.people_rounded,
                  trailing: widget.embedInStaffHome
                      ? const ClinovaHeaderThumb(
                          assetPath: AppAssets.bannerSecondary,
                          semanticLabel: 'Patients',
                        )
                      : Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.refresh_rounded),
                              onPressed: _loading ? null : _loadPatients,
                              tooltip: 'Actualiser',
                              color: AppTheme.textMuted,
                            ),
                            IconButton(
                              icon: const Icon(Icons.logout_rounded),
                              onPressed: _logout,
                              tooltip: AppLocalizations.of(context)!.logout,
                              color: AppTheme.textMuted,
                            ),
                          ],
                        ),
                ),
                if (!widget.embedInStaffHome) ...[
                  const SizedBox(height: 12),
                  const ClinovaIllustrationBanner(
                    assetPath: AppAssets.bannerSecondary,
                    height: 92,
                    semanticLabel: 'Patients',
                  ),
                ],
                const SizedBox(height: 16),
                if (_loading)
                  const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()))
                else if (_error != null)
                  ClinovaModernCard(
                    padding: EdgeInsets.zero,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ClinovaCardTopMedia(
                          assetPath: AppAssets.illustrationSmall,
                          height: 96,
                        ),
                        Padding(
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            children: [
                              Text(_error!, textAlign: TextAlign.center, style: TextStyle(color: Colors.red.shade800, fontWeight: FontWeight.w700)),
                              const SizedBox(height: 16),
                              FilledButton(onPressed: _loadPatients, child: const Text('Réessayer')),
                            ],
                          ),
                        ),
                      ],
                    ),
                  )
                else if (_patients.isEmpty)
                  const ClinovaModernCard(
                    child: ClinovaEmptyState(
                      title: 'Aucun dossier',
                      text: 'Aucun patient n’est encore associé à ce compte.',
                      icon: Icons.folder_off_rounded,
                      illustrationAsset: AppAssets.illustrationDocuments,
                    ),
                  )
                else
                  ..._patients.map((p) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(AppTheme.radiusXl),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => PatientDetailScreen(patientId: p.id)),
                        ),
                        child: ClinovaModernCard(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          child: Row(
                            children: [
                              CircleAvatar(
                                backgroundColor: AppTheme.primaryLight,
                                child: Icon(Icons.person_rounded, color: AppTheme.primary),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(p.displayName, style: const TextStyle(fontWeight: FontWeight.w900)),
                                    const SizedBox(height: 2),
                                    Text(p.subtitle, style: TextStyle(color: AppTheme.textMuted, fontWeight: FontWeight.w600)),
                                  ],
                                ),
                              ),
                              Icon(Icons.chevron_right_rounded, color: AppTheme.textMuted),
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

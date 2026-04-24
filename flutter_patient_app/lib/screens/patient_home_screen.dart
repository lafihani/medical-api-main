import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_gen/gen_l10n/app_localizations.dart';
import 'patient_dossier_tab.dart';
import 'finance_tab.dart';
import 'appointments_tab.dart';
import 'reports_tab.dart';
import 'suivi_tab.dart';
import 'patient_more_tab.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import 'login_screen.dart';

class PatientHomeScreen extends StatefulWidget {
  final int patientId;

  const PatientHomeScreen({super.key, required this.patientId});

  @override
  State<PatientHomeScreen> createState() => _PatientHomeScreenState();
}

class _PatientHomeScreenState extends State<PatientHomeScreen> {
  int _currentIndex = 0;

  List<({String label, IconData icon, IconData iconSelected})> _destinations(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return [
      (label: l.tabPatientRecord, icon: Icons.folder_open_outlined, iconSelected: Icons.folder_open_rounded),
      (label: l.tabFinance, icon: Icons.receipt_long_outlined, iconSelected: Icons.receipt_long_rounded),
      (label: l.tabAppointments, icon: Icons.calendar_month_outlined, iconSelected: Icons.calendar_month_rounded),
      (label: l.tabReports, icon: Icons.article_outlined, iconSelected: Icons.article_rounded),
      (label: l.followUp, icon: Icons.monitor_heart_outlined, iconSelected: Icons.monitor_heart_rounded),
      (label: l.tabMore, icon: Icons.apps_outlined, iconSelected: Icons.apps_rounded),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final destinations = _destinations(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Container(
          width: double.infinity,
          height: double.infinity,
          decoration: const BoxDecoration(
            gradient: AppTheme.pageBackgroundGradient,
          ),
          child: SafeArea(
            bottom: false,
            child: Column(
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(20, 14, 12, 18),
                  decoration: BoxDecoration(
                    gradient: AppTheme.heroGradient,
                    boxShadow: [
                      BoxShadow(
                        color: AppTheme.primary.withValues(alpha: 0.28),
                        blurRadius: 24,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(11),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.22),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
                        ),
                        child: const Icon(Icons.medical_services_rounded, color: Colors.white, size: 28),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppLocalizations.of(context)!.appTitle,
                              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                    letterSpacing: -0.5,
                                  ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              AppLocalizations.of(context)!.postOpFollowUp,
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: Colors.white.withValues(alpha: 0.92),
                                    fontWeight: FontWeight.w500,
                                  ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.logout_rounded, color: Colors.white, size: 26),
                        tooltip: AppLocalizations.of(context)!.logout,
                        onPressed: () async {
                          await ApiService.logout();
                          if (!context.mounted) return;
                          Navigator.of(context).pushAndRemoveUntil(
                            MaterialPageRoute(builder: (_) => const LoginScreen()),
                            (_) => false,
                          );
                        },
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: IndexedStack(
                    index: _currentIndex,
                    children: [
                      PatientDossierTab(patientId: widget.patientId),
                      FinanceTab(patientId: widget.patientId),
                      AppointmentsTab(patientId: widget.patientId),
                      ReportsTab(patientId: widget.patientId),
                      SuiviTab(patientId: widget.patientId),
                      PatientMoreTab(patientId: widget.patientId),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        bottomNavigationBar: Theme(
          data: Theme.of(context).copyWith(
            navigationBarTheme: NavigationBarThemeData(
              height: 68,
              labelTextStyle: WidgetStateProperty.resolveWith((states) {
                final base = Theme.of(context).textTheme.labelSmall;
                if (states.contains(WidgetState.selected)) {
                  return base?.copyWith(fontSize: 11, fontWeight: FontWeight.w700, color: AppTheme.primary);
                }
                return base?.copyWith(fontSize: 10.5, fontWeight: FontWeight.w500, color: AppTheme.textMuted);
              }),
              iconTheme: WidgetStateProperty.resolveWith((states) {
                if (states.contains(WidgetState.selected)) {
                  return const IconThemeData(size: 24, color: AppTheme.primary);
                }
                return IconThemeData(size: 23, color: AppTheme.textMuted.withValues(alpha: 0.9));
              }),
            ),
          ),
          child: NavigationBar(
            selectedIndex: _currentIndex,
            onDestinationSelected: (i) => setState(() => _currentIndex = i),
            labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
            indicatorColor: AppTheme.primaryLight.withValues(alpha: 0.85),
            destinations: [
              for (final d in destinations)
                NavigationDestination(
                  icon: Icon(d.icon),
                  selectedIcon: Icon(d.iconSelected),
                  label: d.label,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

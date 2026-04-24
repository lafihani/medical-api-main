import 'package:flutter/material.dart';
import 'package:flutter_gen/gen_l10n/app_localizations.dart';
import '../services/api_service.dart';
import '../models/report_model.dart';
import '../theme/app_theme.dart';
import '../utils/clinova_formatters.dart';
import '../utils/error_message.dart';
import '../widgets/clinova_ui.dart';
import '../widgets/error_state_card.dart';

/// Rapports médicaux (comptes rendus) associés au patient.
class ReportsTab extends StatefulWidget {
  final int patientId;

  const ReportsTab({super.key, required this.patientId});

  @override
  State<ReportsTab> createState() => _ReportsTabState();
}

class _ReportsTabState extends State<ReportsTab> {
  List<ReportModel> _reports = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await ApiService.getReports(widget.patientId);
      if (mounted) {
        setState(() {
          _reports = list;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = userFacingError(e);
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return RefreshIndicator(
      color: AppTheme.primary,
      onRefresh: _load,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ClinovaSectionHeader(
              title: l.reportsTitle,
              subtitle: l.reportsSubtitle,
              icon: Icons.medical_information_outlined,
            ),
            const SizedBox(height: 16),
            if (_loading)
              const SizedBox(
                height: 200,
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_error != null)
              ErrorStateCard(
                message: _error!,
                hint: l.errorRetryHint,
                retryLabel: l.actionRetry,
                onRetry: _load,
              )
            else if (_reports.isEmpty)
              ClinovaSurfaceCard(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Center(
                    child: Text(
                      l.noReports,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppTheme.textMuted, height: 1.4),
                    ),
                  ),
                ),
              )
            else
              ..._reports.map(
                (r) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: ClinovaSurfaceCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          r.reportType,
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, height: 1.25),
                        ),
                        if (r.createdAt != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            ClinovaFormatters.formatIsoDateTime(context, r.createdAt),
                            style: TextStyle(color: AppTheme.textMuted, fontSize: 12),
                          ),
                        ],
                        if (r.content != null && r.content!.trim().isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Text(r.content!, style: const TextStyle(height: 1.45)),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_gen/gen_l10n/app_localizations.dart';
import '../services/api_service.dart';
import '../models/operation_model.dart';
import '../theme/app_theme.dart';
import '../utils/clinova_formatters.dart';
import '../utils/error_message.dart';
import '../widgets/clinova_ui.dart';
import '../widgets/error_state_card.dart';

/// Rendez-vous et interventions (opérations) liés au patient.
class AppointmentsTab extends StatefulWidget {
  final int patientId;

  const AppointmentsTab({super.key, required this.patientId});

  @override
  State<AppointmentsTab> createState() => _AppointmentsTabState();
}

class _AppointmentsTabState extends State<AppointmentsTab> {
  List<OperationModel> _ops = [];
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
      final all = await ApiService.getOperations();
      final mine = all.where((o) => o.patientId == widget.patientId).toList();
      mine.sort((a, b) => (b.operationDate ?? '').compareTo(a.operationDate ?? ''));
      if (mounted) {
        setState(() {
          _ops = mine;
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
              title: l.appointmentsTitle,
              subtitle: l.appointmentsSubtitle,
              icon: Icons.event_available_rounded,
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
            else if (_ops.isEmpty)
              ClinovaSurfaceCard(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Center(
                    child: Text(
                      l.noAppointments,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppTheme.textMuted, height: 1.4),
                    ),
                  ),
                ),
              )
            else
              ..._ops.map(
                (o) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: ClinovaSurfaceCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          o.operationType,
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, height: 1.25),
                        ),
                        if (o.operationDate != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            ClinovaFormatters.formatIsoDateTime(context, o.operationDate),
                            style: TextStyle(color: AppTheme.textMuted, fontSize: 13),
                          ),
                        ],
                        if (o.doctorName != null && o.doctorName!.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(
                            l.doctorLine(o.doctorName!),
                            style: TextStyle(color: AppTheme.textMuted, fontSize: 13),
                          ),
                        ],
                        if (o.notes != null && o.notes!.trim().isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Text(o.notes!, style: const TextStyle(height: 1.4)),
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

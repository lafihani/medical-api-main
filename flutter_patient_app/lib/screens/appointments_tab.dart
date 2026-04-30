import 'package:flutter/material.dart';
import 'package:flutter_gen/gen_l10n/app_localizations.dart';
import '../services/api_service.dart';
import '../models/operation_model.dart';
import '../theme/app_theme.dart';
import '../utils/clinova_formatters.dart';
import '../utils/error_message.dart';
import '../widgets/clinova_ui.dart';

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
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          ClinovaPageHeader(
            title: l.appointmentsTitle,
            subtitle: l.appointmentsSubtitle,
            icon: Icons.event_available_rounded,
          ),
          const SizedBox(height: 16),
          if (_loading)
            const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()))
          else if (_error != null)
            ClinovaModernCard(
              child: Column(
                children: [
                  Text(_error!, textAlign: TextAlign.center, style: TextStyle(color: Colors.red.shade800, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 12),
                  Text(l.errorRetryHint, textAlign: TextAlign.center, style: TextStyle(color: AppTheme.textMuted, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 16),
                  FilledButton(onPressed: _load, child: Text(l.actionRetry)),
                ],
              ),
            )
          else if (_ops.isEmpty)
            ClinovaModernCard(
              child: ClinovaEmptyState(
                title: 'Aucun rendez-vous',
                text: l.noAppointments,
                icon: Icons.event_busy_rounded,
              ),
            )
          else
            ..._ops.map(
              (o) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: ClinovaModernCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        o.operationType,
                        style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16, height: 1.25),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          if (o.operationDate != null)
                            ClinovaPill(
                              text: ClinovaFormatters.formatIsoDateTime(context, o.operationDate),
                              variant: ClinovaPillVariant.muted,
                            ),
                          const SizedBox(width: 8),
                          if (o.doctorName != null && o.doctorName!.isNotEmpty)
                            Expanded(
                              child: Text(
                                l.doctorLine(o.doctorName!),
                                style: TextStyle(color: AppTheme.textMuted, fontWeight: FontWeight.w700),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                      ),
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
    );
  }
}

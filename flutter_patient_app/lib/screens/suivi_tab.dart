import 'package:flutter/material.dart';
import 'package:flutter_gen/gen_l10n/app_localizations.dart';
import '../services/api_service.dart';
import '../models/health_indicator_model.dart';
import '../models/patient_model.dart';
import '../theme/app_theme.dart';
import '../utils/clinova_formatters.dart';
import '../utils/error_message.dart';
import '../widgets/clinova_ui.dart';

class SuiviTab extends StatefulWidget {
  final int patientId;

  const SuiviTab({super.key, required this.patientId});

  @override
  State<SuiviTab> createState() => _SuiviTabState();
}

class _SuiviTabState extends State<SuiviTab> {
  List<HealthIndicator> _indicators = [];
  PatientModel? _patient;
  bool _loading = true;
  String? _error;
  bool _submitting = false;
  final _tempController = TextEditingController(text: '37.0');
  int _painLevel = 3;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _tempController.dispose();
    super.dispose();
  }

  Future<void> _submitIndicator() async {
    final l = AppLocalizations.of(context)!;
    final temp = double.tryParse(_tempController.text.replaceAll(',', '.'));
    if (temp == null || temp < 30 || temp > 45) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l.followUpInvalidTemp)));
      }
      return;
    }
    setState(() => _submitting = true);
    try {
      await ApiService.createHealthIndicator(patientId: widget.patientId, painLevel: _painLevel, temperature: temp);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l.followUpSavedOk)));
        _load();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(userFacingError(e))));
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        ApiService.getHealthIndicators(widget.patientId),
        ApiService.getPatient(widget.patientId),
      ]);
      final list = results[0] as List<HealthIndicator>;
      final patient = results[1] as PatientModel;
      if (mounted) {
        setState(() {
          _indicators = list;
          _patient = patient;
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

  String _painLabel(AppLocalizations l, int? p) {
    if (p == null) return '—';
    if (p <= 3) return l.followUpPainLow;
    if (p <= 6) return l.followUpPainModerate;
    return l.followUpPainSevere;
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return RefreshIndicator(
      color: AppTheme.primary,
      onRefresh: _load,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ClinovaPageHeader(
              title: l.postOpFollowUp,
              subtitle: l.followUpSubtitle,
              icon: Icons.monitor_heart_rounded,
            ),
            const SizedBox(height: 16),
            ClinovaModernCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    l.followUpEnterVitals,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _tempController,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: l.followUpTempLabel,
                      hintText: l.followUpTempHint,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Text(l.followUpPainLabel, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppTheme.textMuted)),
                      Expanded(
                        child: Slider(
                          value: _painLevel.toDouble(),
                          min: 0,
                          max: 10,
                          divisions: 10,
                          activeColor: AppTheme.primary,
                          label: '$_painLevel',
                          onChanged: (v) => setState(() => _painLevel = v.round()),
                        ),
                      ),
                      Text('$_painLevel', style: const TextStyle(fontWeight: FontWeight.w800, color: AppTheme.primary)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _submitting ? null : _submitIndicator,
                    icon: _submitting
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Icon(Icons.save_rounded),
                    label: Text(_submitting ? l.followUpSaving : l.followUpSave),
                  ),
                ],
              ),
            ),
            if (_patient != null) ...[
              const SizedBox(height: 22),
              Text(
                l.followUpDoctorObs,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700, color: AppTheme.primary),
              ),
              const SizedBox(height: 10),
              ClinovaModernCard(
                child: Text(
                  _patient!.doctorObservations?.trim().isNotEmpty == true ? _patient!.doctorObservations! : l.followUpDoctorObsEmpty,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(height: 1.45),
                ),
              ),
            ],
            const SizedBox(height: 22),
            Text(l.followUpLastReadings, style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            if (_loading)
              const SizedBox(
                height: 120,
                child: Center(child: CircularProgressIndicator()),
              )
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
            else if (_indicators.isEmpty)
              ClinovaModernCard(
                child: ClinovaEmptyState(
                  title: 'Aucune donnée',
                  text: l.followUpNoData,
                  icon: Icons.monitor_heart_outlined,
                ),
              )
            else
              _buildIndicatorsContent(l),
          ],
        ),
      ),
    );
  }

  Widget _buildIndicatorsContent(AppLocalizations l) {
    final last = _indicators.first;
    final when = ClinovaFormatters.formatIsoDateTime(context, last.recordedAt);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClinovaModernCard(
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _statChip(
                    Icons.thermostat_rounded,
                    l.followUpStatTemp,
                    '${last.temperature ?? "—"} °C',
                    last.temperature != null && last.temperature! > 38 ? Colors.red : AppTheme.violet,
                  ),
                  _statChip(Icons.favorite_rounded, l.followUpStatPain, _painLabel(l, last.painLevel), AppTheme.primary),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                l.followUpLastUpdated(when),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppTheme.textMuted),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Text(l.followUpHistoryRecent, style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        ..._indicators.take(5).map(
              (h) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: ClinovaModernCard(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                  child: ListTile(
                    leading: Icon(Icons.history_rounded, color: AppTheme.primary.withValues(alpha: 0.9)),
                    title: Text('${l.followUpStatPain} ${h.painLevel ?? "—"}/10 • ${h.temperature ?? "—"} °C'),
                    subtitle: Text(
                      ClinovaFormatters.formatIsoDateTime(context, h.recordedAt),
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ),
              ),
            ),
      ],
    );
  }

  Widget _statChip(IconData icon, String label, String value, Color color) {
    return Column(
      children: [
        Icon(icon, size: 34, color: color),
        const SizedBox(height: 6),
        Text(label, style: const TextStyle(fontSize: 12, color: AppTheme.textMuted)),
        Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: color)),
      ],
    );
  }
}

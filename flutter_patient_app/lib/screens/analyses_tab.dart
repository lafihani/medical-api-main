import 'package:flutter/material.dart';
import 'package:flutter_gen/gen_l10n/app_localizations.dart';
import '../services/api_service.dart';
import '../models/report_model.dart';
import '../models/lab_document_model.dart';
import '../theme/app_theme.dart';
import '../utils/clinova_formatters.dart';
import '../utils/error_message.dart';
import '../widgets/clinova_ui.dart';

class AnalysesTab extends StatefulWidget {
  final int patientId;

  const AnalysesTab({super.key, required this.patientId});

  @override
  State<AnalysesTab> createState() => _AnalysesTabState();
}

class _AnalysesTabState extends State<AnalysesTab> {
  List<ReportModel> _reports = [];
  List<LabDocumentModel> _labDocs = [];
  bool _loading = true;
  String? _error;
  int? _openingLabId;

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
      final reports = await ApiService.getReports(widget.patientId);
      final labs = await ApiService.getLabDocuments();
      final mine = labs.where((d) => d.patientId == widget.patientId).toList();
      if (mounted) {
        setState(() {
          _reports = reports;
          _labDocs = mine;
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

  Future<void> _openLabPdf(LabDocumentModel d) async {
    setState(() => _openingLabId = d.id);
    try {
      await ApiService.openLabDocumentPdf(d.id, d.originalFilename);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _openingLabId = null);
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
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ClinovaPageHeader(
              title: l.analyses,
              subtitle: l.moreAnalysesDesc,
              icon: Icons.picture_as_pdf_rounded,
            ),
            const SizedBox(height: 16),
            if (_loading)
              const Center(child: Padding(padding: EdgeInsets.all(28), child: CircularProgressIndicator()))
            else if (_error != null)
              ClinovaModernCard(
                child: Column(
                  children: [
                    Text(
                      _error!,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.red.shade800, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 16),
                    FilledButton(onPressed: _load, child: Text(l.actionRetry)),
                  ],
                ),
              )
            else ...[
              Text(
                'Laboratoire (PDF)',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 10),
              if (_labDocs.isEmpty)
                ClinovaModernCard(
                  child: ClinovaEmptyState(
                    title: 'Aucune analyse',
                    text: 'Aucune analyse PDF pour le moment.',
                    icon: Icons.picture_as_pdf_outlined,
                  ),
                )
              else
                ..._labDocs.map(
                  (d) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: ClinovaModernCard(
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                      child: ListTile(
                        leading: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.red.shade50,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(Icons.picture_as_pdf_rounded, color: Colors.red.shade700, size: 28),
                        ),
                        title: Text(d.title, style: const TextStyle(fontWeight: FontWeight.w800)),
                        subtitle: Text(d.originalFilename, style: const TextStyle(fontSize: 12, color: AppTheme.textMuted)),
                        trailing: _openingLabId == d.id
                            ? const SizedBox(width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 2))
                            : IconButton(
                                icon: const Icon(Icons.open_in_new_rounded),
                                color: AppTheme.primary,
                                onPressed: () => _openLabPdf(d),
                              ),
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Rapports médecin',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w900),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _load,
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: Text(l.actionRetry),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (_reports.isEmpty)
                ClinovaModernCard(
                  child: ClinovaEmptyState(
                    title: 'Aucun rapport',
                    text: 'Aucun rapport pour le moment.',
                    icon: Icons.medical_information_outlined,
                  ),
                )
              else
                ..._reports.map(
                  (r) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: ClinovaModernCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            r.reportType,
                            style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900),
                          ),
                          const SizedBox(height: 10),
                          if (r.createdAt != null)
                            ClinovaPill(
                              text: ClinovaFormatters.formatIsoDateTime(context, r.createdAt),
                              variant: ClinovaPillVariant.muted,
                            ),
                          if (r.content != null && r.content!.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            Text(r.content!, style: Theme.of(context).textTheme.bodyMedium?.copyWith(height: 1.45)),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

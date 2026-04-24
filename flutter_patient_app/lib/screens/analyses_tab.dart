import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../models/report_model.dart';
import '../models/lab_document_model.dart';
import '../theme/app_theme.dart';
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
          _error = e.toString();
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
    return RefreshIndicator(
      color: AppTheme.primary,
      onRefresh: _load,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const ClinovaSectionHeader(
              title: 'Analyses laboratoire',
              subtitle: 'Documents PDF envoyés par le laboratoire vers votre dossier. Tirez pour actualiser.',
              icon: Icons.picture_as_pdf_rounded,
            ),
            const SizedBox(height: 16),
            if (_loading)
              const Center(child: Padding(padding: EdgeInsets.all(28), child: CircularProgressIndicator()))
            else if (_error != null)
              ClinovaSurfaceCard(
                padding: const EdgeInsets.all(16),
                child: Text(_error!, style: const TextStyle(color: Colors.red)),
              )
            else if (_labDocs.isEmpty)
              ClinovaSurfaceCard(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Center(
                    child: Text(
                      'Aucune analyse PDF pour le moment.',
                      style: TextStyle(color: AppTheme.textMuted, height: 1.4),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              )
            else
              ..._labDocs.map(
                (d) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: ClinovaSurfaceCard(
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
                      title: Text(d.title, style: const TextStyle(fontWeight: FontWeight.w700)),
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
            const SizedBox(height: 8),
            const ClinovaSectionHeader(
              title: 'Rapports médecin',
              subtitle: 'Comptes rendus rédigés par votre équipe soignante.',
              icon: Icons.medical_information_rounded,
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _loading ? null : _load,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Actualiser tout'),
            ),
            const SizedBox(height: 16),
            if (!_loading && _error == null && _reports.isEmpty)
              ClinovaSurfaceCard(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Center(
                    child: Text('Aucun rapport pour le moment.', style: TextStyle(color: AppTheme.textMuted)),
                  ),
                ),
              )
            else if (!_loading && _error == null)
              ..._reports.map(
                (r) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: ClinovaSurfaceCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(r.reportType, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                        if (r.createdAt != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(r.createdAt!, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppTheme.textMuted)),
                          ),
                        if (r.content != null && r.content!.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Text(r.content!, style: Theme.of(context).textTheme.bodyMedium?.copyWith(height: 1.45)),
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

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/clinova_ui.dart';

class PhotosTab extends StatefulWidget {
  final int patientId;

  const PhotosTab({super.key, required this.patientId});

  @override
  State<PhotosTab> createState() => _PhotosTabState();
}

class _PhotosTabState extends State<PhotosTab> {
  bool _uploading = false;
  String? _message;
  String? _error;

  Future<void> _pickAndUpload() async {
    final picker = ImagePicker();
    final XFile? file = await picker.pickImage(source: ImageSource.camera, maxWidth: 1024, imageQuality: 85);
    if (file == null) return;

    setState(() {
      _uploading = true;
      _error = null;
      _message = null;
    });
    try {
      await ApiService.uploadDressingPhoto(widget.patientId, File(file.path));
      if (mounted) {
        setState(() {
          _uploading = false;
          _message = 'Photo enregistrée avec succès.';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _uploading = false;
          _error = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const ClinovaSectionHeader(
            title: 'Photo du pansement',
            subtitle: 'Téléversez une image pour le suivi post-opératoire. Votre médecin la consulte sur le tableau de bord web.',
            icon: Icons.photo_camera_rounded,
          ),
          const SizedBox(height: 20),
          ClinovaSurfaceCard(
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        AppTheme.primary.withValues(alpha: 0.1),
                        AppTheme.violet.withValues(alpha: 0.06),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                  ),
                  child: Icon(Icons.camera_alt_rounded, size: 56, color: AppTheme.primary.withValues(alpha: 0.95)),
                ),
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: _uploading ? null : _pickAndUpload,
                  icon: _uploading
                      ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.camera_alt_rounded),
                  label: Text(_uploading ? 'Envoi...' : 'Prendre une photo'),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
                  ),
                ),
              ],
            ),
          ),
          if (_message != null)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: ClinovaSurfaceCard(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Icon(Icons.check_circle_rounded, color: Colors.green.shade700),
                    const SizedBox(width: 10),
                    Expanded(child: Text(_message!, style: TextStyle(color: Colors.green.shade800, fontWeight: FontWeight.w600))),
                  ],
                ),
              ),
            ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: ClinovaSurfaceCard(
                padding: const EdgeInsets.all(14),
                child: Text(_error!, style: const TextStyle(color: Colors.red)),
              ),
            ),
        ],
      ),
    );
  }
}

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../services/api_service.dart';
import '../models/user_model.dart';
import '../theme/app_theme.dart';
import '../widgets/clinova_ui.dart';

class ProfileTab extends StatefulWidget {
  const ProfileTab({super.key});

  @override
  State<ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends State<ProfileTab> {
  bool _loading = true;
  String? _error;
  String? _message;
  UserModel? _user;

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
      final u = await ApiService.me();
      if (mounted) {
        setState(() {
          _user = u;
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

  Future<void> _pickAndUploadPhoto() async {
    final picker = ImagePicker();
    final XFile? x = await picker.pickImage(source: ImageSource.gallery, maxWidth: 800, imageQuality: 85);
    if (x == null) return;
    setState(() {
      _message = null;
      _error = null;
    });
    try {
      final u = await ApiService.uploadProfilePhoto(File(x.path));
      if (mounted) {
        setState(() {
          _user = u;
          _message = 'Photo de profil enregistrée. Visible par votre médecin.';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString());
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: CircularProgressIndicator(),
        ),
      );
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ClinovaSurfaceCard(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.red)),
                const SizedBox(height: 16),
                FilledButton(onPressed: _load, child: const Text('Réessayer')),
              ],
            ),
          ),
        ),
      );
    }
    final u = _user;
    if (u == null) return const SizedBox.shrink();

    final profilePhotoUrl = u.profilePhotoUrl;
    final name = u.name.isNotEmpty ? u.name : u.username;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 28),
      child: Column(
        children: [
          const ClinovaSectionHeader(
            title: 'Mon profil',
            subtitle: 'Votre photo est visible par votre médecin sur la plateforme Clinova.',
            icon: Icons.person_rounded,
          ),
          const SizedBox(height: 24),
          GestureDetector(
            onTap: _pickAndUploadPhoto,
            child: Stack(
              alignment: Alignment.bottomRight,
              children: [
                CircleAvatar(
                  radius: 58,
                  backgroundColor: AppTheme.primaryLight,
                  backgroundImage: profilePhotoUrl != null ? NetworkImage(profilePhotoUrl) : null,
                  child: profilePhotoUrl == null
                      ? Text(
                          name.isNotEmpty ? name[0].toUpperCase() : '?',
                          style: const TextStyle(fontSize: 48, color: AppTheme.primary, fontWeight: FontWeight.w800),
                        )
                      : null,
                ),
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    gradient: AppTheme.heroGradient,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(color: AppTheme.primary.withValues(alpha: 0.35), blurRadius: 12, offset: const Offset(0, 4)),
                    ],
                  ),
                  child: const Icon(Icons.camera_alt_rounded, color: Colors.white, size: 22),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text(name, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(u.email, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppTheme.textMuted)),
          const SizedBox(height: 24),
          if (_message != null)
            ClinovaSurfaceCard(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Icon(Icons.check_circle_rounded, color: Colors.green.shade700),
                  const SizedBox(width: 10),
                  Expanded(child: Text(_message!, style: TextStyle(color: Colors.green.shade800, fontWeight: FontWeight.w600))),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

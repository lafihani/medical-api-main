import 'package:flutter/material.dart';
import 'package:flutter_gen/gen_l10n/app_localizations.dart';
import 'photos_tab.dart';
import 'analyses_tab.dart';
import 'messages_tab.dart';
import 'profile_tab.dart';
import '../theme/app_theme.dart';
import '../widgets/clinova_ui.dart';

/// Accès aux écrans secondaires : photos plaie, analyses labo, messages, profil.
class PatientMoreTab extends StatelessWidget {
  final int patientId;

  const PatientMoreTab({super.key, required this.patientId});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClinovaSectionHeader(
            title: l.moreTabTitle,
            subtitle: l.moreTabSubtitle,
            icon: Icons.apps_rounded,
          ),
          const SizedBox(height: 16),
          _tile(
            context,
            icon: Icons.photo_camera_rounded,
            title: l.photos,
            subtitle: l.morePhotosDesc,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => _SubPageScaffold(title: l.photos, child: PhotosTab(patientId: patientId)),
              ),
            ),
          ),
          _tile(
            context,
            icon: Icons.biotech_rounded,
            title: l.analyses,
            subtitle: l.moreAnalysesDesc,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => _SubPageScaffold(title: l.analyses, child: AnalysesTab(patientId: patientId)),
              ),
            ),
          ),
          _tile(
            context,
            icon: Icons.chat_rounded,
            title: l.messages,
            subtitle: l.moreMessagesDesc,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => _SubPageScaffold(title: l.messages, child: MessagesTab(patientId: patientId)),
              ),
            ),
          ),
          _tile(
            context,
            icon: Icons.person_rounded,
            title: l.profile,
            subtitle: l.moreProfileDesc,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => _SubPageScaffold(title: l.profile, child: const ProfileTab()),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tile(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: ClinovaSurfaceCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppTheme.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(icon, color: AppTheme.primary, size: 26),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                      const SizedBox(height: 2),
                      Text(subtitle, style: TextStyle(color: AppTheme.textMuted, fontSize: 12, height: 1.35)),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: AppTheme.textMuted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SubPageScaffold extends StatelessWidget {
  final String title;
  final Widget child;

  const _SubPageScaffold({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        backgroundColor: AppTheme.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(gradient: AppTheme.pageBackgroundGradient),
        child: child,
      ),
    );
  }
}

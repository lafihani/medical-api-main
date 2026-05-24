import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, kReleaseMode, TargetPlatform;

/// API backend Clinova (partagée avec le tableau de bord web).
///
/// - **Web (Chrome)** : `http://localhost:8000/api` (lancer l’API avec `php artisan serve`)
///   Note: si `php artisan serve` écoute sur IPv6 (`::1`) uniquement, `127.0.0.1` peut échouer côté navigateur.
/// - **Émulateur Android** : `http://10.0.2.2:8000/api`
/// - **Téléphone sur le Wi‑Fi** : `flutter run --dart-define=API_LAN_HOST=IP_DE_VOTRE_PC`
/// - **Override total** : `--dart-define=API_BASE_URL=http://host:8000/api`
class ApiConfig {
  static String get baseUrl {
    const envUrl = String.fromEnvironment(
      'API_BASE_URL',
      defaultValue: '',
    );
    if (envUrl.isNotEmpty) return envUrl;

    if (kIsWeb) {
      return 'http://localhost:8000/api';
    }
    if (kReleaseMode) {
      return 'https://votre-api.com/api'; // Remplacer par votre URL de production
    }
    const lanHost = String.fromEnvironment('API_LAN_HOST', defaultValue: '');
    if (lanHost.isNotEmpty) {
      return 'http://$lanHost:8000/api';
    }
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      return 'http://localhost:8000/api';
    }
    return 'http://10.0.2.2:8000/api';
  }

  /// Origine de l'interface web publique (page `/public/dossier/:token`).
  /// Permet d'ouvrir le lien "public dossier" depuis l'app mobile.
  ///
  /// Override : `--dart-define=PUBLIC_APP_ORIGIN=http://host:4200`
  static String get publicAppOrigin {
    const envOrigin = String.fromEnvironment('PUBLIC_APP_ORIGIN', defaultValue: '');
    if (envOrigin.isNotEmpty) return envOrigin;
    // Default dev : Angular `npm start`.
    return 'http://localhost:4200';
  }
}

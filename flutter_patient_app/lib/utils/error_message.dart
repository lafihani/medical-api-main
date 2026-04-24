import '../services/api_service.dart';

/// Message lisible pour l’utilisateur (évite les préfixes « Exception : » inutiles).
String userFacingError(Object error) {
  if (error is ApiException) return error.message;
  final s = error.toString();
  if (s.startsWith('Exception: ')) return s.substring('Exception: '.length);
  return s;
}

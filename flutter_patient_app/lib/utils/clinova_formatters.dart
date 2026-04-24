import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

/// Formats monétaires et dates selon la locale de l’interface.
abstract final class ClinovaFormatters {
  ClinovaFormatters._();

  /// Affiche un montant avec 2 décimales et le code devise (ex. `1 234,56 TND`).
  static String money(BuildContext context, double value, String currencyCode) {
    final locale = Localizations.localeOf(context).toString();
    final nf = NumberFormat.decimalPattern(locale)
      ..minimumFractionDigits = 2
      ..maximumFractionDigits = 2;
    return '${nf.format(value)} $currencyCode'.trim();
  }

  /// Tente de formater une date/heure ISO en texte localisé ; sinon renvoie la chaîne brute.
  static String formatIsoDateTime(BuildContext context, String? iso) {
    if (iso == null || iso.isEmpty) return '—';
    try {
      final dt = DateTime.parse(iso).toLocal();
      final locale = Localizations.localeOf(context).toString();
      return DateFormat.yMMMd(locale).add_Hm().format(dt);
    } catch (_) {
      return iso;
    }
  }

  /// Date courte (jour) pour sous-titres compacts.
  static String formatIsoDateShort(BuildContext context, String? iso) {
    if (iso == null || iso.isEmpty) return '—';
    try {
      final dt = DateTime.parse(iso).toLocal();
      final locale = Localizations.localeOf(context).toString();
      return DateFormat.yMMMd(locale).format(dt);
    } catch (_) {
      return iso;
    }
  }
}

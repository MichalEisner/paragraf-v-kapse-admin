import 'package:intl/intl.dart';

/// Pomocné formátovací funkce pro české prostředí.
class AppFormatters {
  AppFormatters._();

  static final NumberFormat _czkFormat = NumberFormat('#,##0', 'cs_CZ');
  static final NumberFormat _decimalFormat = NumberFormat('#,##0.##', 'cs_CZ');
  static final DateFormat _dateTimeFormat = DateFormat('d. M. yyyy HH:mm');
  static final DateFormat _dateFormat = DateFormat('d. M. yyyy');

  /// Formátuje částku v Kč (např. `10 500 Kč`).
  static String currency(num value) {
    return '${_czkFormat.format(value.round())} Kč';
  }

  /// Formátuje desetinnou sazbu jako procenta (např. `0.071` -> `7,1 %`).
  static String percentFromRatio(double ratio) {
    return '${_decimalFormat.format(ratio * 100)} %';
  }

  /// Formátuje procentní hodnotu pro textové pole (např. `7.1`).
  static String percentInput(double ratio) {
    final pct = (ratio * 10000).round() / 100;
    if (pct == pct.roundToDouble()) {
      return pct.toInt().toString();
    }
    return pct.toString();
  }

  /// Formátuje datum a čas česky (`10. 12. 2026 15:30`).
  static String dateTime(DateTime? dt) {
    if (dt == null) return '—';
    return _dateTimeFormat.format(dt.toLocal());
  }

  /// Formátuje datum česky (`10. 12. 2026`).
  static String date(DateTime? dt) {
    if (dt == null) return '—';
    return _dateFormat.format(dt.toLocal());
  }

  /// Zkrátí text na maximální délku s výpustkou.
  static String truncate(String text, int maxChars) {
    if (text.length <= maxChars) return text;
    return '${text.substring(0, maxChars - 1)}…';
  }
}

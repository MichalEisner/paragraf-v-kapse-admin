import 'package:cloud_firestore/cloud_firestore.dart';

/// Bezpečně parsuje Firestore [Timestamp], ISO8601 [String], epoch ms [int] nebo [DateTime].
DateTime? parseFlexibleDateTime(dynamic raw) {
  if (raw == null) return null;
  if (raw is Timestamp) return raw.toDate();
  if (raw is DateTime) return raw;
  if (raw is String && raw.trim().isNotEmpty) {
    return DateTime.tryParse(raw.trim());
  }
  if (raw is int) {
    return DateTime.fromMillisecondsSinceEpoch(raw);
  }
  return null;
}

double parseDouble(dynamic raw, {double fallback = 0.0}) {
  if (raw is num) return raw.toDouble();
  if (raw is String) {
    return double.tryParse(raw.replaceAll(',', '.').trim()) ?? fallback;
  }
  return fallback;
}

int parseInt(dynamic raw, {int fallback = 0}) {
  if (raw is int) return raw;
  if (raw is num) return raw.toInt();
  if (raw is String) return int.tryParse(raw.trim()) ?? fallback;
  return fallback;
}

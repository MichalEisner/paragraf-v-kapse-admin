import 'package:cloud_firestore/cloud_firestore.dart';

import 'firestore_helpers.dart';

/// Lehký synchronizační manifest (`app_config/sync_manifest`) pro offline cache klienta.
class SyncManifest {
  const SyncManifest({
    required this.lawExplanationsVersion,
    required this.taxParametersVersion,
    required this.lastUpdatedAt,
  });

  final int lawExplanationsVersion;
  final int taxParametersVersion;
  final DateTime lastUpdatedAt;

  factory SyncManifest.empty() {
    return SyncManifest(
      lawExplanationsVersion: 0,
      taxParametersVersion: 0,
      lastUpdatedAt: DateTime.fromMillisecondsSinceEpoch(0),
    );
  }

  factory SyncManifest.fromMap(Map<String, dynamic> data) {
    return SyncManifest(
      lawExplanationsVersion: parseInt(data['lawExplanationsVersion']),
      taxParametersVersion: parseInt(data['taxParametersVersion']),
      lastUpdatedAt:
          parseFlexibleDateTime(data['lastUpdatedAt']) ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap({bool useTimestamp = true}) {
    return {
      'lawExplanationsVersion': lawExplanationsVersion,
      'taxParametersVersion': taxParametersVersion,
      'lastUpdatedAt': useTimestamp
          ? Timestamp.fromDate(lastUpdatedAt)
          : lastUpdatedAt.toIso8601String(),
    };
  }
}

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/sync_manifest.dart';
import 'demo_seed_data.dart';

/// Repozitář pro čtení synchronizačního manifestu (`app_config/sync_manifest`).
abstract class DashboardRepository {
  Stream<SyncManifest> watchSyncManifest();
}

class FirestoreDashboardRepository implements DashboardRepository {
  FirestoreDashboardRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  @override
  Stream<SyncManifest> watchSyncManifest() {
    return _firestore
        .collection('app_config')
        .doc('sync_manifest')
        .snapshots()
        .map((snap) {
      final data = snap.data();
      if (!snap.exists || data == null) {
        return SyncManifest.empty();
      }
      return SyncManifest.fromMap(data);
    });
  }
}

class DemoDashboardRepository implements DashboardRepository {
  DemoDashboardRepository({SyncManifest? initial})
      : _manifest = initial ?? DemoSeedData.manifest;

  SyncManifest _manifest;

  void updateVersion({int? lawVersion, int? taxVersion}) {
    _manifest = SyncManifest(
      lawExplanationsVersion: lawVersion ?? _manifest.lawExplanationsVersion,
      taxParametersVersion: taxVersion ?? _manifest.taxParametersVersion,
      lastUpdatedAt: DateTime.now(),
    );
  }

  @override
  Stream<SyncManifest> watchSyncManifest() => Stream.value(_manifest);
}

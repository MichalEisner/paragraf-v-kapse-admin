import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/tax_parameters.dart';
import 'demo_seed_data.dart';

/// Repozitář pro daňové a mzdové parametry (`app_config/tax_parameters`).
abstract class TaxParametersRepository {
  Stream<TaxParameters> watchCurrent();
  Stream<List<TaxParameters>> watchHistory();
  Future<void> publishNewParameters({
    required TaxParameters parameters,
    required String changeNote,
    required String adminUid,
  });
}

class FirestoreTaxParametersRepository implements TaxParametersRepository {
  FirestoreTaxParametersRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  DocumentReference<Map<String, dynamic>> get _currentDoc =>
      _firestore.collection('app_config').doc('tax_parameters');

  CollectionReference<Map<String, dynamic>> get _historyCol =>
      _firestore.collection('tax_parameters_history');

  DocumentReference<Map<String, dynamic>> get _manifestDoc =>
      _firestore.collection('app_config').doc('sync_manifest');

  @override
  Stream<TaxParameters> watchCurrent() {
    return _currentDoc.snapshots().map((snap) {
      final data = snap.data();
      if (!snap.exists || data == null) {
        return TaxParameters.defaults();
      }
      return TaxParameters.fromMap(data);
    });
  }

  @override
  Stream<List<TaxParameters>> watchHistory() {
    return _historyCol
        .orderBy('version', descending: true)
        .limit(20)
        .snapshots()
        .map((snap) =>
            snap.docs.map((d) => TaxParameters.fromMap(d.data())).toList());
  }

  @override
  Future<void> publishNewParameters({
    required TaxParameters parameters,
    required String changeNote,
    required String adminUid,
  }) async {
    final now = DateTime.now();
    await _firestore.runTransaction((tx) async {
      final currentSnap = await tx.get(_currentDoc);
      final manifestSnap = await tx.get(_manifestDoc);

      var nextVersion = 1;
      if (currentSnap.exists && currentSnap.data() != null) {
        final previous = TaxParameters.fromMap(currentSnap.data()!);
        nextVersion = previous.version + 1;
        tx.set(
          _historyCol.doc('v_${previous.version}_${now.millisecondsSinceEpoch}'),
          previous.toMap(useTimestamp: true),
        );
      }

      final updated = parameters.copyWith(
        version: nextVersion,
        updatedAt: now,
        changeNote: changeNote.trim(),
        updatedByUid: adminUid,
      );

      tx.set(_currentDoc, updated.toMap(useTimestamp: true));

      final currentManifestTaxVer = manifestSnap.exists
          ? ((manifestSnap.data()?['taxParametersVersion'] as num?)?.toInt() ??
              0)
          : 0;
      final newManifestTaxVer =
          nextVersion > currentManifestTaxVer ? nextVersion : currentManifestTaxVer + 1;

      tx.set(
        _manifestDoc,
        {
          'taxParametersVersion': newManifestTaxVer,
          'lastUpdatedAt': Timestamp.fromDate(now),
        },
        SetOptions(merge: true),
      );
    });
  }
}

/// In-memory ukázkový a testovací repozitář daňových parametrů.
class DemoTaxParametersRepository implements TaxParametersRepository {
  DemoTaxParametersRepository({
    TaxParameters? initial,
    List<TaxParameters>? history,
    this.onManifestBump,
  })  : _current = initial ?? DemoSeedData.taxParameters,
        _history = List<TaxParameters>.from(history ?? DemoSeedData.taxHistory);

  TaxParameters _current;
  final List<TaxParameters> _history;
  final void Function(int newVersion)? onManifestBump;

  final _currentController = StreamController<TaxParameters>.broadcast();
  final _historyController = StreamController<List<TaxParameters>>.broadcast();

  @override
  Stream<TaxParameters> watchCurrent() async* {
    yield _current;
    yield* _currentController.stream;
  }

  @override
  Stream<List<TaxParameters>> watchHistory() async* {
    yield List<TaxParameters>.unmodifiable(_history);
    yield* _historyController.stream;
  }

  @override
  Future<void> publishNewParameters({
    required TaxParameters parameters,
    required String changeNote,
    required String adminUid,
  }) async {
    final now = DateTime.now();
    _history.insert(0, _current);
    final nextVersion = _current.version + 1;
    _current = parameters.copyWith(
      version: nextVersion,
      updatedAt: now,
      changeNote: changeNote.trim(),
      updatedByUid: adminUid,
    );
    _currentController.add(_current);
    _historyController.add(List<TaxParameters>.unmodifiable(_history));
    onManifestBump?.call(nextVersion);
  }
}

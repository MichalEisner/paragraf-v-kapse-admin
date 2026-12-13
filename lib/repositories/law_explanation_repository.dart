import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/law_explanation.dart';
import 'demo_seed_data.dart';

/// Repozitář pro edukační obsah (`law_explanations`) a synchronizační manifest.
abstract class LawExplanationRepository {
  Stream<List<LawExplanation>> watchAll();
  Future<void> saveExplanation(LawExplanation explanation, {bool isNew = false});
  Future<void> togglePublished(LawExplanation explanation, bool isPublished);
  Future<void> deleteExplanation(LawExplanation explanation);
  Future<void> reorderExplanations(List<LawExplanation> orderedItems);

  /// Idempotentně nahraje chybějící výchozí vysvětlivky.
  /// Vrací počet nově nahraných položek (existující dokumenty nikdy nepřepisuje).
  Future<int> seedDefaultExplanations(List<LawExplanation> defaults);
}

class FirestoreLawExplanationRepository implements LawExplanationRepository {
  FirestoreLawExplanationRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _col =>
      _firestore.collection('law_explanations');

  DocumentReference<Map<String, dynamic>> get _manifestDoc =>
      _firestore.collection('app_config').doc('sync_manifest');

  Map<String, dynamic> _manifestBumpPayload() => {
        'lawExplanationsVersion': FieldValue.increment(1),
        'lastUpdatedAt': FieldValue.serverTimestamp(),
      };

  @override
  Stream<List<LawExplanation>> watchAll() {
    return _col.orderBy('sortOrder').snapshots().map((snap) {
      return snap.docs
          .map((d) => LawExplanation.fromMap(d.data(), docId: d.id))
          .toList();
    });
  }

  @override
  Future<void> saveExplanation(
    LawExplanation explanation, {
    bool isNew = false,
  }) async {
    await _firestore.runTransaction((tx) async {
      final docRef = _col.doc(explanation.id);
      final existingSnap = await tx.get(docRef);

      final wasPublished = existingSnap.exists &&
          (existingSnap.data()?['isPublished'] as bool? ?? false);
      final prevVersion = existingSnap.exists
          ? ((existingSnap.data()?['version'] as num?)?.toInt() ?? 0)
          : 0;

      final shouldBumpManifest = explanation.isPublished || wasPublished;
      final nextItemVersion = isNew && !existingSnap.exists ? 1 : prevVersion + 1;

      final data = explanation
          .copyWith(version: nextItemVersion)
          .toMap(useTimestamp: true);
      data['updatedAt'] = FieldValue.serverTimestamp();

      tx.set(docRef, data);

      if (shouldBumpManifest) {
        tx.set(_manifestDoc, _manifestBumpPayload(), SetOptions(merge: true));
      }
    });
  }

  @override
  Future<void> togglePublished(
    LawExplanation explanation,
    bool isPublished,
  ) async {
    if (explanation.isPublished == isPublished) return;

    final batch = _firestore.batch();
    batch.update(_col.doc(explanation.id), {
      'isPublished': isPublished,
      'version': FieldValue.increment(1),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    batch.set(_manifestDoc, _manifestBumpPayload(), SetOptions(merge: true));
    await batch.commit();
  }

  @override
  Future<void> deleteExplanation(LawExplanation explanation) async {
    await _firestore.runTransaction((tx) async {
      final docRef = _col.doc(explanation.id);
      final existingSnap = await tx.get(docRef);
      final wasPublished = existingSnap.exists &&
          (existingSnap.data()?['isPublished'] as bool? ?? false);

      tx.delete(docRef);

      if (wasPublished) {
        tx.set(_manifestDoc, _manifestBumpPayload(), SetOptions(merge: true));
      }
    });
  }

  @override
  Future<void> reorderExplanations(List<LawExplanation> orderedItems) async {
    final hasAnyPublished = orderedItems.any((e) => e.isPublished);
    final batch = _firestore.batch();
    var anyChanged = false;

    for (var i = 0; i < orderedItems.length; i++) {
      final item = orderedItems[i];
      if (item.sortOrder != i) {
        anyChanged = true;
        batch.update(_col.doc(item.id), {
          'sortOrder': i,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
    }

    if (!anyChanged) return;

    if (hasAnyPublished) {
      batch.set(_manifestDoc, _manifestBumpPayload(), SetOptions(merge: true));
    }
    await batch.commit();
  }

  @override
  Future<int> seedDefaultExplanations(List<LawExplanation> defaults) async {
    final existingSnap = await _col.get();
    final existingIds = existingSnap.docs.map((d) => d.id).toSet();

    final missing =
        defaults.where((item) => !existingIds.contains(item.id)).toList();
    if (missing.isEmpty) {
      return 0;
    }

    final batch = _firestore.batch();
    for (final item in missing) {
      final payload = item
          .copyWith(isPublished: true, version: 1)
          .toMap(useTimestamp: true);
      payload['updatedAt'] = FieldValue.serverTimestamp();
      batch.set(_col.doc(item.id), payload);
    }

    batch.set(_manifestDoc, _manifestBumpPayload(), SetOptions(merge: true));
    await batch.commit();
    return missing.length;
  }
}

/// In-memory ukázkový a testovací repozitář vysvětlivek.
class DemoLawExplanationRepository implements LawExplanationRepository {
  DemoLawExplanationRepository({
    List<LawExplanation>? initial,
    this.onManifestBump,
  }) : _items = List<LawExplanation>.from(initial ?? DemoSeedData.explanations);

  final List<LawExplanation> _items;
  final void Function(int newVersion)? onManifestBump;
  final _controller = StreamController<List<LawExplanation>>.broadcast();
  int _manifestVersion = DemoSeedData.manifest.lawExplanationsVersion;

  int get currentManifestVersion => _manifestVersion;

  void _emit() {
    final sorted = List<LawExplanation>.from(_items)
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    _controller.add(sorted);
  }

  @override
  Stream<List<LawExplanation>> watchAll() async* {
    final sorted = List<LawExplanation>.from(_items)
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    yield sorted;
    yield* _controller.stream;
  }

  @override
  Future<void> saveExplanation(
    LawExplanation explanation, {
    bool isNew = false,
  }) async {
    final now = DateTime.now();
    final idx = _items.indexWhere((e) => e.id == explanation.id);
    final wasPublished = idx != -1 && _items[idx].isPublished;
    final prevVersion = idx != -1 ? _items[idx].version : 0;

    final updated = explanation.copyWith(
      version: isNew && idx == -1 ? 1 : prevVersion + 1,
      updatedAt: now,
    );

    if (idx == -1) {
      _items.add(updated);
    } else {
      _items[idx] = updated;
    }

    if (updated.isPublished || wasPublished) {
      _manifestVersion++;
      onManifestBump?.call(_manifestVersion);
    }
    _emit();
  }

  @override
  Future<void> togglePublished(
    LawExplanation explanation,
    bool isPublished,
  ) async {
    final idx = _items.indexWhere((e) => e.id == explanation.id);
    if (idx == -1 || _items[idx].isPublished == isPublished) return;
    _items[idx] = _items[idx].copyWith(
      isPublished: isPublished,
      version: _items[idx].version + 1,
      updatedAt: DateTime.now(),
    );
    _manifestVersion++;
    onManifestBump?.call(_manifestVersion);
    _emit();
  }

  @override
  Future<void> deleteExplanation(LawExplanation explanation) async {
    final idx = _items.indexWhere((e) => e.id == explanation.id);
    if (idx == -1) return;
    final wasPublished = _items[idx].isPublished;
    _items.removeAt(idx);
    if (wasPublished) {
      _manifestVersion++;
      onManifestBump?.call(_manifestVersion);
    }
    _emit();
  }

  @override
  Future<void> reorderExplanations(List<LawExplanation> orderedItems) async {
    final now = DateTime.now();
    final anyPublished = orderedItems.any((e) => e.isPublished);
    var anyChanged = false;
    for (var i = 0; i < orderedItems.length; i++) {
      final item = orderedItems[i];
      final idx = _items.indexWhere((e) => e.id == item.id);
      if (idx != -1 && _items[idx].sortOrder != i) {
        anyChanged = true;
        _items[idx] = _items[idx].copyWith(sortOrder: i, updatedAt: now);
      }
    }
    if (anyChanged && anyPublished) {
      _manifestVersion++;
      onManifestBump?.call(_manifestVersion);
    }
    _emit();
  }

  @override
  Future<int> seedDefaultExplanations(List<LawExplanation> defaults) async {
    final existingIds = _items.map((e) => e.id).toSet();
    final now = DateTime.now();
    var added = 0;
    for (final item in defaults) {
      if (!existingIds.contains(item.id)) {
        _items.add(
          item.copyWith(
            isPublished: true,
            version: 1,
            updatedAt: now,
          ),
        );
        added++;
      }
    }
    if (added > 0) {
      _manifestVersion++;
      onManifestBump?.call(_manifestVersion);
      _emit();
    }
    return added;
  }
}

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:gym_app/data/exercise_model.dart';

class ExerciseFirestoreService {
  ExerciseFirestoreService({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  /// Fetches the exercise database from Firestore.
  ///
  /// Schema (recommended):
  /// - collection: `exercise_pages`
  /// - docs: `p0`, `p1`, ...
  /// - fields:
  ///   - `index`: int (for ordering)
  ///   - `items`: List<Map<String, dynamic>> (Exercise JSON)
  Future<List<Exercise>> fetchAllExercises() async {
    final snap = await _firestore
        .collection('exercise_pages')
        .orderBy('index')
        .get();

    final out = <Exercise>[];
    final seen = <String>{};

    for (final doc in snap.docs) {
      final data = doc.data();
      final items = data['items'];
      if (items is! List) continue;

      for (final raw in items) {
        if (raw is! Map) continue;
        final ex = Exercise.fromJson(Map<String, dynamic>.from(raw));
        if (ex.id.isEmpty) continue;
        if (seen.add(ex.id)) {
          out.add(ex);
        }
      }
    }

    return out;
  }

  Future<List<Exercise>> fetchAllExercisesWithProgress({
    void Function(int loaded, int total)? onProgress,
  }) async {
    final snap = await _firestore
        .collection('exercise_pages')
        .orderBy('index')
        .get();

    var total = 0;
    for (final doc in snap.docs) {
      final data = doc.data();
      final t = data['totalExercises'];
      if (t is int && t > 0) {
        total = t;
        break;
      }
    }
    if (total == 0) {
      for (final doc in snap.docs) {
        final data = doc.data();
        final items = data['items'];
        if (items is List) total += items.length;
      }
    }

    final out = <Exercise>[];
    final seen = <String>{};
    var loaded = 0;
    onProgress?.call(loaded, total);

    for (final doc in snap.docs) {
      final data = doc.data();
      final items = data['items'];
      if (items is! List) continue;

      for (final raw in items) {
        if (raw is! Map) continue;
        final ex = Exercise.fromJson(Map<String, dynamic>.from(raw));
        if (ex.id.isEmpty) continue;
        if (seen.add(ex.id)) {
          out.add(ex);
          loaded++;
        }
      }

      onProgress?.call(loaded, total);
    }

    return out;
  }

  Future<void> writeExercisePages(
    List<Exercise> exercises, {
    int pageSize = 250,
  }) async {
    if (exercises.isEmpty) return;

    final pages = <List<Exercise>>[];
    for (var i = 0; i < exercises.length; i += pageSize) {
      final end = (i + pageSize) > exercises.length ? exercises.length : (i + pageSize);
      pages.add(exercises.sublist(i, end));
    }

    for (var pageIndex = 0; pageIndex < pages.length; pageIndex++) {
      final docId = 'p$pageIndex';
      final items = pages[pageIndex].map((e) => e.toJson()).toList();
      await _firestore.collection('exercise_pages').doc(docId).set({
        'index': pageIndex,
        'items': items,
        'updatedAt': FieldValue.serverTimestamp(),
        'schemaVersion': 1,
        'pageSize': pageSize,
        'totalExercises': exercises.length,
      });
    }
  }

  Future<void> clearExercisePages() async {
    final snap = await _firestore.collection('exercise_pages').get();
    final batch = _firestore.batch();
    for (final doc in snap.docs) {
      batch.delete(doc.reference);
    }
    await batch.commit();
  }
}

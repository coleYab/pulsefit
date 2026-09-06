import 'package:flutter/foundation.dart';
import 'package:gym_app/data/exercise_api_service.dart';
import 'package:gym_app/data/exercise_firestore_service.dart';

class ExerciseFirestoreSeeder {
  ExerciseFirestoreSeeder({
    ExerciseApiService? api,
    ExerciseFirestoreService? firestore,
  })  : _api = api ?? ExerciseApiService(),
        _firestore = firestore ?? ExerciseFirestoreService();

  final ExerciseApiService _api;
  final ExerciseFirestoreService _firestore;

  Future<void> seed({
    int totalLimit = 1500,
    int pageSize = 250,
    bool clearBeforeWrite = true,
  }) async {
    debugPrint(
      'ExerciseFirestoreSeeder: starting seed totalLimit=$totalLimit pageSize=$pageSize clear=$clearBeforeWrite',
    );

    final exercises = await _api.fetchAllExercises(totalLimit: totalLimit);
    debugPrint('ExerciseFirestoreSeeder: fetched ${exercises.length} exercises');

    if (clearBeforeWrite) {
      await _firestore.clearExercisePages();
      debugPrint('ExerciseFirestoreSeeder: cleared existing exercise_pages');
    }

    await _firestore.writeExercisePages(exercises, pageSize: pageSize);
    debugPrint('ExerciseFirestoreSeeder: wrote exercise_pages successfully');
  }
}

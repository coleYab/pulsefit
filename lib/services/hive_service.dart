import 'package:flutter/foundation.dart';
import 'package:gym_app/data/exercise_model.dart';
import 'package:hive_flutter/hive_flutter.dart';

class HiveService {
  static const String exerciseBoxName = 'exercise_v2';
  static const String exerciseCacheKey = 'all_exercises';
  static const String _legacyBoxName = 'exercise_db';

  static Future<void> init() async {
    // Initialize Hive with the app's documents directory
    await Hive.initFlutter();

    // Open the exercise box
    await Hive.openBox(exerciseBoxName);
    
    // One-time migration from legacy box if it exists
    await _migrateLegacyBoxIfNeeded();
  }
  
  static Future<void> _migrateLegacyBoxIfNeeded() async {
    if (!await Hive.boxExists(_legacyBoxName)) return;
    
    try {
      final legacyBox = await Hive.openBox(_legacyBoxName);
      final exerciseBox = Hive.box(exerciseBoxName);
      
      if (!exerciseBox.containsKey(exerciseCacheKey) && 
          legacyBox.containsKey(exerciseCacheKey)) {
        final legacyData = legacyBox.get(exerciseCacheKey);
        if (legacyData is List) {
          await exerciseBox.put(exerciseCacheKey, legacyData);
        }
      }
      
      // Clean up legacy box after migration
      await legacyBox.deleteFromDisk();
    } catch (e) {
      debugPrint('Error during legacy box migration: $e');
    }
  }

  static List<Exercise>? readCachedExercises() {
    final box = Hive.box(exerciseBoxName);
    final raw = box.get(exerciseCacheKey);
    if (raw is! List) return null;

    try {
      final list = raw
          .whereType<Map>()
          .map((e) => Exercise.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      if (list.isEmpty) return null;
      return list;
    } catch (e) {
      debugPrint('Error reading cached exercises: $e');
      return null;
    }
  }

  static Future<void> writeCachedExercises(List<Exercise> exercises) async {
    final box = Hive.box(exerciseBoxName);
    final jsonList = exercises.map((e) => e.toJson()).toList();
    await box.put(exerciseCacheKey, jsonList);
  }
  
  static Future<void> clearCache() async {
    final box = Hive.box(exerciseBoxName);
    await box.clear();
  }
}

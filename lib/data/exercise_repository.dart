import 'package:gym_app/data/exercise_api_service.dart';
import 'package:gym_app/data/exercise_model.dart';
import 'package:hive_flutter/hive_flutter.dart';

class ExerciseRepository {
  ExerciseRepository({ExerciseApiService? apiService})
      : _apiService = apiService ?? ExerciseApiService();

  static const String _boxName = 'exercise_v2';
  static const String _cacheKey = 'all_exercises';
  static const String _legacyBoxName = 'exercise_db';

  final ExerciseApiService _apiService;

  List<Exercise>? _inMemoryCache;

  Future<List<Exercise>> loadExercises() async {
    if (_inMemoryCache != null) {
      return _inMemoryCache!;
    }

    final box = await Hive.openBox(_boxName);

    // One-time migration: exercise_db -> exercise_v2 (global/system data)
    if (!box.containsKey(_cacheKey)) {
      final legacyBox = await Hive.openBox(_legacyBoxName);
      final legacyCached = legacyBox.get(_cacheKey);
      if (legacyCached is List) {
        await box.put(_cacheKey, legacyCached);
      }
    }

    final cached = box.get(_cacheKey);

    if (cached is List) {
      try {
        final list = cached
            .cast<Map>()
            .map((e) => Exercise.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        _inMemoryCache = list;
        return list;
      } catch (_) {
        // If cache is corrupted, fall through to refetch.
      }
    }

    final fetched = await _apiService.fetchAllExercises();
    _inMemoryCache = fetched;

    await box.put(
      _cacheKey,
      fetched.map((e) => e.toJson()).toList(),
    );

    return fetched;
  }

  Future<List<Exercise>> loadExercisesOrThrowIfOffline(
      Future<bool> Function() isOnline) async {
    try {
      return await loadExercises();
    } catch (e) {
      final box = await Hive.openBox(_boxName);
      final cached = box.get(_cacheKey);
      if (cached is List) {
        try {
          final list = cached
              .cast<Map>()
              .map((e) => Exercise.fromJson(Map<String, dynamic>.from(e)))
              .toList();
          _inMemoryCache = list;
          return list;
        } catch (_) {
          // ignore and fall through
        }
      }

      final online = await isOnline();
      if (!online) {
        throw Exception(
          'Exercise database not downloaded yet. Connect to the internet once to load exercises.',
        );
      }

      rethrow;
    }
  }

  // Filtering helpers for later UI phases
  List<Exercise> filterBySearch(List<Exercise> source, String query) {
    if (query.trim().isEmpty) return source;
    final lower = query.toLowerCase();
    return source
        .where((e) => e.name.toLowerCase().contains(lower))
        .toList();
  }

  List<Exercise> filterByEquipment(List<Exercise> source, String equipment) {
    final lower = equipment.toLowerCase();
    return source
        .where((e) => e.equipment.toLowerCase() == lower)
        .toList();
  }

  List<Exercise> filterHome(List<Exercise> source) {
    const homeEquipment = {
      'body weight',
      'band',
      'yoga mat',
      'foam roller',
    };
    return source
        .where((e) => homeEquipment.contains(e.equipment.toLowerCase()))
        .toList();
  }

  List<Exercise> filterGym(List<Exercise> source) {
    const homeEquipment = {
      'body weight',
      'band',
      'yoga mat',
      'foam roller',
    };
    return source
        .where((e) => !homeEquipment.contains(e.equipment.toLowerCase()))
        .toList();
  }

  List<Exercise> filterCardio(List<Exercise> source) {
    return source
        .where((e) => e.bodyPart.toLowerCase() == 'cardio')
        .toList();
  }

  List<Exercise> filterByBodyPart(List<Exercise> source, String bodyPart) {
    final lower = bodyPart.toLowerCase();
    return source.where((e) => e.bodyPart.toLowerCase() == lower).toList();
  }

  List<Exercise> filterLegs(List<Exercise> source) {
    const legParts = {'upper legs', 'lower legs'};
    return source
        .where((e) => legParts.contains(e.bodyPart.toLowerCase()))
        .toList();
  }

  List<Exercise> filterArms(List<Exercise> source) {
    const armParts = {'upper arms', 'lower arms', 'forearms'};
    return source
        .where((e) => armParts.contains(e.bodyPart.toLowerCase()))
        .toList();
  }

  List<Exercise> filterAbsCore(List<Exercise> source) {
    const coreParts = {'waist', 'abs', 'core'};
    return source
        .where((e) => coreParts.contains(e.bodyPart.toLowerCase()))
        .toList();
  }
}

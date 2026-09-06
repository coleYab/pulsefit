import 'package:flutter/foundation.dart';
import 'package:gym_app/data/exercise_api_service.dart';
import 'package:gym_app/data/exercise_firestore_service.dart';
import 'package:gym_app/data/exercise_model.dart';
import 'package:gym_app/services/hive_service.dart';

class ExerciseRepository {
  ExerciseRepository({
    ExerciseApiService? apiService,
    ExerciseFirestoreService? firestoreService,
  })  : _apiService = apiService ?? ExerciseApiService(),
        _firestoreService = firestoreService ?? ExerciseFirestoreService();

  final ExerciseApiService _apiService;
  final ExerciseFirestoreService _firestoreService;

  List<Exercise>? _inMemoryCache;

  Future<List<Exercise>> loadExercises({
    void Function(int loaded, int total)? onProgress,
  }) async {
    // Return from memory cache if available
    if (_inMemoryCache != null) {
      onProgress?.call(_inMemoryCache!.length, _inMemoryCache!.length);
      return _inMemoryCache!;
    }

    try {
      final cached = HiveService.readCachedExercises();
      if (cached != null && cached.isNotEmpty) {
        _inMemoryCache = cached;
        onProgress?.call(cached.length, cached.length);
        return cached;
      }

      final fetched = await _firestoreService.fetchAllExercisesWithProgress(
        onProgress: onProgress,
      );
      if (fetched.isNotEmpty) {
        await HiveService.writeCachedExercises(fetched);
        _inMemoryCache = fetched;
        onProgress?.call(fetched.length, fetched.length);
        return fetched;
      }

      throw Exception(
        'No exercises found in Firestore. Seed the exercise_pages collection first.',
      );
      
    } catch (e) {
      debugPrint('Error loading exercises: $e');
      // If we have any cached data, return it even if there was an error
      try {
        final cached = HiveService.readCachedExercises();
        if (cached != null && cached.isNotEmpty) {
          _inMemoryCache = cached;
          return cached;
        }
      } catch (e) {
        debugPrint('Error getting cached exercises: $e');
      }
      
      // If we have nothing cached, rethrow the original error
      rethrow;
    }
  }

  Future<Exercise> getExerciseDetailsById(String id) async {
    final trimmed = id.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Exercise id is empty');
    }

    final current = await loadExercises();
    final existingIndex = current.indexWhere((e) => e.id == trimmed);
    final existing = existingIndex == -1 ? null : current[existingIndex];
    if (existing != null) {
      return existing;
    }

    final fetched = await _apiService.fetchExerciseById(trimmed);

    if (_inMemoryCache == null) {
      _inMemoryCache = current;
    }

    if (existingIndex == -1) {
      _inMemoryCache = [..._inMemoryCache!, fetched];
    } else {
      final updated = [..._inMemoryCache!];
      updated[existingIndex] = fetched;
      _inMemoryCache = updated;
    }

    try {
      await HiveService.writeCachedExercises(_inMemoryCache!);
    } catch (e) {
      debugPrint('Error updating cached exercise details: $e');
    }

    return fetched;
  }

  Future<List<Exercise>> loadExercisesOrThrowIfOffline(
      Future<bool> Function() isOnline) async {
    try {
      return await loadExercises();
    } catch (e) {
      final cached = HiveService.readCachedExercises();
      if (cached != null && cached.isNotEmpty) {
        _inMemoryCache = cached;
        return cached;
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

  List<Exercise> getFilteredExercises({
    required String searchQuery,
    required List<String> activeFilters,
    required List<Exercise> allLocalExercises,
  }) {
    final q = searchQuery.trim().toLowerCase();

    final equipmentFilters = <String>[];
    final otherFilters = <String>[];
    for (final raw in activeFilters) {
      final f = raw.trim().toLowerCase();
      if (f.isEmpty) continue;

      final isEquipment =
          f.startsWith('equip:') ||
          f == 'bodyweight' ||
          f == 'body weight' ||
          f == 'dumbbell' ||
          f == 'barbell';
      if (isEquipment) {
        equipmentFilters.add(f);
      } else {
        otherFilters.add(f);
      }
    }

    const categoryKeys = {
      'chest',
      'back',
      'legs',
      'arms',
      'abs_core',
      'abs/core',
      'abs',
      'core',
      'cardio',
      'cardio_cat',
    };

    bool isCategoryFilter(String filter) {
      final f = filter.trim().toLowerCase();
      return categoryKeys.contains(f);
    }

    bool matchesCategory(Exercise exercise, String category) {
      final f = category.trim().toLowerCase();
      final bodyPart = exercise.bodyPart.toLowerCase();
      final target = exercise.target.toLowerCase();

      return switch (f) {
        'chest' => const {
              'pectorals',
              'serratus anterior',
            }.contains(target) ||
            bodyPart == 'chest',
        'back' => const {
              'lats',
              'traps',
              'upper back',
              'levator scapulae',
              'spine',
            }.contains(target) ||
            bodyPart == 'back',
        'legs' => const {
              'quads',
              'hamstrings',
              'glutes',
              'calves',
              'adductors',
              'abductors',
            }.contains(target) ||
            const {'upper legs', 'lower legs'}.contains(bodyPart),
        'arms' => const {
              'biceps',
              'triceps',
              'forearms',
              'delts',
            }.contains(target) ||
            const {'upper arms', 'lower arms'}.contains(bodyPart),
        'cardio' || 'cardio_cat' =>
          target == 'cardiovascular system' || bodyPart == 'cardio',
        'abs_core' || 'abs/core' || 'abs' || 'core' =>
          target == 'abs' || bodyPart == 'waist',
        _ => true,
      };
    }

    return allLocalExercises.where((exercise) {
      final name = exercise.name.toLowerCase();
      final equipment = exercise.equipment.toLowerCase();

      final matchesSearch = q.isEmpty || name.contains(q);
      if (!matchesSearch) return false;

      if (equipmentFilters.isEmpty && otherFilters.isEmpty) return true;

      final selectedCategories = otherFilters.where(isCategoryFilter).toList();
      final nonCategoryFilters = otherFilters.where((f) => !isCategoryFilter(f)).toList();

      if (selectedCategories.isNotEmpty) {
        final matchesAnyCategory = selectedCategories.any(
          (c) => matchesCategory(exercise, c),
        );
        if (!matchesAnyCategory) return false;
      }

      if (equipmentFilters.isNotEmpty) {
        final matchesAnyEquipment = equipmentFilters.any((f) {
          if (f == 'bodyweight' || f == 'body weight') {
            return equipment == 'body weight';
          }
          if (f == 'dumbbell') return equipment == 'dumbbell';
          if (f == 'barbell') return equipment == 'barbell';
          if (f.startsWith('equip:')) return equipment == f.substring(6);
          return false;
        });

        if (!matchesAnyEquipment) return false;
      }

      for (final f in nonCategoryFilters) {
        final passes = switch (f) {
          // Location (custom logic)
          'home' => const {
              'body weight',
              'resistance band',
              'assisted',
              'medicine ball',
            }.contains(equipment),
          'gym' => const {
              'barbell',
              'cable',
              'leverage machine',
              'smith machine',
            }.contains(equipment),

          // Unknown filter key: ignore
          _ => true,
        };

        if (!passes) return false;
      }

      return true;
    }).toList();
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

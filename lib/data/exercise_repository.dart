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

        // Guard against the ExerciseDB default-limit trap.
        // If we accidentally cached only a tiny subset, treat it as corrupted.
        if (list.length >= 100) {
          // Auto-heal: if any exercise has an empty or malformed gifUrl, refetch all.
          final hasBadGif = list.any((e) {
            final raw = e.gifUrl.trim();
            if (raw.isEmpty) return true;
            final uri = Uri.tryParse(raw);
            return uri == null || !uri.hasScheme;
          });
          if (hasBadGif) {
            // Prefer keeping the app usable over forcing a refetch.
            // Try to refetch to repair the cache, but if the API is rate-limited
            // (e.g. 429) or offline, fall back to the cached list.
            try {
              final fetched = await _apiService.fetchAllExercises(totalLimit: 1500);
              _inMemoryCache = fetched;
              await box.put(
                _cacheKey,
                fetched.map((e) => e.toJson()).toList(),
              );
              return fetched;
            } catch (_) {
              _inMemoryCache = list;
              return list;
            }
          } else {
            _inMemoryCache = list;
            return list;
          }
        }

        await box.delete(_cacheKey);
      } catch (_) {
        // If cache is corrupted, fall through to refetch.
        await box.delete(_cacheKey);
      }
    }

    final fetched = await _apiService.fetchAllExercises(totalLimit: 1500);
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

    return allLocalExercises.where((exercise) {
      final name = exercise.name.toLowerCase();
      final equipment = exercise.equipment.toLowerCase();
      final bodyPart = exercise.bodyPart.toLowerCase();
      final target = exercise.target.toLowerCase();

      final matchesSearch = q.isEmpty || name.contains(q);
      if (!matchesSearch) return false;

      if (equipmentFilters.isEmpty && otherFilters.isEmpty) return true;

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

      for (final f in otherFilters) {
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

          // Body Part / Category
          // Prefer target-based mapping (from ExerciseDB targetList),
          // with bodyPart fallback for safety.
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
          'cardio' => target == 'cardiovascular system' || bodyPart == 'cardio',

          // Existing app chips
          'abs_core' || 'abs/core' || 'abs' || 'core' =>
            target == 'abs' || bodyPart == 'waist',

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

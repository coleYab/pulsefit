import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:gym_app/models/exercise.dart';
import 'package:gym_app/models/workout.dart';
import 'package:gym_app/services/sync_service.dart';
import 'package:hive/hive.dart';

class WorkoutData extends ChangeNotifier {
  final Box _box;

  List<Workout> workoutList = [];
  Map<String, List<String>> completedWorkoutsPerDay = {};
  List<Map<String, dynamic>> sessionHistory = [];

  WorkoutData(this._box) {
    _loadData();
  }

  String _generateExerciseId(String workoutName, String exerciseName) {
    final timestamp = DateTime.now().microsecondsSinceEpoch;
    return '${workoutName}_${exerciseName}_$timestamp';
  }

  void _loadData() {
    final workoutsData = _box.get('workouts');
    final historyData = _box.get('history');
    final sessionsData = _box.get('sessions');

    if (workoutsData != null) {
      workoutList = (workoutsData as List)
          .map(
            (w) {
              final workoutName = w['name'] as String;
              final exercisesData = w['exercises'] as List;
              return Workout(
                name: workoutName,
                exercises: exercisesData
                    .map(
                      (e) => Exercise(
                        id: (e as Map)['id'] as String? ??
                            '${workoutName}_${e['name']}',
                        name: e['name'] as String,
                        weight: e['weight'] as String,
                        reps: e['reps'] as String,
                        sets: e['sets'] as String,
                        distanceKm: (e['distanceKm'] as String?) ?? '',
                        durationMinutes: (e['durationMinutes'] as String?) ?? '',
                        isCompleted: e['isCompleted'] as bool? ?? false,
                      ),
                    )
                    .toList(),
              );
            },
          )
          .toList();
    } else {
      workoutList = [
        Workout(
          name: "Upper Body",
          exercises: [
            Exercise(
              id: 'upper_body_bicep_curls',
              name: "Bicep curls",
              weight: "10",
              reps: "10",
              sets: "3",
            ),
          ],
        ),
      ];
      _saveWorkouts();
    }

    if (historyData != null) {
      completedWorkoutsPerDay = (historyData as Map).map(
        (key, value) => MapEntry(
          key as String,
          List<String>.from(value as List),
        ),
      );
    }

    if (sessionsData != null) {
      sessionHistory = List<Map<String, dynamic>>.from(
        (sessionsData as List).map((e) => Map<String, dynamic>.from(e as Map)),
      );
    }

    // If the app was reinstalled, the per-day completion map can be missing
    // even though sessionHistory was restored from Firestore.
    // Rebuild it from sessions so analytics/calendar history stays intact.
    if (completedWorkoutsPerDay.isEmpty && sessionHistory.isNotEmpty) {
      bool changed = false;
      for (final session in sessionHistory) {
        final workoutName = (session['workoutName'] as String?)?.trim() ?? '';
        if (workoutName.isEmpty) continue;

        final rawDate = (session['date'] as String?)?.trim() ?? '';
        final dt = DateTime.tryParse(rawDate);
        if (dt == null) continue;

        final key = _formatDate(dt);
        final list = completedWorkoutsPerDay[key] ?? <String>[];
        if (!list.contains(workoutName)) {
          list.add(workoutName);
          completedWorkoutsPerDay[key] = list;
          changed = true;
        }
      }
      if (changed) {
        _saveHistory();
      }
    }

    bool changedSessions = false;
    for (int i = 0; i < sessionHistory.length; i++) {
      final session = sessionHistory[i];
      final id = (session['id'] as String?)?.trim() ?? '';
      if (id.isNotEmpty) continue;
      session['id'] = '${DateTime.now().microsecondsSinceEpoch}_$i';
      changedSessions = true;
    }
    if (changedSessions) {
      _saveSessions();
    }

    _migrateSessionHistoryV2();
  }

  void _migrateSessionHistoryV2() {
    final alreadyMigrated = _box.get('sessions_migrated_v2') as bool? ?? false;
    if (alreadyMigrated) return;

    bool changed = false;

    for (final session in sessionHistory) {
      final exercises = session['exercises'];
      if (exercises is! List) continue;

      for (final item in exercises) {
        if (item is! Map) continue;
        final ex = Map<String, dynamic>.from(item);

        final name = (ex['name'] as String?) ?? '';
        if (name.isEmpty) continue;

        if (!ex.containsKey('benchmarkType')) {
          ex['benchmarkType'] = _inferBenchmarkType(name);
          changed = true;
        }

        if (!ex.containsKey('targetMuscle')) {
          ex['targetMuscle'] = _inferTargetMuscle(name, ex['benchmarkType']);
          changed = true;
        }

        item
          ..clear()
          ..addAll(ex);
      }
    }

    if (changed) {
      _saveSessions();
    }
    _box.put('sessions_migrated_v2', true);
  }

  String _inferBenchmarkType(String name) {
    final lower = name.toLowerCase();
    if (lower.contains('bench')) return 'benchpress';
    if (lower.contains('chest') && lower.contains('press')) return 'benchpress';
    if (lower.contains('squat')) return 'squat';
    if (lower.contains('deadlift')) return 'deadlift';
    return 'none';
  }

  String _inferTargetMuscle(String name, Object? benchmarkType) {
    final bt = benchmarkType?.toString().toLowerCase();
    if (bt == 'benchpress') return 'Chest';
    if (bt == 'squat') return 'Legs';
    if (bt == 'deadlift') return 'Back';

    final lower = name.toLowerCase();
    if (lower.contains('bench')) return 'Chest';
    if (lower.contains('press')) return 'Chest';
    if (lower.contains('row')) return 'Back';
    if (lower.contains('pull up') || lower.contains('pulldown')) return 'Back';
    if (lower.contains('squat') || lower.contains('lunge')) return 'Legs';
    if (lower.contains('curl')) return 'Arms';
    if (lower.contains('tricep')) return 'Arms';
    if (lower.contains('plank') || lower.contains('crunch')) return 'Core';

    return 'Unknown';
  }

  void _saveWorkouts() {
    final data = workoutList
        .map(
          (w) => {
            'name': w.name,
            'exercises': w.exercises
                .map(
                  (e) => {
                    'id': e.id,
                    'name': e.name,
                    'weight': e.weight,
                    'reps': e.reps,
                    'sets': e.sets,
                    'distanceKm': e.distanceKm,
                    'durationMinutes': e.durationMinutes,
                    'isCompleted': e.isCompleted,
                  },
                )
                .toList(),
          },
        )
        .toList();

    _box.put('workouts', data);
  }

  void _saveHistory() {
    _box.put('history', completedWorkoutsPerDay);
  }

  void _saveSessions() {
    _box.put('sessions', sessionHistory);
  }

  bool isWorkoutCompletedOnDate(String workoutName, DateTime date) {
    final key = _formatDate(date);
    final list = completedWorkoutsPerDay[key];
    if (list == null) return false;
    return list.contains(workoutName);
  }

  void _markWorkoutCompletedForDate(String workoutName, DateTime date) {
    final key = _formatDate(date);
    final completed = completedWorkoutsPerDay[key] ?? <String>[];
    if (!completed.contains(workoutName)) {
      completed.add(workoutName);
      completedWorkoutsPerDay[key] = completed;
      _saveHistory();
    }
  }

  List<Workout> getWorkoutList() {
    return workoutList;
  }

  int numberOfExercisesInWorkout(String workoutName) {
    Workout relevantWorkout = getRelevantWorkout(workoutName);

    return relevantWorkout.exercises.length;
  }

  void addWorkout(String name) {
    workoutList.add(Workout(name: name, exercises: []));
    _saveWorkouts();
    notifyListeners();
  }

  void upsertWorkoutFromPlan(String workoutName, List<Exercise> exercises) {
    final idx = workoutList.indexWhere((w) => w.name == workoutName);
    if (idx == -1) {
      workoutList.add(Workout(name: workoutName, exercises: exercises));
    } else {
      workoutList[idx] = Workout(name: workoutName, exercises: exercises);
    }
    _saveWorkouts();
    notifyListeners();
  }

  void deleteWorkout(String name) {
    workoutList.removeWhere((workout) => workout.name == name);
    _saveWorkouts();

    // Remove this workout from any completion history entries
    completedWorkoutsPerDay.updateAll((key, workouts) {
      workouts.remove(name);
      return workouts;
    });
    completedWorkoutsPerDay.removeWhere((key, workouts) => workouts.isEmpty);
    _saveHistory();

    notifyListeners();
  }

  void addExercise(
    String workoutName,
    String exerciseName,
    String weight,
    String reps,
    String sets,
    {
    String? exerciseId,
    String distanceKm = '',
    String durationMinutes = '',
  }
  ) {
    Workout relevantWorkout = getRelevantWorkout(workoutName);

    final normalized = exerciseName.trim().toLowerCase();
    if (normalized.isNotEmpty &&
        relevantWorkout.exercises.any(
          (e) => e.name.trim().toLowerCase() == normalized,
        )) {
      return;
    }

    relevantWorkout.exercises.add(
      Exercise(
        id: (exerciseId != null && exerciseId.trim().isNotEmpty)
            ? exerciseId.trim()
            : _generateExerciseId(workoutName, exerciseName),
        name: exerciseName,
        weight: weight,
        reps: reps,
        sets: sets,
        distanceKm: distanceKm,
        durationMinutes: durationMinutes,
      ),
    );
    _saveWorkouts();
    notifyListeners();
  }

  void deleteExercise(String workoutName, String exerciseName) {
    final workout = getRelevantWorkout(workoutName);
    workout.exercises.removeWhere((exercise) => exercise.name == exerciseName);
    _saveWorkouts();
    _updateCompletionForToday(workoutName);
    notifyListeners();
  }

  Map<String, dynamic> logSession(
    String workoutName,
    int durationSeconds, {
    DateTime? sessionDate,
  }) {
    final workout = getRelevantWorkout(workoutName);

    final effectiveDate = sessionDate ?? DateTime.now();

    double totalVolume = 0;
    int completedExercises = 0;

    final List<Map<String, dynamic>> exerciseSnapshots = [];

    for (final exercise in workout.exercises) {
      final weight = double.tryParse(exercise.weight);
      final reps = int.tryParse(exercise.reps);
      final sets = int.tryParse(exercise.sets);

      final benchmarkType = _inferBenchmarkType(exercise.name);
      final targetMuscle = _inferTargetMuscle(exercise.name, benchmarkType);

      if (exercise.isCompleted) {
        completedExercises++;
      }

      if (weight != null && reps != null && sets != null) {
        totalVolume += weight * reps * sets;
      }

      exerciseSnapshots.add({
        'id': exercise.id,
        'name': exercise.name,
        'benchmarkType': benchmarkType,
        'targetMuscle': targetMuscle,
        'weight': exercise.weight,
        'reps': exercise.reps,
        'sets': exercise.sets,
        'distanceKm': exercise.distanceKm,
        'durationMinutes': exercise.durationMinutes,
        'isCompleted': exercise.isCompleted,
      });
    }

    final entry = <String, dynamic>{
      'id': '${DateTime.now().microsecondsSinceEpoch}_${workoutName.hashCode}',
      'date': effectiveDate.toIso8601String(),
      'workoutName': workoutName,
      'durationSeconds': durationSeconds,
      'totalVolume': totalVolume,
      'totalExercises': workout.exercises.length,
      'completedExercises': completedExercises,
      'exercises': exerciseSnapshots,
    };

    sessionHistory.add(entry);
    _saveSessions();

    _markWorkoutCompletedForDate(workoutName, effectiveDate);
    notifyListeners();

    // Best-effort: push session to Firestore.
    // IMPORTANT: not awaiting means try/catch won't capture async failures.
    // Use catchError so failures don't crash and offline queue logic can run.
    unawaited(
      SyncService().pushSession(entry).catchError((_) {}),
    );

    return entry;
  }

  void updateExercise(
    String workoutName,
    String originalExerciseName,
    String newName,
    String weight,
    String reps,
    String sets,
    {
    String distanceKm = '',
    String durationMinutes = '',
  }
  ) {
    final workout = getRelevantWorkout(workoutName);
    final index = workout.exercises.indexWhere(
      (exercise) => exercise.name == originalExerciseName,
    );

    if (index != -1) {
      final existing = workout.exercises[index];
      workout.exercises[index] = Exercise(
        id: existing.id,
        name: newName,
        weight: weight,
        reps: reps,
        sets: sets,
        distanceKm: distanceKm,
        durationMinutes: durationMinutes,
        isCompleted: existing.isCompleted,
      );
      _saveWorkouts();
      _updateCompletionForToday(workoutName);
      notifyListeners();
    }
  }

  void checkOffExercise(String workoutName, String exerciseName) {
    Exercise relevantExercise = getRelevantExercise(workoutName, exerciseName);

    relevantExercise.isCompleted = !relevantExercise.isCompleted;
    _saveWorkouts();
    _updateCompletionForToday(workoutName);
    notifyListeners();
  }

  void _updateCompletionForToday(String workoutName) {
    final todayKey = _formatDate(DateTime.now());
    final relevantWorkout = getRelevantWorkout(workoutName);

    final allCompleted = relevantWorkout.exercises.isNotEmpty &&
        relevantWorkout.exercises.every((exercise) => exercise.isCompleted);

    final completedToday = completedWorkoutsPerDay[todayKey] ?? <String>[];

    if (allCompleted) {
      if (!completedToday.contains(workoutName)) {
        completedToday.add(workoutName);
        completedWorkoutsPerDay[todayKey] = completedToday;
        _saveHistory();
      }
    } else {
      if (completedToday.contains(workoutName)) {
        completedToday.remove(workoutName);
        if (completedToday.isEmpty) {
          completedWorkoutsPerDay.remove(todayKey);
        } else {
          completedWorkoutsPerDay[todayKey] = completedToday;
        }
        _saveHistory();
      }
    }
  }

  Workout getRelevantWorkout(String workoutName) {
    Workout relevantWorkout = workoutList.firstWhere(
      (workout) => workout.name == workoutName,
    );
    return relevantWorkout;
  }

  Exercise getRelevantExercise(String workoutName, String exerciseName) {
    Workout relevantWorkout = getRelevantWorkout(workoutName);

    Exercise relevantExercise = relevantWorkout.exercises.firstWhere(
      (exercise) => exercise.name == exerciseName,
    );
    return relevantExercise;
  }

  void renameWorkout(String oldName, String newName) {
    final index = workoutList.indexWhere((workout) => workout.name == oldName);
    if (index == -1) return;

    final oldWorkout = workoutList[index];
    workoutList[index] = Workout(name: newName, exercises: oldWorkout.exercises);

    // Update history entries with new workout name
    completedWorkoutsPerDay.updateAll((key, workouts) {
      return workouts
          .map((name) => name == oldName ? newName : name)
          .toList();
    });

    _saveWorkouts();
    _saveHistory();
    notifyListeners();
  }

  String _formatDate(DateTime date) {
    return '${date.year}-${date.month}-${date.day}';
  }

  Map<String, dynamic>? latestSessionForWorkoutOnDate(
    String workoutName,
    DateTime date,
  ) {
    final key = _formatDate(date);

    Map<String, dynamic>? best;
    DateTime? bestDt;

    for (final item in sessionHistory) {
      final name = (item['workoutName'] as String?)?.trim() ?? '';
      if (name != workoutName) continue;

      final rawDate = (item['date'] as String?)?.trim() ?? '';
      final dt = DateTime.tryParse(rawDate);
      if (dt == null) continue;
      if (_formatDate(dt) != key) continue;

      if (best == null) {
        best = item;
        bestDt = dt;
        continue;
      }

      if (bestDt == null || dt.isAfter(bestDt)) {
        best = item;
        bestDt = dt;
      }
    }

    return best;
  }

  Map<DateTime, int> getHeatMapData() {
    final Map<DateTime, int> heatMapData = {};

    completedWorkoutsPerDay.forEach((dateString, workouts) {
      final parts = dateString.split('-');
      if (parts.length == 3) {
        final year = int.tryParse(parts[0]);
        final month = int.tryParse(parts[1]);
        final day = int.tryParse(parts[2]);

        if (year != null && month != null && day != null) {
          final date = DateTime(year, month, day);
          heatMapData[date] = workouts.length;
        }
      }
    });

    return heatMapData;
  }

   List<Map<String, dynamic>> getSessionHistory() {
    return List<Map<String, dynamic>>.unmodifiable(sessionHistory);
  }

  Map<DateTime, double> getDailyVolumeLast7Days() {
    final now = DateTime.now();
    final start = now.subtract(const Duration(days: 6));

    final Map<DateTime, double> dailyVolume = {};

    for (final session in sessionHistory) {
      final dateString = session['date'] as String?;
      if (dateString == null) continue;
      final dt = DateTime.tryParse(dateString);
      if (dt == null) continue;

      final day = DateTime(dt.year, dt.month, dt.day);
      if (day.isBefore(DateTime(start.year, start.month, start.day)) ||
          day.isAfter(DateTime(now.year, now.month, now.day))) {
        continue;
      }

      final volume = (session['totalVolume'] as num?)?.toDouble() ?? 0;
      dailyVolume.update(day, (value) => value + volume,
          ifAbsent: () => volume);
    }

    // Ensure all last 7 days are present
    for (int i = 0; i < 7; i++) {
      final day = DateTime(start.year, start.month, start.day + i);
      dailyVolume.putIfAbsent(day, () => 0);
    }

    return dailyVolume;
  }

  Map<String, dynamic> getAnalyticsSummary() {
    int totalSessions = sessionHistory.length;
    double totalVolume = 0;
    int totalDurationSeconds = 0;

    final Map<String, double> volumePerWorkout = {};

    for (final session in sessionHistory) {
      final volume = (session['totalVolume'] as num?)?.toDouble() ?? 0;
      final duration = (session['durationSeconds'] as num?)?.toInt() ?? 0;
      final workoutName = session['workoutName'] as String? ?? 'Workout';

      totalVolume += volume;
      totalDurationSeconds += duration;

      volumePerWorkout.update(workoutName, (value) => value + volume,
          ifAbsent: () => volume);
    }

    final double avgDurationMinutes =
        totalSessions == 0 ? 0 : (totalDurationSeconds / totalSessions) / 60.0;

    String? topWorkoutName;
    double topWorkoutVolume = 0;
    volumePerWorkout.forEach((name, vol) {
      if (vol > topWorkoutVolume) {
        topWorkoutVolume = vol;
        topWorkoutName = name;
      }
    });

    return {
      'totalSessions': totalSessions,
      'totalVolume': totalVolume,
      'avgDurationMinutes': avgDurationMinutes,
      'topWorkoutName': topWorkoutName,
      'topWorkoutVolume': topWorkoutVolume,
      'volumePerWorkout': volumePerWorkout,
    };
  }

  List<String> getAllExerciseNames() {
    final Set<String> names = {};
    for (final workout in workoutList) {
      for (final exercise in workout.exercises) {
        names.add(exercise.name);
      }
    }
    return names.toList()..sort();
  }

  /// Returns a list of data points for a given exercise name.
  /// Each point contains: date (DateTime), sessionVolume (double).
  List<Map<String, dynamic>> getExerciseVolumeHistory(String exerciseName) {
    final List<Map<String, dynamic>> points = [];

    for (final session in sessionHistory) {
      final dateString = session['date'] as String?;
      if (dateString == null) continue;
      final dt = DateTime.tryParse(dateString);
      if (dt == null) continue;

      final exercises = session['exercises'] as List?;
      if (exercises == null) continue;

      double sessionVolumeForExercise = 0;
      for (final e in exercises) {
        final map = e as Map;
        if ((map['name'] as String?) == exerciseName) {
          final weight = double.tryParse((map['weight'] ?? '').toString());
          final reps = int.tryParse((map['reps'] ?? '').toString());
          final sets = int.tryParse((map['sets'] ?? '').toString());
          if (weight != null && reps != null && sets != null) {
            sessionVolumeForExercise += weight * reps * sets;
          }
        }
      }

      if (sessionVolumeForExercise > 0) {
        points.add({
          'date': dt,
          'sessionVolume': sessionVolumeForExercise,
        });
      }
    }

    points.sort((a, b) {
      final ad = a['date'] as DateTime;
      final bd = b['date'] as DateTime;
      return ad.compareTo(bd);
    });

    return points;
  }
}

class WorkoutPlan {
  final String id;
  final String name;
  final List<PlanExercise> exercises;

  const WorkoutPlan({
    required this.id,
    required this.name,
    required this.exercises,
  });

  List<String> get exerciseIds => exercises.map((e) => e.exerciseId).toList();

  List<String> get exerciseNames => exercises.map((e) => e.exerciseName).toList();

  int get exerciseCount => uniqueExerciseCount;

  int get uniqueExerciseCount {
    String norm(String s) => s.trim().toLowerCase();
    final seen = <String>{};
    for (final e in exercises) {
      final id = norm(e.exerciseId);
      final name = norm(e.exerciseName);
      final key = id.isNotEmpty ? 'id:$id' : (name.isNotEmpty ? 'name:$name' : '');
      if (key.isEmpty) continue;
      seen.add(key);
    }
    return seen.length;
  }

  factory WorkoutPlan.fromJson(Map<String, dynamic> json) {
    final rawExercises = json['exercises'];
    if (rawExercises is List) {
      return WorkoutPlan(
        id: json['id'] as String? ?? '',
        name: json['name'] as String? ?? '',
        exercises: rawExercises
            .whereType<Map>()
            .map((e) => PlanExercise.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
      );
    }

    // Legacy fallback: exerciseIds + exerciseNames
    final ids = (json['exerciseIds'] as List?)
            ?.map((e) => e.toString())
            .toList() ??
        const <String>[];
    final names = (json['exerciseNames'] as List?)
            ?.map((e) => e.toString())
            .toList() ??
        const <String>[];

    return WorkoutPlan(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      exercises: List<PlanExercise>.generate(
        ids.length,
        (i) => PlanExercise(
          exerciseId: ids[i],
          exerciseName: i < names.length ? names[i] : ids[i],
        ),
      ),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'exercises': exercises.map((e) => e.toJson()).toList(),
    };
  }
}

class PlanExercise {
  final String exerciseId;
  final String exerciseName;

  // Optional defaults the user can customize per plan
  final int? sets;
  final int? reps;
  final double? weight;
  final String? weightUnit; // 'kg' | 'lb'

  // Optional cardio defaults
  final double? distanceKm;
  final int? durationMinutes;

  const PlanExercise({
    required this.exerciseId,
    required this.exerciseName,
    this.sets,
    this.reps,
    this.weight,
    this.weightUnit,
    this.distanceKm,
    this.durationMinutes,
  });

  factory PlanExercise.fromJson(Map<String, dynamic> json) {
    return PlanExercise(
      exerciseId: json['exerciseId'] as String? ?? '',
      exerciseName: json['exerciseName'] as String? ?? '',
      sets: (json['sets'] as num?)?.toInt(),
      reps: (json['reps'] as num?)?.toInt(),
      weight: (json['weight'] as num?)?.toDouble(),
      weightUnit: (json['weightUnit'] as String?)?.trim(),
      distanceKm: (json['distanceKm'] as num?)?.toDouble(),
      durationMinutes: (json['durationMinutes'] as num?)?.toInt(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'exerciseId': exerciseId,
      'exerciseName': exerciseName,
      'sets': sets,
      'reps': reps,
      'weight': weight,
      'weightUnit': weightUnit,
      'distanceKm': distanceKm,
      'durationMinutes': durationMinutes,
    };
  }
}

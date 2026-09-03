enum BenchmarkType {
  squat,
  benchPress,
  deadlift,
  none,
}

class Exercise {
  final String id;
  final String name;
  final String bodyPart;
  final String target;
  final String targetMuscle;
  final BenchmarkType benchmarkType;
  final String equipment;
  final String gifUrl;
  final List<String> secondaryMuscles;
  final List<String> instructions;

  const Exercise({
    required this.id,
    required this.name,
    required this.bodyPart,
    required this.target,
    required this.targetMuscle,
    required this.benchmarkType,
    required this.equipment,
    required this.gifUrl,
    required this.secondaryMuscles,
    required this.instructions,
  });

  factory Exercise.fromJson(Map<String, dynamic> json) {
    final id = json['id']?.toString() ?? '';
    final name = json['name'] as String? ?? '';
    final target = json['target'] as String? ?? '';

    final String targetMuscle =
        (json['targetMuscle'] as String?) ?? (json['target'] as String? ?? '');

    final BenchmarkType benchmarkType = _benchmarkTypeFromJson(
      json['benchmarkType'],
      id: id,
      name: name,
    );

    return Exercise(
      id: id,
      name: name,
      bodyPart: json['bodyPart'] as String? ?? '',
      target: target,
      targetMuscle: targetMuscle,
      benchmarkType: benchmarkType,
      equipment: json['equipment'] as String? ?? '',
      gifUrl: json['gifUrl'] as String? ?? '',
      secondaryMuscles: (json['secondaryMuscles'] as List?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      instructions: (json['instructions'] as List?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'bodyPart': bodyPart,
      'target': target,
      'targetMuscle': targetMuscle,
      'benchmarkType': benchmarkType.name,
      'equipment': equipment,
      'gifUrl': gifUrl,
      'secondaryMuscles': secondaryMuscles,
      'instructions': instructions,
    };
  }

  String get displayName => _capitalizeWords(name);

  String get displayTarget => _capitalizeWords(target);

  String get displayTargetMuscle => _capitalizeWords(targetMuscle);

  String get displayEquipment => _capitalizeWords(equipment);

  /// Some ExerciseDB entries may use plain HTTP GIF URLs.
  /// This helper normalizes them to HTTPS where possible to
  /// avoid image load failures on stricter devices.
  String get safeGifUrl {
    final trimmed = gifUrl.trim();
    if (trimmed.isEmpty) return '';

    if (trimmed.startsWith('http://')) {
      return 'https://${trimmed.substring(7)}';
    }
    return trimmed;
  }

  String rapidApiImageUrl({int resolution = 180}) {
    return 'https://exercisedb.p.rapidapi.com/image?exerciseId=$id&resolution=$resolution';
  }
}

BenchmarkType _benchmarkTypeFromJson(
  Object? raw, {
  required String id,
  required String name,
}) {
  final normalized = raw?.toString().trim();
  if (normalized != null && normalized.isNotEmpty) {
    for (final v in BenchmarkType.values) {
      if (v.name.toLowerCase() == normalized.toLowerCase()) {
        return v;
      }
    }
  }

  // One-time helper mapping for known ExerciseDB IDs.
  // Example: 0025 = Barbell Bench Press.
  if (id == '0025') {
    return BenchmarkType.benchPress;
  }

  final lower = name.toLowerCase();
  if (lower.contains('bench press')) {
    return BenchmarkType.benchPress;
  }
  if (lower.contains('deadlift')) {
    return BenchmarkType.deadlift;
  }
  if (lower.contains('squat')) {
    return BenchmarkType.squat;
  }
  return BenchmarkType.none;
}

String _capitalizeWords(String input) {
  if (input.isEmpty) return input;
  return input
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty)
      .map((word) {
        if (word.length == 1) return word.toUpperCase();
        return word[0].toUpperCase() + word.substring(1);
      })
      .join(' ');
}

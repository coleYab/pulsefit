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

  final String description;

  Exercise({
    required String id,
    required String name,
    required String bodyPart,
    required String target,
    required String targetMuscle,
    required this.benchmarkType,
    required String equipment,
    required String gifUrl,
    required List<String> secondaryMuscles,
    required List<String> instructions,
    required String description,
  })  : id = id,
        name = name,
        bodyPart = bodyPart,
        target = target,
        targetMuscle = targetMuscle,
        equipment = equipment,
        gifUrl = gifUrl,
        secondaryMuscles = List<String>.from(secondaryMuscles),
        instructions = List<String>.from(instructions),
        description = description;

  // Empty constructor
  Exercise.empty()
      : id = '',
        name = '',
        bodyPart = '',
        target = '',
        targetMuscle = '',
        benchmarkType = BenchmarkType.none,
        equipment = '',
        gifUrl = '',
        secondaryMuscles = const [],
        instructions = const [],
        description = '';

  factory Exercise.fromJson(Map<String, dynamic> json) {
    final id = json['id']?.toString() ?? '';
    final name = (json['name'] as String?) ?? '';
    final target = (json['target'] as String?) ?? '';
    final String targetMuscle = (json['targetMuscle'] as String?) ?? target;
    final description = (json['description'] as String?) ?? '';

    return Exercise(
      id: id,
      name: name,
      bodyPart: (json['bodyPart'] as String?) ?? '',
      target: target,
      targetMuscle: targetMuscle,
      benchmarkType: _benchmarkTypeFromJson(json['benchmarkType'], id: id, name: name),
      equipment: (json['equipment'] as String?) ?? '',
      gifUrl: (json['gifUrl'] as String?) ?? '',
      secondaryMuscles: (json['secondaryMuscles'] is List)
          ? List<String>.from((json['secondaryMuscles'] as List).map((e) => e.toString()))
          : <String>[],
      instructions: (json['instructions'] is List)
          ? List<String>.from((json['instructions'] as List).map((e) => e.toString()))
          : <String>[],
      description: description,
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
      'description': description,
    };
  }

  String get displayName => _capitalizeWords(name);

  String get displayTarget => _capitalizeWords(target);

  String get displayTargetMuscle => _capitalizeWords(targetMuscle);

  String get displayEquipment => _capitalizeWords(equipment);

  /// Some ExerciseDB entries may use plain HTTP GIF URLs.
  /// This helper ensures the URL has a scheme. We do NOT force HTTPS
  /// because many ExerciseDB GIF hosts only work on HTTP.
  String get safeGifUrl {
    final trimmed = gifUrl.trim();
    if (trimmed.isEmpty) return '';

    final uri = Uri.tryParse(trimmed);
    if (uri != null && uri.hasScheme) return trimmed;

    return 'https://${trimmed.replaceFirst(RegExp(r'^/+'), '')}';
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

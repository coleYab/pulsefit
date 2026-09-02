class Exercise {
  final String id;
  final String name;
  final String bodyPart;
  final String target;
  final String equipment;
  final String gifUrl;
  final List<String> secondaryMuscles;
  final List<String> instructions;

  const Exercise({
    required this.id,
    required this.name,
    required this.bodyPart,
    required this.target,
    required this.equipment,
    required this.gifUrl,
    required this.secondaryMuscles,
    required this.instructions,
  });

  factory Exercise.fromJson(Map<String, dynamic> json) {
    return Exercise(
      id: json['id']?.toString() ?? '',
      name: json['name'] as String? ?? '',
      bodyPart: json['bodyPart'] as String? ?? '',
      target: json['target'] as String? ?? '',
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
      'equipment': equipment,
      'gifUrl': gifUrl,
      'secondaryMuscles': secondaryMuscles,
      'instructions': instructions,
    };
  }

  String get displayName => _capitalizeWords(name);

  String get displayTarget => _capitalizeWords(target);

  String get displayEquipment => _capitalizeWords(equipment);

  /// Some ExerciseDB entries may use plain HTTP GIF URLs.
  /// This helper normalizes them to HTTPS where possible to
  /// avoid image load failures on stricter devices.
  String get safeGifUrl {
    final trimmed = gifUrl.trim();
    if (trimmed.startsWith('http://')) {
      return 'https://${trimmed.substring(7)}';
    }
    return trimmed;
  }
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

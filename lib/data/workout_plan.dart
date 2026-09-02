class WorkoutPlan {
  final String id;
  final String name;
  final List<String> exerciseIds;
  final List<String> exerciseNames;

  const WorkoutPlan({
    required this.id,
    required this.name,
    required this.exerciseIds,
    required this.exerciseNames,
  });

  int get exerciseCount => exerciseIds.length;

  factory WorkoutPlan.fromJson(Map<String, dynamic> json) {
    return WorkoutPlan(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      exerciseIds: (json['exerciseIds'] as List?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      exerciseNames: (json['exerciseNames'] as List?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'exerciseIds': exerciseIds,
      'exerciseNames': exerciseNames,
    };
  }
}

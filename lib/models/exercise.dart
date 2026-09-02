class Exercise {
  final String id;
  final String name;
  final String weight;
  final String reps;
  final String sets;
  final String distanceKm;
  final String durationMinutes;
  bool isCompleted;

  Exercise({
    required this.id,
    required this.name,
    required this.weight,
    required this.reps,
    required this.sets,
    this.distanceKm = '',
    this.durationMinutes = '',
    this.isCompleted = false,
  });
}

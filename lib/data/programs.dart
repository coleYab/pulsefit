class ProgramExercise {
  final String exerciseName;
  final int sets;
  final int reps;

  const ProgramExercise({
    required this.exerciseName,
    required this.sets,
    required this.reps,
  });
}

class Program {
  final String id;
  final String name;
  final String goal;
  final String level;
  final int daysPerWeek;
  // Map from day label to list of exercises
  final Map<String, List<ProgramExercise>> plan;

  const Program({
    required this.id,
    required this.name,
    required this.goal,
    required this.level,
    required this.daysPerWeek,
    required this.plan,
  });
}

const List<Program> samplePrograms = [
  Program(
    id: 'full_body_3d',
    name: '3-Day Full Body (Beginner)',
    goal: 'Strength & muscle',
    level: 'Beginner',
    daysPerWeek: 3,
    plan: {
      'Day 1': [
        ProgramExercise(exerciseName: 'Squat', sets: 3, reps: 8),
        ProgramExercise(exerciseName: 'Barbell Bench Press', sets: 3, reps: 8),
        ProgramExercise(exerciseName: 'Lat Pulldown', sets: 3, reps: 10),
      ],
      'Day 2': [
        ProgramExercise(exerciseName: 'Deadlift', sets: 3, reps: 5),
        ProgramExercise(exerciseName: 'Dumbbell Shoulder Press', sets: 3, reps: 10),
        ProgramExercise(exerciseName: 'Bicep Curl', sets: 3, reps: 12),
      ],
      'Day 3': [
        ProgramExercise(exerciseName: 'Leg Press', sets: 3, reps: 10),
        ProgramExercise(exerciseName: 'Dumbbell Bench Press', sets: 3, reps: 10),
        ProgramExercise(exerciseName: 'Tricep Pushdown', sets: 3, reps: 12),
      ],
    },
  ),
  Program(
    id: 'upper_lower_4d',
    name: '4-Day Upper / Lower',
    goal: 'Muscle gain',
    level: 'Intermediate',
    daysPerWeek: 4,
    plan: {
      'Upper A': [
        ProgramExercise(exerciseName: 'Barbell Bench Press', sets: 4, reps: 6),
        ProgramExercise(exerciseName: 'Lat Pulldown', sets: 4, reps: 8),
        ProgramExercise(exerciseName: 'Overhead Press', sets: 3, reps: 8),
        ProgramExercise(exerciseName: 'Bicep Curl', sets: 3, reps: 10),
      ],
      'Lower A': [
        ProgramExercise(exerciseName: 'Squat', sets: 4, reps: 6),
        ProgramExercise(exerciseName: 'Leg Press', sets: 3, reps: 10),
        ProgramExercise(exerciseName: 'Deadlift', sets: 3, reps: 5),
      ],
      'Upper B': [
        ProgramExercise(exerciseName: 'Dumbbell Bench Press', sets: 4, reps: 8),
        ProgramExercise(exerciseName: 'Lat Pulldown', sets: 4, reps: 10),
        ProgramExercise(exerciseName: 'Dumbbell Shoulder Press', sets: 3, reps: 10),
        ProgramExercise(exerciseName: 'Tricep Pushdown', sets: 3, reps: 12),
      ],
      'Lower B': [
        ProgramExercise(exerciseName: 'Squat', sets: 3, reps: 8),
        ProgramExercise(exerciseName: 'Leg Press', sets: 3, reps: 12),
        ProgramExercise(exerciseName: 'Deadlift', sets: 2, reps: 5),
      ],
    },
  ),
];

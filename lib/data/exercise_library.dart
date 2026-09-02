class ExerciseTemplate {
  final String name;
  final String primaryMuscleGroup;
  final String equipment;
  final String difficulty;
  final List<String> instructions;
  final List<String> commonMistakes;

  const ExerciseTemplate({
    required this.name,
    required this.primaryMuscleGroup,
    required this.equipment,
    required this.difficulty,
    required this.instructions,
    required this.commonMistakes,
  });
}

const List<ExerciseTemplate> exerciseTemplates = [
  ExerciseTemplate(
    name: 'Barbell Bench Press',
    primaryMuscleGroup: 'Chest',
    equipment: 'Barbell',
    difficulty: 'Intermediate',
    instructions: [
      'Lie flat on a bench with your feet planted.',
      'Grip the bar slightly wider than shoulder-width.',
      'Lower the bar to your mid-chest under control.',
      'Press the bar back up until your arms are extended.',
    ],
    commonMistakes: [
      'Bouncing the bar off the chest.',
      'Flaring elbows excessively.',
      'Lifting hips off the bench.',
    ],
  ),
  ExerciseTemplate(
    name: 'Dumbbell Bench Press',
    primaryMuscleGroup: 'Chest',
    equipment: 'Dumbbell',
    difficulty: 'Beginner',
    instructions: [
      'Lie on a bench holding dumbbells at chest level.',
      'Press the dumbbells up over your chest.',
      'Lower them under control with elbows at ~45°.',
    ],
    commonMistakes: [
      'Letting dumbbells drift too far over the face.',
      'Using too much weight and losing control.',
    ],
  ),
  ExerciseTemplate(
    name: 'Squat',
    primaryMuscleGroup: 'Legs',
    equipment: 'Barbell',
    difficulty: 'Intermediate',
    instructions: [
      'Stand with feet shoulder-width apart and bar on upper back.',
      'Brace your core and sit your hips back and down.',
      'Descend until thighs are at least parallel to the floor.',
      'Drive through your feet to stand back up.',
    ],
    commonMistakes: [
      'Allowing knees to cave inward.',
      'Rounding the lower back.',
      'Heels lifting off the floor.',
    ],
  ),
  ExerciseTemplate(
    name: 'Leg Press',
    primaryMuscleGroup: 'Legs',
    equipment: 'Machine',
    difficulty: 'Beginner',
    instructions: [
      'Sit in the machine with feet shoulder-width on the platform.',
      'Unlock the safety and lower the platform under control.',
      'Press the platform back up without locking knees fully.',
    ],
    commonMistakes: [
      'Letting the lower back round at the bottom.',
      'Locking out the knees harshly.',
    ],
  ),
  ExerciseTemplate(
    name: 'Deadlift',
    primaryMuscleGroup: 'Back',
    equipment: 'Barbell',
    difficulty: 'Advanced',
    instructions: [
      'Stand with mid-foot under the bar.',
      'Grip the bar just outside your knees.',
      'Brace your core and keep your back flat.',
      'Push the floor away and stand tall with the bar.',
    ],
    commonMistakes: [
      'Rounding the lower back.',
      'Jerking the bar off the floor.',
      'Leaning too far back at the top.',
    ],
  ),
  ExerciseTemplate(
    name: 'Lat Pulldown',
    primaryMuscleGroup: 'Back',
    equipment: 'Machine',
    difficulty: 'Beginner',
    instructions: [
      'Sit down and grip the bar slightly wider than shoulders.',
      'Pull the bar down to your upper chest.',
      'Control the bar back to the starting position.',
    ],
    commonMistakes: [
      'Leaning too far back and turning it into a row.',
      'Pulling the bar behind the neck.',
    ],
  ),
  ExerciseTemplate(
    name: 'Overhead Press',
    primaryMuscleGroup: 'Shoulders',
    equipment: 'Barbell',
    difficulty: 'Intermediate',
    instructions: [
      'Stand with the bar at shoulder height.',
      'Brace your core and press the bar overhead.',
      'Lock out your arms with the bar over mid-foot.',
    ],
    commonMistakes: [
      'Overarching the lower back.',
      'Letting elbows flare wide.',
    ],
  ),
  ExerciseTemplate(
    name: 'Dumbbell Shoulder Press',
    primaryMuscleGroup: 'Shoulders',
    equipment: 'Dumbbell',
    difficulty: 'Beginner',
    instructions: [
      'Sit upright with dumbbells at shoulder height.',
      'Press the dumbbells overhead until arms are extended.',
      'Lower them back down under control.',
    ],
    commonMistakes: [
      'Using momentum or bouncing.',
      'Letting dumbbells drift too far forward.',
    ],
  ),
  ExerciseTemplate(
    name: 'Bicep Curl',
    primaryMuscleGroup: 'Arms',
    equipment: 'Dumbbell',
    difficulty: 'Beginner',
    instructions: [
      'Stand tall holding dumbbells at your sides.',
      'Curl the weights up while keeping elbows close to your body.',
      'Lower back down under control.',
    ],
    commonMistakes: [
      'Swinging the body for momentum.',
      'Letting elbows drift forward.',
    ],
  ),
  ExerciseTemplate(
    name: 'Tricep Pushdown',
    primaryMuscleGroup: 'Arms',
    equipment: 'Cable',
    difficulty: 'Beginner',
    instructions: [
      'Stand facing the cable stack holding the handle.',
      'Keep elbows close to your sides and extend your arms down.',
      'Control the handle back up without letting elbows move.',
    ],
    commonMistakes: [
      'Flaring elbows out.',
      'Using momentum from the torso.',
    ],
  ),
];

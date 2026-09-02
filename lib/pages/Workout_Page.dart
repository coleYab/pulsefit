import 'package:flutter/material.dart';
import 'package:gym_app/components/exercise_tile.dart';
import 'package:gym_app/core/widgets/pulse_widgets.dart';
import 'package:gym_app/data/workout_data.dart';
import 'package:gym_app/pages/exercise_library_page.dart';
import 'package:gym_app/screens/session/active_session_screen.dart';
import 'package:provider/provider.dart';

class WorkoutPage extends StatefulWidget {
  final String workoutName;
  final DateTime? sessionDate;

  const WorkoutPage({super.key, required this.workoutName, this.sessionDate});

  @override
  State<WorkoutPage> createState() => _WorkoutPageState();
}

class _WorkoutPageState extends State<WorkoutPage> {
  // controllers
  final TextEditingController exerciseNameController = TextEditingController();
  final TextEditingController weightController = TextEditingController();
  final TextEditingController repsController = TextEditingController();
  final TextEditingController setsController = TextEditingController();
  final TextEditingController distanceController = TextEditingController();
  final TextEditingController durationController = TextEditingController();

  void onCheckboxChanged(String workoutName, String exerciseName) {
    Provider.of<WorkoutData>(
      context,
      listen: false,
    ).checkOffExercise(workoutName, exerciseName);
  }

  // clear all fields
  void clear() {
    exerciseNameController.clear();
    weightController.clear();
    repsController.clear();
    setsController.clear();
    distanceController.clear();
    durationController.clear();
  }

  // cancel dialog
  void cancel() {
    Navigator.pop(context);
    clear();
  }

  Future<void> _pickExerciseFromLibrary() async {
    final selectedName = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const ExerciseLibraryPage()),
    );

    if (selectedName == null) return;

    exerciseNameController.text = selectedName;
    weightController.clear();
    repsController.clear();
    setsController.clear();
    distanceController.clear();
    durationController.clear();

    createNewExercise();
  }

  // save exercise
  void save() {
    final name = exerciseNameController.text.trim();
    if (name.isEmpty) {
      return;
    }

    final weightStr = weightController.text.trim();
    final repsStr = repsController.text.trim();
    final setsStr = setsController.text.trim();
    final distanceStr = distanceController.text.trim();
    final durationStr = durationController.text.trim();

    num? weight = weightStr.isEmpty ? null : num.tryParse(weightStr);
    num? reps = repsStr.isEmpty ? null : num.tryParse(repsStr);
    num? sets = setsStr.isEmpty ? null : num.tryParse(setsStr);
    num? distance = distanceStr.isEmpty ? null : num.tryParse(distanceStr);
    num? duration = durationStr.isEmpty ? null : num.tryParse(durationStr);

    final invalid =
        (weightStr.isNotEmpty && (weight == null || weight <= 0 || weight > 1000)) ||
            (repsStr.isNotEmpty && (reps == null || reps <= 0 || reps > 100)) ||
            (setsStr.isNotEmpty && (sets == null || sets <= 0 || sets > 50)) ||
            (distanceStr.isNotEmpty && (distance == null || distance <= 0 || distance > 500)) ||
            (durationStr.isNotEmpty && (duration == null || duration <= 0 || duration > 2000));

    if (invalid) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter sensible numbers for exercise fields.'),
        ),
      );
      return;
    }

    Provider.of<WorkoutData>(context, listen: false).addExercise(
      widget.workoutName,
      name,
      weightController.text,
      repsController.text,
      setsController.text,
      distanceKm: distanceController.text,
      durationMinutes: durationController.text,
    );

    Navigator.pop(context);
    clear();
  }

  void createNewExercise() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add a new exercise'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: exerciseNameController,
              decoration: const InputDecoration(labelText: 'Exercise name'),
            ),
            TextField(
              controller: weightController,
              decoration: const InputDecoration(labelText: 'Weight (kg)'),
            ),
            TextField(
              controller: repsController,
              decoration: const InputDecoration(labelText: 'Reps'),
            ),
            TextField(
              controller: setsController,
              decoration: const InputDecoration(labelText: 'Sets'),
            ),
            TextField(
              controller: distanceController,
              decoration: const InputDecoration(labelText: 'Distance (km)'),
            ),
            TextField(
              controller: durationController,
              decoration: const InputDecoration(labelText: 'Duration (min)'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: cancel, child: const Text('Cancel')),
          ElevatedButton(onPressed: save, child: const Text('Save')),
        ],
      ),
    );
  }

  void _editExercise(
    String originalName,
    String weight,
    String reps,
    String sets,
    String distanceKm,
    String durationMinutes,
  ) {
    exerciseNameController.text = originalName;
    weightController.text = weight;
    repsController.text = reps;
    setsController.text = sets;
    distanceController.text = distanceKm;
    durationController.text = durationMinutes;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Edit exercise'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: exerciseNameController,
              decoration: const InputDecoration(labelText: 'Exercise name'),
            ),
            TextField(
              controller: weightController,
              decoration: const InputDecoration(labelText: 'Weight (kg)'),
            ),
            TextField(
              controller: repsController,
              decoration: const InputDecoration(labelText: 'Reps'),
            ),
            TextField(
              controller: setsController,
              decoration: const InputDecoration(labelText: 'Sets'),
            ),
            TextField(
              controller: distanceController,
              decoration: const InputDecoration(labelText: 'Distance (km)'),
            ),
            TextField(
              controller: durationController,
              decoration: const InputDecoration(labelText: 'Duration (min)'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: cancel, child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              final name = exerciseNameController.text.trim();
              if (name.isEmpty) {
                return;
              }

              final weightStr = weightController.text.trim();
              final repsStr = repsController.text.trim();
              final setsStr = setsController.text.trim();
              final distanceStr = distanceController.text.trim();
              final durationStr = durationController.text.trim();

              num? weight = weightStr.isNotEmpty ? num.tryParse(weightStr) : null;
              num? reps = repsStr.isNotEmpty ? num.tryParse(repsStr) : null;
              num? sets = setsStr.isNotEmpty ? num.tryParse(setsStr) : null;
              num? distance =
                  distanceStr.isNotEmpty ? num.tryParse(distanceStr) : null;
              num? duration =
                  durationStr.isNotEmpty ? num.tryParse(durationStr) : null;

              final invalid =
                  (weightStr.isNotEmpty && (weight == null || weight <= 0 || weight > 1000)) ||
                      (repsStr.isNotEmpty && (reps == null || reps <= 0 || reps > 100)) ||
                      (setsStr.isNotEmpty && (sets == null || sets <= 0 || sets > 50)) ||
                      (distanceStr.isNotEmpty &&
                          (distance == null || distance <= 0 || distance > 500)) ||
                      (durationStr.isNotEmpty &&
                          (duration == null || duration <= 0 || duration > 2000));

              if (invalid) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content:
                        Text('Please enter sensible numbers for exercise fields.'),
                  ),
                );
                return;
              }
              Provider.of<WorkoutData>(context, listen: false).updateExercise(
                widget.workoutName,
                originalName,
                name,
                weightController.text,
                repsController.text,
                setsController.text,
                distanceKm: distanceController.text,
                durationMinutes: durationController.text,
              );
              Navigator.pop(context);
              clear();
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  void _confirmDeleteExercise(String exerciseName) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete exercise'),
        content: Text('Are you sure you want to delete "$exerciseName"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Provider.of<WorkoutData>(context, listen: false).deleteExercise(
                widget.workoutName,
                exerciseName,
              );
              Navigator.of(dialogContext).pop();
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<WorkoutData>(
      builder: (context, value, child) {
        final workout = value.getRelevantWorkout(widget.workoutName);

        return Scaffold(
          appBar: AppBar(
            title: Text(widget.workoutName),
            actions: [
              IconButton(
                icon: const Icon(Icons.menu_book_outlined),
                tooltip: 'Exercise library',
                onPressed: _pickExerciseFromLibrary,
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton(
            onPressed: createNewExercise,
            child: const Icon(Icons.add),
          ),
          body: PulseScaffold(
            useSafeArea: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.workoutName,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Container(
                      padding:
                          const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1C1C1E),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text(
                        'Approx. 30 min',
                        style: TextStyle(
                          color: Color(0xFF9E9E9E),
                          fontSize: 12,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding:
                          const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1C1C1E),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text(
                        'Intermediate',
                        style: TextStyle(
                          color: Color(0xFF9E9E9E),
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Text(
                  'A focused session to build strength and consistency. Adjust weights and reps to your level.',
                  style: TextStyle(
                    color: Color(0xFF9E9E9E),
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 24),
                PulsePrimaryButton(
                  label: 'Start workout',
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => ActiveSessionScreen(
                          workoutName: widget.workoutName,
                          sessionDate: widget.sessionDate,
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 24),
                const Text(
                  'Exercises',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: ListView.builder(
                    itemCount: workout.exercises.length,
                    itemBuilder: (context, index) {
                      final exercise = workout.exercises[index];

                      return ExerciseTile(
                        exerciseName: exercise.name,
                        weight: exercise.weight,
                        reps: exercise.reps,
                        sets: exercise.sets,
                        distanceKm: exercise.distanceKm,
                        durationMinutes: exercise.durationMinutes,
                        isCompleted: exercise.isCompleted,
                        onCheckboxChanged: (val) => onCheckboxChanged(
                          widget.workoutName,
                          exercise.name,
                        ),
                        onTap: () => _editExercise(
                          exercise.name,
                          exercise.weight,
                          exercise.reps,
                          exercise.sets,
                          exercise.distanceKm,
                          exercise.durationMinutes,
                        ),
                        onLongPress: () =>
                            _confirmDeleteExercise(exercise.name),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

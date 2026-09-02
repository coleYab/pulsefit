import 'package:flutter/material.dart';
import 'package:gym_app/data/programs.dart';
import 'package:gym_app/data/workout_data.dart';
import 'package:provider/provider.dart';

class ProgramsPage extends StatelessWidget {
  final bool showScaffold;

  const ProgramsPage({super.key, this.showScaffold = true});

  void _startProgram(BuildContext context, Program program) {
    final workoutData = Provider.of<WorkoutData>(context, listen: false);

    for (final entry in program.plan.entries) {
      final dayName = entry.key;
      final exercises = entry.value;
      final workoutName = '${program.name} - $dayName';

      workoutData.addWorkout(workoutName);
      for (final ex in exercises) {
        workoutData.addExercise(
          workoutName,
          ex.exerciseName,
          '',
          ex.reps.toString(),
          ex.sets.toString(),
        );
      }
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Program "${program.name}" added to workouts')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final content = ListView.builder(
        padding: const EdgeInsets.all(16.0),
        itemCount: samplePrograms.length,
        itemBuilder: (context, index) {
          final program = samplePrograms[index];
          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    program.name,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${program.goal} • ${program.level} • '
                    '${program.daysPerWeek} days/week',
                    style: TextStyle(color: Colors.grey[700]),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    program.plan.keys.join('  •  '),
                    style: TextStyle(color: Colors.grey[600]),
                  ),
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerRight,
                    child: ElevatedButton(
                      onPressed: () => _startProgram(context, program),
                      child: const Text('Start program'),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );

    if (!showScaffold) {
      return content;
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Programs'),
      ),
      body: content,
    );
  }
}

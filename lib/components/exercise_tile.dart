import 'package:flutter/material.dart';

class ExerciseTile extends StatelessWidget {
  final String exerciseName;
  final String weight;
  final String reps;
  final String sets;
  final String distanceKm;
  final String durationMinutes;
  final bool isCompleted;
  final ValueChanged<bool?> onCheckboxChanged;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  const ExerciseTile({
    super.key,
    required this.exerciseName,
    required this.weight,
    required this.reps,
    required this.sets,
    this.distanceKm = '',
    this.durationMinutes = '',
    required this.isCompleted,
    required this.onCheckboxChanged,
    this.onTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.grey[100],
      child: ListTile(
        title: Text(exerciseName),
        subtitle: Row(
          children: [
            Chip(label: Text("${weight}kg")),
            Chip(label: Text("${reps}reps")),
            Chip(label: Text("${sets}sets")),
            if (distanceKm.trim().isNotEmpty)
              Chip(label: Text("${distanceKm}km")),
            if (durationMinutes.trim().isNotEmpty)
              Chip(label: Text("${durationMinutes}min")),
          ],
        ),
        trailing:
            Checkbox(value: isCompleted, onChanged: onCheckboxChanged),
        onTap: onTap,
        onLongPress: onLongPress,
      ),
    );
  }
}

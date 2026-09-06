import 'package:flutter/material.dart';
import 'package:gym_app/data/workout_plan.dart';

class AddPlanExerciseDetailsSheet extends StatefulWidget {
  final WorkoutPlan plan;
  final String exerciseId;
  final String exerciseName;
  final bool isCardio;

  const AddPlanExerciseDetailsSheet({
    super.key,
    required this.plan,
    required this.exerciseId,
    required this.exerciseName,
    required this.isCardio,
  });

  @override
  State<AddPlanExerciseDetailsSheet> createState() =>
      _AddPlanExerciseDetailsSheetState();
}

class _AddPlanExerciseDetailsSheetState
    extends State<AddPlanExerciseDetailsSheet> {
  late final TextEditingController _weightController;
  late final TextEditingController _repsController;
  late final TextEditingController _setsController;
  late final TextEditingController _distanceController;
  late final TextEditingController _durationController;
  String _distanceUnit = 'km';

  @override
  void initState() {
    super.initState();
    _weightController = TextEditingController();
    _repsController = TextEditingController();
    _setsController = TextEditingController();
    _distanceController = TextEditingController();
    _durationController = TextEditingController();
  }

  @override
  void dispose() {
    _weightController.dispose();
    _repsController.dispose();
    _setsController.dispose();
    _distanceController.dispose();
    _durationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sheetTheme = Theme.of(context);
    final padBottom = MediaQuery.of(context).viewInsets.bottom;

    InputDecoration deco({
      required String label,
      required IconData icon,
      String? suffix,
    }) {
      return InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon),
        suffixText: suffix,
        filled: true,
        fillColor: sheetTheme.colorScheme.surfaceContainerHighest,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
      );
    }

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 8, 16, 16 + padBottom),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Add to ${widget.plan.name}',
                      style: sheetTheme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(null),
                    icon: const Icon(Icons.close),
                    tooltip: 'Close',
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                widget.exerciseName,
                style: sheetTheme.textTheme.bodyMedium?.copyWith(
                  color:
                      sheetTheme.colorScheme.onSurface.withValues(alpha: 0.7),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _weightController,
                      enabled: !widget.isCardio,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      textInputAction: TextInputAction.next,
                      decoration: deco(
                        label: 'Weight',
                        icon: Icons.scale,
                        suffix: 'kg',
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _repsController,
                      enabled: !widget.isCardio,
                      keyboardType: TextInputType.number,
                      textInputAction: TextInputAction.next,
                      decoration: deco(label: 'Reps', icon: Icons.repeat),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _setsController,
                      enabled: !widget.isCardio,
                      keyboardType: TextInputType.number,
                      textInputAction: TextInputAction.next,
                      decoration: deco(label: 'Sets', icon: Icons.layers),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _durationController,
                      enabled: widget.isCardio,
                      keyboardType: TextInputType.number,
                      textInputAction: widget.isCardio
                          ? TextInputAction.next
                          : TextInputAction.done,
                      decoration: deco(
                        label: 'Duration',
                        icon: Icons.timer,
                        suffix: 'min',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (widget.isCardio) ...[
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _distanceController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        textInputAction: TextInputAction.done,
                        decoration: deco(
                          label: 'Distance',
                          icon: Icons.route,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    SizedBox(
                      width: 96,
                      child: DropdownButtonFormField<String>(
                        value: _distanceUnit,
                        decoration: InputDecoration(
                          filled: true,
                          fillColor:
                              sheetTheme.colorScheme.surfaceContainerHighest,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide.none,
                          ),
                        ),
                        items: const [
                          DropdownMenuItem(value: 'km', child: Text('km')),
                          DropdownMenuItem(value: 'm', child: Text('m')),
                        ],
                        onChanged: (v) {
                          if (v == null) return;
                          setState(() {
                            _distanceUnit = v;
                          });
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
              ] else
                const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(null),
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: () {
                        final weightStr = _weightController.text.trim();
                        final repsStr = _repsController.text.trim();
                        final setsStr = _setsController.text.trim();
                        final durationStr = _durationController.text.trim();
                        final distanceStr = _distanceController.text.trim();

                        final effectiveWeight =
                            !widget.isCardio ? double.tryParse(weightStr) : null;
                        final effectiveReps =
                            !widget.isCardio ? int.tryParse(repsStr) : null;
                        final effectiveSets =
                            !widget.isCardio ? int.tryParse(setsStr) : null;

                        final parsedDistance =
                            widget.isCardio ? double.tryParse(distanceStr) : null;
                        final effectiveDistanceKm = !widget.isCardio
                            ? null
                            : parsedDistance == null
                                ? null
                                : (_distanceUnit == 'm'
                                    ? (parsedDistance / 1000.0)
                                    : parsedDistance);
                        final effectiveDuration =
                            widget.isCardio ? int.tryParse(durationStr) : null;

                        final value = PlanExercise(
                          exerciseId: widget.exerciseId,
                          exerciseName: widget.exerciseName,
                          sets: effectiveSets,
                          reps: effectiveReps,
                          weight: effectiveWeight,
                          weightUnit: !widget.isCardio ? 'kg' : null,
                          distanceKm: effectiveDistanceKm,
                          durationMinutes: effectiveDuration,
                        );
                        Navigator.of(context).pop(value);
                      },
                      child: const Text('Save'),
                    ),
                  ),
                ],
              ),
          ],
          ),
        ),
      ),
    );
  }
}

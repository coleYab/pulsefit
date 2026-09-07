import 'package:flutter/material.dart';
import 'package:gym_app/components/exercise_tile.dart';
import 'package:gym_app/core/widgets/pulse_widgets.dart';
import 'package:gym_app/data/workout_data.dart';
import 'package:gym_app/data/exercise_model.dart';
import 'package:gym_app/data/workout_plan.dart';
import 'package:gym_app/data/workout_plan_repository.dart';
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

  Exercise? _selectedExercise;
  bool _isCardio = false;
  String _distanceUnit = 'km';

  final WorkoutPlanRepository _planRepository = WorkoutPlanRepository();

  Future<void> _syncPlanFromWorkout() async {
    final workoutData = context.read<WorkoutData>();
    final workoutName = widget.workoutName;

    List<WorkoutPlan> plans;
    try {
      plans = await _planRepository.loadPlans();
    } catch (_) {
      return;
    }

    final idx = plans.indexWhere((p) => p.name == workoutName);
    if (idx < 0) return;

    final plan = plans[idx];
    final workout = workoutData.getRelevantWorkout(workoutName);

    String normalize(String s) => s.trim().toLowerCase();

    final existingByName = <String, PlanExercise>{
      for (final e in plan.exercises) normalize(e.exerciseName): e,
    };

    final syncedExercises = workout.exercises.map((e) {
      final name = e.name.trim();
      final key = normalize(name);
      final existing = existingByName[key];
      final stableId = existing?.exerciseId.trim().isNotEmpty == true
          ? existing!.exerciseId
          : key;

      return PlanExercise(
        exerciseId: stableId,
        exerciseName: name,
        sets: int.tryParse(e.sets.trim()),
        reps: int.tryParse(e.reps.trim()),
        weight: double.tryParse(e.weight.trim()),
        weightUnit: e.weight.trim().isNotEmpty ? 'kg' : null,
        distanceKm: double.tryParse(e.distanceKm.trim()),
        durationMinutes: int.tryParse(e.durationMinutes.trim()),
      );
    }).toList();

    await _planRepository.upsertPlan(
      WorkoutPlan(
        id: plan.id,
        name: plan.name,
        exercises: syncedExercises,
      ),
    );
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
    final selected = await Navigator.of(context).push<Exercise>(
      MaterialPageRoute(builder: (_) => const ExerciseLibraryPage()),
    );

    if (selected == null) return;

    _openAddExerciseSheet(presetExercise: selected);
  }

  bool _inferIsCardioFromExercise(Exercise ex) {
    final bodyPart = ex.bodyPart.trim().toLowerCase();
    final target = ex.target.trim().toLowerCase();
    final targetMuscle = ex.targetMuscle.trim().toLowerCase();
    return bodyPart == 'cardio' ||
        target == 'cardiovascular system' ||
        targetMuscle == 'cardiovascular system';
  }

  // save exercise
  void save() {
    final name = exerciseNameController.text.trim();
    if (name.isEmpty) {
      return;
    }

    final workoutData = Provider.of<WorkoutData>(context, listen: false);
    final normalized = name.toLowerCase();
    final relevantWorkout = workoutData.getRelevantWorkout(widget.workoutName);
    if (relevantWorkout.exercises.any(
      (e) => e.name.trim().toLowerCase() == normalized,
    )) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('"$name" is already in ${widget.workoutName}.')),
      );
      return;
    }

    final weightStr = weightController.text.trim();
    final repsStr = repsController.text.trim();
    final setsStr = setsController.text.trim();
    final distanceStr = _isCardio ? distanceController.text.trim() : '';
    final durationStr = durationController.text.trim();

    num? weight = weightStr.isEmpty ? null : num.tryParse(weightStr);
    num? reps = repsStr.isEmpty ? null : num.tryParse(repsStr);
    num? sets = setsStr.isEmpty ? null : num.tryParse(setsStr);
    num? distance = distanceStr.isEmpty ? null : num.tryParse(distanceStr);
    num? duration = durationStr.isEmpty ? null : num.tryParse(durationStr);

    final invalid = (weightStr.isNotEmpty &&
            (weight == null || weight <= 0 || weight > 1000)) ||
        (repsStr.isNotEmpty && (reps == null || reps <= 0 || reps > 100)) ||
        (setsStr.isNotEmpty && (sets == null || sets <= 0 || sets > 50)) ||
        (distanceStr.isNotEmpty &&
            (distance == null || distance <= 0 || distance > 500000)) ||
        (durationStr.isNotEmpty &&
            (duration == null || duration <= 0 || duration > 2000));

    if (invalid) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter sensible numbers for exercise fields.'),
        ),
      );
      return;
    }

    final distanceKm = !_isCardio
        ? ''
        : _distanceUnit == 'm'
            ? (distance == null ? '' : (distance / 1000.0).toString())
            : distanceController.text;

    workoutData.addExercise(
      widget.workoutName,
      name,
      weightController.text,
      repsController.text,
      setsController.text,
      exerciseId: _selectedExercise?.id,
      distanceKm: distanceKm,
      durationMinutes: durationController.text,
    );

    _syncPlanFromWorkout();

    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Added "$name" to ${widget.workoutName}.')),
    );
    clear();
  }

  void createNewExercise() {
    _openAddExerciseSheet(clearExisting: true);
  }

  void _openAddExerciseSheet({
    bool clearExisting = false,
    Exercise? presetExercise,
  }) {
    if (clearExisting) {
      clear();
      _selectedExercise = null;
      _isCardio = false;
      _distanceUnit = 'km';
    }

    if (presetExercise != null && presetExercise.displayName.trim().isNotEmpty) {
      _selectedExercise = presetExercise;
      _isCardio = _inferIsCardioFromExercise(presetExercise);
      _distanceUnit = 'km';
      exerciseNameController.text = presetExercise.displayName.trim();
      weightController.clear();
      repsController.clear();
      setsController.clear();
      distanceController.clear();
      durationController.clear();
    }

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        final theme = Theme.of(sheetContext);
        final padBottom = MediaQuery.of(sheetContext).viewInsets.bottom;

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
            fillColor: theme.colorScheme.surfaceContainerHighest,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide.none,
            ),
          );
        }

        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(16, 8, 16, 16 + padBottom),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Add exercise',
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: () {
                            Navigator.of(sheetContext).pop();
                            clear();
                          },
                          icon: const Icon(Icons.close),
                          tooltip: 'Close',
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: _pickExerciseFromLibrary,
                        icon: const Icon(Icons.menu_book_outlined, size: 18),
                        label: const Text('Pick from library'),
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: exerciseNameController,
                      textInputAction: TextInputAction.next,
                      decoration: deco(label: 'Exercise name', icon: Icons.fitness_center),
                      onChanged: (_) {
                        if (_selectedExercise != null) {
                          setSheetState(() {
                            _selectedExercise = null;
                            _isCardio = false;
                            _distanceUnit = 'km';
                            distanceController.clear();
                          });
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: weightController,
                            keyboardType:
                                const TextInputType.numberWithOptions(decimal: true),
                            textInputAction: TextInputAction.next,
                            decoration: deco(label: 'Weight', icon: Icons.scale, suffix: 'kg'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: repsController,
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
                            controller: setsController,
                            keyboardType: TextInputType.number,
                            textInputAction: TextInputAction.next,
                            decoration: deco(label: 'Sets', icon: Icons.layers),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: durationController,
                            keyboardType: TextInputType.number,
                            textInputAction: TextInputAction.next,
                            decoration: deco(label: 'Duration', icon: Icons.timer, suffix: 'min'),
                          ),
                        ),
                      ],
                    ),
                    if (_isCardio) ...[
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: distanceController,
                              keyboardType:
                                  const TextInputType.numberWithOptions(decimal: true),
                              textInputAction: TextInputAction.done,
                              decoration:
                                  deco(label: 'Distance', icon: Icons.route, suffix: null),
                            ),
                          ),
                          const SizedBox(width: 12),
                          SizedBox(
                            width: 96,
                            child: DropdownButtonFormField<String>(
                              value: _distanceUnit,
                              decoration: InputDecoration(
                                filled: true,
                                fillColor: theme.colorScheme.surfaceContainerHighest,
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
                                setSheetState(() {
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
                            onPressed: () {
                              Navigator.of(sheetContext).pop();
                              clear();
                            },
                            child: const Text('Cancel'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: save,
                            child: const Text('Save'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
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

    final isCardioEdit = distanceKm.trim().isNotEmpty ||
        (durationMinutes.trim().isNotEmpty &&
            weight.trim().isEmpty &&
            reps.trim().isEmpty &&
            sets.trim().isEmpty);

    bool isCardio = isCardioEdit;

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Edit exercise'),
        content: StatefulBuilder(
          builder: (context, setDialogState) {
            return SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: exerciseNameController,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(labelText: 'Exercise name'),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: weightController,
                          enabled: !isCardio,
                          keyboardType:
                              const TextInputType.numberWithOptions(decimal: true),
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(labelText: 'Weight (kg)'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: repsController,
                          enabled: !isCardio,
                          keyboardType: TextInputType.number,
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(labelText: 'Reps'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: setsController,
                          enabled: !isCardio,
                          keyboardType: TextInputType.number,
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(labelText: 'Sets'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: durationController,
                          enabled: isCardio,
                          keyboardType: TextInputType.number,
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(labelText: 'Duration (min)'),
                          onChanged: (_) {
                            if (!isCardio) {
                              setDialogState(() {
                                isCardio = true;
                              });
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: distanceController,
                    enabled: isCardio,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    textInputAction: TextInputAction.done,
                    decoration: const InputDecoration(labelText: 'Distance (km)'),
                    onChanged: (_) {
                      if (!isCardio) {
                        setDialogState(() {
                          isCardio = true;
                        });
                      }
                    },
                  ),
                ],
              ),
            );
          },
        ),
        actions: [
          TextButton(onPressed: cancel, child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              final name = exerciseNameController.text.trim();
              if (name.isEmpty) {
                return;
              }

              final weightStr = weightController.text.trim();
              final repsStr = repsController.text.trim();
              final setsStr = setsController.text.trim();
              final distanceStr = distanceController.text.trim();
              final durationStr = durationController.text.trim();

              final isCardio = distanceStr.isNotEmpty ||
                  (durationStr.isNotEmpty &&
                      weightStr.isEmpty &&
                      repsStr.isEmpty &&
                      setsStr.isEmpty);

              final effectiveWeightStr = isCardio ? '' : weightStr;
              final effectiveRepsStr = isCardio ? '' : repsStr;
              final effectiveSetsStr = isCardio ? '' : setsStr;
              final effectiveDistanceStr = isCardio ? distanceStr : '';
              final effectiveDurationStr = isCardio ? durationStr : '';

              num? weight = effectiveWeightStr.isNotEmpty
                  ? num.tryParse(effectiveWeightStr)
                  : null;
              num? reps = effectiveRepsStr.isNotEmpty
                  ? num.tryParse(effectiveRepsStr)
                  : null;
              num? sets = effectiveSetsStr.isNotEmpty
                  ? num.tryParse(effectiveSetsStr)
                  : null;
              num? distance = effectiveDistanceStr.isNotEmpty
                  ? num.tryParse(effectiveDistanceStr)
                  : null;
              num? duration = effectiveDurationStr.isNotEmpty
                  ? num.tryParse(effectiveDurationStr)
                  : null;

              final invalid =
                  (effectiveWeightStr.isNotEmpty &&
                          (weight == null || weight <= 0 || weight > 1000)) ||
                      (effectiveRepsStr.isNotEmpty &&
                          (reps == null || reps <= 0 || reps > 100)) ||
                      (effectiveSetsStr.isNotEmpty &&
                          (sets == null || sets <= 0 || sets > 50)) ||
                      (effectiveDistanceStr.isNotEmpty &&
                          (distance == null || distance <= 0 || distance > 500000)) ||
                      (effectiveDurationStr.isNotEmpty &&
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
                effectiveWeightStr,
                effectiveRepsStr,
                effectiveSetsStr,
                distanceKm: effectiveDistanceStr,
                durationMinutes: effectiveDurationStr,
              );
              await _syncPlanFromWorkout();
              if (!mounted) return;
              Navigator.of(dialogContext).pop();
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
              _syncPlanFromWorkout();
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
        final theme = Theme.of(context);
        final workout = value.getRelevantWorkout(widget.workoutName);
        final isDark = theme.brightness == Brightness.dark;
        final chipBg = isDark
            ? theme.colorScheme.surfaceContainerHighest
            : theme.colorScheme.surfaceContainerHighest;
        final chipText = theme.colorScheme.onSurface.withValues(alpha: 0.7);
        final bodyMuted = theme.colorScheme.onSurface.withValues(alpha: 0.65);

        return Scaffold(
          appBar: AppBar(
            title: const SizedBox.shrink(),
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
            backgroundColor: theme.colorScheme.primary,
            foregroundColor: theme.colorScheme.onPrimary,
            child: const Icon(Icons.add),
          ),
          body: PulseScaffold(
            useSafeArea: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.workoutName,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Container(
                      padding:
                          const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: chipBg,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        'Approx. 30 min',
                        style: TextStyle(
                          color: chipText,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding:
                          const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: chipBg,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        'Intermediate',
                        style: TextStyle(
                          color: chipText,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  'A focused session to build strength and consistency. Adjust weights and reps to your level.',
                  style: TextStyle(
                    color: bodyMuted,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 24),
                PulsePrimaryButton(
                  label: 'Start workout',
                  onPressed: () {
                    final workoutData = context.read<WorkoutData>();
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => ChangeNotifierProvider.value(
                          value: workoutData,
                          child: ActiveSessionScreen(
                            workoutName: widget.workoutName,
                            sessionDate: widget.sessionDate,
                          ),
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 24),
                const Text(
                  'Exercises',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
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
                        onEdit: () => _editExercise(
                          exercise.name,
                          exercise.weight,
                          exercise.reps,
                          exercise.sets,
                          exercise.distanceKm,
                          exercise.durationMinutes,
                        ),
                        onDelete: () => _confirmDeleteExercise(exercise.name),
                        onTap: () => _editExercise(
                          exercise.name,
                          exercise.weight,
                          exercise.reps,
                          exercise.sets,
                          exercise.distanceKm,
                          exercise.durationMinutes,
                        ),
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

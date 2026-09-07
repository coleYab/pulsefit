import 'package:flutter/material.dart';
import 'package:gym_app/data/exercise_model.dart';
import 'package:gym_app/data/exercise_repository.dart';
import 'package:gym_app/data/workout_plan.dart';
import 'package:gym_app/data/workout_plan_repository.dart';
import 'package:gym_app/pages/_add_plan_exercise_details_sheet.dart';
import 'package:gym_app/widgets/exercise_initial_download_screen.dart';

class ExerciseLibraryPage extends StatefulWidget {
  const ExerciseLibraryPage({super.key});

  @override
  State<ExerciseLibraryPage> createState() => _ExerciseLibraryPageState();
}

class _ExerciseLibraryPageState extends State<ExerciseLibraryPage> {
  final ExerciseRepository _exerciseRepository = ExerciseRepository();
  final WorkoutPlanRepository _planRepository = WorkoutPlanRepository();

  List<Exercise> _allExercises = const [];
  bool _isLoading = true;
  Object? _loadError;
  int _loadedCount = 0;
  int _totalCount = 0;

  String _searchQuery = '';
  String? _selectedMuscle;
  String? _selectedEquipment;
  String? _selectedDifficulty;

  @override
  void initState() {
    super.initState();
    _loadExercises();
  }

  bool _inferIsCardioFromExercise(Exercise ex) {
    final bodyPart = ex.bodyPart.trim().toLowerCase();
    final target = ex.target.trim().toLowerCase();
    final targetMuscle = ex.targetMuscle.trim().toLowerCase();
    return bodyPart == 'cardio' ||
        target == 'cardiovascular system' ||
        targetMuscle == 'cardiovascular system';
  }

  Future<PlanExercise?> _openAddDetailsSheet({
    required WorkoutPlan plan,
    required Exercise exercise,
  }) async {
    final theme = Theme.of(context);
    final isCardio = _inferIsCardioFromExercise(exercise);

    return showModalBottomSheet<PlanExercise>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: theme.colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return AddPlanExerciseDetailsSheet(
          plan: plan,
          exerciseId: exercise.id,
          exerciseName: exercise.displayName,
          isCardio: isCardio,
        );
      },
    );
  }

  Future<void> _addExerciseToRoutine(Exercise exercise) async {
    final messenger = ScaffoldMessenger.of(context);

    List<WorkoutPlan> plans;
    try {
      plans = await _planRepository.loadPlans();
    } catch (_) {
      plans = const <WorkoutPlan>[];
    }

    if (!mounted) return;

    if (plans.isEmpty) {
      messenger.showSnackBar(
        const SnackBar(content: Text('No routines found. Create a routine first.')),
      );
      return;
    }

    final selected = await showModalBottomSheet<WorkoutPlan>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        final theme = Theme.of(sheetContext);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Add to routine',
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(sheetContext).pop(null),
                      icon: const Icon(Icons.close),
                      tooltip: 'Close',
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Choose where to add ${exercise.displayName}.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                  ),
                ),
                const SizedBox(height: 14),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: plans.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final plan = plans[index];
                      final exerciseCount = plan.exerciseCount;
                      final estMinutes = exerciseCount * 5;

                      return ListTile(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        tileColor: theme.colorScheme.surfaceContainerHighest,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 6,
                        ),
                        leading: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color:
                                theme.colorScheme.primary.withValues(alpha: 0.15),
                          ),
                          child: Icon(
                            Icons.fitness_center,
                            size: 18,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                        title: Text(
                          plan.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        subtitle: Text(
                          '$exerciseCount exercises • Est. $estMinutes mins',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurface
                                .withValues(alpha: 0.7),
                          ),
                        ),
                        onTap: () => Navigator.of(sheetContext).pop(plan),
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

    if (selected == null || !mounted) return;

    final selectedId = exercise.id.trim().toLowerCase();
    final selectedName = exercise.displayName.trim().toLowerCase();
    final alreadyAdded = selected.exercises.any(
      (e) {
        final id = e.exerciseId.trim().toLowerCase();
        final name = e.exerciseName.trim().toLowerCase();
        if (selectedId.isNotEmpty && id == selectedId) return true;
        if (selectedName.isNotEmpty && name == selectedName) return true;
        return false;
      },
    );
    if (alreadyAdded) {
      messenger.showSnackBar(
        SnackBar(content: Text('${exercise.displayName} is already in ${selected.name}.')),
      );
      return;
    }

    final details = await _openAddDetailsSheet(plan: selected, exercise: exercise);
    if (!mounted || details == null) return;

    final updated = WorkoutPlan(
      id: selected.id,
      name: selected.name,
      exercises: [...selected.exercises, details],
    );

    try {
      await _planRepository.upsertPlan(updated);
    } catch (_) {
      if (!mounted) return;
      messenger.showSnackBar(
        const SnackBar(content: Text('Failed to add exercise to routine.')),
      );
      return;
    }

    if (!mounted) return;
    messenger.showSnackBar(
      SnackBar(content: Text('Added to ${selected.name}.')),
    );
  }

  Future<void> _loadExercises() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
      _loadedCount = 0;
      _totalCount = 0;
    });

    try {
      final exercises = await _exerciseRepository.loadExercises(
        onProgress: (loaded, total) {
          if (!mounted) return;
          setState(() {
            _loadedCount = loaded;
            _totalCount = total;
          });
        },
      );
      if (!mounted) return;
      setState(() {
        _allExercises = exercises;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadError = e;
        _isLoading = false;
      });
    }
  }

  List<String> get _muscleGroups => {
        for (final e in _allExercises)
          if (e.bodyPart.trim().isNotEmpty) e.displayName.isEmpty ? e.bodyPart : e.bodyPart,
      }.toList()
        ..sort();

  List<String> get _equipmentTypes => {
        for (final e in _allExercises)
          if (e.equipment.trim().isNotEmpty) e.displayEquipment,
      }.toList()
        ..sort();

  List<String> get _difficulties => {
        for (final e in _allExercises)
          if (e.targetMuscle.trim().isNotEmpty) e.displayTargetMuscle,
      }.toList()
        ..sort();

  List<Exercise> get _filteredExercises {
    final q = _searchQuery.trim().toLowerCase();

    return _allExercises.where((e) {
      final matchesSearch = q.isEmpty || e.name.toLowerCase().contains(q);

      final matchesMuscle = _selectedMuscle == null ||
          e.bodyPart.toLowerCase() == _selectedMuscle!.toLowerCase();

      final matchesEquipment = _selectedEquipment == null ||
          e.equipment.toLowerCase() == _selectedEquipment!.toLowerCase();

      final matchesDifficulty = _selectedDifficulty == null ||
          e.targetMuscle.toLowerCase() == _selectedDifficulty!.toLowerCase();

      return matchesSearch && matchesMuscle && matchesEquipment && matchesDifficulty;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return ExerciseInitialDownloadScreen(
        loaded: _loadedCount,
        total: _totalCount,
        error: _loadError,
        onRetry: _loadExercises,
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Exercise Library'),
      ),
      body: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () => FocusScope.of(context).unfocus(),
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            children: [
              TextField(
                decoration: const InputDecoration(
                  hintText: 'Search exercises',
                  prefixIcon: Icon(Icons.search),
                ),
                onChanged: (value) {
                  setState(() => _searchQuery = value);
                },
              ),
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _buildDropdownFilter(
                      label: 'Muscle',
                      value: _selectedMuscle,
                      items: _muscleGroups,
                      onChanged: (val) => setState(() => _selectedMuscle = val),
                    ),
                    const SizedBox(width: 8),
                    _buildDropdownFilter(
                      label: 'Equipment',
                      value: _selectedEquipment,
                      items: _equipmentTypes,
                      onChanged: (val) => setState(() => _selectedEquipment = val),
                    ),
                    const SizedBox(width: 8),
                    _buildDropdownFilter(
                      label: 'Target',
                      value: _selectedDifficulty,
                      items: _difficulties,
                      onChanged: (val) =>
                          setState(() => _selectedDifficulty = val),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: (_loadError != null)
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text('Failed to load exercises.'),
                            const SizedBox(height: 8),
                            ElevatedButton(
                              onPressed: _loadExercises,
                              child: const Text('Retry'),
                            ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        itemCount: _filteredExercises.length,
                        itemBuilder: (context, index) {
                          final exercise = _filteredExercises[index];
                          return Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: ListTile(
                              title: Text(exercise.displayName),
                              subtitle: Text(
                                '${exercise.bodyPart} • '
                                '${exercise.displayEquipment} • '
                                '${exercise.displayTargetMuscle}',
                              ),
                              onTap: () {
                                _showExerciseDetail(exercise);
                              },
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDropdownFilter({
    required String label,
    required String? value,
    required List<String> items,
    required ValueChanged<String?> onChanged,
  }) {
    return DropdownButton<String>(
      hint: Text(label),
      value: value,
      items: [
        const DropdownMenuItem<String>(
          value: null,
          child: Text('All'),
        ),
        ...items.map(
          (item) => DropdownMenuItem<String>(
            value: item,
            child: Text(item),
          ),
        ),
      ],
      onChanged: onChanged,
    );
  }

  void _showExerciseDetail(Exercise exercise) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) {
        return DraggableScrollableSheet(
          expand: false,
          maxChildSize: 0.9,
          builder: (context, scrollController) {
            final steps = exercise.instructions
                .map((s) => s.trim())
                .where((s) => s.isNotEmpty)
                .toList();

            return SingleChildScrollView(
              controller: scrollController,
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    exercise.displayName,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${exercise.bodyPart} • '
                    '${exercise.displayEquipment} • '
                    '${exercise.displayTargetMuscle}',
                    style: TextStyle(color: Colors.grey[700]),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'How to perform',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (steps.isEmpty)
                    Text(
                      'No instructions available for this exercise.',
                      style: TextStyle(color: Colors.grey[700]),
                    )
                  else
                    ...steps.map(
                      (step) => Padding(
                        padding: const EdgeInsets.only(bottom: 4.0),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('• '),
                            Expanded(child: Text(step)),
                          ],
                        ),
                      ),
                    ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: () async {
                              Navigator.of(context).pop();
                              await _addExerciseToRoutine(exercise);
                            },
                            icon: const Icon(Icons.playlist_add),
                            label: const Text('Add to routine'),
                          ),
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: () {
                              Navigator.of(context).pop();
                              Navigator.of(this.context).pop<Exercise>(exercise);
                            },
                            icon: const Icon(Icons.add),
                            label: const Text('Use in workout'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

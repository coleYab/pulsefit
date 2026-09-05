import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:gym_app/data/exercise_model.dart';
import 'package:gym_app/data/workout_data.dart';
import 'package:gym_app/data/workout_plan.dart';
import 'package:gym_app/data/workout_plan_repository.dart';
import 'package:gym_app/pages/workout_page.dart';
import 'package:provider/provider.dart';

class _ExerciseGifUrlCache {
  static final Map<String, String> _gifUrlByExerciseId = {};
  static final Map<String, Future<String>> _inFlightByExerciseId = {};

  static String? getCached(String exerciseId) =>
      _gifUrlByExerciseId[exerciseId];

  static Future<String> getOrFetch({
    required Exercise exercise,
    required String apiKey,
    required String host,
    int resolution = 180,
  }) {
    final id = exercise.id;
    final cached = _gifUrlByExerciseId[id];
    if (cached != null && cached.trim().isNotEmpty) {
      return Future.value(cached);
    }

    final inflight = _inFlightByExerciseId[id];
    if (inflight != null) return inflight;

    final future = Future<String>(() {
      if (apiKey.trim().isEmpty) {
        throw StateError('RAPIDAPI_KEY is not set');
      }
      // We intentionally keep this as a single resolved URL per exercise.
      // CachedNetworkImage will handle the actual network fetch + disk cache.
      return exercise.rapidApiImageUrl(resolution: resolution);
    });

    _inFlightByExerciseId[id] = future;
    future.then((url) {
      _gifUrlByExerciseId[id] = url;
    }).whenComplete(() {
      _inFlightByExerciseId.remove(id);
    });

    return future;
  }

  static void evict(String exerciseId) {
    _gifUrlByExerciseId.remove(exerciseId);
    _inFlightByExerciseId.remove(exerciseId);
  }
}

class ExerciseDetailPage extends StatefulWidget {
  final Exercise exercise;

  const ExerciseDetailPage({super.key, required this.exercise});

  @override
  State<ExerciseDetailPage> createState() => _ExerciseDetailPageState();
}

class _ExerciseDetailPageState extends State<ExerciseDetailPage> {
  late Future<String> _gifUrlFuture;

  final WorkoutPlanRepository _planRepository = WorkoutPlanRepository();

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
  }) async {
    final theme = Theme.of(context);
    final isCardio = _inferIsCardioFromExercise(widget.exercise);

    final weightController = TextEditingController();
    final repsController = TextEditingController();
    final setsController = TextEditingController();
    final distanceController = TextEditingController();
    final durationController = TextEditingController();

    String distanceUnit = 'km';

    PlanExercise? result;

    try {
      result = await showModalBottomSheet<PlanExercise>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        backgroundColor: theme.colorScheme.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (sheetContext) {
          final sheetTheme = Theme.of(sheetContext);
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
              fillColor: sheetTheme.colorScheme.surfaceContainerHighest,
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
                              'Add to ${plan.name}',
                              style: sheetTheme.textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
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
                        widget.exercise.displayName,
                        style: sheetTheme.textTheme.bodyMedium?.copyWith(
                          color: sheetTheme.colorScheme.onSurface
                              .withValues(alpha: 0.7),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: weightController,
                              enabled: !isCardio,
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
                              controller: repsController,
                              enabled: !isCardio,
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
                              enabled: !isCardio,
                              keyboardType: TextInputType.number,
                              textInputAction: TextInputAction.next,
                              decoration: deco(label: 'Sets', icon: Icons.layers),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextField(
                              controller: durationController,
                              enabled: isCardio,
                              keyboardType: TextInputType.number,
                              textInputAction:
                                  isCardio ? TextInputAction.next : TextInputAction.done,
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
                      if (isCardio) ...[
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: distanceController,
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
                                value: distanceUnit,
                                decoration: InputDecoration(
                                  filled: true,
                                  fillColor: sheetTheme
                                      .colorScheme.surfaceContainerHighest,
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
                                    distanceUnit = v;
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
                              onPressed: () => Navigator.of(sheetContext).pop(null),
                              child: const Text('Cancel'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: FilledButton(
                              onPressed: () {
                                final weightStr = weightController.text.trim();
                                final repsStr = repsController.text.trim();
                                final setsStr = setsController.text.trim();
                                final durationStr = durationController.text.trim();
                                final distanceStr = distanceController.text.trim();

                                final effectiveWeight =
                                    !isCardio ? double.tryParse(weightStr) : null;
                                final effectiveReps =
                                    !isCardio ? int.tryParse(repsStr) : null;
                                final effectiveSets =
                                    !isCardio ? int.tryParse(setsStr) : null;

                                final parsedDistance =
                                    isCardio ? double.tryParse(distanceStr) : null;
                                final effectiveDistanceKm = !isCardio
                                    ? null
                                    : parsedDistance == null
                                        ? null
                                        : (distanceUnit == 'm'
                                            ? (parsedDistance / 1000.0)
                                            : parsedDistance);
                                final effectiveDuration =
                                    isCardio ? int.tryParse(durationStr) : null;

                                final value = PlanExercise(
                                  exerciseId: widget.exercise.id,
                                  exerciseName: widget.exercise.displayName,
                                  sets: effectiveSets,
                                  reps: effectiveReps,
                                  weight: effectiveWeight,
                                  weightUnit: !isCardio ? 'kg' : null,
                                  distanceKm: effectiveDistanceKm,
                                  durationMinutes: effectiveDuration,
                                );
                                Navigator.of(sheetContext).pop(value);
                              },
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
    } finally {
      weightController.dispose();
      repsController.dispose();
      setsController.dispose();
      distanceController.dispose();
      durationController.dispose();
    }

    return result;
  }

  Future<void> _showAddedToRoutineSheet({
    required String routineName,
    required bool alreadyAdded,
  }) async {
    final theme = Theme.of(context);
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: theme.colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        final sheetTheme = Theme.of(sheetContext);
        final workoutData = (() {
          try {
            return Provider.of<WorkoutData>(sheetContext, listen: false);
          } catch (_) {
            return null;
          }
        })();

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: sheetTheme.colorScheme.primary
                        .withValues(alpha: 0.14),
                  ),
                  child: Icon(
                    alreadyAdded ? Icons.check_circle : Icons.check,
                    color: sheetTheme.colorScheme.primary,
                    size: 28,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  alreadyAdded ? 'Already added' : 'Added to routine',
                  style: sheetTheme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 6),
                Text(
                  alreadyAdded
                      ? '${widget.exercise.displayName} is already in $routineName.'
                      : '${widget.exercise.displayName} was added to $routineName.',
                  style: sheetTheme.textTheme.bodyMedium?.copyWith(
                    color: sheetTheme.colorScheme.onSurface
                        .withValues(alpha: 0.7),
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(sheetContext).pop(),
                        child: const Text('Done'),
                      ),
                    ),
                    if (workoutData != null) ...[
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton(
                          onPressed: () {
                            Navigator.of(sheetContext).pop();

                            final workoutName = routineName;
                            if (!workoutData
                                .getWorkoutList()
                                .any((w) => w.name == workoutName)) {
                              workoutData.addWorkout(workoutName);
                            }

                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => ChangeNotifierProvider.value(
                                  value: workoutData,
                                  child: WorkoutPage(
                                    workoutName: workoutName,
                                  ),
                                ),
                              ),
                            );
                          },
                          child: const Text('Open routine'),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  static const String _difficulty = 'beginner';
  static const String _category = 'strength';

  @override
  void initState() {
    super.initState();
    _gifUrlFuture = _createGifFuture();
  }

  Future<String> _createGifFuture() {
    final apiKey = dotenv.env['RAPIDAPI_KEY'] ?? '';
    final host = dotenv.env['RAPIDAPI_HOST'] ?? 'exercisedb.p.rapidapi.com';
    return _ExerciseGifUrlCache.getOrFetch(
      exercise: widget.exercise,
      apiKey: apiKey,
      host: host,
      resolution: 360,
    );
  }

  void _retryGif() {
    _ExerciseGifUrlCache.evict(widget.exercise.id);
    setState(() {
      _gifUrlFuture = _createGifFuture();
    });
  }

  Future<void> _addToProgram() async {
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
                  'Choose where to add ${widget.exercise.displayName}.',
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
                            color: theme.colorScheme.primary
                                .withValues(alpha: 0.15),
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

    final alreadyAdded = selected.exercises
        .any((e) => e.exerciseId.trim() == widget.exercise.id.trim());
    if (alreadyAdded) {
      await _showAddedToRoutineSheet(
        routineName: selected.name,
        alreadyAdded: true,
      );
      return;
    }

    final details = await _openAddDetailsSheet(plan: selected);
    if (!mounted || details == null) return;

    final updated = WorkoutPlan(
      id: selected.id,
      name: selected.name,
      exercises: [...selected.exercises, details],
    );

    try {
      await _planRepository.upsertPlan(updated);
      if (!mounted) return;

      WorkoutData? workoutData;
      try {
        workoutData = Provider.of<WorkoutData>(context, listen: false);
      } catch (_) {
        workoutData = null;
      }
      final workoutName = selected.name;
      if (workoutData != null &&
          workoutData.getWorkoutList().any((w) => w.name == workoutName)) {
        final alreadyInWorkout = workoutData
            .getRelevantWorkout(workoutName)
            .exercises
            .any(
              (e) =>
                  e.name.trim().toLowerCase() ==
                  widget.exercise.displayName.trim().toLowerCase(),
            );
        if (!alreadyInWorkout) {
          workoutData.addExercise(
            workoutName,
            widget.exercise.displayName,
            details.weight?.toString() ?? '',
            details.reps?.toString() ?? '',
            details.sets?.toString() ?? '',
            distanceKm: details.distanceKm?.toString() ?? '',
            durationMinutes: details.durationMinutes?.toString() ?? '',
          );
        }
      }
      await _showAddedToRoutineSheet(
        routineName: selected.name,
        alreadyAdded: false,
      );
    } catch (_) {
      if (!mounted) return;
      messenger.showSnackBar(
        const SnackBar(content: Text('Failed to add exercise to routine.')),
      );
    }
  }

  String _capitalize(String raw) {
    final s = raw.trim();
    if (s.isEmpty) return s;
    return '${s[0].toUpperCase()}${s.substring(1)}';
  }

  Widget _chip({
    required IconData icon,
    required String label,
    required Color bgColor,
    required Color textColor,
    required Color borderColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borderColor, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: textColor),
          const SizedBox(width: 6),
          Text(
            label.toUpperCase(),
            style: TextStyle(
              color: textColor,
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _difficultyChip(String difficulty) {
    Color bgColor;
    Color textColor;
    Color borderColor;

    switch (difficulty.toLowerCase()) {
      case 'beginner':
        bgColor = const Color(0xFF065F46).withAlpha(60);
        textColor = const Color(0xFF34D399);
        borderColor = const Color(0xFF065F46).withAlpha(130);
        break;
      case 'intermediate':
        bgColor = const Color(0xFF92400E).withAlpha(60);
        textColor = const Color(0xFFFBBF24);
        borderColor = const Color(0xFF92400E).withAlpha(130);
        break;
      case 'advanced':
        bgColor = const Color(0xFF991B1B).withAlpha(60);
        textColor = const Color(0xFFF87171);
        borderColor = const Color(0xFF991B1B).withAlpha(130);
        break;
      default:
        bgColor = const Color(0xFF2C2C2E);
        textColor = const Color(0xFFCBD5E1);
        borderColor = const Color(0xFF3A3A3C);
    }

    return _chip(
      icon: Icons.bar_chart,
      label: difficulty,
      bgColor: bgColor,
      textColor: textColor,
      borderColor: borderColor,
    );
  }

  Widget _gifSkeleton(BuildContext context) {
    final base = Theme.of(context).colorScheme.onSurface.withAlpha(18);
    final highlight = Theme.of(context).colorScheme.onSurface.withAlpha(30);
    return Stack(
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 600),
          curve: Curves.easeInOut,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [base, highlight, base],
              stops: const [0.1, 0.5, 0.9],
            ),
          ),
        ),
        const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 28,
                height: 28,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              SizedBox(height: 10),
              Text('Loading animation...'),
            ],
          ),
        ),
      ],
    );
  }

  Widget _gifError(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: Theme.of(context).colorScheme.onSurface.withAlpha(12),
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline, color: onSurface.withAlpha(180), size: 34),
            const SizedBox(height: 10),
            Text(
              "Couldn't load animation",
              style: TextStyle(color: onSurface.withAlpha(200)),
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: _retryGif,
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }

  bool _showFullDescription = false;

  @override
  Widget build(BuildContext context) {
    final exercise = widget.exercise;
    final apiKey = dotenv.env['RAPIDAPI_KEY'] ?? '';
    final host = dotenv.env['RAPIDAPI_HOST'] ?? 'exercisedb.p.rapidapi.com';
    final equipmentLabel = exercise.displayEquipment.toUpperCase();

    final subtitle = '${exercise.displayTargetMuscle} • ${exercise.displayEquipment}';
    final primaryMuscle = _capitalize(exercise.displayTargetMuscle);
    final secondary = exercise.secondaryMuscles
        .map((m) => _capitalize(m.toString()))
        .where((m) => m.isNotEmpty)
        .toList();

    final description = exercise.description.trim().isNotEmpty
        ? exercise.description.trim()
        : exercise.instructions
            .map((s) => s.trim())
            .where((s) => s.isNotEmpty)
            .join(' ')
            .trim();

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final onSurface = theme.colorScheme.onSurface;
    final onSurfaceMuted = onSurface.withValues(alpha: 0.65);
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: Stack(
        children: [
          CustomScrollView(
            slivers: [
              SliverAppBar(
                backgroundColor: theme.scaffoldBackgroundColor.withAlpha(230),
                pinned: true,
                elevation: 0,
                leading: IconButton(
                  icon: Icon(
                    Icons.chevron_left,
                    color: onSurface,
                    size: 28,
                  ),
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
                title: Text(
                  'DETAILS',
                  style: TextStyle(
                    color: onSurfaceMuted,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1.5,
                  ),
                ),
                centerTitle: true,
                actions: [
                  IconButton(
                    icon: Icon(Icons.bookmark_border, color: onSurface),
                    onPressed: () {},
                  ),
                ],
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 24),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final side = constraints.maxWidth > 520
                              ? 520.0
                              : constraints.maxWidth;

                          return Center(
                            child: SizedBox(
                              width: side,
                              height: side,
                              child: Container(
                                decoration: BoxDecoration(
                                  color: Colors.transparent,
                                  borderRadius: BorderRadius.circular(24),
                                  border: Border.all(
                                    color: Colors.white.withAlpha(18),
                                  ),
                                ),
                                child: Stack(
                                  children: [
                                    Center(
                                      child: Padding(
                                        padding: const EdgeInsets.all(8.0),
                                        child: ClipRRect(
                                          borderRadius: BorderRadius.circular(20),
                                          child: FutureBuilder<String>(
                                  future: _gifUrlFuture,
                                  builder: (context, snapshot) {
                                    if (snapshot.connectionState ==
                                        ConnectionState.waiting) {
                                      return _gifSkeleton(context);
                                    }
                                    if (snapshot.hasError) {
                                      return _gifError(context);
                                    }

                                    final url = snapshot.data?.trim() ?? '';
                                    if (url.isEmpty || apiKey.trim().isEmpty) {
                                      return _gifError(context);
                                    }

                                    return CachedNetworkImage(
                                      imageUrl: url,
                                      httpHeaders: {
                                        'X-RapidAPI-Key': apiKey,
                                        'X-RapidAPI-Host': host,
                                      },
                                      fit: BoxFit.cover,
                                      fadeInDuration:
                                          const Duration(milliseconds: 250),
                                      placeholder: (context, _) =>
                                          _gifSkeleton(context),
                                      errorWidget: (context, _, __) =>
                                          _gifError(context),
                                      color: Colors.white,
                                      colorBlendMode: BlendMode.modulate,
                                    );
                                  },
                                          ),
                                        ),
                                      ),
                                    ),
                                    Positioned(
                                      bottom: 14,
                                      left: 14,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 6,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.black.withAlpha(210),
                                          borderRadius: BorderRadius.circular(20),
                                          border: Border.all(
                                            color: Colors.white.withAlpha(25),
                                          ),
                                        ),
                                        child: Text(
                                          equipmentLabel,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold,
                                            letterSpacing: 0.5,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 24),
                      Text(
                        exercise.displayName,
                        style: TextStyle(
                          color: onSurface,
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                          height: 1.2,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _difficultyChip(_difficulty),
                          _chip(
                            icon: Icons.fitness_center,
                            label: _category,
                            bgColor: Theme.of(context).colorScheme.primary.withOpacity(0.1),
                            textColor: Theme.of(context).colorScheme.primary,
                            borderColor: Theme.of(context).colorScheme.primary.withOpacity(0.3),
                          ),
                          _chip(
                            icon: Icons.person,
                            label: exercise.bodyPart,
                            bgColor: isDark
                                ? const Color(0xFF1E293B)
                                : theme.colorScheme.primary.withValues(alpha: 0.10),
                            textColor: isDark ? const Color(0xFFCBD5E1) : theme.colorScheme.primary,
                            borderColor: Theme.of(context).dividerColor,
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Text(
                        subtitle,
                        style: TextStyle(
                          color: onSurfaceMuted,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 32),
                      Row(
                        children: [
                          const Icon(
                            Icons.info_outline,
                            size: 18,
                            color: Color(0xFF818CF8),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Description',
                            style: TextStyle(
                              color: onSurface,
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (description.isEmpty)
                        Text(
                          'No description available for this exercise.',
                          style: TextStyle(
                            color: onSurfaceMuted,
                            fontSize: 14,
                            height: 1.6,
                          ),
                        )
                      else
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final style = TextStyle(
                              color: onSurfaceMuted,
                              fontSize: 14,
                              height: 1.6,
                            );

                            final painter = TextPainter(
                              text: TextSpan(text: description, style: style),
                              maxLines: 2,
                              textDirection: TextDirection.ltr,
                            )..layout(maxWidth: constraints.maxWidth);

                            final isOverflowing = painter.didExceedMaxLines;

                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  description,
                                  style: style,
                                  maxLines: _showFullDescription ? null : 2,
                                  overflow: _showFullDescription
                                      ? TextOverflow.visible
                                      : TextOverflow.ellipsis,
                                ),
                                if (isOverflowing)
                                  GestureDetector(
                                    onTap: () {
                                      setState(() {
                                        _showFullDescription =
                                            !_showFullDescription;
                                      });
                                    },
                                    child: Padding(
                                      padding: const EdgeInsets.only(top: 6.0),
                                      child: Text(
                                        _showFullDescription
                                            ? 'See less'
                                            : 'See more',
                                        style: const TextStyle(
                                          color: Color(0xFF818CF8),
                                          fontSize: 13,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            );
                          },
                        ),
                      const SizedBox(height: 32),
                      Text(
                        'MUSCLES TARGETED',
                        style: TextStyle(
                          color: Colors.grey[500],
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 1.0,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.primary,
                              borderRadius: BorderRadius.circular(8),
                              boxShadow: [
                                BoxShadow(
                                  color: Theme.of(context).colorScheme.primary.withOpacity(0.2),
                                  blurRadius: 10,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.gps_fixed,
                                  size: 14,
                                  color: Colors.white,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  primaryMuscle,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          ...secondary.map((muscle) {
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFF1E293B),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: Theme.of(context).dividerColor),
                              ),
                              child: Text(
                                muscle,
                                style: const TextStyle(
                                  color: Color(0xFFCBD5E1),
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            );
                          }),
                        ],
                      ),
                      const SizedBox(height: 32),
                      Text(
                        'Instructions',
                        style: TextStyle(
                          color: onSurface,
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 24),
                      if (exercise.instructions.isEmpty)
                        Text(
                          'No instructions available for this exercise.',
                          style: TextStyle(color: onSurfaceMuted),
                        )
                      else
                        ListView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: exercise.instructions.length,
                          itemBuilder: (context, index) {
                            final step = exercise.instructions[index];
                            final isLast =
                                index == exercise.instructions.length - 1;

                            return IntrinsicHeight(
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  SizedBox(
                                    width: 32,
                                    child: Column(
                                      children: [
                                        Container(
                                          width: 24,
                                          height: 24,
                                          decoration: BoxDecoration(
                                            color: const Color(0xFF1E293B),
                                            shape: BoxShape.circle,
                                            border: Border.all(
                                                color: const Color(0xFF334155)),
                                          ),
                                          child: Center(
                                            child: Text(
                                              '${index + 1}',
                                              style: const TextStyle(
                                                color: Color(0xFF818CF8),
                                                fontSize: 11,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                        ),
                                        if (!isLast)
                                          Expanded(
                                            child: Container(
                                              width: 2,
                                              color: const Color(0xFF1E293B),
                                              margin: const EdgeInsets.symmetric(
                                                  vertical: 4),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Padding(
                                      padding:
                                          const EdgeInsets.only(bottom: 24.0),
                                      child: Text(
                                        step,
                                        style: TextStyle(
                                          color: onSurfaceMuted,
                                          fontSize: 14,
                                          height: 1.6,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      const SizedBox(height: 120),
                    ],
                  ),
                ),
              ),
            ],
          ),
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: [
                    Colors.black,
                    Colors.black,
                    Colors.black.withAlpha(0),
                  ],
                  stops: const [0.0, 0.5, 1.0],
                ),
              ),
              child: SafeArea(
                child: ElevatedButton(
                  onPressed: _addToProgram,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    elevation: 8,
                    shadowColor: Theme.of(context).colorScheme.primary.withOpacity(0.5),
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.add, size: 20),
                      SizedBox(width: 8),
                      Text(
                        'Add to Program',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

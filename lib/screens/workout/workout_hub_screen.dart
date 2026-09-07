import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gym_app/data/exercise_model.dart';
import 'package:gym_app/data/exercise_repository.dart';
import 'package:gym_app/data/plan_schedule.dart';
import 'package:gym_app/data/plan_schedule_repository.dart';
import 'package:gym_app/data/workout_data.dart';
import 'package:gym_app/data/workout_plan.dart';
import 'package:gym_app/data/workout_plan_repository.dart';
import 'package:gym_app/models/exercise.dart' as workout_models;
import 'package:gym_app/pages/workout_page.dart';
import 'package:gym_app/pages/exercise_detail_page.dart';
import 'package:gym_app/pages/plan_builder_page.dart';
import 'package:gym_app/core/onboarding/tour_targets.dart';
import 'package:gym_app/screens/workout/plan_schedule_sheet.dart';
import 'package:provider/provider.dart';
import 'package:hive_flutter/hive_flutter.dart';

class WorkoutHubScreen extends StatefulWidget {
  const WorkoutHubScreen({super.key});
  static final ValueNotifier<bool?> tourShowLibraryNotifier =
      ValueNotifier<bool?>(null);

  @override
  State<WorkoutHubScreen> createState() => _WorkoutHubScreenState();
}

class _WorkoutHubScreenState extends State<WorkoutHubScreen>
    with WidgetsBindingObserver {
  final ExerciseRepository _exerciseRepository = ExerciseRepository();
  Future<List<Exercise>>? _exercisesFuture;
  final WorkoutPlanRepository _planRepository = WorkoutPlanRepository();
  final PlanScheduleRepository _scheduleRepository = PlanScheduleRepository();
  Future<ValueListenable<Box>>? _plansListenableFuture;
  bool _showLibrary = true;
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _equipmentSearchController =
      TextEditingController();
  final Set<String> _activeFilters = <String>{};

  Timer? _midnightRefreshTimer;
  final Set<String> _activeCategories = <String>{};
  Timer? _searchDebounce;
  final ScrollController _scrollController = ScrollController();
  bool _showScrollToTop = false;
  double _scrollProgress = 0.0;
  bool _pendingScrollUiUpdate = false;
  bool _nextShowScrollToTop = false;
  double _nextScrollProgress = 0.0;

  void _scheduleScrollUiUpdate() {
    if (_pendingScrollUiUpdate) return;
    _pendingScrollUiUpdate = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _pendingScrollUiUpdate = false;

      if (_showScrollToTop == _nextShowScrollToTop &&
          _scrollProgress == _nextScrollProgress) {
        return;
      }

      setState(() {
        _showScrollToTop = _nextShowScrollToTop;
        _scrollProgress = _nextScrollProgress;
      });
    });
  }

  void _scheduleMidnightRefresh() {
    _midnightRefreshTimer?.cancel();
    final now = DateTime.now();
    final nextMidnight = DateTime(now.year, now.month, now.day)
        .add(const Duration(days: 1));
    final wait = nextMidnight.difference(now);
    _midnightRefreshTimer = Timer(wait + const Duration(seconds: 1), () {
      if (!mounted) return;
      setState(() {});
      _scheduleMidnightRefresh();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (!mounted) return;
      setState(() {});
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WorkoutHubScreen.tourShowLibraryNotifier.addListener(_onTourModeChanged);
    _plansListenableFuture = _planRepository.plansListenable();
    _scheduleMidnightRefresh();
    _scrollController.addListener(() {
      if (!_scrollController.hasClients) return;

      if (!_showLibrary) {
        return;
      }

      _nextShowScrollToTop = _scrollController.offset > 500;

      final max = _scrollController.position.maxScrollExtent;
      final progress = max <= 0 ? 0.0 : (_scrollController.offset / max);

      _nextScrollProgress = progress.clamp(0.0, 1.0);
      _scheduleScrollUiUpdate();

    });
  }

  bool _isScheduledForToday(PlanSchedule? schedule) {
    if (schedule == null) return false;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    switch (schedule.repeat) {
      case 'daily':
        return true;
      case 'weekly':
        return schedule.weekdays.contains(now.weekday);
      case 'none':
        final d = schedule.date == null ? null : DateTime.tryParse(schedule.date!);
        if (d == null) return false;
        final dd = DateTime(d.year, d.month, d.day);
        return dd == today;
      default:
        return false;
    }
  }

  String _weekdayLetter(int weekday) {
    switch (weekday) {
      case DateTime.monday:
        return 'M';
      case DateTime.tuesday:
        return 'T';
      case DateTime.wednesday:
        return 'W';
      case DateTime.thursday:
        return 'T';
      case DateTime.friday:
        return 'F';
      case DateTime.saturday:
        return 'S';
      case DateTime.sunday:
        return 'S';
      default:
        return '';
    }
  }

  String _formatTimeChip(PlanSchedule? schedule) {
    if (schedule == null) return 'NO TIME';
    return TimeOfDay(hour: schedule.hour, minute: schedule.minute)
        .format(context)
        .toUpperCase();
  }

  Widget _buildRoutineCard({
    required WorkoutPlan plan,
    required PlanSchedule? schedule,
    required String? scheduleText,
    required int estMinutes,
    required List<Exercise> allExercises,
  }) {
    final exerciseCount = plan.exerciseCount;
    final effectiveEstMinutes = exerciseCount * 5;
    final todayActive = _isScheduledForToday(schedule);
    final today = DateTime.now();
    final workoutData = context.read<WorkoutData>();
    final completedToday = workoutData.isWorkoutCompletedOnDate(plan.name, today);
    final timeChip = _formatTimeChip(schedule);
    final subtitle = scheduleText == null
        ? '$exerciseCount exercises • Est. $effectiveEstMinutes mins'
        : '$exerciseCount exercises • $scheduleText';

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final accent = theme.colorScheme.primary;
    final cardBg = isDark ? theme.cardColor : theme.cardColor;
    final cardBorder = isDark
        ? (todayActive ? accent.withAlpha(70) : Colors.white.withAlpha(18))
        : theme.dividerColor.withValues(alpha: 0.55);
    final titleColor = theme.colorScheme.onSurface;
    final subtitleColor = isDark
        ? const Color(0xFF9CA3AF)
        : theme.colorScheme.onSurface.withValues(alpha: 0.65);

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        color: cardBg,
        border: Border.all(
          color: cardBorder,
        ),
        boxShadow: isDark
            ? [
                BoxShadow(
                  color: Colors.black.withAlpha(55),
                  blurRadius: 14,
                  offset: const Offset(0, 8),
                ),
              ]
            : const [
                BoxShadow(
                  color: Color(0x0A000000),
                  blurRadius: 10,
                  offset: Offset(0, 6),
                ),
              ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    plan.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: titleColor,
                      fontSize: 19,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                PopupMenuButton<String>(
                  icon: Icon(
                    Icons.more_vert,
                    color: isDark
                        ? const Color(0xFF9CA3AF)
                        : theme.colorScheme.onSurface.withValues(alpha: 0.6),
                    size: 20,
                  ),
                  color: theme.cardColor,
                  onSelected: (value) async {
                    if (value == 'rename') {
                      final controller = TextEditingController(text: plan.name);
                      final newName = await showDialog<String>(
                        context: context,
                        builder: (dialogContext) {
                          return AlertDialog(
                            title: const Text('Rename routine'),
                            content: TextField(
                              controller: controller,
                              autofocus: true,
                              textInputAction: TextInputAction.done,
                              decoration: const InputDecoration(
                                labelText: 'Routine name',
                              ),
                              onSubmitted: (_) {
                                final next = controller.text.trim();
                                if (next.isEmpty) return;
                                Navigator.of(dialogContext).pop(next);
                              },
                            ),
                            actions: [
                              TextButton(
                                onPressed: () =>
                                    Navigator.of(dialogContext).pop(null),
                                child: const Text('Cancel'),
                              ),
                              TextButton(
                                onPressed: () {
                                  final next = controller.text.trim();
                                  if (next.isEmpty) return;
                                  Navigator.of(dialogContext).pop(next);
                                },
                                child: const Text('Save'),
                              ),
                            ],
                          );
                        },
                      );

                      final trimmed = newName?.trim() ?? '';
                      if (trimmed.isEmpty || trimmed == plan.name) {
                        return;
                      }

                      final workoutData = context.read<WorkoutData>();
                      final oldWorkoutName = plan.name;
                      if (workoutData
                          .getWorkoutList()
                          .any((w) => w.name == oldWorkoutName)) {
                        workoutData.renameWorkout(oldWorkoutName, trimmed);
                      }

                      final renamedPlan = WorkoutPlan(
                        id: plan.id,
                        name: trimmed,
                        exercises: plan.exercises,
                      );

                      await _planRepository.upsertPlan(renamedPlan);

                      final existingSchedule =
                          await _scheduleRepository.getSchedule(plan.id);
                      if (existingSchedule != null) {
                        await _scheduleRepository.saveSchedule(
                          existingSchedule,
                          planName: trimmed,
                          hasExercises: plan.exercises.isNotEmpty,
                        );
                      }
                      if (!mounted) return;
                      setState(() {
                      });
                      return;
                    }

                    if (value == 'edit') {
                      await Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => PlanBuilderPage(
                            allExercises: allExercises,
                            initialPlan: plan,
                            onSave: (updatedPlan) async {
                              await _planRepository.upsertPlan(updatedPlan);

                              final workoutData = context.read<WorkoutData>();
                              final workoutName = updatedPlan.name;
                              if (workoutData
                                  .getWorkoutList()
                                  .any((w) => w.name == workoutName)) {
                                String normalize(String s) =>
                                    s.trim().toLowerCase();

                                final desiredByName = <String, PlanExercise>{
                                  for (final e in updatedPlan.exercises)
                                    normalize(e.exerciseName): e,
                                };

                                final workout =
                                    workoutData.getRelevantWorkout(workoutName);
                                final currentNames = workout.exercises
                                    .map((e) => normalize(e.name))
                                    .toList();

                                // Delete exercises removed from the plan
                                for (final nameKey in currentNames) {
                                  if (!desiredByName.containsKey(nameKey)) {
                                    final exName = workout.exercises
                                        .firstWhere(
                                            (e) => normalize(e.name) == nameKey)
                                        .name;
                                    workoutData.deleteExercise(
                                        workoutName, exName);
                                  }
                                }

                                // Add/update exercises from the plan
                                for (final entry in desiredByName.entries) {
                                  final pex = entry.value;
                                  final exName = pex.exerciseName;
                                  final exists = workoutData
                                      .getRelevantWorkout(workoutName)
                                      .exercises
                                      .any((e) => normalize(e.name) == entry.key);

                                  if (!exists) {
                                    workoutData.addExercise(
                                      workoutName,
                                      exName,
                                      pex.weight?.toString() ?? '',
                                      pex.reps?.toString() ?? '',
                                      pex.sets?.toString() ?? '',
                                      exerciseId: pex.exerciseId,
                                      distanceKm: pex.distanceKm?.toString() ?? '',
                                      durationMinutes:
                                          pex.durationMinutes?.toString() ?? '',
                                    );
                                  } else {
                                    workoutData.updateExercise(
                                      workoutName,
                                      exName,
                                      exName,
                                      pex.weight?.toString() ?? '',
                                      pex.reps?.toString() ?? '',
                                      pex.sets?.toString() ?? '',
                                      distanceKm: pex.distanceKm?.toString() ?? '',
                                      durationMinutes:
                                          pex.durationMinutes?.toString() ?? '',
                                    );
                                  }
                                }
                              }

                              if (!mounted) return;
                              setState(() {
                              });
                            },
                          ),
                        ),
                      );
                      return;
                    }

                    if (value == 'delete') {
                      final confirmed = await showDialog<bool>(
                        context: context,
                        builder: (dialogContext) {
                          return AlertDialog(
                            title: const Text('Delete routine'),
                            content: Text(
                              'Are you sure you want to delete "${plan.name}"?',
                            ),
                            actions: [
                              TextButton(
                                onPressed: () =>
                                    Navigator.of(dialogContext).pop(false),
                                child: const Text('Cancel'),
                              ),
                              TextButton(
                                onPressed: () =>
                                    Navigator.of(dialogContext).pop(true),
                                child: const Text('Delete'),
                              ),
                            ],
                          );
                        },
                      );

                      if (confirmed != true) return;

                      await _planRepository.deletePlan(plan.id);
                      await _scheduleRepository.deleteSchedule(plan.id);
                      if (!mounted) return;
                      setState(() {
                      });
                    }
                  },
                  itemBuilder: (context) => const [
                    PopupMenuItem(
                      value: 'rename',
                      child: Text('Rename'),
                    ),
                    PopupMenuItem(
                      value: 'edit',
                      child: Text('Edit'),
                    ),
                    PopupMenuItem(
                      value: 'delete',
                      child: Text('Delete'),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                _routineChip(
                  icon: Icons.access_time,
                  iconColor: const Color(0xFFF59E0B),
                  label: timeChip,
                ),
                _routineChip(
                  icon: Icons.fitness_center,
                  iconColor: const Color(0xFF93C5FD),
                  label: '$exerciseCount Exercises',
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              subtitle,
              style: TextStyle(
                color: subtitleColor,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'SCHEDULE',
              style: TextStyle(
                color: Color(0xFF6B7280),
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.3,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                for (int d = 1; d <= 7; d++)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: (schedule?.weekdays.contains(d) ?? false)
                            ? accent
                            : (isDark
                                ? const Color(0xFF1F2937)
                                : theme.colorScheme.surfaceContainerHighest),
                      ),
                      child: Center(
                        child: Text(
                          _weekdayLetter(d),
                          style: TextStyle(
                            color: (schedule?.weekdays.contains(d) ?? false)
                                ? Colors.white
                                : (isDark
                                    ? const Color(0xFF64748B)
                                    : theme.colorScheme.onSurface
                                        .withValues(alpha: 0.6)),
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                InkWell(
                  onTap: () async {
                    await _showScheduleSheet(plan);
                    if (!mounted) return;
                    setState(() {
                    });
                  },
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: isDark
                          ? Colors.white.withAlpha(14)
                          : theme.colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isDark
                            ? Colors.white.withAlpha(22)
                            : theme.dividerColor.withValues(alpha: 0.6),
                      ),
                    ),
                    child: const Icon(
                      Icons.calendar_month,
                      color: Color(0xFF34D399),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: SizedBox(
                    height: 56,
                    child: ElevatedButton(
                      onPressed: () async {
                        HapticFeedback.mediumImpact();
                        if (todayActive && completedToday) {
                          _startPlan(plan, allExercises);
                          return;
                        }

                        _startPlan(plan, allExercises);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: theme.colorScheme.primary,
                        foregroundColor: theme.colorScheme.onPrimary,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (todayActive) ...[
                            const Icon(Icons.play_arrow, size: 18),
                            const SizedBox(width: 8),
                          ],
                          Text(
                            todayActive
                                ? (completedToday ? 'REVIEW' : 'START SESSION')
                                : 'View Details',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.6,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _routineChip({
    required IconData icon,
    required Color iconColor,
    required String label,
  }) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withAlpha(18)
            : theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark
              ? Colors.white.withAlpha(24)
              : theme.dividerColor.withValues(alpha: 0.6),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: iconColor),
          const SizedBox(width: 8),
          Text(
            label,
            style: TextStyle(
              color: isDark
                  ? const Color(0xFFE5E7EB)
                  : theme.colorScheme.onSurface.withValues(alpha: 0.8),
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    WorkoutHubScreen.tourShowLibraryNotifier.removeListener(_onTourModeChanged);
    _midnightRefreshTimer?.cancel();
    _searchDebounce?.cancel();
    _searchController.dispose();
    _equipmentSearchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onTourModeChanged() {
    final requested = WorkoutHubScreen.tourShowLibraryNotifier.value;
    if (requested == null || !mounted) return;
    if (_showLibrary == requested) return;
    setState(() {
      _showLibrary = requested;
    });
  }

  @override
  Widget build(BuildContext context) {
    _exercisesFuture ??=
        _exerciseRepository.loadExercisesOrThrowIfOffline(_checkOnline);

    return FutureBuilder<List<Exercise>>(
      future: _exercisesFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          final onSurface = Theme.of(context).colorScheme.onSurface;
          return Scaffold(
            backgroundColor: Theme.of(context).scaffoldBackgroundColor,
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(
                      width: 34,
                      height: 34,
                      child: CircularProgressIndicator(strokeWidth: 3),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Loading Workout Hub...',
                      style: TextStyle(
                        color: onSurface,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Downloading exercise library. This can take a moment the first time.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: onSurface.withValues(alpha: 0.65),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        if (snapshot.hasError) {
          return Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Unable to load Workout Hub',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  snapshot.error.toString(),
                  style: TextStyle(
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withValues(alpha: 0.65),
                  ),
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: () {
                    setState(() {
                      _exercisesFuture = _exerciseRepository
                          .loadExercisesOrThrowIfOffline(_checkOnline);
                    });
                  },
                  child: const Text('Retry'),
                ),
              ],
            ),
          );
        }

        final allExercises = snapshot.data ?? const <Exercise>[];
        final filtered = _applyExerciseFilters(allExercises);

        return Scaffold(
          backgroundColor: Theme.of(context).scaffoldBackgroundColor,
          floatingActionButton: _showScrollToTop
                  && _showLibrary
              ? FloatingActionButton.small(
                  backgroundColor:
                      Theme.of(context).brightness == Brightness.dark
                          ? const Color(0xFF1E1E1E)
                          : Theme.of(context).colorScheme.primary,
                  foregroundColor: Colors.white,
                  onPressed: () {
                    _scrollController.animateTo(
                      0,
                      duration: const Duration(milliseconds: 500),
                      curve: Curves.easeInOut,
                    );
                  },
                  child: const Icon(Icons.arrow_upward),
                )
              : null,
          body: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: () => FocusScope.of(context).unfocus(),
            child: Stack(
              children: [
                ScrollConfiguration(
                  behavior: const _NoStretchScrollBehavior(),
                  child: CustomScrollView(
                    controller: _scrollController,
                    slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.all(16.0),
                    sliver: SliverList(
                      delegate: SliverChildListDelegate(
                        [
                          _buildCommandBar(allExercises),
                          const SizedBox(height: 16),
                          if (_showLibrary) ...[
                            Text(
                              'Browse by category',
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.onSurface,
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 12),
                            _WorkoutCategoryGrid(
                              activeCategories: _activeCategories,
                              onCategorySelected: _onCategorySelected,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'Exercises (${filtered.length}/${allExercises.length})',
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.onSurface,
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 8),
                          ] else
                            _buildMyPlans(allExercises),
                        ],
                      ),
                    ),
                  ),
                  if (_showLibrary)
                    if (filtered.isEmpty)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.only(top: 32.0),
                          child: Center(
                            child: Text(
                              'No exercises match your filters yet.',
                              style: TextStyle(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurface
                                    .withValues(alpha: 0.65),
                              ),
                            ),
                          ),
                        ),
                      )
                    else
                      SliverPadding(
                        padding: const EdgeInsets.symmetric(horizontal: 16.0),
                        sliver: SliverList(
                          delegate: SliverChildBuilderDelegate(
                            (context, i) {
                              if (i.isOdd) {
                                return const SizedBox(height: 4);
                              }
                              final index = i ~/ 2;
                              final ex = filtered[index];
                              return _ExerciseListTile(exercise: ex, index: index);
                            },
                            childCount:
                                filtered.isEmpty ? 0 : (filtered.length * 2 - 1),
                          ),
                        ),
                      ),
                  const SliverToBoxAdapter(child: SizedBox(height: 16)),
                    ],
                  ),
                ),
                if (_showLibrary && filtered.isNotEmpty)
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: IgnorePointer(
                      child: LinearProgressIndicator(
                        value: _scrollProgress,
                        minHeight: 3,
                        backgroundColor: Colors.transparent,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          Theme.of(context)
                              .colorScheme
                              .primary
                              .withValues(alpha: 0.6),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildMyPlans(List<Exercise> allExercises) {
    return FutureBuilder<ValueListenable<Box>>(
      future: _plansListenableFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        final listenable = snapshot.data;
        if (listenable == null) {
          return const SizedBox.shrink();
        }

        return ValueListenableBuilder<Box>(
          valueListenable: listenable,
          builder: (context, box, _) {
            final plans = _planRepository.decodePlansFromBox(box);

            // Simple static featured programs list for now.
            const featuredPrograms = [
              _FeaturedProgramConfig(
                title: 'Full Body Blast',
                level: 'Intermediate • 3 days/week',
              ),
              _FeaturedProgramConfig(
                title: 'PPL Push',
                level: 'Beginner • Push/Pull/Legs',
              ),
              _FeaturedProgramConfig(
                title: 'Cardio Engine',
                level: 'All levels • Conditioning',
              ),
            ];

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Featured programs',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 130,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: featuredPrograms.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 12),
                    itemBuilder: (context, index) {
                      final prog = featuredPrograms[index];
                      final theme = Theme.of(context);
                      final bg = theme.brightness == Brightness.dark
                          ? theme.scaffoldBackgroundColor
                          : theme.cardColor;
                      final border = theme.dividerColor.withValues(alpha: 0.35);
                      return Container(
                        width: 220,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: bg,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: border,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              prog.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: theme.colorScheme.onSurface,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              prog.level,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: theme.colorScheme.onSurface
                                    .withValues(alpha: 0.65),
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(height: 8),
                            SizedBox(
                              height: 34,
                              child: ElevatedButton(
                                onPressed: () {
                                  showDialog<void>(
                                    context: context,
                                    builder: (dialogContext) {
                                      final theme = Theme.of(dialogContext);
                                      return AlertDialog(
                                        title: const Text('Coming soon'),
                                        content: const Text(
                                          'Program details are on the way.\n\nSoon you’ll be able to preview the full weekly plan, swap exercises, and start the program with one tap.',
                                        ),
                                        actions: [
                                          TextButton(
                                            onPressed: () =>
                                                Navigator.of(dialogContext).pop(),
                                            child: Text(
                                              'Got it',
                                              style: TextStyle(
                                                color:
                                                    theme.colorScheme.primary,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                        ],
                                      );
                                    },
                                  );
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: theme.colorScheme.primary,
                                  foregroundColor: Colors.white,
                                  padding:
                                      const EdgeInsets.symmetric(horizontal: 12),
                                  textStyle: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                child: const Text('View program'),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  'My routines',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 12),
                GestureDetector(
                  key: TourTargets.workoutCreateRoutineKey,
                  onTap: () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => PlanBuilderPage(
                          allExercises: allExercises,
                          onSave: (plan) async {
                            await _planRepository.addPlan(plan);
                            setState(() {});
                          },
                        ),
                      ),
                    );
                  },
                  child: _DashedRoundedRect(
                    radius: 18,
                    strokeWidth: 1.4,
                    dashLength: 8,
                    gapLength: 6,
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withValues(alpha: 0.16),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 18,
                      ),
                      decoration: BoxDecoration(
                        color: Theme.of(context).scaffoldBackgroundColor,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: Theme.of(context).cardColor,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurface
                                    .withValues(alpha: 0.14),
                              ),
                            ),
                            child: Icon(
                              Icons.add,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            'Create new routine',
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.onSurface,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                if (plans.isEmpty)
                  Center(
                    child: Text(
                      'No routines yet. Create one to get started.',
                      style: TextStyle(
                        color: Theme.of(context)
                            .colorScheme
                            .onSurface
                            .withValues(alpha: 0.65),
                      ),
                    ),
                  )
                else
                  FutureBuilder<Map<String, PlanSchedule>>(
                    future: _scheduleRepository.getAllSchedulesByPlanId(),
                    builder: (context, schedulesSnap) {
                      final schedules = schedulesSnap.data ?? const <String, PlanSchedule>{};

                      return ListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: plans.length,
                        itemBuilder: (context, index) {
                          final plan = plans[index];
                          final estMinutes = plan.exerciseCount * 5;
                          final schedule = schedules[plan.id];
                          final scheduleText = schedule == null
                              ? null
                              : _formatScheduleSummary(schedule);

                          return _buildRoutineCard(
                            plan: plan,
                            schedule: schedule,
                            scheduleText: scheduleText,
                            estMinutes: estMinutes,
                            allExercises: allExercises,
                          );
                        },
                      );
                    },
                  ),
              ],
            );
          },
        );
      },
    );
  }

  String _formatScheduleSummary(PlanSchedule schedule) {
    final days = schedule.weekdays
        .map(_shortWeekday)
        .where((e) => e.isNotEmpty)
        .toList();
    final time = TimeOfDay(hour: schedule.hour, minute: schedule.minute)
        .format(context);
    return '${days.join(', ')} • $time';
  }

  String _shortWeekday(int weekday) {
    switch (weekday) {
      case DateTime.monday:
        return 'Mon';
      case DateTime.tuesday:
        return 'Tue';
      case DateTime.wednesday:
        return 'Wed';
      case DateTime.thursday:
        return 'Thu';
      case DateTime.friday:
        return 'Fri';
      case DateTime.saturday:
        return 'Sat';
      case DateTime.sunday:
        return 'Sun';
      default:
        return '';
    }
  }

  Future<void> _showScheduleSheet(WorkoutPlan plan) async {
    final existing = await _scheduleRepository.getSchedule(plan.id);
    final today = DateTime.now();
    final todayDate = DateTime(today.year, today.month, today.day);

    final initialRepeat = existing?.repeat ?? 'weekly';
    final initialDate = existing?.date == null
        ? todayDate
        : DateTime.tryParse(existing!.date!);
    final initialWeekdays = existing?.weekdays.toSet() ?? <int>{today.weekday};
    final initialTime = TimeOfDay(
      hour: existing?.hour ?? 8,
      minute: existing?.minute ?? 0,
    );
    final initialSendReminder = existing?.sendReminder ?? true;
    final initialReminderMinutesBefore = existing?.reminderMinutesBefore ?? 0;

    if (!mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).brightness == Brightness.dark
          ? const Color(0xFF1C1C1E)
          : Theme.of(context).cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return PlanScheduleSheet(
          planName: plan.name,
          initialRepeat: initialRepeat,
          initialDate: initialDate,
          initialWeekdays: initialWeekdays,
          initialTime: initialTime,
          initialSendReminder: initialSendReminder,
          initialReminderMinutesBefore: initialReminderMinutesBefore,
          onSave: ({
            required String repeat,
            required DateTime? date,
            required Set<int> weekdays,
            required TimeOfDay time,
            required bool sendReminder,
            required int reminderMinutesBefore,
          }) async {
            final dateStr = date == null
                ? null
                : '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

            final schedule = PlanSchedule(
              planId: plan.id,
              repeat: repeat,
              date: dateStr,
              weekdays: weekdays.toList()..sort(),
              hour: time.hour,
              minute: time.minute,
              sendReminder: sendReminder,
              reminderMinutesBefore: reminderMinutesBefore,
            );
            await _scheduleRepository.saveSchedule(
              schedule,
              planName: plan.name,
              hasExercises: plan.exercises.isNotEmpty,
            );
          },
          onRemove: existing == null
              ? null
              : () async {
                  await _scheduleRepository.deleteSchedule(plan.id);
                },
        );
      },
    );
  }

  void _startPlan(WorkoutPlan plan, List<Exercise> allExercises) {
    final workoutData = context.read<WorkoutData>();
    final workoutName = plan.name;

    final selectedById = {
      for (final e in allExercises) e.id: e,
    };
    final exercises = <workout_models.Exercise>[];
    for (final planEx in plan.exercises) {
      final ex = selectedById[planEx.exerciseId];
      exercises.add(
        workout_models.Exercise(
          id: planEx.exerciseId.trim().isNotEmpty
              ? planEx.exerciseId.trim()
              : '${workoutName}_${planEx.exerciseName}',
          name: ex?.displayName ?? planEx.exerciseName,
          weight: planEx.weight?.toString() ?? '',
          reps: planEx.reps?.toString() ?? '',
          sets: planEx.sets?.toString() ?? '',
          distanceKm: planEx.distanceKm?.toString() ?? '',
          durationMinutes: planEx.durationMinutes?.toString() ?? '',
          isCompleted: false,
        ),
      );
    }
    workoutData.upsertWorkoutFromPlan(workoutName, exercises);

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChangeNotifierProvider.value(
          value: workoutData,
          child: WorkoutPage(
            workoutName: workoutName,
          ),
        ),
      ),
    );
  }

  Future<bool> _checkOnline() async {
    try {
      final result = await InternetAddress.lookup('example.com');
      return result.isNotEmpty && result[0].rawAddress.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  Widget _buildCommandBar(List<Exercise> allExercises) {
    final accent = Theme.of(context).colorScheme.primary;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark
        ? const Color(0xFF1C1C1E)
        : const Color(0xFFF7F8F8);
    final onSurface = Theme.of(context).colorScheme.onSurface;
    final onSurfaceMuted = onSurface.withValues(alpha: 0.65);

    final equipmentOptions = allExercises
        .map((e) => e.equipment.trim().toLowerCase())
        .where((e) => e.isNotEmpty)
        .toSet()
        .toList()
      ..sort();

    const quickEquipment = <String, String>{
      'body weight': 'Bodyweight',
      'dumbbell': 'Dumbbell',
      'barbell': 'Barbell',
      'cable': 'Cable',
      'resistance band': 'Resistance Band',
      'kettlebell': 'Kettlebell',
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          decoration: BoxDecoration(
            color: surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isDark
                  ? Colors.white.withAlpha(16)
                  : Colors.black.withAlpha(10),
            ),
          ),
          padding: const EdgeInsets.all(4),
          child: Row(
            children: [
              Expanded(
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    key: TourTargets.workoutMyPlansKey,
                    borderRadius: BorderRadius.circular(16),
                    onTap: () {
                      setState(() {
                        _showLibrary = true;
                      });
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        vertical: 10,
                        horizontal: 8,
                      ),
                      decoration: BoxDecoration(
                        color: _showLibrary
                            ? accent
                            : (isDark
                                ? Colors.white.withAlpha(10)
                                : Colors.black.withAlpha(8)),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: _showLibrary
                              ? accent.withAlpha(70)
                              : (isDark
                                  ? Colors.white.withAlpha(14)
                                  : Colors.black.withAlpha(10)),
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        'Browse library',
                        style: TextStyle(
                          color: _showLibrary
                              ? Colors.white
                              : (isDark ? Colors.white : onSurface),
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () {
                      setState(() {
                        _showLibrary = false;
                      });
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        vertical: 10,
                        horizontal: 8,
                      ),
                      decoration: BoxDecoration(
                        color: !_showLibrary
                            ? accent
                            : (isDark
                                ? Colors.white.withAlpha(10)
                                : Colors.black.withAlpha(8)),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: !_showLibrary
                              ? accent.withAlpha(70)
                              : (isDark
                                  ? Colors.white.withAlpha(14)
                                  : Colors.black.withAlpha(10)),
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        'My plans',
                        style: TextStyle(
                          color: !_showLibrary
                              ? Colors.white
                              : (isDark ? Colors.white : onSurface),
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _searchController,
                style: TextStyle(color: onSurface),
                decoration: InputDecoration(
                  hintText: _showLibrary
                      ? 'Search 1300+ exercises...'
                      : 'Search in your routines...',
                  hintStyle: TextStyle(color: onSurfaceMuted),
                  prefixIcon: Icon(Icons.search, color: onSurfaceMuted),
                  suffixIcon: IconButton(
                    tooltip: 'Search',
                    icon: Icon(Icons.arrow_forward, color: onSurfaceMuted),
                    onPressed: () {
                      FocusScope.of(context).unfocus();
                      setState(() {
                        _searchQuery = _searchController.text;
                      });
                    },
                  ),
                  filled: true,
                  fillColor: surface,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                ),
                textInputAction: TextInputAction.search,
                onSubmitted: (_) {
                  FocusScope.of(context).unfocus();
                  setState(() {
                    _searchQuery = _searchController.text;
                  });
                },
              ),
            ),
            const SizedBox(width: 10),
            Container(
              decoration: BoxDecoration(
                color: surface,
                borderRadius: BorderRadius.circular(16),
              ),
              child: IconButton(
                key: TourTargets.workoutFiltersKey,
                tooltip: 'Filters',
                icon: Icon(Icons.tune, color: isDark ? Colors.white : onSurface),
                onPressed: () => _showEquipmentFilterSheet(equipmentOptions),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (_showLibrary)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final entry in quickEquipment.entries)
                  _buildEquipmentChip(entry.value, entry.key),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildEquipmentChip(String label, String equipmentKey) {
    final key = 'equip:$equipmentKey';
    final bool selected = _activeFilters.contains(key);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final onSurface = Theme.of(context).colorScheme.onSurface;
    final onSurfaceMuted = onSurface.withValues(alpha: 0.65);
    return Padding(
      padding: const EdgeInsets.only(right: 8.0),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) {
          setState(() {
            if (selected) {
              _activeFilters.remove(key);
            } else {
              _activeFilters.add(key);
            }
          });
        },
        selectedColor: Theme.of(context).colorScheme.primary,
        labelStyle: TextStyle(
          color: selected
              ? Colors.white
              : (isDark ? Colors.white : onSurfaceMuted),
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
        backgroundColor: Theme.of(context).brightness == Brightness.dark
            ? const Color(0xFF1C1C1E)
            : Theme.of(context).colorScheme.primary.withValues(alpha: 0.12),
      ),
    );
  }

  Future<void> _showEquipmentFilterSheet(List<String> equipmentOptions) async {
    final selected = <String>{};
    for (final f in _activeFilters) {
      if (f.startsWith('equip:')) {
        selected.add(f.substring(6));
      }
    }

    _equipmentSearchController.text = '';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final isDark = Theme.of(context).brightness == Brightness.dark;
            final onSurface = Theme.of(context).colorScheme.onSurface;

            IconData iconForSection(String title) {
              switch (title) {
                case 'Free Weights':
                  return Icons.fitness_center;
                case 'Machines':
                  return Icons.precision_manufacturing;
                case 'Accessories':
                  return Icons.extension;
                case 'Cardio':
                  return Icons.directions_run;
                default:
                  return Icons.category;
              }
            }

            Map<String, List<String>> buildGroups(List<String> options) {
              final freeWeights = <String>[];
              final machines = <String>[];
              final accessories = <String>[];
              final cardio = <String>[];
              final other = <String>[];

              for (final eq in options) {
                if (eq.contains('dumbbell') ||
                    eq.contains('barbell') ||
                    eq.contains('kettlebell') ||
                    eq.contains('ez') ||
                    eq.contains('trap bar') ||
                    eq.contains('weighted') ||
                    eq.contains('plate')) {
                  freeWeights.add(eq);
                } else if (eq.contains('machine') ||
                    eq.contains('cable') ||
                    eq.contains('leverage') ||
                    eq.contains('smith')) {
                  machines.add(eq);
                } else if (eq.contains('treadmill') ||
                    eq.contains('bike') ||
                    eq.contains('skierg') ||
                    eq.contains('ergometer') ||
                    eq.contains('cardio') ||
                    eq.contains('stepmill')) {
                  cardio.add(eq);
                } else if (eq.contains('band') ||
                    eq.contains('rope') ||
                    eq.contains('medicine ball') ||
                    eq.contains('stability ball') ||
                    eq.contains('wheel roller') ||
                    eq.contains('tire') ||
                    eq.contains('hammer') ||
                    eq.contains('assisted')) {
                  accessories.add(eq);
                } else {
                  other.add(eq);
                }
              }

              final map = <String, List<String>>{};
              if (freeWeights.isNotEmpty) map['Free Weights'] = freeWeights;
              if (machines.isNotEmpty) map['Machines'] = machines;
              if (accessories.isNotEmpty) map['Accessories'] = accessories;
              if (cardio.isNotEmpty) map['Cardio'] = cardio;
              if (other.isNotEmpty) map['Other'] = other;
              return map;
            }

            final sheetCardColor = isDark
                ? const Color(0xFF1C1C1E)
                : Theme.of(context).cardColor;

            final pillBorder = isDark
                ? const Color(0xFF2C2C2E)
                : Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.12);

            final pillBg = isDark
                ? const Color(0xFF2C2C2E)
                : const Color(0xFFF7F8F8);

            final searchQuery =
                _equipmentSearchController.text.trim().toLowerCase();
            final visibleOptions = searchQuery.isEmpty
                ? equipmentOptions
                : equipmentOptions
                    .where((e) => e.toLowerCase().contains(searchQuery))
                    .toList();
            final groups = buildGroups(visibleOptions);

            return SafeArea(
              child: Container(
                margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: sheetCardColor,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: const [
                    BoxShadow(
                      color: Colors.black26,
                      blurRadius: 18,
                      offset: Offset(0, 10),
                    ),
                  ],
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.of(context).size.height * 0.7,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Equipment',
                        style: TextStyle(
                          color: onSurface,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _equipmentSearchController,
                        onChanged: (_) => setModalState(() {}),
                        decoration: InputDecoration(
                          hintText: 'Search equipment...',
                          prefixIcon: const Icon(Icons.search),
                          filled: true,
                          fillColor: pillBg,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide(color: pillBorder),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide(color: pillBorder),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide(
                              color: Theme.of(context).colorScheme.primary,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (selected.isNotEmpty) ...[
                        Text(
                          'Active filters',
                          style: TextStyle(
                            color: onSurface.withValues(alpha: 0.7),
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        // Build a stable, sorted list so Wrap children is List<Widget>.
                        Builder(
                          builder: (context) {
                            final sortedSelected = selected.toList()..sort();
                            return Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: sortedSelected.map((eq) {
                                return InputChip(
                                  label: Text(_capitalize(eq)),
                                  onDeleted: () {
                                    setModalState(() {
                                      selected.remove(eq);
                                    });
                                  },
                                );
                              }).toList(),
                            );
                          },
                        ),
                        const SizedBox(height: 16),
                      ],
                      Expanded(
                        child: ListView(
                          children: [
                            for (final entry in groups.entries) ...[
                              Row(
                                children: [
                                  Icon(
                                    iconForSection(entry.key),
                                    size: 16,
                                    color:
                                        onSurface.withValues(alpha: 0.75),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    entry.key,
                                    style: TextStyle(
                                      color: onSurface,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 10,
                                runSpacing: 10,
                                children: [
                                  for (final eq in entry.value)
                                    FilterChip(
                                      label: Text(_capitalize(eq)),
                                      selected: selected.contains(eq),
                                      onSelected: (v) {
                                        setModalState(() {
                                          if (v) {
                                            selected.add(eq);
                                          } else {
                                            selected.remove(eq);
                                          }
                                        });
                                      },
                                      showCheckmark: true,
                                      checkmarkColor: Colors.white,
                                      selectedColor:
                                          Theme.of(context).colorScheme.primary,
                                      backgroundColor: pillBg,
                                      side: BorderSide(color: pillBorder),
                                      labelStyle: TextStyle(
                                        color: selected.contains(eq)
                                            ? Colors.white
                                            : onSurface,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 18),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () {
                                setModalState(selected.clear);
                              },
                              child: const Text('Clear'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: () {
                                FocusScope.of(context).unfocus();
                                setState(() {
                                  _activeFilters.removeWhere((f) =>
                                      f.toLowerCase().startsWith('equip:'));
                                  for (final eq in selected) {
                                    _activeFilters.add('equip:$eq');
                                  }
                                });
                                Navigator.of(context).pop();
                              },
                              child: const Text('Apply'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  String _capitalize(String input) {
    if (input.isEmpty) return input;
    return input
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .map((word) {
      if (word.length == 1) return word.toUpperCase();
      return word[0].toUpperCase() + word.substring(1);
    }).join(' ');
  }

  Widget _buildFilterChip(String label, String key) {
    final bool selected = _activeFilters.contains(key);
    final onSurface = Theme.of(context).colorScheme.onSurface;
    final baseTextColor = Theme.of(context).textTheme.bodyMedium?.color ??
        onSurface;
    return Padding(
      padding: const EdgeInsets.only(right: 8.0),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) {
          setState(() {
            if (selected) {
              _activeFilters.remove(key);
            } else {
              _activeFilters.add(key);
            }
          });
        },
        selectedColor: Theme.of(context).colorScheme.primary,
        labelStyle: TextStyle(
          color: selected ? Colors.white : baseTextColor,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
        backgroundColor: Theme.of(context).brightness == Brightness.dark
            ? const Color(0xFF1C1C1E)
            : Theme.of(context).colorScheme.primary.withValues(alpha: 0.12),
      ),
    );
  }

  void _onCategorySelected(String? key) {
    setState(() {
      if (key == null || key.trim().isEmpty) return;
      if (_activeCategories.contains(key)) {
        _activeCategories.remove(key);
      } else {
        _activeCategories.add(key);
      }
    });
  }

  List<Exercise> _applyExerciseFilters(List<Exercise> all) {
    final activeFilters = <String>[];
    activeFilters.addAll(_activeFilters);

    for (final category in _activeCategories) {
      if (category.trim().isEmpty) continue;
      // Map internal category keys to the filter mapper strings.
      switch (category) {
        case 'cardio_cat':
          activeFilters.add('Cardio');
          break;
        default:
          activeFilters.add(category);
      }
    }

    return _exerciseRepository.getFilteredExercises(
      searchQuery: _searchQuery,
      activeFilters: activeFilters,
      allLocalExercises: all,
    );
  }
}

class _NoStretchScrollBehavior extends MaterialScrollBehavior {
  const _NoStretchScrollBehavior();

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    return child;
  }
}

class _DashedRoundedRect extends StatelessWidget {
  final Widget child;
  final double radius;
  final double strokeWidth;
  final double dashLength;
  final double gapLength;
  final Color color;

  const _DashedRoundedRect({
    required this.child,
    required this.radius,
    required this.strokeWidth,
    required this.dashLength,
    required this.gapLength,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _DashedRoundedRectPainter(
        radius: radius,
        strokeWidth: strokeWidth,
        dashLength: dashLength,
        gapLength: gapLength,
        color: color,
      ),
      child: child,
    );
  }
}

class _DashedRoundedRectPainter extends CustomPainter {
  final double radius;
  final double strokeWidth;
  final double dashLength;
  final double gapLength;
  final Color color;

  const _DashedRoundedRectPainter({
    required this.radius,
    required this.strokeWidth,
    required this.dashLength,
    required this.gapLength,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;

    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );

    final path = Path()..addRRect(rrect);
    final metrics = path.computeMetrics().toList();
    for (final metric in metrics) {
      double distance = 0;
      while (distance < metric.length) {
        final next = distance + dashLength;
        final extract = metric.extractPath(distance, next.clamp(0, metric.length));
        canvas.drawPath(extract, paint);
        distance = next + gapLength;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedRoundedRectPainter oldDelegate) {
    return oldDelegate.radius != radius ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.dashLength != dashLength ||
        oldDelegate.gapLength != gapLength ||
        oldDelegate.color != color;
  }
}

class _FeaturedProgramConfig {
  final String title;
  final String level;

  const _FeaturedProgramConfig({required this.title, required this.level});
}

class _WorkoutCategoryGrid extends StatelessWidget {
  final Set<String> activeCategories;
  final ValueChanged<String?> onCategorySelected;

  const _WorkoutCategoryGrid({
    required this.activeCategories,
    required this.onCategorySelected,
  });

  @override
  Widget build(BuildContext context) {
    final categories = [
      const _CategoryConfig('chest', 'Chest', 'assets/categories/chest.png'),
      const _CategoryConfig('back', 'Back', 'assets/categories/back.png'),
      const _CategoryConfig('legs', 'Legs', 'assets/categories/legs.png'),
      const _CategoryConfig('arms', 'Arms', 'assets/categories/arms.png'),
      const _CategoryConfig(
          'abs_core', 'Abs/Core', 'assets/categories/abs_core.png'),
      const _CategoryConfig('cardio_cat', 'Cardio', 'assets/categories/cardio.png'),
    ];

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: 1.5,
      ),
      itemCount: categories.length,
      itemBuilder: (context, index) {
        final accent = Theme.of(context).colorScheme.primary;
        final cat = categories[index];
        final bool selected = activeCategories.contains(cat.key);
        return GestureDetector(
          onTap: () => onCategorySelected(cat.key),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: selected ? accent : const Color(0xFF2C2C2E),
                width: selected ? 2.5 : 1,
              ),
              boxShadow: selected
                  ? [
                      BoxShadow(
                        color: accent.withValues(alpha: 0.35),
                        blurRadius: 18,
                        spreadRadius: 1,
                        offset: const Offset(0, 8),
                      ),
                    ]
                  : null,
              image: DecorationImage(
                image: AssetImage(cat.assetPath),
                fit: BoxFit.cover,
                colorFilter: ColorFilter.mode(
                  Colors.black.withAlpha(selected ? 89 : 140),
                  BlendMode.darken,
                ),
              ),
            ),
            padding: const EdgeInsets.all(12),
            child: Stack(
              children: [
                Align(
                  alignment: Alignment.topRight,
                  child: selected
                      ? Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            color: accent,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.45),
                            ),
                          ),
                          child: const Icon(
                            Icons.check,
                            size: 16,
                            color: Colors.white,
                          ),
                        )
                      : Icon(
                          _iconForCategory(cat.key),
                          size: 20,
                          color: Colors.white.withAlpha(64),
                        ),
                ),
                Align(
                  alignment: Alignment.bottomLeft,
                  child: Text(
                    cat.label,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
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

class _CategoryConfig {
  final String key;
  final String label;
  final String assetPath;

  const _CategoryConfig(this.key, this.label, this.assetPath);
}

IconData _iconForCategory(String key) {
  switch (key) {
    case 'chest':
      return Icons.fitness_center;
    case 'back':
      return Icons.swap_calls;
    case 'legs':
      return Icons.directions_run;
    case 'arms':
      return Icons.pan_tool_alt;
    case 'abs_core':
      return Icons.grid_4x4;
    case 'cardio_cat':
      return Icons.favorite_border;
    default:
      return Icons.circle;
  }
}

class _ExerciseListTile extends StatelessWidget {
  final Exercise exercise;
  final int index;

  const _ExerciseListTile({required this.exercise, required this.index});

  void _openDetail(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ExerciseDetailPage(exercise: exercise),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final images = const [
      'assets/img/Workout1.png',
      'assets/img/Workout2.png',
      'assets/img/Workout3.png',
    ];
    final imagePath = images[index % images.length];

    return InkWell(
      onTap: () => _openDetail(context),
      borderRadius: BorderRadius.circular(20),
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
        padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 15),
        decoration: BoxDecoration(
          color: Theme.of(context).brightness == Brightness.dark
              ? const Color(0xFF1C1C1E)
              : Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(20),
          boxShadow: const [
            BoxShadow(color: Colors.black12, blurRadius: 2),
          ],
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(30),
              child: SizedBox(
                width: 60,
                height: 60,
                child: Image.asset(
                  imagePath,
                  fit: BoxFit.cover,
                ),
              ),
            ),
            const SizedBox(width: 15),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    exercise.displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${exercise.displayTarget} • ${exercise.displayEquipment}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Theme.of(context)
                          .colorScheme
                          .onSurface
                          .withValues(alpha: 0.65),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: () => _openDetail(context),
              icon: Image.asset(
                'assets/img/next_icon.png',
                width: 28,
                height: 28,
                fit: BoxFit.contain,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

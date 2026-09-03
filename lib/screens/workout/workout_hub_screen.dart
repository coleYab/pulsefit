import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:gym_app/data/exercise_model.dart';
import 'package:gym_app/data/exercise_repository.dart';
import 'package:gym_app/data/plan_schedule.dart';
import 'package:gym_app/data/plan_schedule_repository.dart';
import 'package:gym_app/data/workout_data.dart';
import 'package:gym_app/data/workout_plan.dart';
import 'package:gym_app/data/workout_plan_repository.dart';
import 'package:gym_app/screens/workout/plan_detail_screen.dart';
import 'package:gym_app/screens/workout/plan_schedule_sheet.dart';
import 'package:gym_app/pages/workout_page.dart';
import 'package:gym_app/pages/exercise_detail_page.dart';
import 'package:gym_app/pages/plan_builder_page.dart';
import 'package:provider/provider.dart';

class WorkoutHubScreen extends StatefulWidget {
  const WorkoutHubScreen({super.key});

  @override
  State<WorkoutHubScreen> createState() => _WorkoutHubScreenState();
}

class _WorkoutHubScreenState extends State<WorkoutHubScreen> {
  final ExerciseRepository _exerciseRepository = ExerciseRepository();
  Future<List<Exercise>>? _exercisesFuture;
  final WorkoutPlanRepository _planRepository = WorkoutPlanRepository();
  final PlanScheduleRepository _scheduleRepository = PlanScheduleRepository();
  Future<List<WorkoutPlan>>? _plansFuture;
  Future<Map<String, PlanSchedule>>? _schedulesFuture;
  bool _showLibrary = true;
  String _searchQuery = '';
  final Set<String> _activeFilters = <String>{};
  final Set<String> _activeCategories = <String>{};
  Timer? _searchDebounce;
  final ScrollController _scrollController = ScrollController();
  bool _showScrollToTop = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(() {
      final shouldShow = _scrollController.offset > 500;
      if (shouldShow != _showScrollToTop) {
        setState(() {
          _showScrollToTop = shouldShow;
        });
      }
    });
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _exercisesFuture ??=
        _exerciseRepository.loadExercisesOrThrowIfOffline(_checkOnline);

    return FutureBuilder<List<Exercise>>(
      future: _exercisesFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          return Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Unable to load Workout Hub',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  snapshot.error.toString(),
                  style: const TextStyle(color: Color(0xFF9E9E9E)),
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
              ? FloatingActionButton.small(
                  backgroundColor: const Color(0xFF1E1E1E),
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
          body: CustomScrollView(
            controller: _scrollController,
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.all(16.0),
                sliver: SliverList(
                  delegate: SliverChildListDelegate(
                    [
                      _buildCommandBar(),
                      const SizedBox(height: 16),
                      if (_showLibrary) ...[
                        const Text(
                          'Browse by category',
                          style: TextStyle(
                            color: Colors.white,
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
                          style: const TextStyle(
                            color: Colors.white,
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
                  const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.only(top: 32.0),
                      child: Center(
                        child: Text(
                          'No exercises match your filters yet.',
                          style: TextStyle(
                            color: Color(0xFF9E9E9E),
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
        );
      },
    );
  }

  Widget _buildMyPlans(List<Exercise> allExercises) {
    _plansFuture ??= _planRepository.loadPlans();
    _schedulesFuture ??= _scheduleRepository.getAllSchedulesByPlanId();

    return FutureBuilder<List<WorkoutPlan>>(
      future: _plansFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        final plans = snapshot.data ?? const <WorkoutPlan>[];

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
            const Text(
              'Featured programs',
              style: TextStyle(
                color: Colors.white,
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
                  return Container(
                    width: 220,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1C1C1E),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: const Color(0xFF2C2C2E),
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
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          prog.level,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFF9E9E9E),
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextButton(
                          onPressed: () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Program details will be added in a later phase.'),
                              ),
                            );
                          },
                          child: const Text('View program'),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              'My routines',
              style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            GestureDetector(
              onTap: () async {
                await Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => PlanBuilderPage(
                      allExercises: allExercises,
                      onSave: (plan) async {
                        await _planRepository.addPlan(plan);
                        setState(() {
                          _plansFuture = _planRepository.loadPlans();
                        });
                      },
                    ),
                  ),
                );
              },
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.transparent,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: Theme.of(context)
                        .colorScheme
                        .primary
                        .withValues(alpha: 0.6),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Create new routine',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Icon(
                      Icons.add,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (plans.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 16.0),
                child: Center(
                  child: Text(
                    'No routines yet. Create one to get started.',
                    style: TextStyle(
                      color: Color(0xFF9E9E9E),
                    ),
                  ),
                ),
              )
            else
              FutureBuilder<Map<String, PlanSchedule>>(
                future: _schedulesFuture,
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

                      return Card(
                        color: const Color(0xFF1E1E1E),
                        margin: const EdgeInsets.only(bottom: 8),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: ListTile(
                          onTap: () async {
                            await Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => PlanDetailScreen(plan: plan),
                              ),
                            );
                            if (!mounted) return;
                            setState(() {
                              _schedulesFuture =
                                  _scheduleRepository.getAllSchedulesByPlanId();
                            });
                          },
                          title: Text(
                            plan.name,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: Text(
                            scheduleText == null
                                ? '${plan.exerciseCount} exercises • Est. $estMinutes mins'
                                : '${plan.exerciseCount} exercises • $scheduleText',
                            style: const TextStyle(
                              color: Color(0xFF9E9E9E),
                              fontSize: 12,
                            ),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: 'Schedule',
                                icon: Icon(
                                  Icons.calendar_month,
                                  color: schedule == null
                                      ? const Color(0xFF9E9E9E)
                                      : const Color(0xFF84F800),
                                  size: 20,
                                ),
                                onPressed: () async {
                                  await _showScheduleSheet(plan);
                                  if (!mounted) return;
                                  setState(() {
                                    _schedulesFuture =
                                        _scheduleRepository.getAllSchedulesByPlanId();
                                  });
                                },
                              ),
                              TextButton(
                                onPressed: () {
                                  _startPlan(plan, allExercises);
                                },
                                child: const Text('Start'),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
          ],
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

    final initialRepeat = existing?.repeat ?? 'weekly';
    final initialDate = existing?.date == null ? null : DateTime.tryParse(existing!.date!);
    final initialWeekdays = existing?.weekdays.toSet() ?? <int>{1, 3, 5};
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
      backgroundColor: const Color(0xFF1C1C1E),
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

    if (!workoutData.getWorkoutList().any((w) => w.name == workoutName)) {
      workoutData.addWorkout(workoutName);
      final selectedById = {
        for (final e in allExercises) e.id: e,
      };

      for (final planEx in plan.exercises) {
        final ex = selectedById[planEx.exerciseId];
        workoutData.addExercise(
          workoutName,
          ex?.displayName ?? planEx.exerciseName,
          planEx.weight?.toString() ?? '',
          planEx.reps?.toString() ?? '',
          planEx.sets?.toString() ?? '',
          distanceKm: planEx.distanceKm?.toString() ?? '',
          durationMinutes: planEx.durationMinutes?.toString() ?? '',
        );
      }
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => WorkoutPage(
          workoutName: workoutName,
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

  Widget _buildCommandBar() {
    final accent = Theme.of(context).colorScheme.primary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          decoration: BoxDecoration(
            color: const Color(0xFF1C1C1E),
            borderRadius: BorderRadius.circular(20),
          ),
          padding: const EdgeInsets.all(4),
          child: Row(
            children: [
              Expanded(
                child: GestureDetector(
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
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      'Browse library',
                      style: TextStyle(
                        color: _showLibrary ? Colors.white : Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: GestureDetector(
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
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      'My plans',
                      style: TextStyle(
                        color: !_showLibrary ? Colors.white : Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            hintText: _showLibrary
                ? 'Search 1300+ exercises...'
                : 'Search in your routines...',
            hintStyle: const TextStyle(color: Color(0xFF9E9E9E)),
            prefixIcon: const Icon(Icons.search, color: Color(0xFF9E9E9E)),
            filled: true,
            fillColor: const Color(0xFF1C1C1E),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide.none,
            ),
          ),
          onChanged: (value) {
            _searchDebounce?.cancel();
            _searchDebounce = Timer(const Duration(milliseconds: 300), () {
              if (!mounted) return;
              setState(() {
                _searchQuery = value;
              });
            });
          },
        ),
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _buildFilterChip('Bodyweight', 'bodyweight'),
              _buildFilterChip('Dumbbell', 'dumbbell'),
              _buildFilterChip('Home', 'home'),
              _buildFilterChip('Gym', 'gym'),
              _buildFilterChip('Cardio', 'cardio'),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFilterChip(String label, String key) {
    final bool selected = _activeFilters.contains(key);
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
          color: selected ? Colors.white : Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
        backgroundColor: const Color(0xFF1C1C1E),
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
              ),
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
                  child: Icon(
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
          color: const Color(0xFF1C1C1E),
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
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${exercise.displayTarget} • ${exercise.displayEquipment}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF9E9E9E),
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

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_heatmap_calendar/flutter_heatmap_calendar.dart';
import 'package:gym_app/core/widgets/pulse_widgets.dart';
import 'package:gym_app/data/exercise_model.dart';
import 'package:gym_app/data/exercise_repository.dart';
import 'package:gym_app/data/workout_plan.dart';
import 'package:gym_app/data/workout_plan_repository.dart';
import 'package:gym_app/data/workout_data.dart';
import 'package:gym_app/pages/Workout_Page.dart';
import 'package:gym_app/pages/analytics_page.dart';
import 'package:gym_app/pages/exercise_detail_page.dart';
import 'package:gym_app/pages/nutrition_page.dart';
import 'package:gym_app/pages/profile_page.dart';
import 'package:gym_app/pages/programs_page.dart';
import 'package:gym_app/pages/reminders_page.dart';
import 'package:gym_app/pages/plan_builder_page.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:provider/provider.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final TextEditingController newWorkoutNameController =
      TextEditingController();

  int _currentIndex = 0;

  // Workout Hub (ExerciseDB) state
  final ExerciseRepository _exerciseRepository = ExerciseRepository();
  Future<List<Exercise>>? _exercisesFuture;
  final WorkoutPlanRepository _planRepository = WorkoutPlanRepository();
  Future<List<WorkoutPlan>>? _plansFuture;
  bool _showLibrary = true; // true: Browse Library, false: My Plans
  String _searchQuery = '';
  String? _activeFilter; // 'bodyweight','dumbbell','home','gym','cardio'
  String? _activeCategory; // 'chest','back','legs','arms','abs_core','cardio'

  String get _appBarTitle {
    switch (_currentIndex) {
      case 1:
        return 'Analytics';
      case 2:
        return 'Nutrition';
      case 3:
        return 'Programs';
      case 4:
        return 'Profile';
      case 0:
      default:
        return 'Workout Tracker';
    }
  }

  void createNewWorkout() {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text("Create new workout"),
        content: TextField(
          controller: newWorkoutNameController,
          decoration: const InputDecoration(hintText: 'Workout name'),
        ),
        actions: [
          TextButton(
            onPressed: () {
              clear();
              Navigator.of(dialogContext).pop();
            },
            child: const Text("Cancel"),
          ),
          TextButton(
            onPressed: () {
              final name = newWorkoutNameController.text.trim();
              if (name.isEmpty) return;
              context.read<WorkoutData>().addWorkout(name);
              clear();
              Navigator.of(dialogContext).pop();
            },
            child: const Text("Save"),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(WorkoutData value) {
    switch (_currentIndex) {
      case 1:
        return const AnalyticsPage(showScaffold: false);
      case 2:
        return const NutritionPage(showScaffold: false);
      case 3:
        return const ProgramsPage(showScaffold: false);
      case 4:
        return const ProfilePage(showScaffold: false);
      case 0:
      default:
        _exercisesFuture ??=
            _exerciseRepository.loadExercisesOrThrowIfOffline(_checkOnline);

        return FutureBuilder<List<Exercise>>(
          future: _exercisesFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                child: CircularProgressIndicator(),
              );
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

            return LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  padding: const EdgeInsets.all(16.0),
                  child: ConstrainedBox(
                    constraints:
                        BoxConstraints(minHeight: constraints.maxHeight - 32),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Command bar: toggle + search + chips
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
                            activeCategory: _activeCategory,
                            onCategorySelected: _onCategorySelected,
                          ),
                          const SizedBox(height: 16),
                          const Text(
                            'Exercises',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 8),
                          if (filtered.isEmpty)
                            const Padding(
                              padding: EdgeInsets.only(top: 32.0),
                              child: Center(
                                child: Text(
                                  'No exercises match your filters yet.',
                                  style: TextStyle(
                                    color: Color(0xFF9E9E9E),
                                  ),
                                ),
                              ),
                            )
                          else
                            ListView.separated(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: filtered.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 4),
                              itemBuilder: (context, index) {
                                final ex = filtered[index];
                                return _ExerciseListTile(exercise: ex);
                              },
                            ),
                        ]
                        else
                          // My plans view
                          _buildMyPlans(allExercises),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        );
    }
  }

  Widget _buildMyPlans(List<Exercise> allExercises) {
    _plansFuture ??= _planRepository.loadPlans();

    return FutureBuilder<List<WorkoutPlan>>(
      future: _plansFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(),
          );
        }

        final plans = snapshot.data ?? const <WorkoutPlan>[];

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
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
              ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: plans.length,
                itemBuilder: (context, index) {
                  final plan = plans[index];
                  final estMinutes = plan.exerciseCount * 5;
                  return Card(
                    color: const Color(0xFF1C1C1E),
                    margin: const EdgeInsets.only(bottom: 8),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: ListTile(
                      title: Text(
                        plan.name,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        '${plan.exerciseCount} exercises • Est. ${estMinutes} mins',
                        style: const TextStyle(
                          color: Color(0xFF9E9E9E),
                          fontSize: 12,
                        ),
                      ),
                      trailing: TextButton(
                        onPressed: () {
                          _startPlan(plan, allExercises);
                        },
                        child: const Text('Start'),
                      ),
                    ),
                  );
                },
              ),
          ],
        );
      },
    );
  }

  void _startPlan(WorkoutPlan plan, List<Exercise> allExercises) {
    final workoutData = context.read<WorkoutData>();
    final workoutName = plan.name;

    // Ensure a corresponding workout exists in WorkoutData
    if (!workoutData.getWorkoutList().any((w) => w.name == workoutName)) {
      workoutData.addWorkout(workoutName);
      final selected = allExercises
          .where((e) => plan.exerciseIds.contains(e.id))
          .toList();
      for (final ex in selected) {
        workoutData.addExercise(
          workoutName,
          ex.displayName,
          '',
          '',
          '',
        );
      }
    }

    gotoWorkoutPage(workoutName);
  }

  void gotoWorkoutPage(String workoutName) {
    Navigator.push(context, MaterialPageRoute(builder: (context)=>WorkoutPage(
      workoutName:workoutName,
    )));
  }

  void clear() {
    newWorkoutNameController.clear();
  }

  void _showWorkoutOptions(String workoutName) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.edit),
                title: const Text('Rename workout'),
                onTap: () {
                  Navigator.pop(context);
                  _renameWorkout(workoutName);
                },
              ),
              ListTile(
                leading: const Icon(Icons.delete_outline, color: Colors.red),
                title: const Text('Delete workout'),
                textColor: Colors.red,
                onTap: () {
                  Navigator.pop(context);
                  _confirmDeleteWorkout(workoutName);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  void _renameWorkout(String workoutName) {
    newWorkoutNameController.text = workoutName;
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Rename workout'),
        content: TextField(
          controller: newWorkoutNameController,
          decoration: const InputDecoration(hintText: 'Workout name'),
        ),
        actions: [
          TextButton(
            onPressed: () {
              clear();
              Navigator.of(dialogContext).pop();
            },
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              final name = newWorkoutNameController.text.trim();
              if (name.isEmpty) return;
              context.read<WorkoutData>().renameWorkout(workoutName, name);
              clear();
              Navigator.of(dialogContext).pop();
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  void _confirmDeleteWorkout(String workoutName) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete workout'),
        content: Text('Are you sure you want to delete "$workoutName"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              context.read<WorkoutData>().deleteWorkout(workoutName);
              Navigator.of(dialogContext).pop();
            },
            child: const Text('Delete'),
          ),
        ],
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
                    padding:
                        const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                    decoration: BoxDecoration(
                      color: _showLibrary
                          ? Theme.of(context).colorScheme.primary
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
                    padding:
                        const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                    decoration: BoxDecoration(
                      color: !_showLibrary
                          ? Theme.of(context).colorScheme.primary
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
            setState(() {
              _searchQuery = value;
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
    final bool selected = _activeFilter == key;
    return Padding(
      padding: const EdgeInsets.only(right: 8.0),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (selected) {
          setState(() {
            _activeCategory = null;
            _activeFilter = selected ? null : key;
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
      if (_activeCategory == key) {
        _activeCategory = null;
      } else {
        _activeCategory = key;
      }
      // Clear equipment filters when a category is chosen to
      // keep behavior predictable.
      _activeFilter = null;
    });
  }

  List<Exercise> _applyExerciseFilters(List<Exercise> all) {
    Iterable<Exercise> result = all;

    if (_activeFilter != null) {
      switch (_activeFilter) {
        case 'bodyweight':
          result = result.where(
              (e) => e.equipment.toLowerCase() == 'body weight');
          break;
        case 'dumbbell':
          result = result.where(
              (e) => e.equipment.toLowerCase() == 'dumbbell');
          break;
        case 'home':
          const homeEquip = {
            'body weight',
            'band',
            'yoga mat',
            'foam roller',
          };
          result = result.where(
            (e) => homeEquip.contains(e.equipment.toLowerCase()),
          );
          break;
        case 'gym':
          const homeEquip = {
            'body weight',
            'band',
            'yoga mat',
            'foam roller',
          };
          result = result.where(
            (e) => !homeEquip.contains(e.equipment.toLowerCase()),
          );
          break;
        case 'cardio':
          result = result
              .where((e) => e.bodyPart.toLowerCase() == 'cardio');
          break;
      }
    }

    if (_activeCategory != null) {
      switch (_activeCategory) {
        case 'chest':
          result = result
              .where((e) => e.bodyPart.toLowerCase() == 'chest');
          break;
        case 'back':
          result = result
              .where((e) => e.bodyPart.toLowerCase() == 'back');
          break;
        case 'legs':
          result = result.where((e) {
            final bp = e.bodyPart.toLowerCase();
            return bp == 'upper legs' || bp == 'lower legs';
          });
          break;
        case 'arms':
          result = result.where((e) {
            final bp = e.bodyPart.toLowerCase();
            return bp == 'upper arms' ||
                bp == 'lower arms' ||
                bp == 'forearms';
          });
          break;
        case 'abs_core':
          result = result.where((e) {
            final bp = e.bodyPart.toLowerCase();
            return bp == 'waist' || bp == 'abs' || bp == 'core';
          });
          break;
        case 'cardio_cat':
          result = result
              .where((e) => e.bodyPart.toLowerCase() == 'cardio');
          break;
      }
    }

    if (_searchQuery.trim().isNotEmpty) {
      final q = _searchQuery.toLowerCase();
      result = result.where(
        (e) => e.name.toLowerCase().contains(q),
      );
    }
    return result.toList();
  }

  @override
  Widget build(BuildContext context) {
    final value = Provider.of<WorkoutData>(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(_appBarTitle),
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.notifications_outlined),
            tooltip: 'Reminders',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const RemindersPage(),
                ),
              );
            },
          ),
        ],
      ),
      // Let the page resize with the keyboard; the outer scroll view below
      // prevents overflow by making the whole page scrollable.
      resizeToAvoidBottomInset: true,
      floatingActionButton: FloatingActionButton(
        onPressed: createNewWorkout,
        child: const Icon(Icons.add),
      ),
      body: _buildBody(value),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        type: BottomNavigationBarType.fixed,
        onTap: (index) {
          setState(() {
            _currentIndex = index;
          });
        },
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.fitness_center),
            label: 'Workouts',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.insights_outlined),
            label: 'Analytics',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.restaurant_outlined),
            label: 'Nutrition',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.view_list_outlined),
            label: 'Programs',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person_outline),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}

class _WorkoutCategoryGrid extends StatelessWidget {
  final String? activeCategory;
  final ValueChanged<String?> onCategorySelected;

  const _WorkoutCategoryGrid({
    required this.activeCategory,
    required this.onCategorySelected,
  });

  @override
  Widget build(BuildContext context) {
    final categories = [
      _CategoryConfig('chest', 'Chest', 'assets/categories/chest.png'),
      _CategoryConfig('back', 'Back', 'assets/categories/back.png'),
      _CategoryConfig('legs', 'Legs', 'assets/categories/legs.png'),
      _CategoryConfig('arms', 'Arms', 'assets/categories/arms.png'),
      _CategoryConfig('abs_core', 'Abs/Core', 'assets/categories/abs_core.png'),
      _CategoryConfig('cardio_cat', 'Cardio', 'assets/categories/cardio.png'),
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
        final bool selected = activeCategory == cat.key;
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
                  Colors.black.withOpacity(selected ? 0.35 : 0.55),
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
                    color: Colors.white.withOpacity(0.25),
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

  const _ExerciseListTile({required this.exercise});

  @override
  Widget build(BuildContext context) {
    return Card(
      color: const Color(0xFF1C1C1E),
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: ListTile(
        leading: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            width: 60,
            height: 60,
            child: CachedNetworkImage(
              imageUrl: exercise.safeGifUrl,
              fit: BoxFit.cover,
              placeholder: (context, url) => const Center(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
              errorWidget: (context, url, error) => const Icon(
                Icons.image_not_supported_outlined,
                color: Color(0xFF9E9E9E),
              ),
            ),
          ),
        ),
        title: Text(
          exercise.displayName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Text(
          '${exercise.displayTarget} • ${exercise.displayEquipment}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Color(0xFF9E9E9E),
            fontSize: 12,
          ),
        ),
        trailing: const Icon(
          Icons.chevron_right,
          color: Color(0xFF9E9E9E),
        ),
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => ExerciseDetailPage(exercise: exercise),
            ),
          );
        },
      ),
    );
  }
}

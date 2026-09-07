import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:gym_app/core/navigation/navigation_controller.dart';
import 'package:gym_app/core/onboarding/tour_targets.dart';
import 'package:gym_app/screens/home/home_screen.dart';
import 'package:gym_app/screens/workout/workout_hub_screen.dart';
import 'package:gym_app/screens/analytics/analytics_screen.dart';
import 'package:gym_app/pages/profile_page.dart';
import 'package:gym_app/pages/exercise_library_page.dart';
import 'package:gym_app/screens/onboarding/interactive_app_tour.dart';
import 'package:provider/provider.dart';

class MainWrapper extends StatefulWidget {
  const MainWrapper({super.key});

  @override
  State<MainWrapper> createState() => _MainWrapperState();
}

class _MainWrapperState extends State<MainWrapper> {
  bool _didInitIndex = false;
  bool _didCheckTour = false;
  bool _showTour = false;

  static const String _settingsBoxName = 'settings_box';
  static const String _pendingHomeTourKey = 'pending_home_tour_v1';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_didInitIndex) return;
    _didInitIndex = true;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<NavigationController>().setIndex(0);
      _maybeStartInteractiveTour();
    });
  }

  Future<void> _maybeStartInteractiveTour() async {
    if (_didCheckTour) return;
    _didCheckTour = true;

    bool shouldShow = false;
    try {
      final box = await Hive.openBox(_settingsBoxName);
      shouldShow = (box.get(_pendingHomeTourKey) as bool?) ?? false;
      if (shouldShow) {
        await box.put(_pendingHomeTourKey, false);
      }
    } catch (_) {
      // ignore
    }

    if (!mounted || !shouldShow) return;
    setState(() {
      _showTour = true;
    });
  }

  List<InteractiveTourStep> _tourSteps(BuildContext context) {
    final nav = context.read<NavigationController>();
    return [
      InteractiveTourStep(
        targetKey: TourTargets.workoutTabKey,
        title: 'Workout Hub',
        description: 'Use this tab to browse exercises, build routines, and train.',
        beforeStep: () async {
          nav.setIndex(0);
          await Future<void>.delayed(const Duration(milliseconds: 220));
        },
      ),
      InteractiveTourStep(
        targetKey: TourTargets.workoutFiltersKey,
        title: 'All filters here',
        description:
            'Tap this filter button to open full equipment filters and quickly narrow exercises.',
        beforeStep: () async {
          nav.setIndex(1);
          WorkoutHubScreen.tourShowLibraryNotifier.value = true;
          await Future<void>.delayed(const Duration(milliseconds: 260));
        },
      ),
      InteractiveTourStep(
        targetKey: TourTargets.workoutMyPlansKey,
        title: 'Go to My plans',
        description:
            'Switch from Browse library to My plans to manage your own routines.',
        beforeStep: () async {
          nav.setIndex(1);
          WorkoutHubScreen.tourShowLibraryNotifier.value = true;
          await Future<void>.delayed(const Duration(milliseconds: 260));
        },
      ),
      InteractiveTourStep(
        targetKey: TourTargets.workoutCreateRoutineKey,
        title: 'Create and schedule routines',
        description:
            'Tap Create new routine. After creating it, use the schedule action on the routine card to set days and time.',
        beforeStep: () async {
          nav.setIndex(1);
          WorkoutHubScreen.tourShowLibraryNotifier.value = false;
          await Future<void>.delayed(const Duration(milliseconds: 280));
        },
      ),
      InteractiveTourStep(
        targetKey: TourTargets.profileTabKey,
        title: 'Profile settings',
        description: 'Open Profile for account settings, notifications, and sync options.',
        beforeStep: () async {
          nav.setIndex(1);
          await Future<void>.delayed(const Duration(milliseconds: 220));
        },
      ),
      InteractiveTourStep(
        targetKey: TourTargets.profileHealthSyncKey,
        title: 'Connect Health',
        description:
            'Enable Health App Sync to read steps, active calories, and workout data for richer analytics.',
        beforeStep: () async {
          nav.setIndex(3);
          await Future<void>.delayed(const Duration(milliseconds: 280));
        },
      ),
    ];
  }

  String _titleForIndex(int index) {
    switch (index) {
      case 0:
        return 'Dashboard';
      case 1:
        return 'Workout Hub';
      case 2:
        return 'Activity';
      case 3:
        return 'Profile';
      default:
        return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final nav = context.watch<NavigationController>();
    final index = nav.index;

    final pages = <Widget>[
      const HomeScreen(),
      const WorkoutHubScreen(),
      const AnalyticsScreen(),
      const ProfilePage(showScaffold: false),
    ];

    return Stack(
      children: [
        Scaffold(
          appBar: (index == 0 || index == 3)
              ? null
              : AppBar(
                  titleSpacing: 16,
                  title: Text(
                    _titleForIndex(index),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  actions: index == 1
                      ? [
                          IconButton(
                            icon: const Icon(Icons.menu_book_outlined),
                            tooltip: 'Exercise library',
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => const ExerciseLibraryPage(),
                                ),
                              );
                            },
                          ),
                        ]
                      : null,
                ),
          body: IndexedStack(
            index: index,
            children: pages,
          ),
          bottomNavigationBar: BottomNavigationBar(
            currentIndex: index,
            type: BottomNavigationBarType.fixed,
            onTap: (index) {
              nav.setIndex(index);
            },
            items: [
              BottomNavigationBarItem(
                icon: Icon(Icons.home_outlined, key: TourTargets.homeTabKey),
                label: 'Home',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.fitness_center, key: TourTargets.workoutTabKey),
                label: 'Workout Hub',
              ),
              const BottomNavigationBarItem(
                icon: Icon(Icons.insights_outlined),
                label: 'Activity',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.person_outline, key: TourTargets.profileTabKey),
                label: 'Profile',
              ),
            ],
          ),
        ),
        if (_showTour)
          InteractiveAppTour(
            steps: _tourSteps(context),
            onFinish: () {
              if (!mounted) return;
              setState(() {
                _showTour = false;
              });
            },
          ),
      ],
    );
  }
}

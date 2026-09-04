import 'package:flutter/material.dart';
import 'package:gym_app/core/navigation/navigation_controller.dart';
import 'package:gym_app/screens/home/home_screen.dart';
import 'package:gym_app/screens/workout/workout_hub_screen.dart';
import 'package:gym_app/screens/analytics/analytics_screen.dart';
import 'package:gym_app/pages/profile_page.dart';
import 'package:gym_app/pages/exercise_library_page.dart';
import 'package:provider/provider.dart';

class MainWrapper extends StatefulWidget {
  const MainWrapper({super.key});

  @override
  State<MainWrapper> createState() => _MainWrapperState();
}

class _MainWrapperState extends State<MainWrapper> {
  bool _didInitIndex = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_didInitIndex) return;
    _didInitIndex = true;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<NavigationController>().setIndex(0);
    });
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

    return Scaffold(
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
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home_outlined),
            label: 'Home',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.fitness_center),
            label: 'Workout Hub',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.insights_outlined),
            label: 'Activity',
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

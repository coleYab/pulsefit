import 'package:flutter/material.dart';
import 'package:gym_app/data/plan_schedule.dart';
import 'package:gym_app/data/plan_schedule_repository.dart';
import 'package:gym_app/data/workout_plan.dart';
import 'package:gym_app/data/workout_plan_repository.dart';
import 'package:gym_app/screens/home/home_screen.dart';
import 'package:gym_app/screens/workout/workout_hub_screen.dart';
import 'package:gym_app/screens/analytics/analytics_screen.dart';
import 'package:gym_app/pages/profile_page.dart';
import 'package:gym_app/pages/exercise_library_page.dart';
import 'package:gym_app/pages/reminders_page.dart';
import 'package:gym_app/screens/workout/plan_schedule_sheet.dart';

class MainWrapper extends StatefulWidget {
  const MainWrapper({super.key});

  @override
  State<MainWrapper> createState() => _MainWrapperState();
}

class _MainWrapperState extends State<MainWrapper> {
  int _currentIndex = 0;

  final WorkoutPlanRepository _planRepository = WorkoutPlanRepository();
  final PlanScheduleRepository _scheduleRepository = PlanScheduleRepository();

  Future<void> _openPlanPickerAndSchedule(BuildContext context) async {
    final plans = await _planRepository.loadPlans();
    if (!context.mounted) return;

    if (plans.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Create a routine first to schedule it.')),
      );
      return;
    }

    final WorkoutPlan? selected = await showModalBottomSheet<WorkoutPlan>(
      context: context,
      backgroundColor: Theme.of(context).cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 8),
              Container(
                height: 4,
                width: 44,
                decoration: BoxDecoration(
                  color: const Color(0xFF4F4F4F),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              const SizedBox(height: 12),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Schedule a routine',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: plans.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final plan = plans[index];
                    return ListTile(
                      title: Text(plan.name),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.of(context).pop(plan),
                    );
                  },
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );

    if (selected == null) return;

    final existing = await _scheduleRepository.getSchedule(selected.id);

    final initialRepeat = existing?.repeat ?? 'weekly';
    final initialDate =
        existing?.date == null ? null : DateTime.tryParse(existing!.date!);
    final initialWeekdays = existing?.weekdays.toSet() ?? <int>{1, 3, 5};
    final initialTime = TimeOfDay(
      hour: existing?.hour ?? 8,
      minute: existing?.minute ?? 0,
    );
    final initialSendReminder = existing?.sendReminder ?? true;
    final initialReminderMinutesBefore = existing?.reminderMinutesBefore ?? 0;

    if (!context.mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return PlanScheduleSheet(
          planName: selected.name,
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
              planId: selected.id,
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
              planName: selected.name,
            );
          },
          onRemove: existing == null
              ? null
              : () async {
                  await _scheduleRepository.deleteSchedule(selected.id);
                },
        );
      },
    );
  }

  String get _title {
    switch (_currentIndex) {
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

  List<Widget> _actions(BuildContext context) {
    final actions = <Widget>[];

    // Reminders bell on Home / Workout Hub / Activity
    if (_currentIndex == 0 || _currentIndex == 1 || _currentIndex == 2) {
      actions.add(
        IconButton(
          icon: const Icon(Icons.notifications_outlined),
          tooltip: 'Reminders',
          onPressed: () {
            Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const RemindersPage()),
            );
          },
        ),
      );
    }

    // Schedule access on Home
    if (_currentIndex == 0) {
      actions.add(
        IconButton(
          icon: const Icon(Icons.calendar_month_outlined),
          tooltip: 'Schedule',
          onPressed: () => _openPlanPickerAndSchedule(context),
        ),
      );
    }

    // Exercise library shortcut on Workout Hub
    if (_currentIndex == 1) {
      actions.add(
        IconButton(
          icon: const Icon(Icons.menu_book_outlined),
          tooltip: 'Exercise library',
          onPressed: () {
            Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const ExerciseLibraryPage()),
            );
          },
        ),
      );
    }

    return actions;
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      const HomeScreen(),
      const WorkoutHubScreen(),
      const AnalyticsScreen(),
      const ProfilePage(showScaffold: false),
    ];

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Text(
          _title,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        actions: _actions(context),
      ),
      body: IndexedStack(
        index: _currentIndex,
        children: pages,
      ),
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

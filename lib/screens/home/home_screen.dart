import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:gym_app/data/plan_schedule.dart';
import 'package:gym_app/data/plan_schedule_repository.dart';
import 'package:gym_app/data/workout_data.dart';
import 'package:gym_app/data/workout_plan.dart';
import 'package:gym_app/data/workout_plan_repository.dart';
import 'package:gym_app/pages/Workout_Page.dart';
import 'package:gym_app/screens/workout/plan_detail_screen.dart';
import 'package:gym_app/screens/workout/plan_schedule_sheet.dart';
import 'package:provider/provider.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final WorkoutPlanRepository _planRepository = WorkoutPlanRepository();
  final PlanScheduleRepository _scheduleRepository = PlanScheduleRepository();
  Future<List<WorkoutPlan>>? _plansFuture;
  Future<Map<String, PlanSchedule>>? _schedulesFuture;

  @override
  void initState() {
    super.initState();
    _plansFuture = _planRepository.loadPlans();
    _schedulesFuture = _scheduleRepository.getAllSchedulesByPlanId();
  }

  Future<void> _openScheduleSheetForPlan(WorkoutPlan plan) async {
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

    if (!mounted) return;
    setState(() {
      _plansFuture = _planRepository.loadPlans();
      _schedulesFuture = _scheduleRepository.getAllSchedulesByPlanId();
    });
  }

  void _startPlanFromHome(WorkoutPlan plan) {
    final workoutData = context.read<WorkoutData>();
    final workoutName = plan.name;

    if (!workoutData.getWorkoutList().any((w) => w.name == workoutName)) {
      workoutData.addWorkout(workoutName);
      for (final exName in plan.exerciseNames) {
        workoutData.addExercise(
          workoutName,
          exName,
          '',
          '',
          '',
        );
      }
    }

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => WorkoutPage(workoutName: workoutName),
      ),
    );
  }

  _UpcomingPlanOccurrence? _nextOccurrence({
    required List<WorkoutPlan> plans,
    required Map<String, PlanSchedule> schedules,
  }) {
    final now = DateTime.now();

    _UpcomingPlanOccurrence? best;
    for (final plan in plans) {
      final schedule = schedules[plan.id];
      if (schedule == null) continue;
      if (schedule.weekdays.isEmpty) continue;

      final next = _computeNextDateTime(schedule, now);
      if (next == null) continue;

      if (best == null || next.isBefore(best.dateTime)) {
        best = _UpcomingPlanOccurrence(plan: plan, schedule: schedule, dateTime: next);
      }
    }
    return best;
  }

  DateTime? _computeNextDateTime(PlanSchedule schedule, DateTime now) {
    final timeToday = DateTime(now.year, now.month, now.day, schedule.hour, schedule.minute);
    final sortedDays = [...schedule.weekdays]..sort();

    // Find the soonest occurrence from now (within next 7 days).
    DateTime? best;
    for (final weekday in sortedDays) {
      final deltaDays = (weekday - now.weekday) % 7;
      final candidateDate = now.add(Duration(days: deltaDays));
      final candidate = DateTime(
        candidateDate.year,
        candidateDate.month,
        candidateDate.day,
        schedule.hour,
        schedule.minute,
      );

      final effective = candidate.isBefore(now)
          ? candidate.add(const Duration(days: 7))
          : candidate;

      if (best == null || effective.isBefore(best)) {
        best = effective;
      }
    }

    // If it's scheduled for today but time already passed, best will be next week for today's weekday.
    // `timeToday` is unused but keeps intent clear.
    // ignore: unused_local_variable
    final _ = timeToday;

    return best;
  }

  String _formatWhen(DateTime dt) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final thatDay = DateTime(dt.year, dt.month, dt.day);
    final dayDiff = thatDay.difference(today).inDays;
    final time = TimeOfDay.fromDateTime(dt).format(context);

    if (dayDiff == 0) return 'Today • $time';
    if (dayDiff == 1) return 'Tomorrow • $time';
    return '${_weekdayLabel(dt.weekday)} • $time';
  }

  static String _weekdayLabel(int weekday) {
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

  String _greetingForNow() {
    final hour = DateTime.now().hour; // device local time
    if (hour >= 5 && hour < 12) return 'Good morning';
    if (hour >= 12 && hour < 18) return 'Good afternoon';
    return 'Good evening';
  }

  String _displayName() {
    final user = FirebaseAuth.instance.currentUser;
    final raw = user?.displayName?.trim();
    if (raw == null || raw.isEmpty) {
      return 'Athlete';
    }
    // Use first name if possible
    final parts = raw.split(' ');
    return parts.isNotEmpty ? parts.first : raw;
  }

  @override
  Widget build(BuildContext context) {
    final workoutData = context.watch<WorkoutData>();
    final heatMap = workoutData.getHeatMapData();

    return SafeArea(
      child: Padding
      (
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Greeting
            Text(
              '${_greetingForNow()},',
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 18,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              _displayName(),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 28,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 24),

            // Activity rings placeholder
            const _ActivityRingsPlaceholder(),

            const SizedBox(height: 24),

            // Up Next card (mocked using first WorkoutPlan if any)
            FutureBuilder<List<WorkoutPlan>>(
              future: _plansFuture,
              builder: (context, snapshot) {
                final loading = snapshot.connectionState == ConnectionState.waiting;
                final plans = snapshot.data ?? const <WorkoutPlan>[];

                final schedulesFuture = _schedulesFuture;

                Widget content;
                if (loading) {
                  content = const ListTile(
                    title: Text(
                      'Loading today\'s plan...',
                      style: TextStyle(color: Colors.white),
                    ),
                    subtitle: Text(
                      'Fetching your routines',
                      style: TextStyle(color: Color(0xFF9E9E9E)),
                    ),
                  );
                } else if (plans.isNotEmpty && schedulesFuture != null) {
                  content = FutureBuilder<Map<String, PlanSchedule>>(
                    future: schedulesFuture,
                    builder: (context, schedulesSnap) {
                      final schedules = schedulesSnap.data ?? const <String, PlanSchedule>{};
                      final upcoming = _nextOccurrence(plans: plans, schedules: schedules);

                      // If nothing is scheduled, fall back to the first plan (old behavior, but without fake time).
                      final plan = upcoming?.plan ?? plans.first;
                      final when = upcoming == null ? 'Not scheduled' : _formatWhen(upcoming.dateTime);

                      return InkWell(
                        onTap: () async {
                          await Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => PlanDetailScreen(plan: plan),
                            ),
                          );
                          if (!mounted) return;
                          setState(() {
                            _plansFuture = _planRepository.loadPlans();
                            _schedulesFuture =
                                _scheduleRepository.getAllSchedulesByPlanId();
                          });
                        },
                        borderRadius: BorderRadius.circular(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Up next',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              plan.name,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              when,
                              style: const TextStyle(
                                color: Color(0xFF9E9E9E),
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 12),
                            SizedBox(
                              width: double.infinity,
                              child: Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton(
                                      onPressed: () async {
                                        await _openScheduleSheetForPlan(plan);
                                      },
                                      child: const Text('Schedule'),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: ElevatedButton(
                                      onPressed: () {
                                        _startPlanFromHome(plan);
                                      },
                                      child: const Text('Start'),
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
                } else {
                  content = Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      Text(
                        'Rest day',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'No routine scheduled. Create a plan in Workout Hub to see it here.',
                        style: TextStyle(
                          color: Color(0xFF9E9E9E),
                          fontSize: 13,
                        ),
                      ),
                    ],
                  );
                }

                return Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1C1C1E),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: content,
                );
              },
            ),

            const SizedBox(height: 24),

            // Weekly strip
            FutureBuilder<List<WorkoutPlan>>(
              future: _plansFuture,
              builder: (context, plansSnap) {
                final plans = plansSnap.data ?? const <WorkoutPlan>[];
                return FutureBuilder<Map<String, PlanSchedule>>(
                  future: _schedulesFuture,
                  builder: (context, schedulesSnap) {
                    final schedules =
                        schedulesSnap.data ?? const <String, PlanSchedule>{};

                    final Map<int, List<_ScheduledPlanForWeekday>> byWeekday =
                        {};
                    for (final plan in plans) {
                      final schedule = schedules[plan.id];
                      if (schedule == null) continue;
                      for (final weekday in schedule.weekdays) {
                        (byWeekday[weekday] ??= []).add(
                          _ScheduledPlanForWeekday(
                            plan: plan,
                            schedule: schedule,
                          ),
                        );
                      }
                    }

                    return _WeeklyStrip(
                      heatMap: heatMap,
                      hasScheduleForWeekday: (weekday) =>
                          (byWeekday[weekday] ?? const []).isNotEmpty,
                      onDayTap: (date) {
                        final items = byWeekday[date.weekday] ?? const [];
                        _showWeekdayPlansSheet(
                          date: date,
                          items: items,
                        );
                      },
                    );
                  },
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showWeekdayPlansSheet({
    required DateTime date,
    required List<_ScheduledPlanForWeekday> items,
  }) async {
    if (!mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF1C1C1E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        final title = _weekdayLabel(date.weekday);

        if (items.isEmpty) {
          return Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'No routines scheduled for this day.',
                  style: TextStyle(color: Color(0xFF9E9E9E)),
                ),
                const SizedBox(height: 16),
              ],
            ),
          );
        }

        final sorted = [...items]
          ..sort((a, b) {
            if (a.schedule.hour != b.schedule.hour) {
              return a.schedule.hour.compareTo(b.schedule.hour);
            }
            return a.schedule.minute.compareTo(b.schedule.minute);
          });

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: Color(0xFF9E9E9E)),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ...sorted.map((it) {
                  final time = TimeOfDay(
                    hour: it.schedule.hour,
                    minute: it.schedule.minute,
                  ).format(context);

                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFF2C2C2E),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                it.plan.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                time,
                                style: const TextStyle(
                                  color: Color(0xFF9E9E9E),
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        TextButton(
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => PlanDetailScreen(plan: it.plan),
                              ),
                            );
                          },
                          child: const Text('View'),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ActivityRingsPlaceholder extends StatelessWidget {
  const _ActivityRingsPlaceholder();

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;

    return Center(
      child: SizedBox(
        height: 180,
        width: 180,
        child: Stack(
          alignment: Alignment.center,
          children: [
            SizedBox(
              height: 180,
              width: 180,
              child: CircularProgressIndicator(
                value: 0.7,
                strokeWidth: 12,
                color: accent,
                backgroundColor: const Color(0xFF2C2C2E),
              ),
            ),
            SizedBox(
              height: 140,
              width: 140,
              child: CircularProgressIndicator(
                value: 0.5,
                strokeWidth: 12,
                color: Colors.blueAccent,
                backgroundColor: Colors.transparent,
              ),
            ),
            SizedBox(
              height: 100,
              width: 100,
              child: CircularProgressIndicator(
                value: 0.3,
                strokeWidth: 12,
                color: Colors.pinkAccent,
                backgroundColor: Colors.transparent,
              ),
            ),
            const Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Activity',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Rings are mock data',
                  style: TextStyle(
                    color: Color(0xFF9E9E9E),
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _WeeklyStrip extends StatelessWidget {
  final Map<DateTime, int> heatMap;
  final bool Function(int weekday) hasScheduleForWeekday;
  final void Function(DateTime date) onDayTap;

  const _WeeklyStrip({
    required this.heatMap,
    required this.hasScheduleForWeekday,
    required this.onDayTap,
  });

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final accent = Theme.of(context).colorScheme.primary;
    // Start week on Monday
    final int weekday = now.weekday; // 1=Mon..7=Sun
    final startOfWeek = now.subtract(Duration(days: weekday - 1));

    final days = List.generate(7, (index) {
      final date = DateTime(
        startOfWeek.year,
        startOfWeek.month,
        startOfWeek.day + index,
      );
      return date;
    });

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'This week',
          style: TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: days.map((date) {
            final isToday = _isSameDay(date, now);
            final hasWorkout = heatMap.entries.any((e) => _isSameDay(e.key, date) && e.value > 0);
            final isScheduled = hasScheduleForWeekday(date.weekday);
            final label = _weekdayLabel(date.weekday);

            return InkWell(
              onTap: () => onDayTap(date),
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 10),
                      decoration: BoxDecoration(
                        color: isToday ? accent : Colors.transparent,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        label,
                        style: TextStyle(
                          color: isToday ? Colors.white : Colors.white,
                          fontSize: 12,
                          fontWeight: isToday ? FontWeight.w600 : FontWeight.w400,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    if (hasWorkout)
                      Container(
                        height: 6,
                        width: 6,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: accent,
                        ),
                      )
                    else if (isScheduled)
                      Container(
                        height: 6,
                        width: 6,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: Color(0xFF4F4F4F),
                        ),
                      )
                    else
                      const SizedBox(height: 6, width: 6),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  static bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  static String _weekdayLabel(int weekday) {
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
}

class _ScheduledPlanForWeekday {
  final WorkoutPlan plan;
  final PlanSchedule schedule;

  const _ScheduledPlanForWeekday({
    required this.plan,
    required this.schedule,
  });
}

class _UpcomingPlanOccurrence {
  final WorkoutPlan plan;
  final PlanSchedule schedule;
  final DateTime dateTime;

  const _UpcomingPlanOccurrence({
    required this.plan,
    required this.schedule,
    required this.dateTime,
  });
}

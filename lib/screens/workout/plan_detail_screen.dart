import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:gym_app/data/exercise_model.dart';
import 'package:gym_app/data/exercise_repository.dart';
import 'package:gym_app/data/plan_schedule.dart';
import 'package:gym_app/data/plan_schedule_repository.dart';
import 'package:gym_app/data/workout_data.dart';
import 'package:gym_app/data/workout_plan.dart';
import 'package:gym_app/models/exercise.dart' as workout_models;
import 'package:gym_app/pages/workout_page.dart';
import 'package:gym_app/screens/workout/plan_schedule_sheet.dart';
import 'package:provider/provider.dart';

class PlanDetailScreen extends StatefulWidget {
  final WorkoutPlan plan;

  const PlanDetailScreen({super.key, required this.plan});

  @override
  State<PlanDetailScreen> createState() => _PlanDetailScreenState();
}

class _PlanDetailScreenState extends State<PlanDetailScreen> {
  final PlanScheduleRepository _scheduleRepository = PlanScheduleRepository();
  final ExerciseRepository _exerciseRepository = ExerciseRepository();
  Future<PlanSchedule?>? _scheduleFuture;
  Future<List<Exercise>>? _exercisesFuture;

  @override
  void initState() {
    super.initState();
    _scheduleFuture = _scheduleRepository.getSchedule(widget.plan.id);
    _exercisesFuture = _exerciseRepository.loadExercises();
  }

  Future<void> _openScheduleSheet() async {
    final existing = await _scheduleRepository.getSchedule(widget.plan.id);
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
      backgroundColor: const Color(0xFF1C1C1E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return PlanScheduleSheet(
          planName: widget.plan.name,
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
              planId: widget.plan.id,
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
              planName: widget.plan.name,
              hasExercises: widget.plan.exercises.isNotEmpty,
            );
          },
          onRemove: existing == null
              ? null
              : () async {
                  await _scheduleRepository.deleteSchedule(widget.plan.id);
                },
        );
      },
    );

    if (!mounted) return;
    setState(() {
      _scheduleFuture = _scheduleRepository.getSchedule(widget.plan.id);
    });
  }

  void _startPlan() {
    final workoutData = context.read<WorkoutData>();
    final workoutName = widget.plan.name;

    final exercises = <workout_models.Exercise>[];
    for (final ex in widget.plan.exercises) {
      exercises.add(
        workout_models.Exercise(
          id: ex.exerciseId.trim().isNotEmpty
              ? ex.exerciseId.trim()
              : '${workoutName}_${ex.exerciseName}',
          name: ex.exerciseName,
          weight: ex.weight?.toString() ?? '',
          reps: ex.reps?.toString() ?? '',
          sets: ex.sets?.toString() ?? '',
          distanceKm: ex.distanceKm?.toString() ?? '',
          durationMinutes: ex.durationMinutes?.toString() ?? '',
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
          child: WorkoutPage(workoutName: workoutName),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    final int estimatedMinutes = widget.plan.exerciseCount * 5;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.plan.name,
                style: const TextStyle(
                  color: Color(0xFFF5F5F5),
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '$estimatedMinutes mins • Intermediate',
                style: const TextStyle(
                  color: Color(0xFF9E9E9E),
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: ElevatedButton(
                        onPressed: _startPlan,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: accent,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: const Text(
                          'Start Workout',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  SizedBox(
                    height: 48,
                    width: 48,
                    child: OutlinedButton(
                      onPressed: _openScheduleSheet,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: BorderSide(
                          color: Theme.of(context)
                              .colorScheme
                              .primary
                              .withValues(alpha: 0.6),
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Icon(Icons.calendar_month_outlined, size: 20),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              FutureBuilder<PlanSchedule?>(
                future: _scheduleFuture,
                builder: (context, snapshot) {
                  final schedule = snapshot.data;
                  final subtitle = schedule == null
                      ? 'Not scheduled'
                      : _formatScheduleSummary(schedule);

                  return InkWell(
                    onTap: _openScheduleSheet,
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1E1E1E),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Schedule',
                                  style: TextStyle(
                                    color: Color(0xFFF5F5F5),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  subtitle,
                                  style: const TextStyle(
                                    color: Color(0xFF9E9E9E),
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(
                            Icons.chevron_right,
                            color: Color(0xFF9E9E9E),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 18),
              const Text(
                'Exercises',
                style: TextStyle(
                  color: Color(0xFFF5F5F5),
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: FutureBuilder<List<Exercise>>(
                  future: _exercisesFuture,
                  builder: (context, snapshot) {
                    final all = snapshot.data ?? const <Exercise>[];

                    return ListView.separated(
                      padding: const EdgeInsets.only(bottom: 16),
                      itemCount: widget.plan.exercises.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final planEx = widget.plan.exercises[index];
                        final ex = all.cast<Exercise?>().firstWhere(
                              (e) => e?.id == planEx.exerciseId,
                              orElse: () => null,
                            );
                        final rawGifUrl = ex?.gifUrl.trim() ?? '';
                        final uri = Uri.tryParse(rawGifUrl);
                        final gifUrl = rawGifUrl.isEmpty
                            ? ''
                            : ((uri != null && uri.hasScheme)
                                ? rawGifUrl
                                : 'https://${rawGifUrl.replaceFirst(RegExp(r'^/+'), '')}');
                        final bool showGif = gifUrl.isNotEmpty;

                        return Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: const Color(0xFF2C2C2E),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Row(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: SizedBox(
                                  width: 56,
                                  height: 56,
                                  child: showGif
                                      ? CachedNetworkImage(
                                          imageUrl: gifUrl,
                                          httpHeaders: const {
                                            'Accept': 'image/*',
                                            'User-Agent': 'Mozilla/5.0',
                                          },
                                          fit: BoxFit.cover,
                                          placeholder: (context, url) => Container(
                                            color: Colors.grey[900],
                                            child: const Center(
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                                color: Color(0xFF2979FF),
                                              ),
                                            ),
                                          ),
                                          errorWidget: (context, url, error) {
                                            debugPrint('Plan GIF failed to load: $url');
                                            debugPrint('Plan GIF error: $error');
                                            return Container(
                                            color: Colors.grey[900],
                                            child: const Column(
                                              mainAxisAlignment: MainAxisAlignment.center,
                                              children: [
                                                Icon(Icons.broken_image, color: Colors.grey),
                                                Text(
                                                  'No Preview',
                                                  style: TextStyle(
                                                    fontSize: 10,
                                                    color: Colors.grey,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          );
                                          },
                                        )
                                      : Container(
                                          color: Colors.grey[900],
                                          child: const Column(
                                            mainAxisAlignment: MainAxisAlignment.center,
                                            children: [
                                              Icon(Icons.broken_image, color: Colors.grey),
                                              Text(
                                                'No Preview',
                                                style: TextStyle(
                                                  fontSize: 10,
                                                  color: Colors.grey,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  planEx.exerciseName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Color(0xFFF5F5F5),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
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

  String _formatScheduleSummary(PlanSchedule schedule) {
    final days = schedule.weekdays.map(_shortWeekday).where((e) => e.isNotEmpty);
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
}

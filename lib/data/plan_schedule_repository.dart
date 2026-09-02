import 'package:flutter/material.dart';
import 'package:gym_app/data/plan_schedule.dart';
import 'package:gym_app/services/notification_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:gym_app/services/sync_service.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:timezone/timezone.dart' as tz;

class PlanScheduleRepository {
  static const String _boxName = 'plan_schedules_box';

  final SyncService _syncService = SyncService();

  String _scopedBoxName() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    return uid == null ? _boxName : '${_boxName}_$uid';
  }

  Future<Box> _openBox() => Hive.openBox(_scopedBoxName());

  Future<PlanSchedule?> getSchedule(String planId) async {
    final box = await _openBox();
    final raw = box.get(planId);
    if (raw is Map) {
      try {
        return PlanSchedule.fromJson(Map<String, dynamic>.from(raw));
      } catch (_) {
        return null;
      }
    }
    return null;
  }

  Future<Map<String, PlanSchedule>> getAllSchedulesByPlanId() async {
    final box = await _openBox();
    final Map<String, PlanSchedule> out = {};
    for (final key in box.keys) {
      final planId = key?.toString();
      if (planId == null || planId.isEmpty) continue;
      final raw = box.get(planId);
      if (raw is! Map) continue;
      try {
        out[planId] = PlanSchedule.fromJson(Map<String, dynamic>.from(raw));
      } catch (_) {
        // ignore malformed entries
      }
    }
    return out;
  }

  Future<void> saveSchedule(PlanSchedule schedule, {required String planName}) async {
    final box = await _openBox();
    await box.put(schedule.planId, schedule.toJson());

    try {
      await _syncService.upsertPlanSchedule(schedule);
    } catch (_) {
      // ignore
    }

    await NotificationService().init();
    await _cancelNotificationsForPlan(schedule.planId);

    if (!schedule.sendReminder) {
      return;
    }

    final offset = Duration(minutes: schedule.reminderMinutesBefore);

    if (schedule.repeat == 'none') {
      final dateStr = schedule.date;
      if (dateStr == null || dateStr.isEmpty) return;
      final dt = DateTime.tryParse(dateStr);
      if (dt == null) return;

      final local = tz.TZDateTime(
        tz.local,
        dt.year,
        dt.month,
        dt.day,
        schedule.hour,
        schedule.minute,
      ).subtract(offset);

      if (local.isBefore(tz.TZDateTime.now(tz.local))) return;

      await NotificationService().scheduleOneTimeNotification(
        id: _oneTimeNotificationId(schedule.planId, dateStr),
        dateTime: local,
        title: 'Workout scheduled',
        body: planName,
      );
      return;
    }

    // Option A: daily is represented as all weekdays [1..7]
    final weekdays = schedule.repeat == 'daily'
        ? List<int>.generate(7, (i) => i + 1)
        : schedule.weekdays;

    for (final weekday in weekdays) {
      final adjusted = _applyOffsetToWeekdayTime(
        weekday: weekday,
        time: TimeOfDay(hour: schedule.hour, minute: schedule.minute),
        offset: offset,
      );

      await NotificationService().scheduleWeeklyNotification(
        id: _notificationId(schedule.planId, adjusted.weekday),
        weekday: adjusted.weekday,
        time: adjusted.time,
        title: 'Workout scheduled',
        body: planName,
      );
    }
  }

  Future<void> deleteSchedule(String planId) async {
    final box = await _openBox();
    await box.delete(planId);

    try {
      await _syncService.deletePlanSchedule(planId);
    } catch (_) {
      // ignore
    }

    await NotificationService().init();
    await _cancelNotificationsForPlan(planId);
  }

  Future<void> _cancelNotificationsForPlan(String planId) async {
    for (int weekday = 1; weekday <= 7; weekday++) {
      await NotificationService().cancel(_notificationId(planId, weekday));
    }
    // Also cancel any one-time notification for this plan if it exists.
    // We cannot enumerate all dates, but we can cancel a small moving window
    // deterministically by using stable IDs based on date strings.
    final now = DateTime.now();
    for (int i = -7; i <= 60; i++) {
      final d = DateTime(now.year, now.month, now.day).add(Duration(days: i));
      final dateStr =
          '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
      await NotificationService().cancel(_oneTimeNotificationId(planId, dateStr));
    }
  }

  _AdjustedWeekdayTime _applyOffsetToWeekdayTime({
    required int weekday,
    required TimeOfDay time,
    required Duration offset,
  }) {
    if (offset == Duration.zero) {
      return _AdjustedWeekdayTime(weekday: weekday, time: time);
    }

    // Use a stable reference week (2020-01-06 is a Monday) to compute shift.
    final baseMonday = DateTime(2020, 1, 6, time.hour, time.minute);
    final base = baseMonday.add(Duration(days: weekday - DateTime.monday));
    final adjusted = base.subtract(offset);

    final adjustedWeekday = adjusted.weekday;
    final adjustedTime = TimeOfDay(hour: adjusted.hour, minute: adjusted.minute);
    return _AdjustedWeekdayTime(weekday: adjustedWeekday, time: adjustedTime);
  }

  int _notificationId(String planId, int weekday) {
    final base = _stableHash32(planId) % 100000;
    return base * 10 + weekday;
  }

  int _oneTimeNotificationId(String planId, String dateStr) {
    // Use a separate range from weekday ids to avoid collisions.
    final base = _stableHash32('$planId|$dateStr') % 900000;
    return 900000 + base;
  }

  int _stableHash32(String input) {
    // FNV-1a 32-bit hash for stable, deterministic ids (independent of Dart's hashCode).
    const int fnvOffset = 0x811c9dc5;
    const int fnvPrime = 0x01000193;
    int hash = fnvOffset;
    for (final unit in input.codeUnits) {
      hash ^= unit;
      hash = (hash * fnvPrime) & 0xffffffff;
    }
    return hash & 0x7fffffff;
  }
}

class _AdjustedWeekdayTime {
  final int weekday;
  final TimeOfDay time;

  const _AdjustedWeekdayTime({required this.weekday, required this.time});
}

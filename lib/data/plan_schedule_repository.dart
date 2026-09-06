import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:gym_app/data/plan_schedule.dart';
import 'package:gym_app/services/notification_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:gym_app/services/sync_service.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:timezone/timezone.dart' as tz;

class PlanScheduleRepository {
  static const String _boxName = 'plan_schedules_box';
  static const int _maxDaysToSchedule = 60;

  final SyncService _syncService = SyncService();

  String _scopedBoxName() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    return uid == null ? _boxName : '${_boxName}_$uid';
  }

  Future<Box> _openBox() => Hive.openBox(_scopedBoxName());

  Future<ValueListenable<Box>> schedulesListenable() async {
    final box = await _openBox();
    return box.listenable();
  }

  Map<String, PlanSchedule> decodeSchedulesFromBox(Box box) {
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

  Future<void> saveSchedule(
    PlanSchedule schedule, {
    required String planName,
    required bool hasExercises,
  }) async {
    final box = await _openBox();
    await box.put(schedule.planId, schedule.toJson());

    try {
      await _syncService.upsertPlanSchedule(schedule);
    } catch (_) {
      // ignore
    }

    // Notifications are best-effort. We already saved to Hive above, so a
    // notification failure should not prevent schedules from being persisted.
    try {
      await NotificationService().init();
      await _cancelNotificationsForPlan(schedule.planId);

      if (!schedule.sendReminder || !hasExercises) {
        return;
      }

      final offset = Duration(minutes: schedule.reminderMinutesBefore);

      tz.TZDateTime exactDateTime(DateTime d) {
        return tz.TZDateTime(
          tz.local,
          d.year,
          d.month,
          d.day,
          schedule.hour,
          schedule.minute,
        );
      }

      Future<void> scheduleForDate(DateTime d) async {
        final exact = exactDateTime(d);
        final pre = exact.subtract(offset);
        final now = tz.TZDateTime.now(tz.local);

        final dateStr =
            '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

        if (pre.isAfter(now)) {
          await NotificationService().scheduleOneTimeNotification(
            id: _preNotificationId(schedule.planId, dateStr),
            dateTime: pre,
            title: 'Workout reminder',
            body: offset.inMinutes <= 0
                ? planName
                : 'In ${offset.inMinutes} min • $planName',
            payload: '/notifications',
          );
        }

        // Only schedule an exact-time follow-up if the pre-reminder is meaningfully before.
        // This notification will be canceled when the user opens the app after the pre-time.
        if (offset.inMinutes > 0 && exact.isAfter(now)) {
          await NotificationService().scheduleOneTimeNotification(
            id: _exactNotificationId(schedule.planId, dateStr),
            dateTime: exact,
            title: 'Workout time',
            body: planName,
            payload: '/notifications',
          );
        }
      }

      if (schedule.repeat == 'none') {
        final dateStr = schedule.date;
        if (dateStr == null || dateStr.isEmpty) return;
        final dt = DateTime.tryParse(dateStr);
        if (dt == null) return;

        final day = DateTime(dt.year, dt.month, dt.day);
        await scheduleForDate(day);
        return;
      }

      // For repeating reminders we schedule one-time notifications for the upcoming window.
      // This enables the "exact-time follow-up" to be canceled per occurrence.
      final weekdays = schedule.repeat == 'daily'
          ? List<int>.generate(7, (i) => i + 1)
          : schedule.weekdays;

      final today = DateTime.now();
      for (int i = 0; i <= _maxDaysToSchedule; i++) {
        final d = DateTime(today.year, today.month, today.day).add(
          Duration(days: i),
        );
        if (!weekdays.contains(d.weekday)) continue;
        await scheduleForDate(d);
      }
    } catch (_) {
      // ignore notification errors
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
      await NotificationService().cancel(_preNotificationId(planId, dateStr));
      await NotificationService().cancel(_exactNotificationId(planId, dateStr));
    }
  }

  Future<void> cancelExactFollowUpsOnAppOpen() async {
    final box = await _openBox();
    final schedules = decodeSchedulesFromBox(box);
    final now = tz.TZDateTime.now(tz.local);

    for (final schedule in schedules.values) {
      if (!schedule.sendReminder) continue;
      if (schedule.reminderMinutesBefore <= 0) continue;

      final offset = Duration(minutes: schedule.reminderMinutesBefore);
      final weekdays = schedule.repeat == 'daily'
          ? List<int>.generate(7, (i) => i + 1)
          : schedule.weekdays;

      final today = DateTime(now.year, now.month, now.day);
      for (int i = 0; i <= 2; i++) {
        final d = today.add(Duration(days: i));

        if (schedule.repeat == 'none') {
          final dateStr = schedule.date;
          if (dateStr == null || dateStr.isEmpty) break;
          final dt = DateTime.tryParse(dateStr);
          if (dt == null) break;
          final target = DateTime(dt.year, dt.month, dt.day);
          if (target != d) continue;
        } else {
          if (!weekdays.contains(d.weekday)) continue;
        }

        final exact = tz.TZDateTime(
          tz.local,
          d.year,
          d.month,
          d.day,
          schedule.hour,
          schedule.minute,
        );
        final pre = exact.subtract(offset);

        if (now.isAfter(pre) && now.isBefore(exact)) {
          final dateStr =
              '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
          await NotificationService().cancel(
            _exactNotificationId(schedule.planId, dateStr),
          );
        }
      }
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

  int _preNotificationId(String planId, String dateStr) {
    final base = _stableHash32('$planId|$dateStr|pre') % 900000;
    return 300000 + base;
  }

  int _exactNotificationId(String planId, String dateStr) {
    final base = _stableHash32('$planId|$dateStr|exact') % 900000;
    return 600000 + base;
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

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

      String motivationalLine(String name) {
        final lower = name.toLowerCase();
        if (lower.contains('leg')) return 'Strong legs, strong life.';
        if (lower.contains('chest')) return 'Own the press. Control the tempo.';
        if (lower.contains('back')) return 'Pull with purpose. Squeeze the reps.';
        if (lower.contains('shoulder')) return 'Stand tall. Smooth reps, full range.';
        if (lower.contains('arm') || lower.contains('bicep') || lower.contains('tricep')) {
          return 'Chase the pump—clean reps beat heavy ego.';
        }
        if (lower.contains('core') || lower.contains('abs')) {
          return 'Brace, breathe, repeat.';
        }
        if (lower.contains('cardio') || lower.contains('run') || lower.contains('hiit')) {
          return 'Start easy, finish strong.';
        }
        return 'Consistency beats motivation.';
      }

      String reminderTitle() {
        final mins = offset.inMinutes;
        return mins <= 0
            ? 'Workout time • $planName'
            : 'Workout in $mins min • $planName';
      }

      String reminderBody() {
        final mins = offset.inMinutes;
        final lead = mins <= 0
            ? 'Open PulseFit and start now.'
            : 'Get ready—your session starts soon.';
        return '${motivationalLine(planName)}\n$lead';
      }

      String formatTime12h({required int hour, required int minute}) {
        final h = hour % 12 == 0 ? 12 : hour % 12;
        final ampm = hour >= 12 ? 'PM' : 'AM';
        final mm = minute.toString().padLeft(2, '0');
        return '$h:$mm $ampm';
      }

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

        final startTimeLabel = formatTime12h(
          hour: schedule.hour,
          minute: schedule.minute,
        );

        final dateStr =
            '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

        if (pre.isAfter(now)) {
          await NotificationService().scheduleOneTimeNotification(
            id: _preNotificationId(schedule.planId, dateStr),
            dateTime: pre,
            title: reminderTitle(),
            body: '${reminderBody()}\nStarts at $startTimeLabel',
            payload: '/notifications',
          );
        }

        // Only schedule an exact-time follow-up if the pre-reminder is meaningfully before.
        // This notification will be canceled when the user opens the app after the pre-time.
        if (offset.inMinutes > 0 && exact.isAfter(now)) {
          await NotificationService().scheduleOneTimeNotification(
            id: _exactNotificationId(schedule.planId, dateStr),
            dateTime: exact,
            title: 'Workout time • $planName',
            body: 'Starts now • $startTimeLabel',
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

      if (schedule.repeat == 'daily') {
        await NotificationService().scheduleDailyNotification(
          id: _dailyNotificationId(schedule.planId),
          time: TimeOfDay(hour: schedule.hour, minute: schedule.minute),
          title: reminderTitle(),
          body: reminderBody(),
          payload: '/notifications',
        );

        await NotificationService().showInstantNotification(
          id: _saveConfirmId(schedule.planId),
          title: 'Reminder saved',
          body: 'Daily • $planName',
          payload: '/notifications',
          type: 'system',
        );
        return;
      }

      // Repeating plans should use recurring weekly alarms for each selected day.
      // This matches routine expectations and avoids scheduling dozens of one-time entries.
      final weekdays = schedule.weekdays;

      if (weekdays.isEmpty) return;

      for (final weekday in weekdays) {
        final adjusted = _applyOffsetToWeekdayTime(
          weekday: weekday,
          time: TimeOfDay(hour: schedule.hour, minute: schedule.minute),
          offset: offset,
        );
        await NotificationService().scheduleWeeklyNotification(
          id: _notificationId(schedule.planId, weekday),
          weekday: adjusted.weekday,
          time: adjusted.time,
          title: reminderTitle(),
          body: reminderBody(),
          payload: '/notifications',
        );
      }

      await NotificationService().showInstantNotification(
        id: _saveConfirmId(schedule.planId),
        title: 'Reminder saved',
        body: schedule.weekdays.isEmpty
            ? planName
            : 'Weekly • $planName',
        payload: '/notifications',
        type: 'system',
      );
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
    await NotificationService().cancel(_dailyNotificationId(planId));
    await NotificationService().cancel(_saveConfirmId(planId));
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
    // Disabled intentionally.
    //
    // This previous behavior canceled exact follow-up reminders whenever the app
    // was opened between pre-reminder time and exact session time. For short
    // lead-time schedules (e.g. now + 2 min with a 15-min offset), that removed
    // the only pending notification and users received nothing.
    //
    // Keeping exact follow-ups is safer than over-canceling.
    return;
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

  int _dailyNotificationId(String planId) {
    // Separate range from weekday ids.
    final base = _stableHash32('$planId|daily') % 800000;
    return 100000 + base;
  }

  int _saveConfirmId(String planId) {
    final base = _stableHash32('$planId|saved') % 800000;
    return 200000 + base;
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

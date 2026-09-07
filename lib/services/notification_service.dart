import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:gym_app/data/app_settings_repository.dart';
import 'package:gym_app/data/in_app_notifications_repository.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;

  NotificationService._internal();

  final FlutterLocalNotificationsPlugin _flutterLocalNotificationsPlugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  bool _canScheduleExactAlarms = true;

  void Function(String? payload)? _onNotificationTap;

  final AppSettingsRepository _settingsRepository = AppSettingsRepository();
  final InAppNotificationsRepository _inAppNotificationsRepository =
      InAppNotificationsRepository();

  AndroidFlutterLocalNotificationsPlugin? get _androidPlugin =>
      _flutterLocalNotificationsPlugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();

  AndroidScheduleMode get _preferredAndroidScheduleMode =>
      _canScheduleExactAlarms
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle;

  Future<void> _logToInbox({
    required int notificationId,
    required String title,
    required String body,
    required String type,
    DateTime? scheduledFor,
  }) async {
    try {
      await _inAppNotificationsRepository.add(
        notificationId: notificationId,
        title: title,
        body: body,
        type: type,
        scheduledFor: scheduledFor,
      );
    } catch (e) {
      debugPrint('NotificationService: Failed to log to inbox: $e');
    }
  }

  Future<bool> popupsEnabled() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return true;
    return _settingsRepository.getPopupNotificationsEnabled();
  }

  Future<void> init({void Function(String? payload)? onNotificationTap}) async {
    if (onNotificationTap != null) {
      _onNotificationTap = onNotificationTap;
    }
    if (_initialized) return;

    debugPrint('NotificationService: Initializing...');
    const androidSettings =
        AndroidInitializationSettings('@drawable/ic_stat_notification');
    const settings = InitializationSettings(android: androidSettings);
    await _flutterLocalNotificationsPlugin.initialize(
      settings,
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        _onNotificationTap?.call(response.payload);
      },
    );

    // Ensure Android notification channels exist (some OEMs behave better with explicit creation).
    try {
      await _androidPlugin?.createNotificationChannel(
        const AndroidNotificationChannel(
          'one_time_channel_v2',
          'One-time reminders',
          description: 'One-time workout reminders',
          importance: Importance.max,
        ),
      );
      await _androidPlugin?.createNotificationChannel(
        const AndroidNotificationChannel(
          'daily_channel_v2',
          'Daily reminders',
          description: 'Daily workout and hydration reminders',
          importance: Importance.max,
        ),
      );
      await _androidPlugin?.createNotificationChannel(
        const AndroidNotificationChannel(
          'weekly_channel_v2',
          'Weekly reminders',
          description: 'Weekly workout reminders on selected days',
          importance: Importance.max,
        ),
      );
    } catch (e) {
      debugPrint('NotificationService: Failed to create channels: $e');
    }

    // Request Android 13+ permission
    try {
      final granted = await _androidPlugin?.requestNotificationsPermission();
      debugPrint('NotificationService: Android permission granted=$granted');
    } catch (_) {
      debugPrint('NotificationService: Failed to request Android permission');
    }

    // Request/check Android 12+ exact alarm capability
    try {
      final canExact = await _androidPlugin?.canScheduleExactNotifications();
      if (canExact == false) {
        final requested = await _androidPlugin?.requestExactAlarmsPermission();
        debugPrint(
          'NotificationService: Requested exact alarms permission result=$requested',
        );
      }
      _canScheduleExactAlarms =
          await _androidPlugin?.canScheduleExactNotifications() ?? true;
      debugPrint(
        'NotificationService: canScheduleExactNotifications=$_canScheduleExactAlarms',
      );
    } catch (e) {
      _canScheduleExactAlarms = true;
      debugPrint(
        'NotificationService: Failed to verify exact alarm capability: $e',
      );
    }

    // iOS permission
    try {
      final ios = _flutterLocalNotificationsPlugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();
      await ios?.requestPermissions(alert: true, badge: true, sound: true);
    } catch (_) {
      // ignore
    }

    tz.initializeTimeZones();
    try {
      final tzInfo = await FlutterTimezone.getLocalTimezone();
      debugPrint('NotificationService: Local timezone=${tzInfo.identifier}');
      tz.setLocalLocation(tz.getLocation(tzInfo.identifier));
    } catch (e) {
      debugPrint('NotificationService: Failed to set local timezone: $e');
      try {
        tz.setLocalLocation(tz.getLocation('Etc/UTC'));
      } catch (_) {
        // ignore
      }
    }
    _initialized = true;
    debugPrint('NotificationService: Initialization complete');
  }

  Future<bool?> requestPopupPermission() async {
    try {
      await init();
    } catch (_) {
      // ignore
    }

    bool? androidGranted;
    try {
      androidGranted = await _androidPlugin?.requestNotificationsPermission();
    } catch (_) {
      // ignore
    }

    bool? iosGranted;
    try {
      final ios = _flutterLocalNotificationsPlugin
          .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin>();
      iosGranted =
          await ios?.requestPermissions(alert: true, badge: true, sound: true);
    } catch (_) {
      // ignore
    }

    return androidGranted ?? iosGranted;
  }

  Future<void> showInstantNotification({
    required int id,
    required String title,
    required String body,
    String? payload,
    String type = 'system',
  }) async {
    if (!await popupsEnabled()) {
      debugPrint(
        'NotificationService: popups disabled; skipping showInstantNotification id=$id title=$title',
      );
      return;
    }

    final androidDetails = AndroidNotificationDetails(
      'one_time_channel_v2',
      'One-time reminders',
      channelDescription: 'One-time workout reminders',
      icon: '@drawable/ic_stat_notification',
      importance: Importance.max,
      priority: Priority.high,
      playSound: true,
      enableVibration: true,
    );
    final details = NotificationDetails(android: androidDetails);

    try {
      await _flutterLocalNotificationsPlugin.show(
        id,
        title,
        body,
        details,
        payload: payload,
      );
    } catch (e) {
      debugPrint('NotificationService: showInstantNotification failed: $e');
    }

    await _logToInbox(
      notificationId: id,
      title: title,
      body: body,
      type: type,
    );
  }

  Future<void> scheduleOneTimeNotification({
    required int id,
    required tz.TZDateTime dateTime,
    required String title,
    required String body,
    String? payload,
  }) async {
    if (!await popupsEnabled()) {
      debugPrint('NotificationService: popups disabled; skipping scheduleOneTimeNotification id=$id title=$title');
      return;
    }
    debugPrint('NotificationService: Scheduling one-time id=$id at=$dateTime title=$title');
    final androidDetails = AndroidNotificationDetails(
      'one_time_channel_v2',
      'One-time reminders',
      channelDescription: 'One-time workout reminders',
      icon: '@drawable/ic_stat_notification',
      importance: Importance.max,
      priority: Priority.high,
      playSound: true,
      enableVibration: true,
    );

    final details = NotificationDetails(android: androidDetails);

    try {
      await _flutterLocalNotificationsPlugin.zonedSchedule(
        id,
        title,
        body,
        dateTime,
        details,
        payload: payload,
        androidScheduleMode: _preferredAndroidScheduleMode,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
      );
    } catch (e) {
      debugPrint(
        'NotificationService: Exact schedule failed for id=$id, retrying inexact. error=$e',
      );
      await _flutterLocalNotificationsPlugin.zonedSchedule(
        id,
        title,
        body,
        dateTime,
        details,
        payload: payload,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
      );
    }
    await _logToInbox(
      notificationId: id,
      title: title,
      body: body,
      type: 'one_time',
      scheduledFor: dateTime.toLocal(),
    );
    debugPrint('NotificationService: Scheduled one-time id=$id');
  }

  Future<void> scheduleDailyNotification({
    required int id,
    required TimeOfDay time,
    required String title,
    required String body,
    String? payload,
  }) async {
    if (!await popupsEnabled()) return;
    final androidDetails = AndroidNotificationDetails(
      'daily_channel_v2',
      'Daily reminders',
      channelDescription: 'Daily workout and hydration reminders',
      icon: '@drawable/ic_stat_notification',
      importance: Importance.max,
      priority: Priority.high,
      playSound: true,
      enableVibration: true,
    );

    final details = NotificationDetails(android: androidDetails);

    final now = tz.TZDateTime.now(tz.local);
    var scheduled = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      time.hour,
      time.minute,
    );

    if (scheduled.isBefore(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }

    try {
      await _flutterLocalNotificationsPlugin.zonedSchedule(
        id,
        title,
        body,
        scheduled,
        details,
        payload: payload,
        androidScheduleMode: _preferredAndroidScheduleMode,
        matchDateTimeComponents: DateTimeComponents.time,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
      );
    } catch (e) {
      debugPrint(
        'NotificationService: Daily exact schedule failed for id=$id, retrying inexact. error=$e',
      );
      await _flutterLocalNotificationsPlugin.zonedSchedule(
        id,
        title,
        body,
        scheduled,
        details,
        payload: payload,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
      );
    }

    await _logToInbox(
      notificationId: id,
      title: title,
      body: body,
      type: 'daily',
      scheduledFor: scheduled.toLocal(),
    );
  }

  Future<void> scheduleWeeklyNotification({
    required int id,
    required int weekday,
    required TimeOfDay time,
    required String title,
    required String body,
    String? payload,
  }) async {
    if (!await popupsEnabled()) return;
    final androidDetails = AndroidNotificationDetails(
      'weekly_channel_v2',
      'Weekly reminders',
      channelDescription: 'Weekly workout reminders on selected days',
      icon: '@drawable/ic_stat_notification',
      importance: Importance.max,
      priority: Priority.high,
      playSound: true,
      enableVibration: true,
    );

    final details = NotificationDetails(android: androidDetails);

    final now = tz.TZDateTime.now(tz.local);

    var scheduled = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      time.hour,
      time.minute,
    );

    while (scheduled.weekday != weekday) {
      scheduled = scheduled.add(const Duration(days: 1));
    }

    if (scheduled.isBefore(now)) {
      scheduled = scheduled.add(const Duration(days: 7));
    }

    try {
      await _flutterLocalNotificationsPlugin.zonedSchedule(
        id,
        title,
        body,
        scheduled,
        details,
        payload: payload,
        androidScheduleMode: _preferredAndroidScheduleMode,
        matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
      );
    } catch (e) {
      debugPrint(
        'NotificationService: Weekly exact schedule failed for id=$id, retrying inexact. error=$e',
      );
      await _flutterLocalNotificationsPlugin.zonedSchedule(
        id,
        title,
        body,
        scheduled,
        details,
        payload: payload,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
      );
    }

    await _logToInbox(
      notificationId: id,
      title: title,
      body: body,
      type: 'weekly',
      scheduledFor: scheduled.toLocal(),
    );
  }

  Future<void> cancel(int id) async {
    await _flutterLocalNotificationsPlugin.cancel(id);
  }

  Future<void> cancelAll() async {
    await _flutterLocalNotificationsPlugin.cancelAll();
  }

  Future<List<PendingNotificationRequest>> pendingRequests() async {
    return _flutterLocalNotificationsPlugin.pendingNotificationRequests();
  }
}

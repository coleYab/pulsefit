import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:gym_app/data/plan_schedule.dart';
import 'package:gym_app/data/workout_plan.dart';
import 'package:hive_flutter/hive_flutter.dart';

class SyncService {
  static final SyncService _instance = SyncService._internal();
  factory SyncService() => _instance;
  SyncService._internal();

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  Future<void> initialSync() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    try {
      await _syncPlans(uid);
      await _syncPlanSchedules(uid);
      await _syncReminders(uid);
      await _syncSessions(uid);
      await _setSyncStatus(uid, error: null);
    } catch (e) {
      await _setSyncStatus(uid, error: e.toString());
      rethrow;
    }
  }

  /// Write-through helpers used by repositories/UI.
  Future<void> upsertPlan(WorkoutPlan plan) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    await _db
        .collection('users')
        .doc(uid)
        .collection('plans')
        .doc(plan.id)
        .set({
      ...plan.toJson(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> deletePlan(String planId) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    await _db
        .collection('users')
        .doc(uid)
        .collection('plans')
        .doc(planId)
        .delete();
  }

  Future<void> upsertPlanSchedule(PlanSchedule schedule) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    await _db
        .collection('users')
        .doc(uid)
        .collection('planSchedules')
        .doc(schedule.planId)
        .set({
      ...schedule.toJson(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> deletePlanSchedule(String planId) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    await _db
        .collection('users')
        .doc(uid)
        .collection('planSchedules')
        .doc(planId)
        .delete();
  }

  Future<void> pushRemindersFromHive() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    final box = await Hive.openBox('reminders_box_$uid');

    final payload = <String, dynamic>{};
    for (final k in box.keys) {
      final key = k?.toString();
      if (key == null || key.isEmpty) continue;
      payload[key] = box.get(k);
    }

    await _db
        .collection('users')
        .doc(uid)
        .collection('reminders')
        .doc('settings')
        .set({
      ...payload,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /// -----------------------
  /// Initial sync primitives
  /// -----------------------

  Future<void> _syncPlans(String uid) async {
    final box = await Hive.openBox('plans_box_$uid');
    final localRaw = box.get('plans');
    final localHasPlans = localRaw is List && localRaw.isNotEmpty;

    final remoteSnap = await _db
        .collection('users')
        .doc(uid)
        .collection('plans')
        .get();
    final remoteHasPlans = remoteSnap.docs.isNotEmpty;

    if (remoteHasPlans) {
      final plans = remoteSnap.docs.map((d) {
        final data = Map<String, dynamic>.from(d.data());
        // Ensure id is present and stable.
        data['id'] = (data['id'] as String?) ?? d.id;
        return WorkoutPlan.fromJson(data);
      }).toList();

      await box.put('plans', plans.map((p) => p.toJson()).toList());
      return;
    }

    // If Firestore has no plans but local does, push local up.
    if (localHasPlans) {
      try {
        final plans = localRaw
            .map((e) => WorkoutPlan.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        for (final p in plans) {
          await upsertPlan(p);
        }
      } catch (_) {
        // ignore malformed local plans
      }
    }
  }

  Future<void> _syncPlanSchedules(String uid) async {
    final box = await Hive.openBox('plan_schedules_box_$uid');

    final remoteSnap = await _db
        .collection('users')
        .doc(uid)
        .collection('planSchedules')
        .get();

    if (remoteSnap.docs.isNotEmpty) {
      // Remote wins on initial pull.
      for (final d in remoteSnap.docs) {
        final data = Map<String, dynamic>.from(d.data());
        final planId = (data['planId'] as String?) ?? d.id;
        data['planId'] = planId;
        final schedule = PlanSchedule.fromJson(data);
        await box.put(planId, schedule.toJson());
      }
      return;
    }

    // Push local schedules if remote empty.
    if (box.isNotEmpty) {
      for (final k in box.keys) {
        final planId = k?.toString();
        if (planId == null || planId.isEmpty) continue;
        final raw = box.get(k);
        if (raw is! Map) continue;
        try {
          final schedule = PlanSchedule.fromJson(Map<String, dynamic>.from(raw));
          await upsertPlanSchedule(schedule);
        } catch (_) {
          // ignore
        }
      }
    }
  }

  Future<void> _syncReminders(String uid) async {
    final box = await Hive.openBox('reminders_box_$uid');
    final remoteDoc = await _db
        .collection('users')
        .doc(uid)
        .collection('reminders')
        .doc('settings')
        .get();

    if (remoteDoc.exists) {
      final data = remoteDoc.data();
      if (data != null) {
        // Remote wins on initial pull.
        for (final entry in data.entries) {
          if (entry.key == 'updatedAt') continue;
          await box.put(entry.key, entry.value);
        }
      }
      return;
    }

    // Push local reminders if remote empty.
    if (box.isNotEmpty) {
      await pushRemindersFromHive();
    }
  }

  Future<void> _syncSessions(String uid) async {
    // MVP: sessions are stored as a single list inside workout_box_<uid>.
    // We mirror them to a single Firestore doc. This is simple and avoids heavy per-session indexing.
    final box = await Hive.openBox('workout_box_$uid');
    final local = box.get('sessions');
    final localList = local is List ? local : const [];

    final docRef = _db
        .collection('users')
        .doc(uid)
        .collection('sessions')
        .doc('all');

    final remoteDoc = await docRef.get();
    final remote = remoteDoc.data();
    final remoteList = (remote?['sessions'] is List) ? remote!['sessions'] as List : const [];

    if (remoteDoc.exists && remoteList.isNotEmpty) {
      // Remote wins on initial pull.
      await box.put('sessions', remoteList);
      return;
    }

    if (remoteList.isEmpty && localList.isNotEmpty) {
      await docRef.set({
        'sessions': localList,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    }
  }

  Future<void> _setSyncStatus(String uid, {required String? error}) async {
    try {
      final settings = await Hive.openBox('settings_box');
      await settings.put('last_sync_at_$uid', DateTime.now().toIso8601String());
      await settings.put('last_sync_error_$uid', error);
    } catch (e) {
      debugPrint('Failed to persist sync status: $e');
    }
  }
}

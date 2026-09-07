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

  static const String _sessionsBoxNameBase = 'workout_box';
  static const String _sessionsKey = 'sessions';
  static const String _sessionsCollection = 'sessions';
  static const String _legacySessionsDocId = 'all';
  static const String _metaDocId = '__meta__';
  static const String _pendingSessionsKey = 'pending_sessions_v1';

  Future<void> initialSync() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    try {
      await _syncPlans(uid);
      await _syncPlanSchedules(uid);
      await _syncReminders(uid);
      await _syncSessions(uid);
      await _pushPendingSessions(uid);
      await _setSyncStatus(uid, error: null);
    } catch (e) {
      await _setSyncStatus(uid, error: e.toString());
      rethrow;
    }
  }

  Future<void> pushSession(Map<String, dynamic> session) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    final id = (session['id'] as String?)?.trim();
    if (id == null || id.isEmpty) {
      throw ArgumentError('Session is missing id');
    }

    try {
      await _db
          .collection('users')
          .doc(uid)
          .collection(_sessionsCollection)
          .doc(id)
          .set({
        ...Map<String, dynamic>.from(session),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      // Offline-first: if we can't push now, keep a local pending queue.
      try {
        final box = await Hive.openBox('${_sessionsBoxNameBase}_$uid');
        final raw = box.get(_pendingSessionsKey);
        final list = raw is List ? List.from(raw) : <dynamic>[];
        list.add(Map<String, dynamic>.from(session));
        await box.put(_pendingSessionsKey, list);
      } catch (_) {
        // ignore - keep app usable
      }
      rethrow;
    }
  }

  Future<void> _pushPendingSessions(String uid) async {
    final box = await Hive.openBox('${_sessionsBoxNameBase}_$uid');
    final raw = box.get(_pendingSessionsKey);
    if (raw is! List || raw.isEmpty) return;

    final sessionsCol = _db
        .collection('users')
        .doc(uid)
        .collection(_sessionsCollection);

    final remaining = <dynamic>[];

    for (final item in raw) {
      if (item is! Map) continue;
      final map = Map<String, dynamic>.from(item);
      final id = (map['id'] as String?)?.trim() ?? '';
      if (id.isEmpty) continue;

      try {
        await sessionsCol.doc(id).set({
          ...map,
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      } catch (_) {
        remaining.add(map);
      }
    }

    await box.put(_pendingSessionsKey, remaining);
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
    // Option A: Store sessions as one Firestore doc per session.
    // Local remains a single Hive list (workout_box_<uid>/sessions) for fast offline access.
    final box = await Hive.openBox('${_sessionsBoxNameBase}_$uid');
    final local = box.get(_sessionsKey);
    final localList = local is List ? local : const [];

    final sessionsCol = _db
        .collection('users')
        .doc(uid)
        .collection(_sessionsCollection);

    // 1) Migrate legacy remote doc (users/<uid>/sessions/all) if it exists.
    final legacyRef = sessionsCol.doc(_legacySessionsDocId);
    final legacySnap = await legacyRef.get();
    if (legacySnap.exists) {
      final data = legacySnap.data();
      final legacyList = (data?[_sessionsKey] is List) ? data![_sessionsKey] as List : const [];
      if (legacyList.isNotEmpty) {
        for (final item in legacyList) {
          if (item is! Map) continue;
          final map = Map<String, dynamic>.from(item);
          final id = (map['id'] as String?)?.trim() ?? '';
          if (id.isEmpty) continue;
          await sessionsCol.doc(id).set({
            ...map,
            'migratedFromLegacy': true,
            'updatedAt': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
        }
      }

      // Keep a marker so we don't repeat migration.
      await sessionsCol.doc(_metaDocId).set({
        'legacyMigratedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      // Best-effort remove legacy doc.
      try {
        await legacyRef.delete();
      } catch (_) {
        // ignore
      }
    }

    // 2) Pull remote sessions (non-legacy docs) and merge into Hive.
    final remoteSnap = await sessionsCol.get();
    final remoteSessions = <Map<String, dynamic>>[];
    for (final d in remoteSnap.docs) {
      if (d.id == _legacySessionsDocId || d.id == _metaDocId) continue;
      final data = Map<String, dynamic>.from(d.data());
      data['id'] = (data['id'] as String?) ?? d.id;
      remoteSessions.add(data);
    }

    debugPrint(
      'SyncService: sessions remote=${remoteSessions.length} local=${localList.length}',
    );

    Map<String, Map<String, dynamic>> byId(List list) {
      final out = <String, Map<String, dynamic>>{};
      for (final item in list) {
        if (item is! Map) continue;
        final map = Map<String, dynamic>.from(item);
        final id = (map['id'] as String?)?.trim() ?? '';
        if (id.isEmpty) continue;
        out[id] = map;
      }
      return out;
    }

    final localById = byId(localList);
    final remoteById = <String, Map<String, dynamic>>{
      for (final s in remoteSessions) (s['id'] as String).trim(): s,
    };

    // Remote-first merge for now: if remote contains an id, prefer remote.
    // Local-only sessions are kept and pushed.
    final merged = <Map<String, dynamic>>[
      ...remoteById.values,
      for (final e in localById.entries)
        if (!remoteById.containsKey(e.key)) e.value,
    ];

    debugPrint('SyncService: sessions merged=${merged.length}');

    if (merged.isNotEmpty) {
      await box.put(_sessionsKey, merged);
    }

    // 3) Push any local-only sessions to remote (incremental).
    for (final entry in localById.entries) {
      if (remoteById.containsKey(entry.key)) continue;
      try {
        await sessionsCol.doc(entry.key).set({
          ...entry.value,
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      } catch (_) {
        // ignore
      }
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

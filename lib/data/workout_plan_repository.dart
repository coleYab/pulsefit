import 'package:gym_app/data/workout_plan.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:gym_app/services/sync_service.dart';
import 'package:hive_flutter/hive_flutter.dart';

class WorkoutPlanRepository {
  static const String _boxName = 'plans_box';
  static const String _keyPlans = 'plans';

  final SyncService _syncService = SyncService();

  String _scopedBoxName() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    return uid == null ? _boxName : '${_boxName}_$uid';
  }

  Future<Box> _openBox() => Hive.openBox(_scopedBoxName());

  Future<Box> openBox() => _openBox();

  Future<ValueListenable<Box>> plansListenable() async {
    final box = await _openBox();
    return box.listenable(keys: const <String>[_keyPlans]);
  }

  WorkoutPlan _normalizePlan(WorkoutPlan plan) {
    String norm(String s) => s.trim().toLowerCase();

    final seen = <String>{};
    final normalizedExercises = <PlanExercise>[];
    for (final ex in plan.exercises) {
      final id = norm(ex.exerciseId);
      final name = norm(ex.exerciseName);

      final key = id.isNotEmpty ? 'id:$id' : (name.isNotEmpty ? 'name:$name' : '');
      if (key.isEmpty) continue;
      if (seen.contains(key)) continue;
      seen.add(key);
      normalizedExercises.add(ex);
    }

    if (normalizedExercises.length == plan.exercises.length) {
      return plan;
    }

    return WorkoutPlan(
      id: plan.id,
      name: plan.name,
      exercises: normalizedExercises,
    );
  }

  List<WorkoutPlan> decodePlansFromBox(Box box) {
    final raw = box.get(_keyPlans);
    if (raw is! List) return const <WorkoutPlan>[];
    try {
      final parsed = raw
          .cast<Map>()
          .map((e) => WorkoutPlan.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      return parsed.map(_normalizePlan).toList();
    } catch (_) {
      return const <WorkoutPlan>[];
    }
  }

  Future<WorkoutPlan?> getPlanById(String id) async {
    final plans = await loadPlans();
    try {
      return plans.firstWhere((p) => p.id == id);
    } catch (_) {
      return null;
    }
  }

  Future<List<WorkoutPlan>> loadPlans() async {
    final box = await _openBox();
    final raw = box.get(_keyPlans);
    if (raw is List) {
      try {
        final parsed = raw
            .cast<Map>()
            .map((e) => WorkoutPlan.fromJson(Map<String, dynamic>.from(e)))
            .toList();

        final normalized = parsed.map(_normalizePlan).toList();
        final changed = normalized.asMap().entries.any(
              (e) => e.value.exercises.length != parsed[e.key].exercises.length,
            );
        if (changed) {
          await box.put(
            _keyPlans,
            normalized.map((p) => p.toJson()).toList(),
          );
        }

        return normalized;
      } catch (_) {
        return const [];
      }
    }
    return const [];
  }

  Future<void> savePlans(List<WorkoutPlan> plans) async {
    final box = await _openBox();
    final normalized = plans.map(_normalizePlan).toList();
    await box.put(_keyPlans, normalized.map((p) => p.toJson()).toList());

    // Best-effort write-through sync.
    for (final p in normalized) {
      try {
        await _syncService.upsertPlan(p);
      } catch (_) {
        // ignore sync errors (offline) - local remains authoritative
      }
    }
  }

  Future<void> upsertPlan(WorkoutPlan plan) async {
    final plans = await loadPlans();
    final idx = plans.indexWhere((p) => p.id == plan.id);
    final updated = [...plans];
    if (idx >= 0) {
      updated[idx] = plan;
    } else {
      updated.add(plan);
    }
    await savePlans(updated);

    try {
      await _syncService.upsertPlan(plan);
    } catch (_) {
      // ignore
    }
  }

  Future<void> addPlan(WorkoutPlan plan) async {
    final plans = await loadPlans();
    final updated = [...plans, plan];
    await savePlans(updated);

    try {
      await _syncService.upsertPlan(plan);
    } catch (_) {
      // ignore
    }
  }

  Future<void> deletePlan(String id) async {
    final plans = await loadPlans();
    final updated = plans.where((p) => p.id != id).toList();
    await savePlans(updated);

    try {
      await _syncService.deletePlan(id);
    } catch (_) {
      // ignore
    }
  }
}

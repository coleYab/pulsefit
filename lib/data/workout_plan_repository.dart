import 'package:gym_app/data/workout_plan.dart';
import 'package:hive_flutter/hive_flutter.dart';

class WorkoutPlanRepository {
  static const String _boxName = 'plans_box';
  static const String _keyPlans = 'plans';

  Future<Box> _openBox() => Hive.openBox(_boxName);

  Future<List<WorkoutPlan>> loadPlans() async {
    final box = await _openBox();
    final raw = box.get(_keyPlans);
    if (raw is List) {
      try {
        return raw
            .cast<Map>()
            .map((e) => WorkoutPlan.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      } catch (_) {
        return const [];
      }
    }
    return const [];
  }

  Future<void> savePlans(List<WorkoutPlan> plans) async {
    final box = await _openBox();
    await box.put(_keyPlans, plans.map((p) => p.toJson()).toList());
  }

  Future<void> addPlan(WorkoutPlan plan) async {
    final plans = await loadPlans();
    final updated = [...plans, plan];
    await savePlans(updated);
  }

  Future<void> deletePlan(String id) async {
    final plans = await loadPlans();
    final updated = plans.where((p) => p.id != id).toList();
    await savePlans(updated);
  }
}

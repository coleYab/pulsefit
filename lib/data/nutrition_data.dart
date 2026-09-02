import 'package:flutter/foundation.dart';
import 'package:hive/hive.dart';

class NutritionData extends ChangeNotifier {
  final Box _box;

  Map<String, List<Map<String, dynamic>>> mealsPerDay = {};
  Map<String, num> macroTargets = {
    'calories': 2200,
    'protein': 160,
    'carbs': 220,
    'fats': 70,
  };
  List<Map<String, dynamic>> mealTemplates = [];

  NutritionData(this._box) {
    _load();
  }

  void _load() {
    final data = _box.get('nutrition');
    if (data != null) {
      mealsPerDay = (data as Map).map(
        (key, value) => MapEntry(
          key as String,
          List<Map<String, dynamic>>.from(
            (value as List).map((e) => Map<String, dynamic>.from(e as Map)),
          ),
        ),
      );
    }

    final targetsData = _box.get('nutrition_targets');
    if (targetsData is Map) {
      macroTargets = (targetsData as Map).map(
        (key, value) => MapEntry(key as String, (value as num)),
      );
    }

    final templatesData = _box.get('nutrition_templates');
    if (templatesData is List) {
      mealTemplates = List<Map<String, dynamic>>.from(
        templatesData.map((e) => Map<String, dynamic>.from(e as Map)),
      );
    }
  }

  void _save() {
    _box.put('nutrition', mealsPerDay);
  }

  void _saveTargets() {
    _box.put('nutrition_targets', macroTargets);
  }

  void _saveTemplates() {
    _box.put('nutrition_templates', mealTemplates);
  }

  String _dateKey(DateTime date) {
    return '${date.year}-${date.month}-${date.day}';
  }

  List<Map<String, dynamic>> getMealsForDate(DateTime date) {
    final key = _dateKey(date);
    return List<Map<String, dynamic>>.unmodifiable(mealsPerDay[key] ?? const []);
  }

  Map<String, num> getDailyTotals(DateTime date) {
    final meals = getMealsForDate(date);
    num calories = 0;
    num protein = 0;
    num carbs = 0;
    num fats = 0;

    for (final meal in meals) {
      calories += (meal['calories'] as num?) ?? 0;
      protein += (meal['protein'] as num?) ?? 0;
      carbs += (meal['carbs'] as num?) ?? 0;
      fats += (meal['fats'] as num?) ?? 0;
    }

    return {
      'calories': calories,
      'protein': protein,
      'carbs': carbs,
      'fats': fats,
    };
  }

  void addMeal({
    required DateTime date,
    required String name,
    required num calories,
    num protein = 0,
    num carbs = 0,
    num fats = 0,
  }) {
    final key = _dateKey(date);
    final meals = mealsPerDay[key] ?? <Map<String, dynamic>>[];
    meals.add({
      'name': name,
      'calories': calories,
      'protein': protein,
      'carbs': carbs,
      'fats': fats,
      'timestamp': DateTime.now().toIso8601String(),
    });
    mealsPerDay[key] = meals;
    _save();
    notifyListeners();
  }

  void deleteMeal(DateTime date, int index) {
    final key = _dateKey(date);
    final meals = mealsPerDay[key];
    if (meals == null || index < 0 || index >= meals.length) return;
    meals.removeAt(index);
    if (meals.isEmpty) {
      mealsPerDay.remove(key);
    } else {
      mealsPerDay[key] = meals;
    }
    _save();
    notifyListeners();
  }

  Map<String, num> getTargets() {
    return Map<String, num>.unmodifiable(macroTargets);
  }

  void setTargets({
    required num calories,
    required num protein,
    required num carbs,
    required num fats,
  }) {
    macroTargets = {
      'calories': calories,
      'protein': protein,
      'carbs': carbs,
      'fats': fats,
    };
    _saveTargets();
    notifyListeners();
  }

  List<Map<String, dynamic>> getTemplates() {
    return List<Map<String, dynamic>>.unmodifiable(mealTemplates);
  }

  void addTemplate({
    required String name,
    required num calories,
    num protein = 0,
    num carbs = 0,
    num fats = 0,
  }) {
    mealTemplates.add({
      'name': name,
      'calories': calories,
      'protein': protein,
      'carbs': carbs,
      'fats': fats,
    });
    _saveTemplates();
    notifyListeners();
  }

  void deleteTemplate(int index) {
    if (index < 0 || index >= mealTemplates.length) return;
    mealTemplates.removeAt(index);
    _saveTemplates();
    notifyListeners();
  }

  Map<DateTime, num> getCaloriesLast7Days() {
    final now = DateTime.now();
    final start = now.subtract(const Duration(days: 6));

    final Map<DateTime, num> caloriesPerDay = {};

    mealsPerDay.forEach((dateString, meals) {
      final parts = dateString.split('-');
      if (parts.length == 3) {
        final year = int.tryParse(parts[0]);
        final month = int.tryParse(parts[1]);
        final day = int.tryParse(parts[2]);
        if (year == null || month == null || day == null) return;

        final date = DateTime(year, month, day);
        final dayOnly = DateTime(date.year, date.month, date.day);
        final startOnly = DateTime(start.year, start.month, start.day);
        final nowOnly = DateTime(now.year, now.month, now.day);

        if (dayOnly.isBefore(startOnly) || dayOnly.isAfter(nowOnly)) {
          return;
        }

        num cals = 0;
        for (final meal in meals) {
          cals += (meal['calories'] as num?) ?? 0;
        }

        caloriesPerDay.update(dayOnly, (v) => v + cals, ifAbsent: () => cals);
      }
    });

    for (int i = 0; i < 7; i++) {
      final day = DateTime(start.year, start.month, start.day + i);
      caloriesPerDay.putIfAbsent(day, () => 0);
    }

    return caloriesPerDay;
  }
}

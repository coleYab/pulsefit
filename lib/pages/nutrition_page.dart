import 'package:flutter/material.dart';
import 'package:gym_app/data/nutrition_data.dart';
import 'package:provider/provider.dart';
import 'package:fl_chart/fl_chart.dart';

class NutritionPage extends StatefulWidget {
  final bool showScaffold;

  const NutritionPage({super.key, this.showScaffold = true});

  @override
  State<NutritionPage> createState() => _NutritionPageState();
}

class _NutritionPageState extends State<NutritionPage> {
  DateTime _selectedDate = DateTime.now();

  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _caloriesController = TextEditingController();
  final TextEditingController _proteinController = TextEditingController();
  final TextEditingController _carbsController = TextEditingController();
  final TextEditingController _fatsController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    _caloriesController.dispose();
    _proteinController.dispose();
    _carbsController.dispose();
    _fatsController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  /* ---------------- ADD MEAL ---------------- */

  void _showAddMealDialog() {
    _nameController.clear();
    _caloriesController.clear();
    _proteinController.clear();
    _carbsController.clear();
    _fatsController.clear();

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Add meal'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _numberField(_nameController, 'Meal name',
                  keyboard: TextInputType.text),
              _numberField(_caloriesController, 'Calories'),
              _numberField(_proteinController, 'Protein (g, optional)'),
              _numberField(_carbsController, 'Carbs (g, optional)'),
              _numberField(_fatsController, 'Fats (g, optional)'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              final name = _nameController.text.trim();
              final calories = num.tryParse(_caloriesController.text.trim());

              if (name.isEmpty || calories == null) return;

              context.read<NutritionData>().addMeal(
                    date: _selectedDate,
                    name: name,
                    calories: calories,
                    protein:
                        num.tryParse(_proteinController.text.trim()) ?? 0,
                    carbs: num.tryParse(_carbsController.text.trim()) ?? 0,
                    fats: num.tryParse(_fatsController.text.trim()) ?? 0,
                  );

              Navigator.pop(dialogContext);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  /* ---------------- TARGETS ---------------- */

  void _showEditTargetsDialog() {
    final data = context.read<NutritionData>();
    final targets = data.getTargets();

    _caloriesController.text =
        (targets['calories'] as num? ?? 0).toStringAsFixed(0);
    _proteinController.text =
        (targets['protein'] as num? ?? 0).toStringAsFixed(0);
    _carbsController.text =
        (targets['carbs'] as num? ?? 0).toStringAsFixed(0);
    _fatsController.text =
        (targets['fats'] as num? ?? 0).toStringAsFixed(0);

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Edit targets'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _numberField(_caloriesController, 'Calories'),
            _numberField(_proteinController, 'Protein (g)'),
            _numberField(_carbsController, 'Carbs (g)'),
            _numberField(_fatsController, 'Fats (g)'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              data.setTargets(
                calories:
                    num.tryParse(_caloriesController.text.trim()) ?? 0,
                protein: num.tryParse(_proteinController.text.trim()) ?? 0,
                carbs: num.tryParse(_carbsController.text.trim()) ?? 0,
                fats: num.tryParse(_fatsController.text.trim()) ?? 0,
              );
              Navigator.pop(dialogContext);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  /* ---------------- STATUS ---------------- */

  Color get statusColor {
    final data = context.read<NutritionData>();
    final totals = data.getDailyTotals(_selectedDate);
    final targets = data.getTargets();

    final double cal =
        (totals['calories'] as num? ?? 0).toDouble();
    final double target =
        (targets['calories'] as num? ?? 0).toDouble();

    if (target == 0) return Colors.grey;
    final ratio = cal / target;

    if (ratio < 0.9) return Colors.blue;
    if (ratio <= 1.1) return Colors.green;
    return Colors.red;
  }

  String get statusText {
    final data = context.read<NutritionData>();
    final totals = data.getDailyTotals(_selectedDate);
    final targets = data.getTargets();

    final double cal =
        (totals['calories'] as num? ?? 0).toDouble();
    final double target =
        (targets['calories'] as num? ?? 0).toDouble();

    if (target == 0) return 'No target';
    final ratio = cal / target;

    if (ratio < 0.9) return 'Under target';
    if (ratio <= 1.1) return 'On target';
    return 'Over target';
  }

  /* ---------------- UI ---------------- */

  @override
  Widget build(BuildContext context) {
    final content = Padding(
        padding: const EdgeInsets.all(16),
        child: Consumer<NutritionData>(
          builder: (context, value, _) {
            final totals = value.getDailyTotals(_selectedDate);
            final meals = value.getMealsForDate(_selectedDate);
            final targets = value.getTargets();
            final caloriesLast7 = value.getCaloriesLast7Days();
            final templates = value.getTemplates();

            final days = caloriesLast7.keys.toList()..sort();

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${_selectedDate.year}-${_selectedDate.month}-${_selectedDate.day}',
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    CircleAvatar(radius: 5, backgroundColor: statusColor),
                    const SizedBox(width: 8),
                    Text(statusText),
                  ],
                ),
                const SizedBox(height: 16),

                /* -------- MACROS -------- */
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _MacroTile(
                        label: 'Calories',
                        value:
                            (totals['calories'] as num).toStringAsFixed(0)),
                    _MacroTile(
                        label: 'Protein',
                        value:
                            '${(totals['protein'] as num).toStringAsFixed(0)} g'),
                    _MacroTile(
                        label: 'Carbs',
                        value:
                            '${(totals['carbs'] as num).toStringAsFixed(0)} g'),
                    _MacroTile(
                        label: 'Fats',
                        value:
                            '${(totals['fats'] as num).toStringAsFixed(0)} g'),
                  ],
                ),

                const SizedBox(height: 16),

                /* -------- CHART -------- */
                SizedBox(
                  height: 180,
                  child: BarChart(
                    BarChartData(
                      borderData: FlBorderData(show: false),
                      gridData: const FlGridData(show: false),
                      barGroups: [
                        for (int i = 0; i < days.length; i++)
                          BarChartGroupData(
                            x: i,
                            barRods: [
                              BarChartRodData(
                                toY: (caloriesLast7[days[i]] ?? 0)
                                    .toDouble(),
                                width: 16,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                /* -------- MEALS -------- */
                const Text('Meals',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                Expanded(
                  child: meals.isEmpty
                      ? const Center(child: Text('No meals logged'))
                      : ListView.builder(
                          itemCount: meals.length,
                          itemBuilder: (_, index) {
                            final meal = meals[index];
                            return ListTile(
                              title: Text(meal['name']),
                              subtitle: Text(
                                  '${meal['calories']} kcal'),
                              trailing: IconButton(
                                icon: const Icon(Icons.delete),
                                onPressed: () {
                                  value.deleteMeal(
                                      _selectedDate, index);
                                },
                              ),
                            );
                          },
                        ),
                ),
              ],
            );
          },
        ),
      );

    if (!widget.showScaffold) {
      return content;
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Nutrition'),
        actions: [
          IconButton(
            icon: const Icon(Icons.flag_outlined),
            onPressed: _showEditTargetsDialog,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _showAddMealDialog,
        child: const Icon(Icons.add),
      ),
      body: content,
    );
  }

  Widget _numberField(TextEditingController c, String label,
      {TextInputType keyboard = TextInputType.number}) {
    return TextField(
      controller: c,
      keyboardType: keyboard,
      decoration: InputDecoration(labelText: label),
    );
  }
}

/* ---------------- SMALL WIDGETS ---------------- */

class _MacroTile extends StatelessWidget {
  final String label;
  final String value;

  const _MacroTile({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(value,
            style:
                const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        Text(label,
            style: const TextStyle(fontSize: 12, color: Colors.grey)),
      ],
    );
  }
}

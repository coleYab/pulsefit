import 'package:flutter/material.dart';
import 'package:gym_app/data/exercise_model.dart';
import 'package:gym_app/data/workout_plan.dart';
import 'package:uuid/uuid.dart';

class PlanBuilderPage extends StatefulWidget {
  final List<Exercise> allExercises;
  final void Function(WorkoutPlan) onSave;

  const PlanBuilderPage({
    super.key,
    required this.allExercises,
    required this.onSave,
  });

  @override
  State<PlanBuilderPage> createState() => _PlanBuilderPageState();
}

class _PlanBuilderPageState extends State<PlanBuilderPage> {
  final TextEditingController _nameController = TextEditingController();
  String _searchQuery = '';
  final Set<String> _selectedIds = {};

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _applySearch(widget.allExercises, _searchQuery);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Create routine'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: 'Routine name',
                hintText: 'e.g. Monday - Chest Focus',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              decoration: const InputDecoration(
                hintText: 'Search exercises...',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (value) {
                setState(() {
                  _searchQuery = value;
                });
              },
            ),
            const SizedBox(height: 12),
            Text(
              'Selected: ${_selectedIds.length} exercises',
              style: const TextStyle(
                color: Color(0xFF9E9E9E),
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: ListView.builder(
                itemCount: filtered.length,
                itemBuilder: (context, index) {
                  final ex = filtered[index];
                  final selected = _selectedIds.contains(ex.id);
                  return CheckboxListTile(
                    value: selected,
                    title: Text(
                      ex.displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      '${ex.displayTarget} • ${ex.displayEquipment}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onChanged: (v) {
                      setState(() {
                        if (v == true) {
                          _selectedIds.add(ex.id);
                        } else {
                          _selectedIds.remove(ex.id);
                        }
                      });
                    },
                  );
                },
              ),
            ),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _onSave,
                child: const Text('Save routine'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Exercise> _applySearch(List<Exercise> source, String query) {
    if (query.trim().isEmpty) return source;
    final lower = query.toLowerCase();
    return source
        .where((e) => e.name.toLowerCase().contains(lower))
        .toList();
  }

  void _onSave() {
    final name = _nameController.text.trim();
    if (name.isEmpty || _selectedIds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter a name and select at least one exercise.'),
        ),
      );
      return;
    }

    final selectedExercises = widget.allExercises
        .where((e) => _selectedIds.contains(e.id))
        .toList();

    final plan = WorkoutPlan(
      id: const Uuid().v4(),
      name: name,
      exerciseIds: selectedExercises.map((e) => e.id).toList(),
      exerciseNames: selectedExercises.map((e) => e.displayName).toList(),
    );

    widget.onSave(plan);
    Navigator.of(context).pop();
  }
}

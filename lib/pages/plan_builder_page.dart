import 'package:flutter/material.dart';
import 'package:gym_app/data/exercise_model.dart';
import 'package:gym_app/data/workout_plan.dart';
import 'package:uuid/uuid.dart';

class PlanBuilderPage extends StatefulWidget {
  final List<Exercise> allExercises;
  final void Function(WorkoutPlan) onSave;
  final WorkoutPlan? initialPlan;

  const PlanBuilderPage({
    super.key,
    required this.allExercises,
    required this.onSave,
    this.initialPlan,
  });

  @override
  State<PlanBuilderPage> createState() => _PlanBuilderPageState();
}

class _PlanBuilderPageState extends State<PlanBuilderPage> {
  final TextEditingController _nameController = TextEditingController();
  String _searchQuery = '';
  final Set<String> _selectedIds = {};

  final Map<String, TextEditingController> _setsControllers = {};
  final Map<String, TextEditingController> _repsControllers = {};
  final Map<String, TextEditingController> _weightControllers = {};
  final Map<String, TextEditingController> _distanceControllers = {};
  final Map<String, TextEditingController> _durationControllers = {};

  @override
  void initState() {
    super.initState();
    final initial = widget.initialPlan;
    if (initial == null) return;

    _nameController.text = initial.name;
    for (final pex in initial.exercises) {
      _selectedIds.add(pex.exerciseId);
      _ensureControllers(pex.exerciseId);
      _setsControllers[pex.exerciseId]?.text = pex.sets?.toString() ?? '';
      _repsControllers[pex.exerciseId]?.text = pex.reps?.toString() ?? '';
      _weightControllers[pex.exerciseId]?.text = pex.weight?.toString() ?? '';
      _distanceControllers[pex.exerciseId]?.text = pex.distanceKm?.toString() ?? '';
      _durationControllers[pex.exerciseId]?.text =
          pex.durationMinutes?.toString() ?? '';
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    for (final c in _setsControllers.values) {
      c.dispose();
    }
    for (final c in _repsControllers.values) {
      c.dispose();
    }
    for (final c in _weightControllers.values) {
      c.dispose();
    }
    for (final c in _distanceControllers.values) {
      c.dispose();
    }
    for (final c in _durationControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _ensureControllers(String exerciseId) {
    _setsControllers.putIfAbsent(exerciseId, () => TextEditingController());
    _repsControllers.putIfAbsent(exerciseId, () => TextEditingController());
    _weightControllers.putIfAbsent(exerciseId, () => TextEditingController());
    _distanceControllers.putIfAbsent(exerciseId, () => TextEditingController());
    _durationControllers.putIfAbsent(exerciseId, () => TextEditingController());
  }

  void _removeControllers(String exerciseId) {
    _setsControllers.remove(exerciseId)?.dispose();
    _repsControllers.remove(exerciseId)?.dispose();
    _weightControllers.remove(exerciseId)?.dispose();
    _distanceControllers.remove(exerciseId)?.dispose();
    _durationControllers.remove(exerciseId)?.dispose();
  }

  Future<void> _openDefaultsSheet(Exercise ex) async {
    _ensureControllers(ex.id);

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        final isSelected = _selectedIds.contains(ex.id);

        return SafeArea(
          child: Container(
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            padding: EdgeInsets.fromLTRB(
              16,
              16,
              16,
              MediaQuery.viewInsetsOf(context).bottom + 16,
            ),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(20),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black26,
                  blurRadius: 18,
                  offset: Offset(0, 10),
                ),
              ],
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          ex.displayName,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.onSurface,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  Text(
                    '${ex.displayTarget} • ${ex.displayEquipment}',
                    style: TextStyle(
                      color: Theme.of(context)
                          .colorScheme
                          .onSurface
                          .withValues(alpha: 0.65),
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _setsControllers[ex.id],
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Sets',
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _repsControllers[ex.id],
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Reps',
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _weightControllers[ex.id],
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Weight (kg)',
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _distanceControllers[ex.id],
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Distance (km)',
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _durationControllers[ex.id],
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Duration (min)',
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () {
                            setState(() {
                              if (isSelected) {
                                _selectedIds.remove(ex.id);
                                _removeControllers(ex.id);
                              } else {
                                _selectedIds.add(ex.id);
                              }
                            });
                            Navigator.of(context).pop();
                          },
                          child: Text(isSelected ? 'Remove' : 'Add'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () {
                            setState(() {
                              _selectedIds.add(ex.id);
                            });
                            Navigator.of(context).pop();
                          },
                          child: const Text('Done'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _applySearch(widget.allExercises, _searchQuery);

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.initialPlan == null ? 'Create routine' : 'Edit routine'),
      ),
      body: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () => FocusScope.of(context).unfocus(),
        child: Padding(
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
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  itemCount: filtered.length,
                  itemBuilder: (context, index) {
                    final ex = filtered[index];
                    final selected = _selectedIds.contains(ex.id);

                    return ListTile(
                      onTap: () => _openDefaultsSheet(ex),
                      leading: Icon(
                        selected
                            ? Icons.check_circle
                            : Icons.radio_button_unchecked,
                        color: selected
                            ? Theme.of(context).colorScheme.primary
                            : Theme.of(context)
                                .colorScheme
                                .onSurface
                                .withValues(alpha: 0.35),
                      ),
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
                      trailing: const Icon(Icons.chevron_right),
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
              Padding(
                padding: EdgeInsets.only(
                  bottom: MediaQuery.viewInsetsOf(context).bottom,
                ),
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _onSave,
                    child: const Text('Save routine'),
                  ),
                ),
              ),
            ],
          ),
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
      id: widget.initialPlan?.id ?? const Uuid().v4(),
      name: name,
      exercises: selectedExercises
          .map(
            (e) => PlanExercise(
              exerciseId: e.id,
              exerciseName: e.displayName,
              sets: int.tryParse(_setsControllers[e.id]?.text.trim() ?? ''),
              reps: int.tryParse(_repsControllers[e.id]?.text.trim() ?? ''),
              weight:
                  double.tryParse(_weightControllers[e.id]?.text.trim() ?? ''),
              weightUnit: 'kg',
              distanceKm:
                  double.tryParse(_distanceControllers[e.id]?.text.trim() ?? ''),
              durationMinutes:
                  int.tryParse(_durationControllers[e.id]?.text.trim() ?? ''),
            ),
          )
          .toList(),
    );

    widget.onSave(plan);
    Navigator.of(context).pop();
  }
}

import 'package:flutter/material.dart';
import 'package:gym_app/data/exercise_model.dart';
import 'package:gym_app/data/exercise_repository.dart';

class ExerciseLibraryPage extends StatefulWidget {
  const ExerciseLibraryPage({super.key});

  @override
  State<ExerciseLibraryPage> createState() => _ExerciseLibraryPageState();
}

class _ExerciseLibraryPageState extends State<ExerciseLibraryPage> {
  final ExerciseRepository _exerciseRepository = ExerciseRepository();

  List<Exercise> _allExercises = const [];
  bool _isLoading = true;
  Object? _loadError;

  String _searchQuery = '';
  String? _selectedMuscle;
  String? _selectedEquipment;
  String? _selectedDifficulty;

  @override
  void initState() {
    super.initState();
    _loadExercises();
  }

  Future<void> _loadExercises() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });

    try {
      final exercises = await _exerciseRepository.loadExercises();
      if (!mounted) return;
      setState(() {
        _allExercises = exercises;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadError = e;
        _isLoading = false;
      });
    }
  }

  List<String> get _muscleGroups => {
        for (final e in _allExercises)
          if (e.bodyPart.trim().isNotEmpty) e.displayName.isEmpty ? e.bodyPart : e.bodyPart,
      }.toList()
        ..sort();

  List<String> get _equipmentTypes => {
        for (final e in _allExercises)
          if (e.equipment.trim().isNotEmpty) e.displayEquipment,
      }.toList()
        ..sort();

  List<String> get _difficulties => {
        for (final e in _allExercises)
          if (e.targetMuscle.trim().isNotEmpty) e.displayTargetMuscle,
      }.toList()
        ..sort();

  List<Exercise> get _filteredExercises {
    final q = _searchQuery.trim().toLowerCase();

    return _allExercises.where((e) {
      final matchesSearch = q.isEmpty || e.name.toLowerCase().contains(q);

      final matchesMuscle = _selectedMuscle == null ||
          e.bodyPart.toLowerCase() == _selectedMuscle!.toLowerCase();

      final matchesEquipment = _selectedEquipment == null ||
          e.equipment.toLowerCase() == _selectedEquipment!.toLowerCase();

      final matchesDifficulty = _selectedDifficulty == null ||
          e.targetMuscle.toLowerCase() == _selectedDifficulty!.toLowerCase();

      return matchesSearch && matchesMuscle && matchesEquipment && matchesDifficulty;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Exercise Library'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            TextField(
              decoration: const InputDecoration(
                hintText: 'Search exercises',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (value) {
                setState(() => _searchQuery = value);
              },
            ),
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _buildDropdownFilter(
                    label: 'Muscle',
                    value: _selectedMuscle,
                    items: _muscleGroups,
                    onChanged: (val) => setState(() => _selectedMuscle = val),
                  ),
                  const SizedBox(width: 8),
                  _buildDropdownFilter(
                    label: 'Equipment',
                    value: _selectedEquipment,
                    items: _equipmentTypes,
                    onChanged: (val) => setState(() => _selectedEquipment = val),
                  ),
                  const SizedBox(width: 8),
                  _buildDropdownFilter(
                    label: 'Target',
                    value: _selectedDifficulty,
                    items: _difficulties,
                    onChanged: (val) => setState(() => _selectedDifficulty = val),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : (_loadError != null)
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text('Failed to load exercises.'),
                              const SizedBox(height: 8),
                              ElevatedButton(
                                onPressed: _loadExercises,
                                child: const Text('Retry'),
                              ),
                            ],
                          ),
                        )
                      : ListView.builder(
                          itemCount: _filteredExercises.length,
                          itemBuilder: (context, index) {
                            final exercise = _filteredExercises[index];
                            return Card(
                              margin: const EdgeInsets.only(bottom: 8),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: ListTile(
                                title: Text(exercise.displayName),
                                subtitle: Text(
                                  '${exercise.bodyPart} • '
                                  '${exercise.displayEquipment} • '
                                  '${exercise.displayTargetMuscle}',
                                ),
                                onTap: () {
                                  Navigator.of(context).pop(exercise);
                                },
                              ),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDropdownFilter({
    required String label,
    required String? value,
    required List<String> items,
    required ValueChanged<String?> onChanged,
  }) {
    return DropdownButton<String>(
      hint: Text(label),
      value: value,
      items: [
        const DropdownMenuItem<String>(
          value: null,
          child: Text('All'),
        ),
        ...items.map(
          (item) => DropdownMenuItem<String>(
            value: item,
            child: Text(item),
          ),
        ),
      ],
      onChanged: onChanged,
    );
  }

  void _showExerciseDetail(Exercise exercise) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) {
        return DraggableScrollableSheet(
          expand: false,
          maxChildSize: 0.9,
          builder: (context, scrollController) {
            final steps = exercise.instructions
                .map((s) => s.trim())
                .where((s) => s.isNotEmpty)
                .toList();

            return SingleChildScrollView(
              controller: scrollController,
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    exercise.displayName,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${exercise.bodyPart} • '
                    '${exercise.displayEquipment} • '
                    '${exercise.displayTargetMuscle}',
                    style: TextStyle(color: Colors.grey[700]),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'How to perform',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (steps.isEmpty)
                    Text(
                      'No instructions available for this exercise.',
                      style: TextStyle(color: Colors.grey[700]),
                    )
                  else
                    ...steps.map(
                      (step) => Padding(
                        padding: const EdgeInsets.only(bottom: 4.0),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('• '),
                            Expanded(child: Text(step)),
                          ],
                        ),
                      ),
                    ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.of(context).pop();
                        Navigator.of(this.context)
                            .pop<String>(exercise.displayName);
                      },
                      icon: const Icon(Icons.add),
                      label: const Text('Add to workout'),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

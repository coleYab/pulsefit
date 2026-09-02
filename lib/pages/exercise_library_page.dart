import 'package:flutter/material.dart';
import 'package:gym_app/data/exercise_library.dart';

class ExerciseLibraryPage extends StatefulWidget {
  const ExerciseLibraryPage({super.key});

  @override
  State<ExerciseLibraryPage> createState() => _ExerciseLibraryPageState();
}

class _ExerciseLibraryPageState extends State<ExerciseLibraryPage> {
  String _searchQuery = '';
  String? _selectedMuscle;
  String? _selectedEquipment;
  String? _selectedDifficulty;

  List<String> get _muscleGroups => {
        for (final e in exerciseTemplates) e.primaryMuscleGroup,
      }.toList()
        ..sort();

  List<String> get _equipmentTypes => {
        for (final e in exerciseTemplates) e.equipment,
      }.toList()
        ..sort();

  List<String> get _difficulties => {
        for (final e in exerciseTemplates) e.difficulty,
      }.toList()
        ..sort();

  List<ExerciseTemplate> get _filteredExercises {
    return exerciseTemplates.where((e) {
      final matchesSearch = _searchQuery.isEmpty ||
          e.name.toLowerCase().contains(_searchQuery.toLowerCase());
      final matchesMuscle =
          _selectedMuscle == null || e.primaryMuscleGroup == _selectedMuscle;
      final matchesEquipment =
          _selectedEquipment == null || e.equipment == _selectedEquipment;
      final matchesDifficulty =
          _selectedDifficulty == null || e.difficulty == _selectedDifficulty;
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
                    label: 'Difficulty',
                    value: _selectedDifficulty,
                    items: _difficulties,
                    onChanged: (val) => setState(() => _selectedDifficulty = val),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: ListView.builder(
                itemCount: _filteredExercises.length,
                itemBuilder: (context, index) {
                  final exercise = _filteredExercises[index];
                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: ListTile(
                      title: Text(exercise.name),
                      subtitle: Text(
                        '${exercise.primaryMuscleGroup} • '
                        '${exercise.equipment} • '
                        '${exercise.difficulty}',
                      ),
                      onTap: () {
                        _showExerciseDetail(exercise);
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

  void _showExerciseDetail(ExerciseTemplate exercise) {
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
            return SingleChildScrollView(
              controller: scrollController,
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    exercise.name,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${exercise.primaryMuscleGroup} • '
                    '${exercise.equipment} • '
                    '${exercise.difficulty}',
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
                  ...exercise.instructions.map(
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
                  const SizedBox(height: 16),
                  const Text(
                    'Common mistakes',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ...exercise.commonMistakes.map(
                    (mistake) => Padding(
                      padding: const EdgeInsets.only(bottom: 4.0),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('• '),
                          Expanded(child: Text(mistake)),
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
                            .pop<String>(exercise.name);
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

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:gym_app/data/workout_data.dart';
import 'package:provider/provider.dart';

class ExerciseAnalyticsPage extends StatefulWidget {
  const ExerciseAnalyticsPage({super.key});

  @override
  State<ExerciseAnalyticsPage> createState() => _ExerciseAnalyticsPageState();
}

class _ExerciseAnalyticsPageState extends State<ExerciseAnalyticsPage> {
  String? _selectedExercise;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Exercise trends'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Consumer<WorkoutData>(
          builder: (context, value, child) {
            final exercises = value.getAllExerciseNames();

            if (exercises.isEmpty) {
              return const Center(
                child: Text('No exercises found yet. Add exercises to a workout first.'),
              );
            }

            _selectedExercise ??= exercises.first;

            final history = value.getExerciseVolumeHistory(_selectedExercise!);

            final spots = <FlSpot>[];
            final labels = <int, String>{};

            for (int i = 0; i < history.length; i++) {
              final point = history[i];
              final dt = point['date'] as DateTime;
              final vol = (point['sessionVolume'] as num).toDouble();
              spots.add(FlSpot(i.toDouble(), vol));
              labels[i] = '${dt.month}/${dt.day}';
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DropdownButton<String>(
                  value: _selectedExercise,
                  items: exercises
                      .map(
                        (name) => DropdownMenuItem(
                          value: name,
                          child: Text(name),
                        ),
                      )
                      .toList(),
                  onChanged: (val) {
                    if (val == null) return;
                    setState(() {
                      _selectedExercise = val;
                    });
                  },
                ),
                const SizedBox(height: 16),
                if (history.isEmpty)
                  const Text('No logged sessions for this exercise yet.')
                else ...[
                  const Text(
                    'Session volume over time',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 220,
                    child: LineChart(
                      LineChartData(
                        borderData: FlBorderData(show: false),
                        gridData: const FlGridData(show: false),
                        titlesData: FlTitlesData(
                          leftTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: true),
                          ),
                          topTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                          rightTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                          bottomTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              getTitlesWidget: (value, meta) {
                                final index = value.toInt();
                                if (!labels.containsKey(index)) {
                                  return const SizedBox.shrink();
                                }
                                return Padding(
                                  padding: const EdgeInsets.only(top: 4.0),
                                  child: Text(
                                    labels[index]!,
                                    style: const TextStyle(fontSize: 10),
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                        lineBarsData: [
                          LineChartBarData(
                            spots: spots,
                            isCurved: true,
                            dotData: const FlDotData(show: true),
                            color: Colors.indigo,
                            barWidth: 3,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

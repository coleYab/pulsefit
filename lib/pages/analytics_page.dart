import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:gym_app/core/widgets/pulse_widgets.dart';
import 'package:gym_app/data/workout_data.dart';
import 'package:gym_app/pages/exercise_analytics_page.dart';
import 'package:provider/provider.dart';

class AnalyticsPage extends StatelessWidget {
  final bool showScaffold;

  const AnalyticsPage({super.key, this.showScaffold = true});

  @override
  Widget build(BuildContext context) {
    final content = PulseScaffold(
      useSafeArea: false,
      child: Consumer<WorkoutData>(
        builder: (context, value, child) {
          final dailyVolume = value.getDailyVolumeLast7Days();
          final sortedDays = dailyVolume.keys.toList()..sort();
          final summary = value.getAnalyticsSummary();
          final volumePerWorkout =
              Map<String, double>.from(summary['volumePerWorkout'] as Map);

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const PulseHeading(
                title: 'Progress',
                subtitle: 'Track your training consistency.',
              ),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _SummaryTile(
                    label: 'Sessions',
                    value: (summary['totalSessions'] as int).toString(),
                  ),
                  _SummaryTile(
                    label: 'Volume (7d)',
                    value: dailyVolume.values
                        .fold<double>(0, (p, v) => p + v)
                        .toStringAsFixed(0),
                  ),
                  _SummaryTile(
                    label: 'Avg duration',
                    value:
                        '${(summary['avgDurationMinutes'] as double).toStringAsFixed(0)} min',
                  ),
                ],
              ),
              const SizedBox(height: 24),
              const Text(
                'Last 7 days volume',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 12),
              if (sortedDays.isEmpty)
                const Text(
                  'No session data yet. Complete a workout to see your weekly volume.',
                  style: TextStyle(color: Color(0xFF9E9E9E)),
                )
              else ...[
                SizedBox(
                  height: 220,
                  child: BarChart(
                    BarChartData(
                      alignment: BarChartAlignment.spaceAround,
                      borderData: FlBorderData(show: false),
                      gridData: const FlGridData(show: false),
                      titlesData: FlTitlesData(
                        leftTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false)),
                        topTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false)),
                        rightTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false)),
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            getTitlesWidget: (value, meta) {
                              final index = value.toInt();
                              if (index < 0 || index >= sortedDays.length) {
                                return const SizedBox.shrink();
                              }
                              final day = sortedDays[index];
                              final label =
                                  ['M', 'T', 'W', 'T', 'F', 'S', 'S'][day.weekday - 1];
                              return Padding(
                                padding: const EdgeInsets.only(top: 4.0),
                                child: Text(
                                  label,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Color(0xFF9E9E9E),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                      barGroups: [
                        for (int i = 0; i < sortedDays.length; i++)
                          BarChartGroupData(
                            x: i,
                            barRods: [
                              BarChartRodData(
                                toY: dailyVolume[sortedDays[i]]!,
                                width: 16,
                                borderRadius: BorderRadius.circular(8),
                                color: Theme.of(context).colorScheme.primary,
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 24),
              if (volumePerWorkout.isNotEmpty) ...[
                const Text(
                  'Top workouts by volume',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 120,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: volumePerWorkout.entries
                        .toList()
                        .map(
                          (e) => Container(
                            width: 160,
                            margin: const EdgeInsets.only(right: 12),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: const Color(0xFF1C1C1E),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment:
                                  MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  e.key,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  '${e.value.toStringAsFixed(0)} kg',
                                  style: const TextStyle(
                                    color: Color(0xFF9E9E9E),
                                    fontSize: 14,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ),
                const SizedBox(height: 24),
              ],
              const Text(
                'Recent sessions',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: ListView.builder(
                  itemCount: value.getSessionHistory().length,
                  itemBuilder: (context, index) {
                    final session = value.getSessionHistory()[
                        value.getSessionHistory().length - 1 - index];
                    final date =
                        DateTime.tryParse(session['date'] as String? ?? '');
                    final volume =
                        (session['totalVolume'] as num?)?.toDouble() ?? 0;
                    final durationSeconds =
                        (session['durationSeconds'] as num?)?.toInt() ?? 0;
                    final minutes = durationSeconds ~/ 60;

                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        session['workoutName'] as String? ?? 'Workout',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        '${date != null ? '${date.year}-${date.month}-${date.day}' : ''} • '
                        '${volume.toStringAsFixed(0)} kg volume • '
                        '${minutes} min',
                        style: const TextStyle(
                          color: Color(0xFF9E9E9E),
                          fontSize: 12,
                        ),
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

    if (!showScaffold) {
      return content;
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Progress'),
        actions: [
          IconButton(
            icon: const Icon(Icons.show_chart_outlined),
            tooltip: 'Exercise trends',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const ExerciseAnalyticsPage(),
                ),
              );
            },
          ),
        ],
      ),
      body: content,
    );
  }
}

class _SummaryTile extends StatelessWidget {
  final String label;
  final String value;

  const _SummaryTile({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            color: Color(0xFF9E9E9E),
          ),
        ),
      ],
    );
  }
}

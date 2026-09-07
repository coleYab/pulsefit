import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:gym_app/data/workout_data.dart';
import 'package:provider/provider.dart';
import 'package:table_calendar/table_calendar.dart';

class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _MuscleBalanceRadarChart extends StatelessWidget {
  final List<Map<String, dynamic>> sessionHistory;

  const _MuscleBalanceRadarChart({required this.sessionHistory});

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    final totals = _computeMuscleTotals(sessionHistory);
    final values = [
      totals['chest'] ?? 0,
      totals['back'] ?? 0,
      totals['legs'] ?? 0,
      totals['arms'] ?? 0,
      totals['core'] ?? 0,
    ];
    final maxValue = values.fold<double>(0, (m, v) => v > m ? v : m);
    final normalized = maxValue <= 0
        ? List<double>.filled(values.length, 0)
        : values.map((v) => v / maxValue).toList();

    return RadarChart(
      RadarChartData(
        radarShape: RadarShape.polygon,
        titleTextStyle: const TextStyle(
          color: Color(0xFF9E9E9E),
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
        getTitle: (index, angle) {
          switch (index) {
            case 0:
              return const RadarChartTitle(text: 'Chest');
            case 1:
              return const RadarChartTitle(text: 'Back');
            case 2:
              return const RadarChartTitle(text: 'Legs');
            case 3:
              return const RadarChartTitle(text: 'Arms');
            case 4:
              return const RadarChartTitle(text: 'Core');
            default:
              return const RadarChartTitle(text: '');
          }
        },
        dataSets: [
          RadarDataSet(
            dataEntries: normalized.map((v) => RadarEntry(value: v)).toList(),
            borderColor: accent,
            borderWidth: 2,
            fillColor: accent.withValues(alpha: 0.25),
            entryRadius: 2,
          ),
        ],
        radarBorderData: const BorderSide(color: Color(0xFF2C2C2E)),
        gridBorderData: const BorderSide(color: Color(0xFF2C2C2E), width: 1),
        tickBorderData: const BorderSide(color: Color(0xFF2C2C2E), width: 1),
        ticksTextStyle: const TextStyle(color: Color(0xFF4F4F4F), fontSize: 10),
        tickCount: 4,
      ),
    );
  }
}

class _OneRmProgressLineChart extends StatelessWidget {
  final List<Map<String, dynamic>> sessionHistory;

  const _OneRmProgressLineChart({required this.sessionHistory});

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;

    final series = _computeOneRmSeries(sessionHistory);
    final bench = series['benchPress'] ?? const <DateTime, double>{};
    final squat = series['squat'] ?? const <DateTime, double>{};
    final deadlift = series['deadlift'] ?? const <DateTime, double>{};

    final allDates = <DateTime>{...bench.keys, ...squat.keys, ...deadlift.keys}.toList()..sort();
    if (allDates.isEmpty) {
      return const Center(
        child: Text(
          'No benchmark lifts logged yet.',
          style: TextStyle(color: Color(0xFF9E9E9E)),
        ),
      );
    }

    final dateToX = <DateTime, double>{};
    for (int i = 0; i < allDates.length; i++) {
      dateToX[allDates[i]] = i.toDouble();
    }

    List<FlSpot> toSpots(Map<DateTime, double> data) {
      final entries = data.entries.toList()..sort((a, b) => a.key.compareTo(b.key));
      return entries.map((e) => FlSpot(dateToX[e.key]!, e.value)).toList();
    }

    final benchSpots = toSpots(bench);
    final squatSpots = toSpots(squat);
    final deadliftSpots = toSpots(deadlift);

    final allYs = [...benchSpots, ...squatSpots, ...deadliftSpots]
        .map((s) => s.y)
        .toList();
    final maxY = allYs.isEmpty ? 100.0 : allYs.reduce((a, b) => a > b ? a : b) * 1.2;

    return Column(
      children: [
        Expanded(
          child: LineChart(
            LineChartData(
              gridData: FlGridData(show: true, drawVerticalLine: false),
              titlesData: FlTitlesData(
                rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 28,
                    interval: (allDates.length / 4).clamp(1, 9999).toDouble(),
                    getTitlesWidget: (value, meta) {
                      final idx = value.round();
                      if (idx < 0 || idx >= allDates.length) {
                        return const SizedBox.shrink();
                      }
                      final dt = allDates[idx];
                      return Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          '${dt.month}/${dt.day}',
                          style: const TextStyle(
                            color: Color(0xFF9E9E9E),
                            fontSize: 10,
                          ),
                        ),
                      );
                    },
                  ),
                ),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 40,
                    getTitlesWidget: (value, meta) {
                      return Text(
                        value.toStringAsFixed(0),
                        style: const TextStyle(
                          color: Color(0xFF9E9E9E),
                          fontSize: 10,
                        ),
                      );
                    },
                  ),
                ),
              ),
              borderData: FlBorderData(show: false),
              minX: 0,
              maxX: (allDates.length - 1).toDouble(),
              minY: 0,
              maxY: maxY,
              lineBarsData: [
                if (benchSpots.isNotEmpty)
                  LineChartBarData(
                    spots: benchSpots,
                    isCurved: true,
                    color: accent,
                    barWidth: 3,
                    dotData: const FlDotData(show: false),
                  ),
                if (squatSpots.isNotEmpty)
                  LineChartBarData(
                    spots: squatSpots,
                    isCurved: true,
                    color: const Color(0xFFB39DDB),
                    barWidth: 3,
                    dotData: const FlDotData(show: false),
                  ),
                if (deadliftSpots.isNotEmpty)
                  LineChartBarData(
                    spots: deadliftSpots,
                    isCurved: true,
                    color: const Color(0xFFFFAB91),
                    barWidth: 3,
                    dotData: const FlDotData(show: false),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 12,
          runSpacing: 6,
          children: [
            _LegendChip(color: accent, label: 'Bench'),
            const _LegendChip(color: Color(0xFFB39DDB), label: 'Squat'),
            const _LegendChip(color: Color(0xFFFFAB91), label: 'Deadlift'),
          ],
        ),
      ],
    );
  }
}

class _LegendChip extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendChip({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E1E),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0xFF2C2C2E)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            height: 8,
            width: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFFF5F5F5),
              fontWeight: FontWeight.w600,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

Map<String, double> _computeMuscleTotals(List<Map<String, dynamic>> sessions) {
  final totals = <String, double>{
    'chest': 0,
    'back': 0,
    'legs': 0,
    'arms': 0,
    'core': 0,
  };

  for (final session in sessions) {
    final exercises = session['exercises'];
    if (exercises is! List) continue;
    for (final ex in exercises) {
      if (ex is! Map) continue;
      final map = Map<String, dynamic>.from(ex);
      final muscle = _normalizeTargetMuscle(map['targetMuscle'] as String?);
      if (muscle == null) continue;
      final volume = _computeVolumeFromSnapshot(map);
      totals[muscle] = (totals[muscle] ?? 0) + volume;
    }
  }
  return totals;
}

double? _parseDoubleFlexible(Object? raw) {
  if (raw == null) return null;
  if (raw is num) return raw.toDouble();
  final s = raw.toString().trim();
  if (s.isEmpty) return null;
  final match = RegExp(r'[-+]?[0-9]*\.?[0-9]+').firstMatch(s);
  if (match == null) return null;
  return double.tryParse(match.group(0)!);
}

int? _parseIntFlexible(Object? raw) {
  if (raw == null) return null;
  if (raw is int) return raw;
  if (raw is num) return raw.toInt();
  final s = raw.toString().trim();
  if (s.isEmpty) return null;
  final match = RegExp(r'[-+]?[0-9]+').firstMatch(s);
  if (match == null) return null;
  return int.tryParse(match.group(0)!);
}

double _computeVolumeFromSnapshot(Map<String, dynamic> ex) {
  final weight = _parseDoubleFlexible(ex['weight']);
  final reps = _parseIntFlexible(ex['reps']);
  final sets = _parseIntFlexible(ex['sets']);
  if (weight == null || reps == null || sets == null) return 0;
  return weight * reps * sets;
}

String? _normalizeTargetMuscle(String? raw) {
  if (raw == null) return null;
  final lower = raw.toLowerCase();

  if (lower.contains('chest') || lower.contains('pector')) return 'chest';
  if (lower.contains('back') || lower.contains('lats') || lower.contains('traps')) {
    return 'back';
  }
  if (lower.trim() == 'legs') return 'legs';
  if (lower.contains('upper legs') ||
      lower.contains('lower legs') ||
      lower.contains('quadriceps') ||
      lower.contains('hamstrings') ||
      lower.contains('glutes') ||
      lower.contains('calves')) {
    return 'legs';
  }
  if (lower.trim() == 'arms') return 'arms';
  if (lower.contains('biceps') ||
      lower.contains('triceps') ||
      lower.contains('forearms') ||
      lower.contains('delts') ||
      lower.contains('shoulders')) {
    return 'arms';
  }
  if (lower.contains('abs') || lower.contains('waist') || lower.contains('core')) {
    return 'core';
  }
  return null;
}

String _inferBenchmarkTypeFromName(String name) {
  final lower = name.toLowerCase();
  if (lower.contains('bench')) return 'benchpress';
  if (lower.contains('chest') && lower.contains('press')) return 'benchpress';
  if (lower.contains('squat')) return 'squat';
  if (lower.contains('deadlift')) return 'deadlift';
  return 'none';
}

Map<String, Map<DateTime, double>> _computeOneRmSeries(
  List<Map<String, dynamic>> sessions,
) {
  final result = <String, Map<DateTime, double>>{
    'benchPress': {},
    'squat': {},
    'deadlift': {},
  };

  for (final session in sessions) {
    final dateString = session['date'] as String?;
    final dt = dateString == null ? null : DateTime.tryParse(dateString);
    if (dt == null) continue;
    final day = DateTime(dt.year, dt.month, dt.day);

    final exercises = session['exercises'];
    if (exercises is! List) continue;

    for (final ex in exercises) {
      if (ex is! Map) continue;
      final map = Map<String, dynamic>.from(ex);
      final btRaw = (map['benchmarkType'] ?? 'none').toString();
      final btFromField = btRaw.toLowerCase();
      final name = (map['name'] as String?) ?? '';
      final inferred = name.trim().isEmpty ? 'none' : _inferBenchmarkTypeFromName(name);
      final bt = (btFromField == 'none' || btFromField.trim().isEmpty)
          ? inferred
          : btFromField;
      if (bt != 'benchpress' && bt != 'squat' && bt != 'deadlift') continue;

      final key = bt == 'benchpress' ? 'benchPress' : bt;

      final weight = _parseDoubleFlexible(map['weight']);
      final reps = _parseIntFlexible(map['reps']);
      if (weight == null || reps == null || reps <= 0) continue;

      // Epley formula (simple, common estimate)
      final oneRm = weight * (1 + reps / 30.0);
      final lift = result[key]!;
      final current = lift[day];
      if (current == null || oneRm > current) {
        lift[day] = oneRm;
      }
    }
  }

  return result;
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  late DateTime _focusedDay;
  DateTime? _selectedDay;

  @override
  void initState() {
    super.initState();
    _focusedDay = DateTime.now();
    _selectedDay = DateTime.now();
  }

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;

    return Consumer<WorkoutData>(
      builder: (context, workoutData, child) {
        final sessionHistory = workoutData.getSessionHistory();
        final today = DateTime.now();

          final Set<DateTime> completedDays = {};
          for (final session in sessionHistory) {
            final dateString = session['date'] as String?;
            if (dateString == null) continue;
            final dt = DateTime.tryParse(dateString);
            if (dt == null) continue;
            completedDays.add(DateTime(dt.year, dt.month, dt.day));
          }

          List<Map<String, dynamic>> sessionsForSelectedDay = [];
          if (_selectedDay != null) {
            sessionsForSelectedDay = sessionHistory.where((session) {
              final dateString = session['date'] as String?;
              if (dateString == null) return false;
              final dt = DateTime.tryParse(dateString);
              if (dt == null) return false;
              final day = DateTime(dt.year, dt.month, dt.day);
              return _isSameDay(day, _selectedDay!);
            }).toList();
          }

        return ListView(
          padding: const EdgeInsets.all(16.0),
          children: [
            SizedBox(
              height: 360,
              child: TableCalendar(
                firstDay: DateTime.utc(today.year - 1, 1, 1),
                lastDay: DateTime.utc(today.year + 1, 12, 31),
                focusedDay: _focusedDay,
                selectedDayPredicate: (day) =>
                    _selectedDay != null && _isSameDay(day, _selectedDay!),
                calendarFormat: CalendarFormat.month,
                onDaySelected: (selectedDay, focusedDay) {
                  setState(() {
                    _selectedDay = selectedDay;
                    _focusedDay = focusedDay;
                  });
                },
                onPageChanged: (focusedDay) {
                  _focusedDay = focusedDay;
                },
                calendarStyle: CalendarStyle(
                  todayDecoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primary,
                    shape: BoxShape.circle,
                  ),
                  todayTextStyle: TextStyle(
                    color: Theme.of(context).colorScheme.onPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                  selectedDecoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primary,
                    shape: BoxShape.circle,
                  ),
                  selectedTextStyle: TextStyle(
                    color: Theme.of(context).colorScheme.onPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                  outsideTextStyle: TextStyle(
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withValues(alpha: 0.35),
                  ),
                  weekendTextStyle: TextStyle(
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withValues(alpha: 0.8),
                  ),
                  defaultTextStyle: TextStyle(
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withValues(alpha: 0.8),
                  ),
                ),
                calendarBuilders: CalendarBuilders(
                  markerBuilder: (context, day, events) {
                    final date = DateTime(day.year, day.month, day.day);
                    if (completedDays.contains(date)) {
                      return Padding(
                        padding: const EdgeInsets.only(top: 2.0),
                        child: Icon(
                          Icons.check_circle,
                          size: 12,
                          color: accent,
                        ),
                      );
                    }

                    return const SizedBox.shrink();
                  },
                ),
              ),
            ),
            const SizedBox(height: 16),
            _buildSummarySection(_selectedDay, sessionsForSelectedDay),
            const SizedBox(height: 18),
            Text(
              'Muscle balance',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 220,
              child: _MuscleBalanceRadarChart(sessionHistory: sessionHistory),
            ),
            const SizedBox(height: 18),
            Text(
              '1RM progress',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 220,
              child: _OneRmProgressLineChart(sessionHistory: sessionHistory),
            ),
            const SizedBox(height: 18),
            Text(
              'Weekly volume (kg)',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 160,
              child: _WeeklyVolumeLineChart(sessionHistory: sessionHistory),
            ),
          ],
        );
      },
    );
  }

  static bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  Widget _buildSummarySection(
    DateTime? selectedDay,
    List<Map<String, dynamic>> sessionsForDay,
  ) {
    if (selectedDay == null) {
      return const SizedBox.shrink();
    }

    final String dateLabel =
        '${selectedDay.year}-${selectedDay.month.toString().padLeft(2, '0')}-${selectedDay.day.toString().padLeft(2, '0')}';

    if (sessionsForDay.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            dateLabel,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurface,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'No workout logged.',
            style: TextStyle(
              color: Color(0xFF9E9E9E),
              fontSize: 13,
            ),
          ),
        ],
      );
    }

    int totalSessions = sessionsForDay.length;
    double totalVolume = 0;
    int totalMinutes = 0;
    for (final session in sessionsForDay) {
      totalVolume += (session['totalVolume'] as num?)?.toDouble() ?? 0;
      final durationSeconds = (session['durationSeconds'] as num?)?.toInt() ?? 0;
      totalMinutes += durationSeconds ~/ 60;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          dateLabel,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          '$totalSessions session(s) • ${totalVolume.toStringAsFixed(0)} kg • ~$totalMinutes min',
          style: const TextStyle(
            color: Color(0xFF9E9E9E),
            fontSize: 13,
          ),
        ),
      ],
    );
  }
}

class _WeeklyVolumeLineChart extends StatelessWidget {
  final List<Map<String, dynamic>> sessionHistory;

  const _WeeklyVolumeLineChart({required this.sessionHistory});

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    final Map<DateTime, double> weeklyVolume = {};

    for (final session in sessionHistory) {
      final dateString = session['date'] as String?;
      if (dateString == null) continue;
      final dt = DateTime.tryParse(dateString);
      if (dt == null) continue;

      final weekStart = _weekStart(dt);
      final volumeFromSession = (session['totalVolume'] as num?)?.toDouble() ?? 0;
      var volume = volumeFromSession;
      if (volume <= 0) {
        final exercises = session['exercises'];
        if (exercises is List) {
          volume = exercises
              .whereType<Map>()
              .map((e) => _computeVolumeFromSnapshot(Map<String, dynamic>.from(e)))
              .fold<double>(0, (a, b) => a + b);
        }
      }
      weeklyVolume.update(weekStart, (v) => v + volume, ifAbsent: () => volume);
    }

    final weeks = weeklyVolume.keys.toList()..sort();
    if (weeks.isEmpty) {
      return const Center(
        child: Text(
          'No data yet. Complete a workout to see your weekly volume.',
          style: TextStyle(color: Color(0xFF9E9E9E)),
        ),
      );
    }

    // Keep only the last 8 weeks for readability
    final visibleWeeks = weeks.length > 8 ? weeks.sublist(weeks.length - 8) : weeks;

    final spots = <FlSpot>[];
    for (int i = 0; i < visibleWeeks.length; i++) {
      final w = visibleWeeks[i];
      final volume = weeklyVolume[w] ?? 0;
      spots.add(FlSpot(i.toDouble(), volume));
    }

    final maxVolume = spots.map((s) => s.y).fold<double>(0, (p, v) => v > p ? v : p);

    return LineChart(
      LineChartData(
        gridData: const FlGridData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (value, meta) {
                final index = value.toInt();
                if (index < 0 || index >= visibleWeeks.length) {
                  return const SizedBox.shrink();
                }
                final week = visibleWeeks[index];
                final label = '${week.month}/${week.day}';
                return Padding(
                  padding: const EdgeInsets.only(top: 4.0),
                  child: Text(
                    label,
                    style: const TextStyle(
                      fontSize: 10,
                      color: Color(0xFF9E9E9E),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        minY: 0,
        maxY: maxVolume == 0 ? 10 : maxVolume * 1.2,
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: true,
            color: accent,
            barWidth: 3,
            dotData: const FlDotData(show: false),
          ),
        ],
      ),
    );
  }

  DateTime _weekStart(DateTime dt) {
    final int weekday = dt.weekday; // 1=Mon..7=Sun
    return DateTime(dt.year, dt.month, dt.day).subtract(Duration(days: weekday - 1));
  }
}

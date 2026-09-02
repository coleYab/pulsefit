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

        return Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 2,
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
                      color: accent,
                      shape: BoxShape.circle,
                    ),
                    todayTextStyle: const TextStyle(color: Colors.white),
                    selectedDecoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                    selectedTextStyle: const TextStyle(color: Colors.black),
                    outsideTextStyle: const TextStyle(color: Color(0xFF6B6B6B)),
                    weekendTextStyle: const TextStyle(color: Colors.white),
                    defaultTextStyle: const TextStyle(color: Colors.white),
                  ),
                  calendarBuilders: CalendarBuilders(
                    markerBuilder: (context, day, events) {
                      final date = DateTime(day.year, day.month, day.day);
                      if (date.isAfter(
                          DateTime(today.year, today.month, today.day))) {
                        return const Align(
                          alignment: Alignment.bottomCenter,
                          child: Icon(
                            Icons.circle,
                            size: 6,
                            color: Color(0xFF4F4F4F),
                          ),
                        );
                      }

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

                      return const Align(
                        alignment: Alignment.bottomCenter,
                        child: Icon(
                          Icons.circle,
                          size: 8,
                          color: Colors.redAccent,
                        ),
                      );
                    },
                  ),
                ),
              ),
              const SizedBox(height: 16),
              _buildSummarySection(_selectedDay, sessionsForSelectedDay),
              const SizedBox(height: 16),
              const Text(
                'Weekly volume (kg)',
                style: TextStyle(
                  color: Colors.white,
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
          ),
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
            style: const TextStyle(
              color: Colors.white,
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
          style: const TextStyle(
            color: Colors.white,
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
    final now = DateTime.now();
    final Map<DateTime, double> weeklyVolume = {};

    for (final session in sessionHistory) {
      final dateString = session['date'] as String?;
      if (dateString == null) continue;
      final dt = DateTime.tryParse(dateString);
      if (dt == null) continue;

      final weekStart = _weekStart(dt);
      final volume = (session['totalVolume'] as num?)?.toDouble() ?? 0;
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

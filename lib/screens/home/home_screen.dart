import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gym_app/data/app_settings_repository.dart';
import 'package:gym_app/core/navigation/navigation_controller.dart';
import 'package:gym_app/data/plan_schedule.dart';
import 'package:gym_app/data/plan_schedule_repository.dart';
import 'package:gym_app/data/workout_data.dart';
import 'package:gym_app/data/workout_plan.dart';
import 'package:gym_app/data/workout_plan_repository.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:gym_app/pages/workout_page.dart';
import 'package:gym_app/pages/session_summary_page.dart';
import 'package:gym_app/screens/workout/plan_schedule_sheet.dart';
import 'package:health/health.dart';
import 'package:provider/provider.dart';
import 'package:gym_app/models/exercise.dart' as workout_models;

import 'widgets/daily_activity_section.dart';
import 'widgets/home_header.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _BmiCard extends StatefulWidget {
  const _BmiCard();

  @override
  State<_BmiCard> createState() => _BmiCardState();
}

class _BmiCardState extends State<_BmiCard> {
  Stream<Map<String, double?>?> _heightWeightStream() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return const Stream.empty();
    return FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .snapshots()
        .map((doc) {
      if (!doc.exists) return null;
      final data = doc.data();
      if (data == null) return null;

      double? toDouble(Object? raw) {
        if (raw == null) return null;
        if (raw is num) return raw.toDouble();
        final s = raw.toString().trim();
        if (s.isEmpty) return null;
        return double.tryParse(s);
      }

      return {
        'height': toDouble(data['height']),
        'weight': toDouble(data['weight']),
      };
    });
  }

  Map<String, double?>? _loadHeightWeightFromSnapshot(
    Map<String, double?>? data,
  ) {
    double? toDouble(Object? raw) {
      if (raw == null) return null;
      if (raw is num) return raw.toDouble();
      final s = raw.toString().trim();
      if (s.isEmpty) return null;
      return double.tryParse(s);
    }

    return {
      'height': toDouble(data?['height']),
      'weight': toDouble(data?['weight']),
    };
  }

  double? _computeBmi({required double? height, required double? weight}) {
    if (height == null || weight == null) return null;
    if (height <= 0 || weight <= 0) return null;

    final meters = height > 3 ? (height / 100.0) : height;
    if (meters <= 0) return null;
    return weight / (meters * meters);
  }

  String _bmiLabel(double bmi) {
    if (bmi < 18.5) return 'You are underweight';
    if (bmi < 25) return 'You have a normal weight';
    if (bmi < 30) return 'You are overweight';
    return 'You are obese';
  }

  List<PieChartSectionData> _sections({required double value}) {
    final clamped = value.clamp(0.0, 40.0);
    final percent = (clamped / 40.0) * 100.0;
    final rest = 100.0 - percent;

    final bmiText = value.toStringAsFixed(1);

    return <PieChartSectionData>[
      PieChartSectionData(
        color: const Color(0xFFC58BFF),
        value: percent,
        title: '',
        radius: 52,
        badgeWidget: Text(
          bmiText,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
        badgePositionPercentageOffset: 0.62,
      ),
      PieChartSectionData(
        color: const Color(0xFFEFF3FF),
        value: rest,
        title: '',
        radius: 44,
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context).size;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final bgStart = isDark
        ? theme.colorScheme.surfaceContainerHighest
        : const Color(0xFF9DBBFF);
    final bgEnd = isDark
        ? theme.colorScheme.surfaceContainerHigh
        : const Color(0xFF8DA9FF);
    final buttonBg = isDark
        ? theme.colorScheme.primary.withValues(alpha: 0.20)
        : const Color(0xFFEEA4D6);
    final buttonFg = isDark ? theme.colorScheme.onSurface : Colors.white;

    return StreamBuilder<Map<String, double?>?>(
      stream: _heightWeightStream(),
      builder: (context, snapshot) {
        final height = snapshot.data?['height'];
        final weight = snapshot.data?['weight'];
        final bmi = _computeBmi(height: height, weight: weight);

        final status = (bmi == null)
            ? 'Please fill your height and weight first'
            : _bmiLabel(bmi);

        return Container(
          height: media.width * 0.4,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                bgStart,
                bgEnd,
              ],
            ),
            borderRadius: BorderRadius.circular(media.width * 0.075),
            border: isDark
                ? Border.all(
                    color:
                        theme.colorScheme.onSurface.withValues(alpha: 0.08),
                  )
                : null,
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Image.asset(
                'assets/img/bg_dots.png',
                height: media.width * 0.4,
                width: double.maxFinite,
                fit: BoxFit.fitHeight,
                color: Colors.white.withValues(alpha: 0.12),
                colorBlendMode: BlendMode.srcATop,
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 25, horizontal: 25),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'BMI (Body Mass Index)',
                            style: TextStyle(
                              color: isDark
                                  ? theme.colorScheme.onSurface
                                  : Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            status,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: isDark
                                  ? theme.colorScheme.onSurface
                                      .withValues(alpha: 0.70)
                                  : Colors.white.withValues(alpha: 0.7),
                              fontSize: 12,
                            ),
                          ),
                          SizedBox(height: media.width * 0.05),
                          SizedBox(
                            width: 120,
                            height: 35,
                            child: FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: buttonBg,
                                foregroundColor: buttonFg,
                                padding: const EdgeInsets.symmetric(horizontal: 14),
                                textStyle: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(25),
                                ),
                              ),
                              onPressed: () {
                                context.read<NavigationController>().setIndex(3);
                              },
                              child: const Text('View More'),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    AspectRatio(
                      aspectRatio: 1,
                      child: (bmi == null)
                          ? const SizedBox.shrink()
                          : PieChart(
                              PieChartData(
                                pieTouchData: PieTouchData(
                                  touchCallback: (event, response) {},
                                ),
                                startDegreeOffset: 250,
                                borderData: FlBorderData(show: false),
                                sectionsSpace: 1,
                                centerSpaceRadius: 0,
                                sections: _sections(value: bmi),
                              ),
                            ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ActivityProgressCard extends StatefulWidget {
  final WorkoutData workoutData;

  const _ActivityProgressCard({
    super.key,
    required this.workoutData,
  });

  @override
  State<_ActivityProgressCard> createState() => _ActivityProgressCardState();
}

class _ActivityProgressCardState extends State<_ActivityProgressCard>
    with WidgetsBindingObserver {
  final Health _health = Health();
  final AppSettingsRepository _settingsRepository = AppSettingsRepository();
  final List<int> _showingTooltipOnSpots = [0];
  final List<int> _showingWorkoutTooltipOnSpots = [6];
  bool _configured = false;
  bool _loadingDistance = true;
  String? _distanceError;
  List<FlSpot> _distanceSpots = List<FlSpot>.generate(
    24,
    (i) => FlSpot(i.toDouble(), 0),
  );
  List<int> _stepsByHour = List<int>.filled(24, 0);
  int _peakHour = 0;
  double _peakKm = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadDistanceDataForToday();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _loadDistanceDataForToday();
    }
  }

  double? _healthValueToDouble(HealthValue value) {
    if (value is NumericHealthValue) {
      return value.numericValue.toDouble();
    }
    return double.tryParse(value.toString());
  }

  Future<bool> _ensureHealthConnectReady() async {
    if (kIsWeb || Theme.of(context).platform != TargetPlatform.android) {
      return true;
    }
    final status = await _health.getHealthConnectSdkStatus();
    return status == HealthConnectSdkStatus.sdkAvailable;
  }

  Future<void> _loadDistanceDataForToday() async {
    if (!mounted) return;
    setState(() {
      _loadingDistance = true;
      _distanceError = null;
    });

    final now = DateTime.now();
    final dayStart = DateTime(now.year, now.month, now.day);
    final dayEnd = now;
    final distanceMetersByHour = List<double>.filled(24, 0);
    final stepsByHour = List<int>.filled(24, 0);

    try {
      final enabled = await _settingsRepository.getHealthSyncEnabled();
      if (!mounted) return;
      if (!enabled) {
        setState(() {
          _distanceSpots = List<FlSpot>.generate(
            24,
            (i) => FlSpot(i.toDouble(), 0),
          );
          _stepsByHour = stepsByHour;
          _peakHour = 0;
          _peakKm = 0;
          _loadingDistance = false;
        });
        return;
      }

      if (!_configured) {
        await _health.configure();
        _configured = true;
      }

      final hcReady = await _ensureHealthConnectReady();
      if (!hcReady) {
        setState(() {
          _distanceError = 'Install or update Health Connect to load distance.';
          _loadingDistance = false;
        });
        return;
      }

      final read = HealthDataAccess.READ;
      final hasStepsPerm = await _health.hasPermissions(
            const [HealthDataType.STEPS],
            permissions: [read],
          ) ??
          false;
      final hasDistanceDeltaPerm = await _health.hasPermissions(
            const [HealthDataType.DISTANCE_DELTA],
            permissions: [read],
          ) ??
          false;
      final hasWalkRunDistancePerm = await _health.hasPermissions(
            const [HealthDataType.DISTANCE_WALKING_RUNNING],
            permissions: [read],
          ) ??
          false;

      if (!hasStepsPerm || (!hasDistanceDeltaPerm && !hasWalkRunDistancePerm)) {
        setState(() {
          _distanceError =
              'Health data access is not granted. Enable it in Profile > Health App Sync.';
          _loadingDistance = false;
        });
        return;
      }

      final distanceTypes = hasDistanceDeltaPerm
          ? const [HealthDataType.DISTANCE_DELTA]
          : const [
              HealthDataType.DISTANCE_WALKING_RUNNING,
              HealthDataType.DISTANCE_CYCLING,
              HealthDataType.DISTANCE_SWIMMING,
            ];

      final distancePoints = await _health.getHealthDataFromTypes(
        startTime: dayStart,
        endTime: dayEnd,
        types: distanceTypes,
      );
      final stepPoints = await _health.getHealthDataFromTypes(
        startTime: dayStart,
        endTime: dayEnd,
        types: const [HealthDataType.STEPS],
      );

      for (final p in distancePoints) {
        final meters = _healthValueToDouble(p.value);
        if (meters == null || meters <= 0) continue;
        final hour = p.dateFrom.toLocal().hour.clamp(0, 23);
        distanceMetersByHour[hour] += meters;
      }
      for (final p in stepPoints) {
        final count = _healthValueToDouble(p.value);
        if (count == null || count <= 0) continue;
        final hour = p.dateFrom.toLocal().hour.clamp(0, 23);
        stepsByHour[hour] += count.round();
      }

      final spots = List<FlSpot>.generate(24, (i) {
        final km = distanceMetersByHour[i] / 1000.0;
        return FlSpot(i.toDouble(), km);
      });

      int peakHour = 0;
      double peakKm = 0;
      for (int i = 0; i < spots.length; i++) {
        if (spots[i].y > peakKm) {
          peakKm = spots[i].y;
          peakHour = i;
        }
      }

      setState(() {
        _distanceSpots = spots;
        _stepsByHour = stepsByHour;
        _peakHour = peakHour;
        _peakKm = peakKm;
        _showingTooltipOnSpots
          ..clear()
          ..add(peakHour);
        _loadingDistance = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _distanceError = 'Unable to load distance data right now.';
        _loadingDistance = false;
      });
    }
  }

  double _selectedDistanceKm() {
    if (_showingTooltipOnSpots.isEmpty) return 0;
    final idx = _showingTooltipOnSpots.first;
    if (idx < 0 || idx >= _distanceSpots.length) return 0;
    return _distanceSpots[idx].y;
  }

  int _selectedHourSteps() {
    if (_showingTooltipOnSpots.isEmpty) return 0;
    final idx = _showingTooltipOnSpots.first;
    if (idx < 0 || idx >= _stepsByHour.length) return 0;
    return _stepsByHour[idx];
  }

  bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  List<FlSpot> _workoutDurationSpots() {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day).subtract(
      const Duration(days: 6),
    );

    final secondsByDay = <DateTime, int>{
      for (int i = 0; i < 7; i++)
        DateTime(start.year, start.month, start.day).add(Duration(days: i)): 0,
    };

    for (final session in widget.workoutData.sessionHistory) {
      final dateString = session['date'] as String?;
      if (dateString == null) continue;
      final dt = DateTime.tryParse(dateString);
      if (dt == null) continue;

      for (final day in secondsByDay.keys) {
        if (!_isSameDay(dt, day)) continue;
        secondsByDay[day] =
            (secondsByDay[day] ?? 0) + ((session['durationSeconds'] as num?)?.toInt() ?? 0);
        break;
      }
    }

    final days = secondsByDay.keys.toList()..sort();
    return List<FlSpot>.generate(days.length, (i) {
      final seconds = secondsByDay[days[i]] ?? 0;
      final minutes = seconds / 60.0;
      return FlSpot(i.toDouble(), minutes);
    });
  }

  int _selectedWorkoutMinutes(List<FlSpot> spots) {
    if (_showingWorkoutTooltipOnSpots.isEmpty) return 0;
    final idx = _showingWorkoutTooltipOnSpots.first;
    if (idx < 0 || idx >= spots.length) return 0;
    return spots[idx].y.round();
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context).size;
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    final onSurface = theme.colorScheme.onSurface;

    final lineBarsData = [
      LineChartBarData(
        showingIndicators: _showingTooltipOnSpots,
        spots: _distanceSpots,
        isCurved: false,
        barWidth: 3,
        belowBarData: BarAreaData(
          show: true,
          gradient: LinearGradient(
            colors: [
              accent.withAlpha(85),
              accent.withAlpha(15),
            ],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        dotData: const FlDotData(show: false),
        gradient: LinearGradient(
          colors: [
            accent.withAlpha(230),
            accent,
          ],
        ),
      ),
    ];

    final tooltipsOnBar = lineBarsData[0];
    final selectedDistanceKm = _selectedDistanceKm();
    final selectedHourSteps = _selectedHourSteps();
    final selectedHour = _showingTooltipOnSpots.isEmpty
        ? DateTime.now().hour
        : _showingTooltipOnSpots.first.clamp(0, 23);
    final peakLabel =
        '${_peakHour.toString().padLeft(2, '0')}:00 • ${_peakKm.toStringAsFixed(2)} km';
    final double maxDistanceY = _distanceSpots.isEmpty
        ? 1
        : (_distanceSpots
                    .map((e) => e.y)
                    .reduce((a, b) => a > b ? a : b) +
                0.5)
            .clamp(1, 30);

    final workoutSpots = _workoutDurationSpots();
    final workoutMinutes = _selectedWorkoutMinutes(workoutSpots);
    final double maxWorkoutY = workoutSpots.isEmpty
        ? 60
        : (workoutSpots.map((e) => e.y).reduce((a, b) => a > b ? a : b) + 10)
            .clamp(30, 240);

    return Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(25),
          child: Container(
            height: media.width * 0.42,
            width: double.maxFinite,
            decoration: BoxDecoration(
              color: theme.cardColor,
              borderRadius: BorderRadius.circular(25),
              border: Border.all(
                color: theme.dividerColor.withValues(alpha: 0.65),
              ),
            ),
            child: Stack(
              alignment: Alignment.topLeft,
              children: [
                Padding(
                  padding:
                      const EdgeInsets.symmetric(vertical: 20, horizontal: 20),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Activity Progress',
                        style: TextStyle(
                          color: onSurface,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Distance (24h)',
                        style: TextStyle(
                          color: onSurface.withValues(alpha: 0.75),
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      ShaderMask(
                        blendMode: BlendMode.srcIn,
                        shaderCallback: (bounds) {
                          return LinearGradient(
                            colors: [
                              accent.withAlpha(230),
                              accent,
                            ],
                            begin: Alignment.centerLeft,
                            end: Alignment.centerRight,
                          ).createShader(
                            Rect.fromLTRB(0, 0, bounds.width, bounds.height),
                          );
                        },
                        child: Text(
                          _loadingDistance
                              ? 'Loading...'
                              : '${selectedDistanceKm.toStringAsFixed(2)} km',
                          style: TextStyle(
                            color: Colors.white.withAlpha(180),
                            fontWeight: FontWeight.w800,
                            fontSize: 18,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _loadingDistance
                            ? 'Reading Samsung Health via Health Connect'
                            : (_distanceError != null
                                ? _distanceError!
                                : 'Peak: $peakLabel'),
                        style: TextStyle(
                          color: onSurface.withValues(alpha: 0.65),
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: LineChart(
                    LineChartData(
                      showingTooltipIndicators:
                          _showingTooltipOnSpots.map((index) {
                        return ShowingTooltipIndicators([
                          LineBarSpot(
                            tooltipsOnBar,
                            lineBarsData.indexOf(tooltipsOnBar),
                            tooltipsOnBar.spots[index],
                          ),
                        ]);
                      }).toList(),
                      lineTouchData: LineTouchData(
                        enabled: true,
                        handleBuiltInTouches: false,
                        touchCallback:
                            (FlTouchEvent event, LineTouchResponse? response) {
                          if (response == null || response.lineBarSpots == null) {
                            return;
                          }
                          if (event is FlTapUpEvent) {
                            final spotIndex =
                                response.lineBarSpots!.first.spotIndex;
                            setState(() {
                              _showingTooltipOnSpots
                                ..clear()
                                ..add(spotIndex);
                            });
                          }
                        },
                        mouseCursorResolver:
                            (FlTouchEvent event, LineTouchResponse? response) {
                          if (response == null || response.lineBarSpots == null) {
                            return SystemMouseCursors.basic;
                          }
                          return SystemMouseCursors.click;
                        },
                        getTouchedSpotIndicator: (LineChartBarData barData,
                            List<int> spotIndexes) {
                          return spotIndexes.map((index) {
                            return TouchedSpotIndicatorData(
                              FlLine(
                                color: Colors.transparent,
                              ),
                              FlDotData(
                                show: true,
                                getDotPainter:
                                    (spot, percent, barData, index) =>
                                        FlDotCirclePainter(
                                  radius: 3,
                                  color: Colors.white,
                                  strokeWidth: 3,
                                  strokeColor: accent,
                                ),
                              ),
                            );
                          }).toList();
                        },
                        touchTooltipData: LineTouchTooltipData(
                          getTooltipColor: (touchedSpot) => accent,
                          getTooltipItems: (List<LineBarSpot> lineBarsSpot) {
                            return lineBarsSpot.map((lineBarSpot) {
                              return LineTooltipItem(
                                '${lineBarSpot.x.toInt().toString().padLeft(2, '0')}:00\n${_stepsByHour[lineBarSpot.x.toInt()].toString()} steps',
                                const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              );
                            }).toList();
                          },
                        ),
                      ),
                      lineBarsData: lineBarsData,
                      minY: 0,
                      maxY: maxDistanceY,
                      titlesData: const FlTitlesData(show: false),
                      gridData: const FlGridData(show: false),
                      borderData: FlBorderData(
                        show: true,
                        border: Border.all(color: Colors.transparent),
                      ),
                    ),
                  ),
                ),
                if (!_loadingDistance)
                  Positioned(
                    right: 16,
                    top: 16,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primary.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color:
                              theme.colorScheme.primary.withValues(alpha: 0.28),
                        ),
                      ),
                      child: Text(
                        '${selectedHour.toString().padLeft(2, '0')}:00 • $selectedHourSteps steps',
                        style: TextStyle(
                          color: theme.colorScheme.primary,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(25),
          child: Container(
            height: media.width * 0.38,
            width: double.maxFinite,
            decoration: BoxDecoration(
              color: theme.cardColor,
              borderRadius: BorderRadius.circular(25),
              border: Border.all(
                color: theme.dividerColor.withValues(alpha: 0.65),
              ),
            ),
            child: Stack(
              alignment: Alignment.topLeft,
              children: [
                Padding(
                  padding:
                      const EdgeInsets.symmetric(vertical: 18, horizontal: 20),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Workout Progress',
                        style: TextStyle(
                          color: onSurface,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Duration',
                        style: TextStyle(
                          color: onSurface.withValues(alpha: 0.75),
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      ShaderMask(
                        blendMode: BlendMode.srcIn,
                        shaderCallback: (bounds) {
                          return LinearGradient(
                            colors: [
                              accent.withAlpha(230),
                              accent,
                            ],
                            begin: Alignment.centerLeft,
                            end: Alignment.centerRight,
                          ).createShader(
                            Rect.fromLTRB(0, 0, bounds.width, bounds.height),
                          );
                        },
                        child: Text(
                          '$workoutMinutes min',
                          style: TextStyle(
                            color: Colors.white.withAlpha(180),
                            fontWeight: FontWeight.w800,
                            fontSize: 18,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: LineChart(
                    LineChartData(
                      showingTooltipIndicators:
                          _showingWorkoutTooltipOnSpots.map((index) {
                        return ShowingTooltipIndicators([
                          LineBarSpot(
                            tooltipsOnBar,
                            0,
                            workoutSpots[index],
                          ),
                        ]);
                      }).toList(),
                      lineTouchData: LineTouchData(
                        enabled: true,
                        handleBuiltInTouches: false,
                        touchCallback:
                            (FlTouchEvent event, LineTouchResponse? response) {
                          if (response == null || response.lineBarSpots == null) {
                            return;
                          }
                          if (event is FlTapUpEvent) {
                            final spotIndex =
                                response.lineBarSpots!.first.spotIndex;
                            setState(() {
                              _showingWorkoutTooltipOnSpots
                                ..clear()
                                ..add(spotIndex);
                            });
                          }
                        },
                        getTouchedSpotIndicator: (LineChartBarData barData,
                            List<int> spotIndexes) {
                          return spotIndexes.map((index) {
                            return TouchedSpotIndicatorData(
                              FlLine(
                                color: Colors.transparent,
                              ),
                              FlDotData(
                                show: true,
                                getDotPainter:
                                    (spot, percent, barData, index) =>
                                        FlDotCirclePainter(
                                  radius: 3,
                                  color: Colors.white,
                                  strokeWidth: 3,
                                  strokeColor: accent,
                                ),
                              ),
                            );
                          }).toList();
                        },
                        touchTooltipData: LineTouchTooltipData(
                          getTooltipColor: (touchedSpot) => accent,
                          getTooltipItems: (List<LineBarSpot> lineBarsSpot) {
                            return lineBarsSpot.map((lineBarSpot) {
                              return LineTooltipItem(
                                '${lineBarSpot.y.toInt()} min',
                                const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              );
                            }).toList();
                          },
                        ),
                      ),
                      lineBarsData: [
                        LineChartBarData(
                          showingIndicators: _showingWorkoutTooltipOnSpots,
                          spots: workoutSpots,
                          isCurved: false,
                          barWidth: 3,
                          belowBarData: BarAreaData(
                            show: true,
                            gradient: LinearGradient(
                              colors: [
                                accent.withAlpha(65),
                                accent.withAlpha(10),
                              ],
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                            ),
                          ),
                          dotData: const FlDotData(show: false),
                          gradient: LinearGradient(
                            colors: [
                              accent.withAlpha(230),
                              accent,
                            ],
                          ),
                        ),
                      ],
                      minY: 0,
                      maxY: maxWorkoutY,
                      titlesData: const FlTitlesData(show: false),
                      gridData: const FlGridData(show: false),
                      borderData: FlBorderData(
                        show: true,
                        border: Border.all(color: Colors.transparent),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _HeroScheduledList extends StatelessWidget {
  final String subtitle;
  final List<_ScheduledPlanForWeekday> items;
  final WorkoutData workoutData;
  final DateTime selectedDate;
  final void Function(WorkoutPlan plan) onSchedule;
  final void Function(WorkoutPlan plan) onStart;
  final void Function(WorkoutPlan plan) onReview;

  const _HeroScheduledList({
    super.key,
    required this.subtitle,
    required this.items,
    required this.workoutData,
    required this.selectedDate,
    required this.onSchedule,
    required this.onStart,
    required this.onReview,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final item in items) ...[
          _HeroScheduledSingle(
            subtitle: subtitle,
            item: item,
            workoutData: workoutData,
            selectedDate: selectedDate,
            onSchedule: () => onSchedule(item.plan),
            onStart: () => onStart(item.plan),
            onReview: () => onReview(item.plan),
          ),
          const SizedBox(height: 12),
        ],
      ],
    );
  }
}

class _HeroScheduledSingle extends StatelessWidget {
  final String subtitle;
  final _ScheduledPlanForWeekday item;
  final WorkoutData workoutData;
  final DateTime selectedDate;
  final VoidCallback onSchedule;
  final VoidCallback onStart;
  final VoidCallback onReview;

  const _HeroScheduledSingle({
    super.key,
    required this.subtitle,
    required this.item,
    required this.workoutData,
    required this.selectedDate,
    required this.onSchedule,
    required this.onStart,
    required this.onReview,
  });

  @override
  Widget build(BuildContext context) {
    final time = TimeOfDay(
      hour: item.schedule.hour,
      minute: item.schedule.minute,
    ).format(context);
    final accent = Theme.of(context).colorScheme.primary;
    final completed = workoutData.isWorkoutCompletedOnDate(
      item.plan.name,
      selectedDate,
    );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            const Color(0xFF1C1C1E),
            accent.withAlpha(28),
          ],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: accent.withAlpha(30),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  subtitle,
                  style: TextStyle(
                    color: accent,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ),
              if (completed) ...[
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFF34D399).withAlpha(28),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Text(
                    'Completed',
                    style: TextStyle(
                      color: Color(0xFF34D399),
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),
          Text(
            item.plan.name,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Scheduled • $time',
            style: const TextStyle(
              color: Color(0xFF9E9E9E),
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${item.plan.uniqueExerciseCount} exercises',
            style: const TextStyle(
              color: Color(0xFF9E9E9E),
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: onSchedule,
                  child: const Text('Schedule'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  onPressed: completed ? onReview : onStart,
                  child: Text(completed ? 'Review' : 'Start'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HomeScreenState extends State<HomeScreen> {
  final WorkoutPlanRepository _planRepository = WorkoutPlanRepository();
  final PlanScheduleRepository _scheduleRepository = PlanScheduleRepository();
  Future<ValueListenable<Box>>? _plansListenableFuture;
  Future<ValueListenable<Box>>? _schedulesListenableFuture;
  late DateTime _selectedDate;

  static const String _settingsBoxName = 'settings_box';
  String _profileImageKeyForUid(String uid) => 'profile_image_path_$uid';

  void _reviewPlanFromHome(
    WorkoutPlan plan, {
    required WorkoutData workoutData,
    required DateTime date,
  }) {
    final session = workoutData.latestSessionForWorkoutOnDate(plan.name, date);
    if (session == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No session found to review.')),
      );
      return;
    }

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SessionSummaryPage(
          workoutName: session['workoutName'] as String? ?? plan.name,
          durationSeconds: (session['durationSeconds'] as num?)?.toInt() ?? 0,
          totalVolume: (session['totalVolume'] as num?)?.toDouble() ?? 0,
          totalExercises: (session['totalExercises'] as num?)?.toInt() ?? 0,
          completedExercises:
              (session['completedExercises'] as num?)?.toInt() ?? 0,
        ),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _plansListenableFuture = _planRepository.plansListenable();
    _schedulesListenableFuture = _scheduleRepository.schedulesListenable();

    final now = DateTime.now();
    _selectedDate = DateTime(now.year, now.month, now.day);

  }

  Future<void> _openScheduleSheetForPlan(WorkoutPlan plan) async {
    final existing = await _scheduleRepository.getSchedule(plan.id);
    final today = DateTime.now();
    final todayDate = DateTime(today.year, today.month, today.day);

    final initialRepeat = existing?.repeat ?? 'weekly';
    final initialDate = existing?.date == null
        ? todayDate
        : DateTime.tryParse(existing!.date!);
    final initialWeekdays = existing?.weekdays.toSet() ?? <int>{today.weekday};
    final initialTime = TimeOfDay(
      hour: existing?.hour ?? 8,
      minute: existing?.minute ?? 0,
    );
    final initialSendReminder = existing?.sendReminder ?? true;
    final initialReminderMinutesBefore = existing?.reminderMinutesBefore ?? 0;

    if (!mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1C1C1E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return PlanScheduleSheet(
          planName: plan.name,
          initialRepeat: initialRepeat,
          initialDate: initialDate,
          initialWeekdays: initialWeekdays,
          initialTime: initialTime,
          initialSendReminder: initialSendReminder,
          initialReminderMinutesBefore: initialReminderMinutesBefore,
          onSave: ({
            required String repeat,
            required DateTime? date,
            required Set<int> weekdays,
            required TimeOfDay time,
            required bool sendReminder,
            required int reminderMinutesBefore,
          }) async {
            final dateStr = date == null
                ? null
                : '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

            final schedule = PlanSchedule(
              planId: plan.id,
              repeat: repeat,
              date: dateStr,
              weekdays: weekdays.toList()..sort(),
              hour: time.hour,
              minute: time.minute,
              sendReminder: sendReminder,
              reminderMinutesBefore: reminderMinutesBefore,
            );
            await _scheduleRepository.saveSchedule(
              schedule,
              planName: plan.name,
              hasExercises: plan.exercises.isNotEmpty,
            );
          },
          onRemove: existing == null
              ? null
              : () async {
                  await _scheduleRepository.deleteSchedule(plan.id);
                },
        );
      },
    );
  }

  Future<void> _startPlanFromHome(WorkoutPlan plan, {DateTime? sessionDate}) async {
    final workoutData = context.read<WorkoutData>();
    final latest = await _planRepository.getPlanById(plan.id);
    if (!mounted) return;

    final effectivePlan = latest ?? plan;
    final workoutName = effectivePlan.name;

    final exercises = <workout_models.Exercise>[];
    for (final ex in effectivePlan.exercises) {
      exercises.add(
        workout_models.Exercise(
          id: ex.exerciseId.trim().isNotEmpty
              ? ex.exerciseId.trim()
              : '${workoutName}_${ex.exerciseName}',
          name: ex.exerciseName,
          weight: ex.weight?.toString() ?? '',
          reps: ex.reps?.toString() ?? '',
          sets: ex.sets?.toString() ?? '',
          distanceKm: ex.distanceKm?.toString() ?? '',
          durationMinutes: ex.durationMinutes?.toString() ?? '',
          isCompleted: false,
        ),
      );
    }
    workoutData.upsertWorkoutFromPlan(workoutName, exercises);

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ChangeNotifierProvider.value(
          value: workoutData,
          child: WorkoutPage(
            workoutName: workoutName,
            sessionDate: sessionDate,
          ),
        ),
      ),
    );
  }

  List<_ScheduledPlanForWeekday> _scheduledPlansForDate({
    required DateTime date,
    required List<WorkoutPlan> plans,
    required Map<String, PlanSchedule> schedules,
  }) {
    final dateOnly = DateTime(date.year, date.month, date.day);
    final yyyyMmDd =
        '${dateOnly.year.toString().padLeft(4, '0')}-${dateOnly.month.toString().padLeft(2, '0')}-${dateOnly.day.toString().padLeft(2, '0')}';

    final result = <_ScheduledPlanForWeekday>[];
    for (final plan in plans) {
      final schedule = schedules[plan.id];
      if (schedule == null) continue;

      final repeat = schedule.repeat;
      bool matches = false;

      if (repeat == 'daily') {
        matches = true;
      } else if (repeat == 'weekly') {
        matches = schedule.weekdays.contains(dateOnly.weekday);
      } else if (repeat == 'none') {
        matches = schedule.date == yyyyMmDd;
      }

      if (!matches) continue;

      result.add(
        _ScheduledPlanForWeekday(
          plan: plan,
          schedule: schedule,
        ),
      );
    }

    result.sort((a, b) {
      if (a.schedule.hour != b.schedule.hour) {
        return a.schedule.hour.compareTo(b.schedule.hour);
      }
      return a.schedule.minute.compareTo(b.schedule.minute);
    });

    return result;
  }

  String _heroSubtitleForDate(DateTime date) {
    final today = DateTime.now();
    final todayOnly = DateTime(today.year, today.month, today.day);
    final dateOnly = DateTime(date.year, date.month, date.day);
    final diff = dateOnly.difference(todayOnly).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Tomorrow';
    if (diff == -1) return 'Yesterday';
    return '${_weekdayLabel(date.weekday)} • ${date.month}/${date.day}';
  }

  static String _weekdayLabel(int weekday) {
    switch (weekday) {
      case DateTime.monday:
        return 'Mon';
      case DateTime.tuesday:
        return 'Tue';
      case DateTime.wednesday:
        return 'Wed';
      case DateTime.thursday:
        return 'Thu';
      case DateTime.friday:
        return 'Fri';
      case DateTime.saturday:
        return 'Sat';
      case DateTime.sunday:
        return 'Sun';
      default:
        return '';
    }
  }

  String _greetingForNow() {
    final hour = DateTime.now().hour; // device local time
    if (hour >= 5 && hour < 12) return 'Good morning';
    if (hour >= 12 && hour < 18) return 'Good afternoon';
    return 'Good evening';
  }

  String _displayName() {
    final user = FirebaseAuth.instance.currentUser;
    final raw = user?.displayName?.trim();
    if (raw == null || raw.isEmpty) {
      return 'Athlete';
    }
    // Use first name if possible
    final parts = raw.split(' ');
    return parts.isNotEmpty ? parts.first : raw;
  }

  @override
  Widget build(BuildContext context) {
    final workoutData = context.watch<WorkoutData>();
    final heatMap = workoutData.getHeatMapData();

    final uid = FirebaseAuth.instance.currentUser?.uid;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FutureBuilder<Box>(
              future: Hive.openBox(_settingsBoxName),
              builder: (context, snap) {
                final box = snap.data;
                if (box == null || uid == null) {
                  return HomeHeader(
                    greeting: _greetingForNow(),
                    displayName: _displayName(),
                    onAvatarTap: () {
                      HapticFeedback.lightImpact();
                      context.read<NavigationController>().setIndex(3);
                    },
                  );
                }

                return ValueListenableBuilder<Box>(
                  valueListenable: box.listenable(
                    keys: <String>[_profileImageKeyForUid(uid)],
                  ),
                  builder: (context, box, _) {
                    final path = (box.get(_profileImageKeyForUid(uid)) as String?)
                        ?.trim();
                    final workoutBoxName = 'workout_box_$uid';
                    return FutureBuilder<Box>(
                      future: Hive.openBox(workoutBoxName),
                      builder: (context, workoutSnap) {
                        final workoutBox = workoutSnap.data;
                        final pendingRaw = workoutBox?.get('pending_sessions_v1');
                        final pendingCount = pendingRaw is List ? pendingRaw.length : 0;

                        return HomeHeader(
                          greeting: _greetingForNow(),
                          displayName: _displayName(),
                          profileImagePath:
                              (path != null && path.isNotEmpty) ? path : null,
                          pendingSyncCount: pendingCount,
                          onAvatarTap: () {
                            HapticFeedback.lightImpact();
                            context.read<NavigationController>().setIndex(3);
                          },
                        );
                      },
                    );
                  },
                );
              },
            ),
            const SizedBox(height: 20),
            DailyActivitySection(
              pulse: _ActivityPulse(workoutData: workoutData),
            ),
            const SizedBox(height: 20),
            Text(
              'Schedule',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            FutureBuilder<ValueListenable<Box>>(
              future: _plansListenableFuture,
              builder: (context, listenableSnap) {
                final listenable = listenableSnap.data;
                if (listenable == null) {
                  return const SizedBox.shrink();
                }

                return ValueListenableBuilder<Box>(
                  valueListenable: listenable,
                  builder: (context, box, _) {
                    final plans = _planRepository.decodePlansFromBox(box);
                    return FutureBuilder<ValueListenable<Box>>(
                      future: _schedulesListenableFuture,
                      builder: (context, schedulesSnap) {
                        final schedulesListenable = schedulesSnap.data;
                        if (schedulesListenable == null) {
                          return const SizedBox.shrink();
                        }

                        return ValueListenableBuilder<Box>(
                          valueListenable: schedulesListenable,
                          builder: (context, schedulesBox, _) {
                            final schedules =
                                _scheduleRepository.decodeSchedulesFromBox(
                              schedulesBox,
                            );

                            final Map<int, List<_ScheduledPlanForWeekday>>
                                byWeekday = {};
                            for (final plan in plans) {
                              final schedule = schedules[plan.id];
                              if (schedule == null) continue;
                              for (final weekday in schedule.weekdays) {
                                (byWeekday[weekday] ??= []).add(
                                  _ScheduledPlanForWeekday(
                                    plan: plan,
                                    schedule: schedule,
                                  ),
                                );
                              }
                            }

                            return _WeeklyStrip(
                              heatMap: heatMap,
                              selectedDate: _selectedDate,
                              hasScheduleForWeekday: (weekday) =>
                                  (byWeekday[weekday] ?? const []).isNotEmpty,
                              onDayTap: (date) {
                                HapticFeedback.lightImpact();
                                setState(() {
                                  _selectedDate =
                                      DateTime(date.year, date.month, date.day);
                                });
                              },
                            );
                          },
                        );
                      },
                    );
                  },
                );
              },
            ),
            const SizedBox(height: 20),
            Text(
              "Today's Routine",
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            KeyedSubtree(
              key: ValueKey<String>(
                '${_selectedDate.year}-${_selectedDate.month}-${_selectedDate.day}',
              ),
              child: FutureBuilder<ValueListenable<Box>>(
                future: _plansListenableFuture,
                builder: (context, listenableSnap) {
                  final listenable = listenableSnap.data;
                  if (listenable == null) {
                    return const SizedBox.shrink();
                  }

                  return ValueListenableBuilder<Box>(
                    valueListenable: listenable,
                    builder: (context, box, _) {
                      final plans = _planRepository.decodePlansFromBox(box);

                      return FutureBuilder<ValueListenable<Box>>(
                        future: _schedulesListenableFuture,
                        builder: (context, schedulesSnap) {
                          final schedulesListenable = schedulesSnap.data;
                          if (schedulesListenable == null) {
                            return const SizedBox.shrink();
                          }

                          return ValueListenableBuilder<Box>(
                            valueListenable: schedulesListenable,
                            builder: (context, schedulesBox, _) {
                              final schedules =
                                  _scheduleRepository.decodeSchedulesFromBox(
                                schedulesBox,
                              );

                              final items = _scheduledPlansForDate(
                                date: _selectedDate,
                                plans: plans,
                                schedules: schedules,
                              );

                              final subtitle =
                                  _heroSubtitleForDate(_selectedDate);
                              final hasWorkout = items.isNotEmpty;

                              return AnimatedSwitcher(
                                duration: const Duration(milliseconds: 250),
                                switchInCurve: Curves.easeOut,
                                switchOutCurve: Curves.easeIn,
                                child: hasWorkout
                                    ? _HeroScheduledList(
                                        key: ValueKey<String>(
                                          'hero-scheduled-$subtitle-${items.first.plan.id}',
                                        ),
                                        subtitle: subtitle,
                                        items: items,
                                        workoutData: workoutData,
                                        selectedDate: _selectedDate,
                                        onSchedule: (plan) async {
                                          await _openScheduleSheetForPlan(plan);
                                        },
                                        onStart: (plan) {
                                          HapticFeedback.lightImpact();
                                          _startPlanFromHome(
                                            plan,
                                            sessionDate: _selectedDate,
                                          );
                                        },
                                        onReview: (plan) {
                                          HapticFeedback.lightImpact();
                                          _reviewPlanFromHome(
                                            plan,
                                            workoutData: workoutData,
                                            date: _selectedDate,
                                          );
                                        },
                                      )
                                    : _HeroRestDay(
                                        key: ValueKey<String>(
                                          'hero-rest-$subtitle',
                                        ),
                                        subtitle: subtitle,
                                      ),
                              );
                            },
                          );
                        },
                      );
                    },
                  );
                },
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Progress',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            _ActivityProgressCard(workoutData: workoutData),
            const SizedBox(height: 16),
            const _BmiCard(),
          ],
        ),
      ),
    );
  }

  Future<void> _showWeekdayPlansSheet({
    required DateTime date,
    required List<_ScheduledPlanForWeekday> items,
  }) async {
    if (!mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF1C1C1E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        final title = _weekdayLabel(date.weekday);

        if (items.isEmpty) {
          return Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'No routines scheduled for this day.',
                  style: TextStyle(color: Color(0xFF9E9E9E)),
                ),
                const SizedBox(height: 16),
              ],
            ),
          );
        }

        final sorted = [...items]
          ..sort((a, b) {
            if (a.schedule.hour != b.schedule.hour) {
              return a.schedule.hour.compareTo(b.schedule.hour);
            }
            return a.schedule.minute.compareTo(b.schedule.minute);
          });

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.7,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(
                          Icons.close,
                          color: Color(0xFF9E9E9E),
                        ),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: ListView.builder(
                      itemCount: sorted.length,
                      itemBuilder: (context, index) {
                        final it = sorted[index];
                        final time = TimeOfDay(
                          hour: it.schedule.hour,
                          minute: it.schedule.minute,
                        ).format(context);

                        return Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: const Color(0xFF2C2C2E),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      it.plan.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      time,
                                      style: const TextStyle(
                                        color: Color(0xFF9E9E9E),
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _showHeroPlansSheet({
    required DateTime date,
    required List<_ScheduledPlanForWeekday> items,
  }) async {
    if (!mounted) return;

    final title = _heroSubtitleForDate(date);
    final sorted = [...items]
      ..sort((a, b) {
        if (a.schedule.hour != b.schedule.hour) {
          return a.schedule.hour.compareTo(b.schedule.hour);
        }
        return a.schedule.minute.compareTo(b.schedule.minute);
      });

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF1C1C1E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.7,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(
                          Icons.close,
                          color: Color(0xFF9E9E9E),
                        ),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: ListView.builder(
                      itemCount: sorted.length,
                      itemBuilder: (context, index) {
                        final it = sorted[index];
                        final time = TimeOfDay(
                          hour: it.schedule.hour,
                          minute: it.schedule.minute,
                        ).format(context);

                        return Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: const Color(0xFF2C2C2E),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      it.plan.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      time,
                                      style: const TextStyle(
                                        color: Color(0xFF9E9E9E),
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              ElevatedButton(
                                onPressed: () {
                                  Navigator.of(context).pop();
                                  HapticFeedback.lightImpact();
                                  _startPlanFromHome(
                                    it.plan,
                                    sessionDate: date,
                                  );
                                },
                                child: const Text('Start'),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ActivityPulse extends StatefulWidget {
  final WorkoutData workoutData;

  const _ActivityPulse({required this.workoutData});

  @override
  State<_ActivityPulse> createState() => _ActivityPulseState();
}

class _ActivityPulseState extends State<_ActivityPulse>
    with WidgetsBindingObserver {
  static const String _settingsBoxName = 'settings_box';
  final Health _health = Health();
  final AppSettingsRepository _settingsRepository = AppSettingsRepository();
  int _steps = 0;
  int _activeCalories = 0;
  bool _loading = true;
  bool _healthSyncEnabled = true;
  bool? _hasHealthPermissions;
  bool? _lastRequestGranted;
  String? _lastHealthError;
  bool _configured = false;
  HealthConnectSdkStatus? _sdkStatus;
  Timer? _autoRefreshTimer;
  bool _refreshInFlight = false;
  bool _didShowStartupHealthReminder = false;
  StreamSubscription<BoxEvent>? _healthSyncSettingSub;

  double? _healthValueToDouble(HealthValue value) {
    if (value is NumericHealthValue) {
      return value.numericValue.toDouble();
    }
    return double.tryParse(value.toString());
  }

  int _estimateCaloriesFallback({required int minutes, required int steps}) {
    // Best-effort fallback for devices/providers that return 0 kcal.
    // These are conservative estimates; Health Connect (when available) remains the source of truth.
    final fromWorkout = (minutes * 8.0).round();
    final fromSteps = (steps * 0.04).round();
    final estimate = fromWorkout > fromSteps ? fromWorkout : fromSteps;
    return estimate < 0 ? 0 : estimate;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // IMPORTANT: do not request Health Connect permissions on startup.
    // On Android this often fails or gets ignored unless triggered by a user gesture.
    Future(() async {
      await _loadHealthSyncEnabled();
      _startHealthSyncSettingWatcher();
      if (!mounted) return;
      if (_healthSyncEnabled) {
        _startAutoRefresh();
        await _loadHealth(requestPermissions: false);
      } else {
        _stopAutoRefresh();
        setState(() {
          _steps = 0;
          _hasHealthPermissions = false;
          _lastRequestGranted = false;
          _activeCalories = _estimateCaloriesFallback(
            minutes: _todayWorkoutMinutes(),
            steps: 0,
          );
          _loading = false;
        });
      }
      _maybeShowHealthSetupReminderOnOpen();
    });
  }

  Future<void> _startHealthSyncSettingWatcher() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    final box = await Hive.openBox(_settingsBoxName);
    final watchKey = 'health_sync_enabled_$uid';
    _healthSyncSettingSub?.cancel();
    _healthSyncSettingSub = box.watch(key: watchKey).listen((event) async {
      if (!mounted) return;
      final enabled = (event.value as bool?) ?? true;
      if (enabled == _healthSyncEnabled) return;

      setState(() {
        _healthSyncEnabled = enabled;
      });

      if (enabled) {
        _startAutoRefresh();
        await _loadHealth(requestPermissions: false);
      } else {
        _stopAutoRefresh();
        if (!mounted) return;
        setState(() {
          _steps = 0;
          _hasHealthPermissions = false;
          _lastRequestGranted = false;
          _activeCalories = _estimateCaloriesFallback(
            minutes: _todayWorkoutMinutes(),
            steps: 0,
          );
          _loading = false;
        });
      }
    });
  }

  Future<void> _loadHealthSyncEnabled() async {
    try {
      final enabled = await _settingsRepository.getHealthSyncEnabled();
      if (!mounted) return;
      setState(() {
        _healthSyncEnabled = enabled;
      });
    } catch (_) {
      // ignore
    }
  }

  Future<void> _maybeShowHealthSetupReminderOnOpen() async {
    if (!mounted || _didShowStartupHealthReminder) return;
    _didShowStartupHealthReminder = true;

    final connected =
        (_hasHealthPermissions ?? false) || (_lastRequestGranted ?? false);
    if (connected) return;

    await Future<void>.delayed(const Duration(milliseconds: 250));
    if (!mounted) return;

    final shouldConnect = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Connect Health for Activity Data'),
          content: const Text(
            'To show real steps and calories in PulseFit:\n\n'
            '1. Install Health Connect\n'
            '2. Open Samsung Health and enable Health Connect sync\n'
            '3. Return to PulseFit and allow read access\n'
            '4. Tap Connect to refresh data',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Later'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Connect'),
            ),
          ],
        );
      },
    );

    if (shouldConnect != true || !mounted) return;
    setState(() {
      _loading = true;
    });
    await refreshHealth();
  }

  Future<void> refreshHealth() async {
    // User explicitly asked to connect / refresh.
    await _loadHealthSyncEnabled();
    if (!_healthSyncEnabled) {
      _stopAutoRefresh();
      return;
    }
    _startAutoRefresh();
    await _loadHealth(requestPermissions: true);
  }

  void _startAutoRefresh() {
    _autoRefreshTimer?.cancel();
    _autoRefreshTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      _refreshHealthSilently();
    });
  }

  void _stopAutoRefresh() {
    _autoRefreshTimer?.cancel();
    _autoRefreshTimer = null;
  }

  Future<void> _refreshHealthSilently() async {
    if (!mounted || !_healthSyncEnabled || _refreshInFlight) return;
    _refreshInFlight = true;
    try {
      await _loadHealth(requestPermissions: false);
    } finally {
      _refreshInFlight = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshHealthSilently();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stopAutoRefresh();
    _healthSyncSettingSub?.cancel();
    super.dispose();
  }

  Future<void> _loadHealth({required bool requestPermissions}) async {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day);
    final end = now;
    // Samsung Health often writes daily calorie data as records that span the
    // full day. Query until next midnight so those records are included.
    final calorieEnd = DateTime(now.year, now.month, now.day + 1);

    final types = <HealthDataType>[
      HealthDataType.STEPS,
      HealthDataType.ACTIVE_ENERGY_BURNED,
      HealthDataType.TOTAL_CALORIES_BURNED,
      HealthDataType.BASAL_ENERGY_BURNED,
    ];

    int steps = 0;
    int activeCalories = 0;

    try {
      if (!_configured) {
        await _health.configure();
        _configured = true;
        if (kDebugMode) {
          debugPrint('[ActivityPulse] health.configure() ok');
        }
      }

      final canProceed = await _ensureHealthConnectReady(
        requestPermissions: requestPermissions,
      );
      if (!canProceed) {
        _hasHealthPermissions = false;
        _lastRequestGranted = false;
        if (requestPermissions && mounted && _lastHealthError != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(_lastHealthError!)),
          );
        }
        if (!mounted) return;
        setState(() {
          _steps = steps;
          _activeCalories = activeCalories;
          _loading = false;
        });
        return;
      }

      final permissions =
          types.map((_) => HealthDataAccess.READ).toList(growable: false);

      bool hasPerm =
          await _health.hasPermissions(types, permissions: permissions) ?? false;

      // Only request permissions when the user explicitly taps "Connect Health".
      bool grantedNow = false;
      if (requestPermissions && !hasPerm) {
        grantedNow = await _health.requestAuthorization(
          types,
          permissions: permissions,
        );
        hasPerm = grantedNow;
      } else {
        grantedNow = hasPerm;
      }

      bool stepPerm = false;
      bool totalCalPerm = false;
      bool activeCalPerm = false;
      bool basalCalPerm = false;
      try {
        stepPerm = await _health.hasPermissions(
              const [HealthDataType.STEPS],
              permissions: const [HealthDataAccess.READ],
            ) ??
            false;
        totalCalPerm = await _health.hasPermissions(
              const [HealthDataType.TOTAL_CALORIES_BURNED],
              permissions: const [HealthDataAccess.READ],
            ) ??
            false;
        activeCalPerm = await _health.hasPermissions(
              const [HealthDataType.ACTIVE_ENERGY_BURNED],
              permissions: const [HealthDataAccess.READ],
            ) ??
            false;
        basalCalPerm = await _health.hasPermissions(
              const [HealthDataType.BASAL_ENERGY_BURNED],
              permissions: const [HealthDataAccess.READ],
            ) ??
            false;
      } catch (_) {
        // Continue best-effort if a device fails granular permission checks.
      }

      final granted = hasPerm ||
          stepPerm ||
          totalCalPerm ||
          activeCalPerm ||
          basalCalPerm ||
          (!requestPermissions && (_lastRequestGranted ?? false));

      if (kDebugMode) {
        debugPrint(
          '[ActivityPulse] hasPermissions(all)=$hasPerm steps=$stepPerm totalCal=$totalCalPerm activeCal=$activeCalPerm basalCal=$basalCalPerm requestPermissions=$requestPermissions grantedNow=$grantedNow effectiveGranted=$granted',
        );
      }

      _hasHealthPermissions = granted;
      _lastRequestGranted = granted;
      _lastHealthError = null;

      if (granted) {
        if (stepPerm || hasPerm || (_lastRequestGranted ?? false)) {
          steps = await _health.getTotalStepsInInterval(start, end) ?? 0;
        }

        final caloriePoints = await _health.getHealthAggregateDataFromTypes(
          types: const [
            HealthDataType.ACTIVE_ENERGY_BURNED,
            HealthDataType.TOTAL_CALORIES_BURNED,
            HealthDataType.BASAL_ENERGY_BURNED,
          ],
          startDate: start,
          endDate: calorieEnd,
        );

        double activeCaloriesSum = 0;
        double totalCaloriesSum = 0;
        double basalCaloriesSum = 0;
        for (final p in caloriePoints) {
          final value = (p.value is NumericHealthValue)
              ? (p.value as NumericHealthValue).numericValue.toDouble()
              : double.tryParse(p.value.toString());
          if (value == null) continue;

          if (p.type == HealthDataType.ACTIVE_ENERGY_BURNED) {
            activeCaloriesSum += value;
          } else if (p.type == HealthDataType.TOTAL_CALORIES_BURNED) {
            totalCaloriesSum += value;
          } else if (p.type == HealthDataType.BASAL_ENERGY_BURNED) {
            basalCaloriesSum += value;
          }
        }
        final selectedCalories = totalCaloriesSum > 0
            ? totalCaloriesSum
            : (activeCaloriesSum + basalCaloriesSum);
        activeCalories = selectedCalories.round();

        // Fallback: some providers/devices return 0 for aggregate APIs even when
        // raw points exist. Sum raw points when totals are zero.
        if (steps == 0 || activeCalories == 0) {
          final rawPoints = await _health.getHealthDataFromTypes(
            startTime: start,
            endTime: calorieEnd,
            types: const [
              HealthDataType.STEPS,
              HealthDataType.ACTIVE_ENERGY_BURNED,
              HealthDataType.TOTAL_CALORIES_BURNED,
              HealthDataType.BASAL_ENERGY_BURNED,
            ],
          );

          int fallbackSteps = 0;
          double fallbackActiveCalories = 0;
          double fallbackTotalCalories = 0;
          double fallbackBasalCalories = 0;
          for (final p in rawPoints) {
            final value = _healthValueToDouble(p.value);
            if (value == null) continue;
            if (p.type == HealthDataType.STEPS) {
              fallbackSteps += value.round();
            } else if (p.type == HealthDataType.ACTIVE_ENERGY_BURNED) {
              fallbackActiveCalories += value;
            } else if (p.type == HealthDataType.TOTAL_CALORIES_BURNED) {
              fallbackTotalCalories += value;
            } else if (p.type == HealthDataType.BASAL_ENERGY_BURNED) {
              fallbackBasalCalories += value;
            }
          }

          if (steps == 0 && fallbackSteps > 0) {
            steps = fallbackSteps;
          }
          if (activeCalories == 0) {
            final fallbackCalories = fallbackTotalCalories > 0
                ? fallbackTotalCalories
                : (fallbackActiveCalories + fallbackBasalCalories);
            if (fallbackCalories > 0) {
              activeCalories = fallbackCalories.round();
            }
          }

          if (kDebugMode) {
            debugPrint(
              '[ActivityPulse] calorie sums agg(total=$totalCaloriesSum active=$activeCaloriesSum basal=$basalCaloriesSum) raw(total=$fallbackTotalCalories active=$fallbackActiveCalories basal=$fallbackBasalCalories)',
            );
          }
        }

        // Final calorie fallback: some providers store energy on EXERCISE records.
        if (activeCalories == 0) {
          final workoutPoints = await _health.getHealthDataFromTypes(
            startTime: start,
            endTime: calorieEnd,
            types: const [HealthDataType.WORKOUT],
          );
          int exerciseCalories = 0;
          for (final p in workoutPoints) {
            if (p.value is WorkoutHealthValue) {
              exerciseCalories +=
                  (p.value as WorkoutHealthValue).totalEnergyBurned ?? 0;
            }
          }
          if (exerciseCalories > 0) {
            activeCalories = exerciseCalories;
          }
        }

        if (kDebugMode) {
          debugPrint(
            '[ActivityPulse] result steps=$steps calories=$activeCalories',
          );
        }
      } else {
        steps = 0;
        activeCalories = 0;
      }
    } catch (e, st) {
      if (kDebugMode) {
        debugPrint('[ActivityPulse] Health error: $e');
        debugPrint('$st');
      }
      // Don’t surface noisy errors in the UI; use demo data instead.
      // Keep last known values (or zero) if Health Connect read fails.
      _lastHealthError = e.toString();
      _configured = false;
    }

    if (!mounted) return;
    setState(() {
      _steps = steps;
      _activeCalories = activeCalories == 0
          ? _estimateCaloriesFallback(
              minutes: _todayWorkoutMinutes(),
              steps: steps,
            )
          : activeCalories;
      _loading = false;
    });
  }

  Future<bool> _ensureHealthConnectReady({
    required bool requestPermissions,
  }) async {
    if (kIsWeb || Theme.of(context).platform != TargetPlatform.android) {
      _sdkStatus = null;
      return true;
    }

    final status = await _health.getHealthConnectSdkStatus();
    _sdkStatus = status;
    if (kDebugMode) {
      debugPrint('[ActivityPulse] HealthConnectSdkStatus=$status');
    }

    if (status == HealthConnectSdkStatus.sdkAvailable) {
      _lastHealthError = null;
      return true;
    }

    if (status == HealthConnectSdkStatus.sdkUnavailableProviderUpdateRequired) {
      _lastHealthError =
          'Health Connect needs an update. Please update it and try again.';
      if (requestPermissions) {
        await _health.installHealthConnect();
      }
      return false;
    }

    _lastHealthError =
        'Health Connect is not available on this device. Install it and try again.';
    if (requestPermissions) {
      await _health.installHealthConnect();
    }
    return false;
  }

  bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  int _todayWorkoutMinutes() {
    final now = DateTime.now();
    int seconds = 0;

    for (final session in widget.workoutData.sessionHistory) {
      final dateString = session['date'] as String?;
      if (dateString == null) continue;
      final dt = DateTime.tryParse(dateString);
      if (dt == null) continue;
      if (!_isSameDay(dt, now)) continue;

      seconds += (session['durationSeconds'] as num?)?.toInt() ?? 0;
    }

    return (seconds / 60).round();
  }

  String _formatInt(int value) {
    final s = value.toString();
    final buffer = StringBuffer();
    for (int i = 0; i < s.length; i++) {
      final idxFromEnd = s.length - i;
      buffer.write(s[i]);
      if (idxFromEnd > 1 && idxFromEnd % 3 == 1) buffer.write(',');
    }
    return buffer.toString();
  }

  String _healthConnectionLabel() {
    if (!_healthSyncEnabled) return 'Health Sync disabled';
    final connected =
        (_hasHealthPermissions ?? false) || (_lastRequestGranted ?? false);
    return connected ? 'Health Connected' : 'Connect Health';
  }

  @override
  Widget build(BuildContext context) {
    const stepsTarget = 10000;
    const kcalTarget = 500;
    const minutesTarget = 60;

    final minutes = _todayWorkoutMinutes();

    final stepsP = (_steps / stepsTarget).clamp(0.0, 1.0);
    final kcalP = (_activeCalories / kcalTarget).clamp(0.0, 1.0);
    final minutesP = (minutes / minutesTarget).clamp(0.0, 1.0);

    final blue = Theme.of(context).colorScheme.primary;
    const green = Color(0xFF00E676);
    const orange = Color(0xFFFF9800);
    final ringBg = Theme.of(context).colorScheme.onSurface.withAlpha(30);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 130,
            height: 130,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  width: 130,
                  height: 130,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: blue.withAlpha(70),
                        blurRadius: 10,
                        spreadRadius: 2,
                      ),
                      const BoxShadow(
                        color: Color(0x1A00E676),
                        blurRadius: 10,
                        spreadRadius: 2,
                      ),
                      const BoxShadow(
                        color: Color(0x1AFF9800),
                        blurRadius: 10,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                ),
                SizedBox(
                  width: 130,
                  height: 130,
                  child: CircularProgressIndicator(
                    value: stepsP,
                    strokeWidth: 11,
                    color: blue,
                    backgroundColor: ringBg,
                  ),
                ),
                SizedBox(
                  width: 100,
                  height: 100,
                  child: CircularProgressIndicator(
                    value: kcalP,
                    strokeWidth: 11,
                    color: green,
                    backgroundColor: Colors.transparent,
                  ),
                ),
                SizedBox(
                  width: 70,
                  height: 70,
                  child: CircularProgressIndicator(
                    value: minutesP,
                    strokeWidth: 11,
                    color: orange,
                    backgroundColor: Colors.transparent,
                  ),
                ),
                if (_loading)
                  const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _PulseLegendRow(
                  icon: Icons.directions_walk,
                  color: const Color(0xFF2979FF),
                  value: _formatInt(_steps),
                  label: 'Steps',
                ),
                const SizedBox(height: 12),
                _PulseLegendRow(
                  icon: Icons.local_fire_department,
                  color: green,
                  value: '${_formatInt(_activeCalories)} kcal',
                  label: 'Calories burned',
                ),
                const SizedBox(height: 12),
                _PulseLegendRow(
                  icon: Icons.timer_outlined,
                  color: orange,
                  value: '${_formatInt(minutes)} min',
                  label: 'Workout duration',
                ),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: () async {
                      if (!_healthSyncEnabled) return;
                      setState(() {
                        _loading = true;
                      });
                      await refreshHealth();
                    },
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      backgroundColor:
                          Theme.of(context).colorScheme.primary.withAlpha(18),
                      foregroundColor: Theme.of(context).colorScheme.primary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                        side: BorderSide(
                          color: Theme.of(context)
                              .colorScheme
                              .primary
                              .withAlpha(50),
                        ),
                      ),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      visualDensity:
                          const VisualDensity(horizontal: -2, vertical: -2),
                    ),
                    child: Text(
                      _healthConnectionLabel(),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PulseLegendRow extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String value;
  final String label;

  const _PulseLegendRow({
    required this.icon,
    required this.color,
    required this.value,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    final valueColor = Theme.of(context).colorScheme.onSurface;
    final labelColor = Theme.of(context).colorScheme.onSurface.withAlpha(160);
    return Row(
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: color.withAlpha(25),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: color, size: 18),
        ),
        const SizedBox(width: 10),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              style: TextStyle(
                color: valueColor,
                fontWeight: FontWeight.w700,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                color: labelColor,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _HeroScheduled extends StatelessWidget {
  final String subtitle;
  final List<_ScheduledPlanForWeekday> items;
  final VoidCallback onOpenPlan;
  final VoidCallback onSchedule;
  final VoidCallback? onSeeAll;
  final VoidCallback onStart;

  const _HeroScheduled({
    super.key,
    required this.subtitle,
    required this.items,
    required this.onOpenPlan,
    required this.onSchedule,
    required this.onSeeAll,
    required this.onStart,
  });

  @override
  Widget build(BuildContext context) {
    final primary = items.first;
    final time = TimeOfDay(
      hour: primary.schedule.hour,
      minute: primary.schedule.minute,
    ).format(context);
    final accent = Theme.of(context).colorScheme.primary;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            const Color(0xFF1C1C1E),
            accent.withAlpha(28),
          ],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: accent.withAlpha(30),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  subtitle,
                  style: TextStyle(
                    color: accent,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ),
              const Spacer(),
              IconButton(
                onPressed: onOpenPlan,
                icon: const Icon(Icons.chevron_right, color: Colors.white70),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            primary.plan.name,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Scheduled • $time',
            style: const TextStyle(
              color: Color(0xFF9E9E9E),
              fontSize: 13,
            ),
          ),
          if (items.length > 1) ...[
            const SizedBox(height: 10),
            GestureDetector(
              onTap: onSeeAll,
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: const Color(0xFF2C2C2E),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '+${items.length - 1} more',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Text(
                    'See all',
                    style: TextStyle(
                      color: Colors.white70,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                  const Spacer(),
                  const Icon(Icons.expand_more, color: Colors.white70),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: onSchedule,
                  child: const Text('Schedule'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  onPressed: onStart,
                  child: const Text('Start'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeroRestDay extends StatelessWidget {
  final String subtitle;

  const _HeroRestDay({super.key, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            const Color(0xFF1C1C1E),
            accent.withAlpha(18),
          ],
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: Color(0xFF9E9E9E),
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Rest day',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'No routine scheduled. Recover and come back stronger.',
                  style: TextStyle(
                    color: Color(0xFF9E9E9E),
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: accent.withAlpha(25),
            ),
            child: Icon(
              Icons.nights_stay_outlined,
              color: accent,
              size: 28,
            ),
          ),
        ],
      ),
    );
  }
}

class _WeeklyStrip extends StatelessWidget {
  final Map<DateTime, int> heatMap;
  final DateTime selectedDate;
  final bool Function(int weekday) hasScheduleForWeekday;
  final void Function(DateTime date) onDayTap;

  const _WeeklyStrip({
    required this.heatMap,
    required this.selectedDate,
    required this.hasScheduleForWeekday,
    required this.onDayTap,
  });

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final accent = Theme.of(context).colorScheme.primary;
    // Start week on Monday
    final int weekday = now.weekday; // 1=Mon..7=Sun
    final startOfWeek = now.subtract(Duration(days: weekday - 1));

    final days = List.generate(7, (index) {
      final date = DateTime(
        startOfWeek.year,
        startOfWeek.month,
        startOfWeek.day + index,
      );
      return date;
    });

    return SizedBox(
      height: 80,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: days.length,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          final date = days[index];
          final isToday = _isSameDay(date, now);
          final isSelected = _isSameDay(date, selectedDate);
          final hasWorkout = heatMap.entries
              .any((e) => _isSameDay(e.key, date) && e.value > 0);
          final isScheduled = hasScheduleForWeekday(date.weekday);
          final label = _weekdayLabel(date.weekday);

          return InkWell(
            onTap: () => onDayTap(date),
            borderRadius: BorderRadius.circular(16),
            child: Container(
              width: 58,
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                color: isSelected ? accent : Colors.transparent,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      color: isSelected
                          ? Colors.white
                          : const Color(0xFF9E9E9E),
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    date.day.toString(),
                    style: TextStyle(
                      color: isSelected ? Colors.white : Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 8),
                  _Dot(
                    color: isToday
                        ? Colors.green
                        : isScheduled
                            ? const Color(0xFF9E9E9E)
                            : Colors.transparent,
                    hollow: !isToday && isScheduled,
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  static bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  static String _weekdayLabel(int weekday) {
    switch (weekday) {
      case DateTime.monday:
        return 'Mon';
      case DateTime.tuesday:
        return 'Tue';
      case DateTime.wednesday:
        return 'Wed';
      case DateTime.thursday:
        return 'Thu';
      case DateTime.friday:
        return 'Fri';
      case DateTime.saturday:
        return 'Sat';
      case DateTime.sunday:
        return 'Sun';
      default:
        return '';
    }
  }
}

class _Dot extends StatelessWidget {
  final Color color;
  final bool hollow;

  const _Dot({required this.color, required this.hollow});

  @override
  Widget build(BuildContext context) {
    if (color == Colors.transparent) {
      return const SizedBox(height: 6, width: 6);
    }

    return Container(
      height: 6,
      width: 6,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: hollow ? Colors.transparent : color,
        border: hollow ? Border.all(color: color, width: 1.5) : null,
      ),
    );
  }
}

class _ScheduledPlanForWeekday {
  final WorkoutPlan plan;
  final PlanSchedule schedule;

  const _ScheduledPlanForWeekday({
    required this.plan,
    required this.schedule,
  });
}

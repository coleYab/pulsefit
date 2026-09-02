import 'dart:async';

import 'package:flutter/material.dart';
import 'package:gym_app/core/widgets/pulse_widgets.dart';
import 'package:gym_app/data/workout_data.dart';
import 'package:gym_app/pages/session_summary_page.dart';
import 'package:provider/provider.dart';

class WorkoutExecutionPage extends StatefulWidget {
  final String workoutName;
  final DateTime? sessionDate;

  const WorkoutExecutionPage({
    super.key,
    required this.workoutName,
    this.sessionDate,
  });

  @override
  State<WorkoutExecutionPage> createState() => _WorkoutExecutionPageState();
}

class _WorkoutExecutionPageState extends State<WorkoutExecutionPage> {
  Timer? _sessionTimer;
  int _sessionSeconds = 0;

  Timer? _restTimer;
  int _restSecondsRemaining = 0;

  @override
  void initState() {
    super.initState();
    _startSessionTimer();
  }

  @override
  void dispose() {
    _sessionTimer?.cancel();
    _restTimer?.cancel();
    super.dispose();
  }

  void _startSessionTimer() {
    _sessionTimer?.cancel();
    _sessionTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() {
        _sessionSeconds++;
      });
    });
  }

  void _startRestTimer({int seconds = 90}) {
    _restTimer?.cancel();
    setState(() {
      _restSecondsRemaining = seconds;
    });

    _restTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_restSecondsRemaining <= 1) {
        timer.cancel();
        setState(() {
          _restSecondsRemaining = 0;
        });
      } else {
        setState(() {
          _restSecondsRemaining--;
        });
      }
    });
  }

  String _formatTime(int totalSeconds) {
    final minutes = totalSeconds ~/ 60;
    final seconds = totalSeconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<WorkoutData>(
      builder: (context, value, child) {
        final workout = value.getRelevantWorkout(widget.workoutName);

        return Scaffold(
          appBar: AppBar(
            title: Text('Session - ${widget.workoutName}'),
            actions: [
              TextButton(
                onPressed: () {
                  final session =
                      value.logSession(
                    widget.workoutName,
                    _sessionSeconds,
                    sessionDate: widget.sessionDate,
                  );

                  Navigator.of(context).pushReplacement(
                    MaterialPageRoute(
                      builder: (_) => SessionSummaryPage(
                        workoutName:
                            session['workoutName'] as String? ?? widget.workoutName,
                        durationSeconds:
                            (session['durationSeconds'] as num?)?.toInt() ?? 0,
                        totalVolume:
                            (session['totalVolume'] as num?)?.toDouble() ?? 0,
                        totalExercises:
                            (session['totalExercises'] as num?)?.toInt() ?? 0,
                        completedExercises:
                            (session['completedExercises'] as num?)?.toInt() ?? 0,
                      ),
                    ),
                  );
                },
                child: const Text(
                  'Finish',
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ],
          ),
          body: PulseScaffold(
            useSafeArea: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Session time',
                          style: TextStyle(
                            color: Color(0xFF9E9E9E),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _formatTime(_sessionSeconds),
                          style: const TextStyle(
                            fontSize: 32,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        const Text(
                          'Rest timer',
                          style: TextStyle(
                            color: Color(0xFF9E9E9E),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _restSecondsRemaining > 0
                              ? _formatTime(_restSecondsRemaining)
                              : '--:--',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: _restSecondsRemaining > 0
                                ? Colors.redAccent
                                : Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Expanded(
                  child: ListView.builder(
                    itemCount: workout.exercises.length,
                    itemBuilder: (context, index) {
                      final exercise = workout.exercises.length > index
                          ? workout.exercises[index]
                          : null;

                      if (exercise == null) {
                        return const SizedBox.shrink();
                      }

                      return Card(
                        color: const Color(0xFF1C1C1E),
                        margin: const EdgeInsets.only(bottom: 8),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: ListTile(
                          title: Text(
                            exercise.name,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: Text(
                            '${exercise.sets} sets • ${exercise.reps} reps • ${exercise.weight} kg',
                            style: const TextStyle(
                              color: Color(0xFF9E9E9E),
                              fontSize: 13,
                            ),
                          ),
                          trailing: Checkbox(
                            value: exercise.isCompleted,
                            onChanged: (_) {
                              value.checkOffExercise(
                                widget.workoutName,
                                exercise.name,
                              );
                              _startRestTimer();
                            },
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

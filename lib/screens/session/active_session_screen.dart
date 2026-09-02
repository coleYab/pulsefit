import 'dart:async';

import 'package:flutter/material.dart';
import 'package:gym_app/core/widgets/pulse_widgets.dart';
import 'package:gym_app/data/workout_data.dart';
import 'package:gym_app/models/exercise.dart';
import 'package:gym_app/pages/session_summary_page.dart';
import 'package:provider/provider.dart';

class ActiveSessionScreen extends StatefulWidget {
  final String workoutName;
  final DateTime? sessionDate;

  const ActiveSessionScreen({
    super.key,
    required this.workoutName,
    this.sessionDate,
  });

  @override
  State<ActiveSessionScreen> createState() => _ActiveSessionScreenState();
}

class _ActiveSessionScreenState extends State<ActiveSessionScreen>
    with TickerProviderStateMixin {
  Timer? _sessionTimer;
  int _sessionSeconds = 0;

  Timer? _restTimer;
  int _restSecondsRemaining = 0;

  late AnimationController _slideController;
  late Animation<Offset> _slideAnimation;

  bool _isRestTimerVisible = false;

  @override
  void initState() {
    super.initState();
    _startSessionTimer();
    _initializeSlideAnimation();
  }

  @override
  void dispose() {
    _sessionTimer?.cancel();
    _restTimer?.cancel();
    _slideController.dispose();
    super.dispose();
  }

  void _initializeSlideAnimation() {
    _slideController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 1),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _slideController,
      curve: Curves.easeOut,
    ));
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
      _isRestTimerVisible = true;
    });

    _slideController.forward();

    _restTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_restSecondsRemaining <= 1) {
        timer.cancel();
        setState(() {
          _restSecondsRemaining = 0;
        });
        Future.delayed(const Duration(milliseconds: 500), () {
          if (mounted) {
            _slideController.reverse().then((_) {
              if (mounted) {
                setState(() {
                  _isRestTimerVisible = false;
                });
              }
            });
          }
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

  bool _isCardioExercise(String exerciseName) {
    final cardioKeywords = [
      'run', 'running', 'jog', 'jogging', 'sprint', 'cardio',
      'bike', 'cycling', 'row', 'rowing', 'elliptical',
      'walk', 'walking', 'treadmill', 'stair', 'stepper',
      'jump', 'rope', 'skipping', 'swim', 'swimming'
    ];
    
    final lowerCaseName = exerciseName.toLowerCase();
    return cardioKeywords.any((keyword) => lowerCaseName.contains(keyword));
  }

  Widget _buildStrengthInputs(Exercise exercise, WorkoutData workoutData) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 8),
        const Text(
          'Track your sets:',
          style: TextStyle(
            color: Color(0xFF9E9E9E),
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFF2C2C2E),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Weight',
                      style: TextStyle(
                        color: Color(0xFF9E9E9E),
                        fontSize: 11,
                      ),
                    ),
                    Text(
                      '${exercise.weight} kg',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFF2C2C2E),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Reps',
                      style: TextStyle(
                        color: Color(0xFF9E9E9E),
                        fontSize: 11,
                      ),
                    ),
                    Text(
                      exercise.reps,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFF2C2C2E),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Sets',
                      style: TextStyle(
                        color: Color(0xFF9E9E9E),
                        fontSize: 11,
                      ),
                    ),
                    Text(
                      exercise.sets,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildCardioInputs(Exercise exercise, WorkoutData workoutData) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 8),
        const Text(
          'Track your cardio session:',
          style: TextStyle(
            color: Color(0xFF9E9E9E),
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFF2C2C2E),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Duration',
                      style: TextStyle(
                        color: Color(0xFF9E9E9E),
                        fontSize: 11,
                      ),
                    ),
                    Text(
                      '${exercise.sets} min',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFF2C2C2E),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Intensity',
                      style: TextStyle(
                        color: Color(0xFF9E9E9E),
                        fontSize: 11,
                      ),
                    ),
                    Text(
                      'Moderate',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFF2C2C2E),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Distance',
                      style: TextStyle(
                        color: Color(0xFF9E9E9E),
                        fontSize: 11,
                      ),
                    ),
                    Text(
                      'Track',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<WorkoutData>(
      builder: (context, value, child) {
        final workout = value.getRelevantWorkout(widget.workoutName);

        return Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: Colors.black,
            elevation: 0,
            title: Text(
              'Session - ${widget.workoutName}',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
            leading: IconButton(
              icon: const Icon(Icons.close, color: Colors.white),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
          body: Column(
            children: [
              PulseScaffold(
                useSafeArea: false,
                child: Padding(
                  padding: const EdgeInsets.all(16),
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

                            final isCardio = _isCardioExercise(exercise.name);

                            return Card(
                              color: const Color(0xFF1C1C1E),
                              margin: const EdgeInsets.only(bottom: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                exercise.name,
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontWeight: FontWeight.w600,
                                                  fontSize: 16,
                                                ),
                                              ),
                                              const SizedBox(height: 4),
                                              Container(
                                                padding: const EdgeInsets.symmetric(
                                                  horizontal: 8,
                                                  vertical: 2,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: isCardio
                                                      ? Colors.orange.withAlpha(51)
                                                      : Colors.blue.withAlpha(51),
                                                  borderRadius: BorderRadius.circular(12),
                                                ),
                                                child: Text(
                                                  isCardio ? 'Cardio' : 'Strength',
                                                  style: TextStyle(
                                                    color: isCardio ? Colors.orange : Colors.blue,
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w500,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        GestureDetector(
                                          onTap: () {
                                            value.checkOffExercise(
                                              widget.workoutName,
                                              exercise.name,
                                            );
                                            _startRestTimer();
                                          },
                                          child: Container(
                                            width: 32,
                                            height: 32,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: exercise.isCompleted
                                                  ? Colors.green
                                                  : Colors.grey[600],
                                              border: Border.all(
                                                color: exercise.isCompleted
                                                    ? Colors.green
                                                    : Colors.grey[600]!,
                                                width: 2,
                                              ),
                                            ),
                                            child: exercise.isCompleted
                                                ? const Icon(
                                                    Icons.check,
                                                    color: Colors.white,
                                                    size: 18,
                                                  )
                                                : null,
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (exercise.isCompleted) ...[
                                      const SizedBox(height: 12),
                                      isCardio
                                          ? _buildCardioInputs(exercise, value)
                                          : _buildStrengthInputs(exercise, value),
                                    ],
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 80), // Space for slide-to-finish button
            ],
          ),
          bottomSheet: _isRestTimerVisible
              ? SlideTransition(
                  position: _slideAnimation,
                  child: Container(
                    margin: EdgeInsets.only(
                      bottom: 80, // Account for slide-to-finish button
                      left: 16,
                      right: 16,
                    ),
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1C1C1E),
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withAlpha(77),
                          blurRadius: 10,
                          offset: const Offset(0, -2),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'Rest Time',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          _formatTime(_restSecondsRemaining),
                          style: const TextStyle(
                            color: Colors.redAccent,
                            fontSize: 48,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 16),
                        GestureDetector(
                          onTap: () {
                            _restTimer?.cancel();
                            setState(() {
                              _restSecondsRemaining = 0;
                            });
                            _slideController.reverse().then((_) {
                              if (mounted) {
                                setState(() {
                                  _isRestTimerVisible = false;
                                });
                              }
                            });
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 24,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.grey[700],
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Text(
                              'Skip Rest',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : null,
          floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
          floatingActionButton: Container(
            margin: const EdgeInsets.all(16),
            child: _SlideToFinishButton(
              onFinished: () {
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
            ),
          ),
        );
      },
    );
  }
}

class _SlideToFinishButton extends StatefulWidget {
  final VoidCallback onFinished;

  const _SlideToFinishButton({required this.onFinished});

  @override
  State<_SlideToFinishButton> createState() => _SlideToFinishButtonState();
}

class _SlideToFinishButtonState extends State<_SlideToFinishButton>
    with TickerProviderStateMixin {
  late AnimationController _animationController;
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;
  bool _isDragging = false;
  double _dragPosition = 0.0;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
    
    _pulseAnimation = Tween<double>(
      begin: 1.0,
      end: 1.1,
    ).animate(CurvedAnimation(
      parent: _pulseController,
      curve: Curves.easeInOut,
    ));
    
    _pulseController.repeat(reverse: true);
  }

  @override
  void dispose() {
    _animationController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  void _handlePanUpdate(DragUpdateDetails details, BoxConstraints constraints) {
    final maxDrag = constraints.maxWidth - 60; // Account for thumb size
    setState(() {
      _dragPosition = (_dragPosition + details.delta.dx).clamp(0.0, maxDrag);
    });
  }

  void _handlePanEnd(DragEndDetails details) {
    if (_dragPosition >= 200) { // Threshold for completion
      _animationController.forward().then((_) {
        widget.onFinished();
      });
    } else {
      setState(() {
        _dragPosition = 0.0;
        _isDragging = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 60,
      decoration: BoxDecoration(
        color: const Color(0xFF1C1C1E),
        borderRadius: BorderRadius.circular(30),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(77),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final progress = _dragPosition / (constraints.maxWidth - 60);
          
          return Stack(
            children: [
              // Progress background
              Positioned.fill(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(30),
                  child: LinearProgressIndicator(
                    value: progress,
                    backgroundColor: Colors.transparent,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      Colors.green.withAlpha(77),
                    ),
                  ),
                ),
              ),
              // Center text
              Center(
                child: AnimatedBuilder(
                  animation: _pulseAnimation,
                  builder: (context, child) {
                    return Transform.scale(
                      scale: _isDragging ? 1.0 : _pulseAnimation.value,
                      child: Text(
                        'Slide to Finish',
                        style: TextStyle(
                          color: Colors.white.withAlpha(_isDragging ? 77 : 179),
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    );
                  },
                ),
              ),
              // Draggable thumb
              Positioned(
                left: _dragPosition,
                top: 0,
                bottom: 0,
                child: GestureDetector(
                  onPanStart: (_) => setState(() => _isDragging = true),
                  onPanUpdate: (details) => _handlePanUpdate(details, constraints),
                  onPanEnd: _handlePanEnd,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _isDragging ? Colors.green : Colors.grey[600],
                      boxShadow: [
                        BoxShadow(
                          color: (_isDragging ? Colors.green : Colors.grey[600])!.withAlpha(102),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Icon(
                      Icons.arrow_forward_ios,
                      color: Colors.white,
                      size: _isDragging ? 24 : 20,
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

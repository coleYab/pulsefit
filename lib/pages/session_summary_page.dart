import 'package:flutter/material.dart';
import 'package:gym_app/core/widgets/pulse_widgets.dart';

class SessionSummaryPage extends StatelessWidget {
  final String workoutName;
  final int durationSeconds;
  final double totalVolume;
  final int totalExercises;
  final int completedExercises;

  const SessionSummaryPage({
    super.key,
    required this.workoutName,
    required this.durationSeconds,
    required this.totalVolume,
    required this.totalExercises,
    required this.completedExercises,
  });

  String _formatTime(int totalSeconds) {
    final minutes = totalSeconds ~/ 60;
    final seconds = totalSeconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    final completionRate = totalExercises == 0
        ? 1.0
        : (completedExercises / totalExercises).clamp(0, 1).toDouble();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Session summary'),
      ),
      body: PulseScaffold(
        useSafeArea: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 16),
            Center(
              child: Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: accent,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check,
                  color: Colors.white,
                  size: 40,
                ),
              ),
            ),
            const SizedBox(height: 24),
            const Center(
              child: Text(
                'Workout completed',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              workoutName,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _SummaryStat(
                  label: 'Duration',
                  value: _formatTime(durationSeconds),
                ),
                _SummaryStat(
                  label: 'Volume',
                  value: '${totalVolume.toStringAsFixed(0)} kg',
                ),
                _SummaryStat(
                  label: 'Completed',
                  value: '$completedExercises/$totalExercises',
                ),
              ],
            ),
            const SizedBox(height: 16),
            LinearProgressIndicator(
              value: completionRate,
              backgroundColor: const Color(0xFF1C1C1E),
              color: accent,
            ),
            const SizedBox(height: 24),
            const Text(
              'Nice work! This session has been logged and will be visible in your Analytics.',
              style: TextStyle(
                color: Color(0xFF9E9E9E),
                fontSize: 14,
              ),
            ),
            const Spacer(),
            PulsePrimaryButton(
              label: 'Done',
              onPressed: () {
                Navigator.of(context).pop();
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryStat extends StatelessWidget {
  final String label;
  final String value;

  const _SummaryStat({
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFF9E9E9E),
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

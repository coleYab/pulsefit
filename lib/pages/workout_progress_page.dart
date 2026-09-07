import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:gym_app/data/workout_data.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:provider/provider.dart';

class WorkoutProgressPage extends StatefulWidget {
  const WorkoutProgressPage({super.key});

  @override
  State<WorkoutProgressPage> createState() => _WorkoutProgressPageState();
}

class _WorkoutProgressPageState extends State<WorkoutProgressPage> {
  static const String _settingsBox = 'settings_box';

  final _weeklySessionsController = TextEditingController();
  final _weeklyVolumeController = TextEditingController();

  bool _loading = true;

  Future<List<Map<String, dynamic>>> _loadSessionsFromHive() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    final boxName = uid == null ? 'workout_box' : 'workout_box_$uid';
    final box = await Hive.openBox(boxName);
    final raw = box.get('sessions');
    if (raw is List) {
      return List<Map<String, dynamic>>.from(
        raw.map((e) => Map<String, dynamic>.from(e as Map)),
      );
    }
    return const <Map<String, dynamic>>[];
  }

  String _key(String base) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    return uid == null ? base : '${base}_$uid';
  }

  Future<void> _loadGoals() async {
    final box = await Hive.openBox(_settingsBox);
    final weeklySessions = (box.get(_key('goal_weekly_sessions')) as int?) ?? 3;
    final weeklyVolume = (box.get(_key('goal_weekly_volume_kg')) as int?) ?? 5000;

    _weeklySessionsController.text = weeklySessions.toString();
    _weeklyVolumeController.text = weeklyVolume.toString();

    if (mounted) {
      setState(() => _loading = false);
    }
  }

  Future<void> _saveGoals() async {
    final sessions = int.tryParse(_weeklySessionsController.text.trim());
    final volume = int.tryParse(_weeklyVolumeController.text.trim());

    if (sessions == null || sessions <= 0 || volume == null || volume <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter valid goal values.')),
      );
      return;
    }

    final box = await Hive.openBox(_settingsBox);
    await box.put(_key('goal_weekly_sessions'), sessions);
    await box.put(_key('goal_weekly_volume_kg'), volume);

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Goals saved.')),
    );
  }

  @override
  void initState() {
    super.initState();
    _loadGoals();
  }

  @override
  void dispose() {
    _weeklySessionsController.dispose();
    _weeklyVolumeController.dispose();
    super.dispose();
  }

  DateTime _startOfWeek(DateTime d) {
    final day = DateTime(d.year, d.month, d.day);
    return day.subtract(Duration(days: day.weekday - DateTime.monday));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    Widget buildWithSessions(List<Map<String, dynamic>> sessions) {
      final now = DateTime.now();
      final weekStart = _startOfWeek(now);
      final weekEnd = weekStart.add(const Duration(days: 7));

      int weekSessions = 0;
      double weekVolume = 0;

      for (final s in sessions) {
        final dateString = s['date'] as String?;
        if (dateString == null) continue;
        final dt = DateTime.tryParse(dateString);
        if (dt == null) continue;
        if (dt.isBefore(weekStart) || !dt.isBefore(weekEnd)) continue;

        weekSessions += 1;
        weekVolume += (s['totalVolume'] as num?)?.toDouble() ?? 0;
      }

      final targetSessions =
          int.tryParse(_weeklySessionsController.text.trim()) ?? 3;
      final targetVolume = int.tryParse(_weeklyVolumeController.text.trim()) ?? 5000;

      final sessionsProgress =
          (weekSessions / targetSessions).clamp(0, 1).toDouble();
      final volumeProgress =
          (weekVolume / targetVolume).clamp(0, 1).toDouble();

      Widget goalCard({
        required String title,
        required String subtitle,
        required double progress,
      }) {
        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: cs.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: cs.onSurface.withValues(alpha: 0.08),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                subtitle,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: cs.onSurface.withValues(alpha: 0.75),
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 10,
                  backgroundColor: cs.onSurface.withValues(alpha: 0.10),
                  valueColor: AlwaysStoppedAnimation<Color>(cs.primary),
                ),
              ),
            ],
          ),
        );
      }

      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'This week',
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 12),
          goalCard(
            title: 'Sessions',
            subtitle: '$weekSessions / $targetSessions workouts',
            progress: sessionsProgress,
          ),
          const SizedBox(height: 12),
          goalCard(
            title: 'Training volume',
            subtitle: '${weekVolume.toStringAsFixed(0)} / $targetVolume kg',
            progress: volumeProgress,
          ),
          const SizedBox(height: 18),
          Text(
            'Goals',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _weeklySessionsController,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Weekly workout sessions',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _weeklyVolumeController,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Weekly volume goal (kg)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: FilledButton(
              onPressed: _saveGoals,
              child: const Text('Save goals'),
            ),
          ),
          const SizedBox(height: 16),
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Workout progress'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Builder(
              builder: (context) {
                WorkoutData? workoutData;
                try {
                  workoutData = Provider.of<WorkoutData>(context, listen: false);
                } catch (_) {
                  workoutData = null;
                }

                if (workoutData != null) {
                  return buildWithSessions(workoutData.getSessionHistory());
                }

                return FutureBuilder<List<Map<String, dynamic>>>(
                  future: _loadSessionsFromHive(),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final sessions = snapshot.data ?? const <Map<String, dynamic>>[];
                    return buildWithSessions(sessions);
                  },
                );
              },
            ),
    );
  }
}

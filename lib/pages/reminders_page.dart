import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:gym_app/services/notification_service.dart';
import 'package:gym_app/pages/profile_page.dart';
import 'package:gym_app/services/sync_service.dart';
import 'package:hive/hive.dart';
import 'package:timezone/timezone.dart' as tz;

class RemindersPage extends StatefulWidget {
  const RemindersPage({super.key});

  @override
  State<RemindersPage> createState() => _RemindersPageState();
}

class _RemindersPageState extends State<RemindersPage> {
  late Box _box;
  bool _loading = true;

  String? _goal; // 'lose', 'gain', or 'maintain'

  bool _workoutEnabled = false;
  List<TimeOfDay> _workoutTimes = [
    TimeOfDay(hour: 7, minute: 0),
    TimeOfDay(hour: 18, minute: 0),
  ];
  List<int> _workoutDays = [1, 3, 5];

  bool _hydrationEnabled = false;
  TimeOfDay _hydrationTime = const TimeOfDay(hour: 10, minute: 0);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final uid = FirebaseAuth.instance.currentUser?.uid ?? 'anon';
    _box = await Hive.openBox('reminders_box_$uid');

    // Load goal from profile (Firestore)
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        final doc = await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .get();
        if (doc.exists) {
          final data = doc.data();
          if (data != null) {
            _goal = (data['goal'] as String?) ?? 'maintain';
          }
        }
      }
    } catch (_) {
      // Ignore profile errors here; fall back to neutral messages.
    }

    setState(() {
      _workoutEnabled = _box.get('workoutEnabled', defaultValue: false) as bool;

      // New multi-time format: list of "H:M" strings
      final wts = _box.get('workoutTimes');
      if (wts is List) {
        final List<TimeOfDay> parsed = [];
        for (final item in wts) {
          if (item is String) {
            final parts = item.split(':');
            if (parts.length == 2) {
              final h = int.tryParse(parts[0]);
              final m = int.tryParse(parts[1]);
              if (h != null && m != null) {
                parsed.add(TimeOfDay(hour: h, minute: m));
              }
            }
          }
        }
        if (parsed.isNotEmpty) {
          _workoutTimes = parsed;
        }
      } else {
        // Backwards compatibility: single workoutTime string
        final wt = _box.get('workoutTime');
        if (wt is String) {
          final parts = wt.split(':');
          if (parts.length == 2) {
            final h = int.tryParse(parts[0]);
            final m = int.tryParse(parts[1]);
            if (h != null && m != null) {
              _workoutTimes = [TimeOfDay(hour: h, minute: m)];
            }
          }
        }
      }

      _hydrationEnabled =
          _box.get('hydrationEnabled', defaultValue: false) as bool;
      final ht = _box.get('hydrationTime');
      if (ht is String) {
        final parts = ht.split(':');
        if (parts.length == 2) {
          final h = int.tryParse(parts[0]);
          final m = int.tryParse(parts[1]);
          if (h != null && m != null) {
            _hydrationTime = TimeOfDay(hour: h, minute: m);
          }
        }
      }

      final days = _box.get('workoutDays');
      if (days is List) {
        _workoutDays = days.cast<int>();
      }

      _loading = false;
    });
  }

  String _workoutBody() {
    switch (_goal) {
      case 'lose':
        return 'Time for your fat loss workout. Stay consistent and keep moving.';
      case 'gain':
        return 'Time to lift heavy and build muscle. Log your session afterwards.';
      case 'maintain':
      default:
        return 'Time to train and log your session.';
    }
  }

  String _hydrationBody() {
    switch (_goal) {
      case 'lose':
        return 'Drink some water. Staying hydrated helps control appetite.';
      case 'gain':
        return 'Drink water to support recovery and muscle growth.';
      case 'maintain':
      default:
        return 'Drink some water and stay hydrated.';
    }
  }

  Future<void> _pickTime({required bool isWorkout}) async {
    final initial = isWorkout ? _workoutTimes.first : _hydrationTime;
    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
    );
    if (picked == null) return;

    setState(() {
      if (isWorkout) {
        if (_workoutTimes.isEmpty) {
          _workoutTimes = [picked];
        } else {
          _workoutTimes[0] = picked;
        }
      } else {
        _hydrationTime = picked;
      }
    });
  }

  Future<void> _pickWorkoutTimeAt(int index) async {
    final initial = _workoutTimes[index];
    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
    );
    if (picked == null) return;

    setState(() {
      _workoutTimes[index] = picked;
    });
  }

  Future<void> _save() async {
    await NotificationService().init();

    await _box.put('workoutEnabled', _workoutEnabled);
    await _box.put(
      'workoutTimes',
      _workoutTimes
          .map((t) => '${t.hour}:${t.minute}')
          .toList(),
    );
    await _box.put('workoutDays', _workoutDays);
    await _box.put('hydrationEnabled', _hydrationEnabled);
    await _box.put(
        'hydrationTime', '${_hydrationTime.hour}:${_hydrationTime.minute}');

    try {
      await SyncService().pushRemindersFromHive();
    } catch (_) {
      // ignore sync errors
    }

    // Cancel existing workout notifications (ids 110-179)
    for (int weekday = 1; weekday <= 7; weekday++) {
      for (int i = 0; i < 10; i++) {
        await NotificationService().cancel(110 + weekday * 10 + i);
      }
    }

    if (_workoutEnabled && _workoutDays.isNotEmpty && _workoutTimes.isNotEmpty) {
      final t = _workoutTimes.first;
      for (final weekday in _workoutDays) {
        await NotificationService().scheduleWeeklyNotification(
          id: 110 + weekday * 10,
          weekday: weekday,
          time: t,
          title: 'Workout reminder',
          body: _workoutBody(),
          payload: '/notifications',
        );
      }
    }

    if (_hydrationEnabled) {
      await NotificationService().scheduleDailyNotification(
        id: 2,
        time: _hydrationTime,
        title: 'Hydration reminder',
        body: _hydrationBody(),
        payload: '/notifications',
      );
    } else {
      await NotificationService().cancel(2);
    }

    final pending = await NotificationService().pendingRequests();
    debugPrint('RemindersPage: pending notifications=${pending.length}');
    for (final p in pending.take(8)) {
      debugPrint('RemindersPage: pending id=${p.id} title=${p.title} body=${p.body}');
    }

    if (mounted) {
      String motivationLine() {
        switch (_goal) {
          case 'lose':
            return 'Small wins add up. Consistency burns the difference.';
          case 'gain':
            return 'Show up, lift with intent, recover like a pro.';
          case 'maintain':
          default:
            return 'Keep the streak alive—your future self will thank you.';
        }
      }

      String weekdayLabel(int w) {
        switch (w) {
          case 1:
            return 'Mon';
          case 2:
            return 'Tue';
          case 3:
            return 'Wed';
          case 4:
            return 'Thu';
          case 5:
            return 'Fri';
          case 6:
            return 'Sat';
          case 7:
            return 'Sun';
          default:
            return '';
        }
      }

      final workoutDaysSummary = _workoutDays.isEmpty
          ? ''
          : _workoutDays.map(weekdayLabel).where((e) => e.isNotEmpty).join(', ');
      final workoutTimesSummary = _workoutTimes.isEmpty
          ? ''
          : _workoutTimes.map((t) => t.format(context)).join(', ');

      final parts = <String>[];
      if (_workoutEnabled && workoutDaysSummary.isNotEmpty && workoutTimesSummary.isNotEmpty) {
        parts.add('Workouts: $workoutDaysSummary at $workoutTimesSummary');
      }
      if (_hydrationEnabled) {
        parts.add('Hydration: daily at ${_hydrationTime.format(context)}');
      }

      final summary = parts.isEmpty ? 'Your reminders are saved.' : parts.join('  •  ');

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Locked in. $summary\n${motivationLine()}'),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 3),
        ),
      );
    }
  }

  Future<void> _testNotification() async {
    await NotificationService().init();
    final now = tz.TZDateTime.now(tz.local);
    final when = now.add(const Duration(seconds: 10));
    await NotificationService().scheduleOneTimeNotification(
      id: 999001,
      dateTime: when,
      title: 'PulseFit test',
      body: 'If you see this, reminders work.',
      payload: '/notifications',
    );

    final pending = await NotificationService().pendingRequests();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Test scheduled for ${TimeOfDay.fromDateTime(when).format(context)} (pending: ${pending.length})',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Reminders'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Reminders',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                  if (_goal != null) ...[
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            'Current goal: ${_goal == 'lose' ? 'Lose fat' : _goal == 'gain' ? 'Gain muscle' : 'Maintain'}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.grey,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const ProfilePage(),
                              ),
                            );
                          },
                          child: const Text(
                            'Edit in profile',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 12),
                  SwitchListTile(
                    title: const Text('Workout reminder'),
                    subtitle: Text(
                      'On selected days at ${_workoutTimes.map((t) => t.format(context)).join(', ')}',
                    ),
                    value: _workoutEnabled,
                    onChanged: (v) {
                      setState(() => _workoutEnabled = v);
                    },
                  ),
                  ...List.generate(_workoutTimes.length, (index) {
                    final labelIndex = index + 1;
                    return ListTile(
                      title: Text('Workout time $labelIndex'),
                      subtitle: Text(_workoutTimes[index].format(context)),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.access_time),
                            onPressed: () => _pickWorkoutTimeAt(index),
                          ),
                          if (_workoutTimes.length > 1)
                            IconButton(
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () {
                                setState(() {
                                  _workoutTimes.removeAt(index);
                                });
                              },
                            ),
                        ],
                      ),
                    );
                  }),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () {
                        setState(() {
                          if (_workoutTimes.length < 6) {
                            _workoutTimes.add(const TimeOfDay(hour: 18, minute: 0));
                          }
                        });
                      },
                      icon: const Icon(Icons.add),
                      label: const Text('Add workout time'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: List<Widget>.generate(7, (index) {
                      const labels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
                      final weekday = index + 1; // 1=Mon
                      final selected = _workoutDays.contains(weekday);
                      return FilterChip(
                        label: Text(labels[index]),
                        selected: selected,
                        onSelected: (v) {
                          setState(() {
                            if (v) {
                              if (!_workoutDays.contains(weekday)) {
                                _workoutDays.add(weekday);
                              }
                            } else {
                              _workoutDays.remove(weekday);
                            }
                          });
                        },
                      );
                    }),
                  ),
                  const Divider(),
                  SwitchListTile(
                    title: const Text('Hydration reminder'),
                    subtitle: Text(
                      'Daily at ${_hydrationTime.format(context)}',
                    ),
                    value: _hydrationEnabled,
                    onChanged: (v) {
                      setState(() => _hydrationEnabled = v);
                    },
                  ),
                  ListTile(
                    title: const Text('Hydration time'),
                    subtitle: Text(_hydrationTime.format(context)),
                    trailing: const Icon(Icons.access_time),
                    onTap: () => _pickTime(isWorkout: false),
                  ),
                  const Spacer(),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _testNotification,
                      icon: const Icon(Icons.notifications_active_outlined),
                      label: const Text('Test notification (10 sec)'),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _save,
                      child: const Text('Save'),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

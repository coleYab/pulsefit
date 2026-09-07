import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:gym_app/services/notification_service.dart';

class PlanScheduleSheet extends StatefulWidget {
  final String planName;
  final String initialRepeat; // 'none' | 'daily' | 'weekly'
  final DateTime? initialDate;
  final Set<int> initialWeekdays;
  final TimeOfDay initialTime;
  final bool initialSendReminder;
  final int initialReminderMinutesBefore; // 0 | 15 | 60
  final Future<void> Function({
    required String repeat,
    required DateTime? date,
    required Set<int> weekdays,
    required TimeOfDay time,
    required bool sendReminder,
    required int reminderMinutesBefore,
  }) onSave;
  final Future<void> Function()? onRemove;

  const PlanScheduleSheet({
    super.key,
    required this.planName,
    required this.initialRepeat,
    required this.initialDate,
    required this.initialWeekdays,
    required this.initialTime,
    required this.initialSendReminder,
    required this.initialReminderMinutesBefore,
    required this.onSave,
    required this.onRemove,
  });

  @override
  State<PlanScheduleSheet> createState() => _PlanScheduleSheetState();
}

class _PlanScheduleSheetState extends State<PlanScheduleSheet> {
  late String _repeat;
  DateTime? _date;
  late Set<int> _weekdays;
  late TimeOfDay _time;
  late bool _sendReminder;
  late int _reminderMinutesBefore;
  bool _saving = false;

  Future<void> _closeSheet() async {
    final didPop = await Navigator.of(context).maybePop();
    if (didPop) return;
    if (!mounted) return;
    Navigator.of(context, rootNavigator: true).pop();
  }

  @override
  void initState() {
    super.initState();
    _repeat = widget.initialRepeat;
    _date = widget.initialDate;
    _weekdays = {...widget.initialWeekdays};
    _time = widget.initialTime;
    _sendReminder = widget.initialSendReminder;
    _reminderMinutesBefore = widget.initialReminderMinutesBefore;
  }

  String _weekdayLabel(int weekday) {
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
        return weekday.toString();
    }
  }

  Future<void> _pickTimeWheel() async {
    final initial = DateTime(
      2020,
      1,
      1,
      _time.hour,
      _time.minute,
    );

    if (!mounted) return;

    DateTime temp = initial;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Theme.of(context).cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return SafeArea(
          child: SizedBox(
            height: 320,
            child: Column(
              children: [
                Row(
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Cancel'),
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: () {
                        setState(() {
                          _time = TimeOfDay(
                            hour: temp.hour,
                            minute: temp.minute,
                          );
                        });
                        Navigator.of(context).pop();
                      },
                      child: const Text('Done'),
                    ),
                  ],
                ),
                const Divider(height: 1),
                Expanded(
                  child: CupertinoDatePicker(
                    mode: CupertinoDatePickerMode.time,
                    initialDateTime: initial,
                    use24hFormat: false,
                    onDateTimeChanged: (dt) {
                      temp = dt;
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

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final initial = _date ?? DateTime(now.year, now.month, now.day);

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 2),
    );
    if (picked == null) return;
    setState(() {
      _date = DateTime(picked.year, picked.month, picked.day);
    });
  }

  String _formatDate(DateTime date) {
    return '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  }

  Future<void> _save() async {
    final messenger = ScaffoldMessenger.of(context);
    final rootMessenger = ScaffoldMessenger.of(
      Navigator.of(context, rootNavigator: true).context,
    );
    if (_repeat == 'weekly' && _weekdays.isEmpty) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Pick at least one day.')),
      );
      return;
    }

    if (_repeat == 'none' && _date == null) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Pick a date.')),
      );
      return;
    }

    setState(() {
      _saving = true;
    });

    try {
      try {
        await widget.onSave(
          repeat: _repeat,
          date: _date,
          weekdays: _weekdays,
          time: _time,
          sendReminder: _sendReminder,
          reminderMinutesBefore: _reminderMinutesBefore,
        );
      } catch (_) {
        if (!mounted) return;
        rootMessenger.showSnackBar(
          const SnackBar(content: Text('Failed to save schedule.')),
        );
        return;
      }

      int? pendingCount;
      try {
        final pending = await NotificationService().pendingRequests();
        pendingCount = pending.length;
        debugPrint('PlanScheduleSheet: pending notifications=${pending.length}');
        for (final p in pending.take(8)) {
          debugPrint(
            'PlanScheduleSheet: pending id=${p.id} title=${p.title} body=${p.body}',
          );
        }
      } catch (e) {
        debugPrint('PlanScheduleSheet: pending requests read failed: $e');
      }

      if (!mounted) return;
      await _closeSheet();
      rootMessenger.showSnackBar(
        SnackBar(
          content: Text(
            pendingCount == null
                ? 'Schedule saved.'
                : 'Schedule saved (${pendingCount} scheduled).',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
        });
      }
    }
  }

  Future<void> _remove() async {
    final remove = widget.onRemove;
    if (remove == null) return;

    setState(() {
      _saving = true;
    });

    try {
      await remove();
      if (!mounted) return;
      await _closeSheet();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Schedule removed.')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Failed to remove schedule.')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomPadding = MediaQuery.of(context).viewInsets.bottom;
    final accent = Theme.of(context).colorScheme.primary;

    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: 16 + bottomPadding,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Schedule',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close, color: Color(0xFF9E9E9E)),
                onPressed: _saving ? null : () => Navigator.of(context).pop(),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            widget.planName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Color(0xFF9E9E9E),
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Repeat',
            style: TextStyle(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Theme.of(context).scaffoldBackgroundColor,
              borderRadius: BorderRadius.circular(16),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: _repeat,
                isExpanded: true,
                items: const [
                  DropdownMenuItem(
                    value: 'none',
                    child: Text('Does not repeat'),
                  ),
                  DropdownMenuItem(
                    value: 'daily',
                    child: Text('Every Day'),
                  ),
                  DropdownMenuItem(
                    value: 'weekly',
                    child: Text('Every Week'),
                  ),
                ],
                onChanged: _saving
                    ? null
                    : (val) {
                        if (val == null) return;
                        setState(() {
                          _repeat = val;
                          if (_repeat == 'daily') {
                            _weekdays = {1, 2, 3, 4, 5, 6, 7};
                          }
                        });
                      },
              ),
            ),
          ),
          const SizedBox(height: 14),
          if (_repeat == 'none')
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Date',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 10),
                GestureDetector(
                  onTap: _saving ? null : _pickDate,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: Theme.of(context).scaffoldBackgroundColor,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            _date == null ? 'Pick a date' : _formatDate(_date!),
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: _date == null
                                  ? const Color(0xFF9E9E9E)
                                  : null,
                            ),
                          ),
                        ),
                        const Icon(
                          Icons.calendar_today_outlined,
                          color: Color(0xFF9E9E9E),
                          size: 18,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
              ],
            ),
          if (_repeat == 'weekly')
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Days',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (int weekday = 1; weekday <= 7; weekday++)
                      ChoiceChip(
                        selected: _weekdays.contains(weekday),
                        label: Text(_weekdayLabel(weekday)),
                        onSelected: _saving
                            ? null
                            : (selected) {
                                setState(() {
                                  if (selected) {
                                    _weekdays.add(weekday);
                                  } else {
                                    _weekdays.remove(weekday);
                                  }
                                });
                              },
                        selectedColor: accent,
                        backgroundColor:
                            Theme.of(context).scaffoldBackgroundColor,
                        labelStyle: TextStyle(
                          color: _weekdays.contains(weekday)
                              ? Colors.white
                              : Theme.of(context)
                                  .textTheme
                                  .bodyMedium
                                  ?.color,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
              ],
            ),
          const Text(
            'Time',
            style: TextStyle(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          GestureDetector(
            onTap: _saving ? null : _pickTimeWheel,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: Theme.of(context).scaffoldBackgroundColor,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _time.format(context),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  const Icon(
                    Icons.access_time,
                    color: Color(0xFF9E9E9E),
                    size: 18,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Notification',
            style: TextStyle(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          Container(
            decoration: BoxDecoration(
              color: Theme.of(context).scaffoldBackgroundColor,
              borderRadius: BorderRadius.circular(16),
            ),
            child: SwitchListTile(
              title: const Text('Send Reminder'),
              value: _sendReminder,
              onChanged: _saving
                  ? null
                  : (val) {
                      setState(() {
                        _sendReminder = val;
                      });
                    },
            ),
          ),
          const SizedBox(height: 10),
          if (_sendReminder)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: Theme.of(context).scaffoldBackgroundColor,
                borderRadius: BorderRadius.circular(16),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<int>(
                  value: _reminderMinutesBefore,
                  isExpanded: true,
                  items: const [
                    DropdownMenuItem(
                      value: 0,
                      child: Text('At time of event'),
                    ),
                    DropdownMenuItem(
                      value: 15,
                      child: Text('15 min before'),
                    ),
                    DropdownMenuItem(
                      value: 60,
                      child: Text('1 hour before'),
                    ),
                  ],
                  onChanged: _saving
                      ? null
                      : (val) {
                          if (val == null) return;
                          setState(() {
                            _reminderMinutesBefore = val;
                          });
                        },
                ),
              ),
            ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Save schedule'),
            ),
          ),
        ],
      ),
    );
  }
}

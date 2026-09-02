class PlanSchedule {
  final String planId;
  final String repeat; // 'none' | 'daily' | 'weekly'
  final String? date; // yyyy-MM-dd (only for repeat == 'none')
  final List<int> weekdays;
  final int hour;
  final int minute;
  final bool sendReminder;
  final int reminderMinutesBefore;

  const PlanSchedule({
    required this.planId,
    required this.repeat,
    required this.date,
    required this.weekdays,
    required this.hour,
    required this.minute,
    required this.sendReminder,
    required this.reminderMinutesBefore,
  });

  factory PlanSchedule.fromJson(Map<String, dynamic> json) {
    final repeat = (json['repeat'] as String?)?.trim().toLowerCase();
    final normalizedRepeat =
        (repeat == 'none' || repeat == 'daily' || repeat == 'weekly')
            ? repeat
            : null;

    return PlanSchedule(
      planId: json['planId'] as String? ?? '',
      repeat: normalizedRepeat ?? 'weekly',
      date: json['date'] as String?,
      weekdays: (json['weekdays'] as List?)
              ?.map((e) => int.tryParse(e.toString()) ?? 1)
              .toList() ??
          const <int>[],
      hour: (json['hour'] as num?)?.toInt() ?? 8,
      minute: (json['minute'] as num?)?.toInt() ?? 0,
      sendReminder: (json['sendReminder'] as bool?) ?? true,
      reminderMinutesBefore:
          (json['reminderMinutesBefore'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'planId': planId,
      'repeat': repeat,
      'date': date,
      'weekdays': weekdays,
      'hour': hour,
      'minute': minute,
      'sendReminder': sendReminder,
      'reminderMinutesBefore': reminderMinutesBefore,
    };
  }
}

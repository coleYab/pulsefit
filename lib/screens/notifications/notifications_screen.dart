import 'dart:ui';

import 'package:flutter/material.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final List<Map<String, dynamic>> notificationArr = [
    {
      'id': 'welcome',
      'image': 'assets/img/Workout1.png',
      'title': 'Welcome to PulseFit! Set up your first plan.',
      'createdAt':
          DateTime.now().subtract(const Duration(hours: 2)).toIso8601String(),
      'isRead': false,
    },
    {
      'id': 'water',
      'image': 'assets/img/Workout2.png',
      'title': 'Reminder: Drink water today.',
      'createdAt':
          DateTime.now().subtract(const Duration(hours: 5)).toIso8601String(),
      'isRead': false,
    },
    {
      'id': 'lower_body',
      'image': 'assets/img/Workout3.png',
      'title': 'Don’t miss your lower body workout',
      'createdAt':
          DateTime.now().subtract(const Duration(days: 1)).toIso8601String(),
      'isRead': true,
    },
  ];

  DateTime? _createdAtOf(Map<String, dynamic> nObj) {
    final createdAtRaw = (nObj['createdAt'] as String?)?.trim();
    if (createdAtRaw == null || createdAtRaw.isEmpty) return null;
    return DateTime.tryParse(createdAtRaw);
  }

  String _idOf(Map<String, dynamic> nObj, int fallbackIndex) {
    final raw = (nObj['id'] as String?)?.trim();
    if (raw != null && raw.isNotEmpty) return raw;
    final dt = _createdAtOf(nObj);
    return '${dt?.millisecondsSinceEpoch ?? 0}_$fallbackIndex';
  }

  bool _isReadOf(Map<String, dynamic> nObj) => (nObj['isRead'] as bool?) ?? false;

  void _toggleRead(String id) {
    setState(() {
      final idx = notificationArr.indexWhere(
        (n) => _idOf(n, notificationArr.indexOf(n)) == id,
      );
      if (idx < 0) return;
      final current = Map<String, dynamic>.from(notificationArr[idx]);
      current['isRead'] = !(_isReadOf(current));
      notificationArr[idx] = current;
    });
  }

  void _deleteById(String id) {
    setState(() {
      notificationArr.removeWhere(
        (n) => _idOf(n, notificationArr.indexOf(n)) == id,
      );
    });
  }

  void _markAllRead() {
    setState(() {
      for (int i = 0; i < notificationArr.length; i++) {
        final current = Map<String, dynamic>.from(notificationArr[i]);
        current['isRead'] = true;
        notificationArr[i] = current;
      }
    });
  }

  void _clearAll() {
    setState(() {
      notificationArr.clear();
    });
  }

  String _timeAgo(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inSeconds < 45) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
    if (diff.inHours < 24) return '${diff.inHours} h ago';
    if (diff.inDays < 7) return '${diff.inDays} d ago';
    final weeks = (diff.inDays / 7).floor();
    if (weeks < 5) return '${weeks} w ago';
    final months = (diff.inDays / 30).floor();
    if (months < 12) return '${months} mo ago';
    final years = (diff.inDays / 365).floor();
    return '${years} y ago';
  }

  @override
  Widget build(BuildContext context) {
    final bg = Theme.of(context).scaffoldBackgroundColor;
    final card = Theme.of(context).cardColor;
    final primary = Theme.of(context).colorScheme.primary;

    final now = DateTime.now();
    bool isSameDay(DateTime a, DateTime b) =>
        a.year == b.year && a.month == b.month && a.day == b.day;

    final sorted = [...notificationArr]
      ..sort((a, b) {
        final aDt = _createdAtOf(a);
        final bDt = _createdAtOf(b);
        if (aDt == null && bDt == null) return 0;
        if (aDt == null) return 1;
        if (bDt == null) return -1;
        return bDt.compareTo(aDt);
      });

    final today = <Map<String, dynamic>>[];
    final thisWeek = <Map<String, dynamic>>[];
    final earlier = <Map<String, dynamic>>[];

    for (final n in sorted) {
      final dt = _createdAtOf(n);
      if (dt == null) {
        earlier.add(n);
        continue;
      }
      if (isSameDay(dt, now)) {
        today.add(n);
        continue;
      }
      final diffDays = now.difference(dt).inDays;
      if (diffDays >= 0 && diffDays < 7) {
        thisWeek.add(n);
      } else {
        earlier.add(n);
      }
    }

    final groups = <({String title, List<Map<String, dynamic>> items})>[
      (title: 'Today', items: today),
      (title: 'This week', items: thisWeek),
      (title: 'Earlier', items: earlier),
    ].where((g) => g.items.isNotEmpty).toList();

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        centerTitle: true,
        elevation: 0,
        leading: IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.arrow_back_ios_new_rounded),
        ),
        title: const Text(
          'Notification',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_horiz),
            onSelected: (value) {
              if (value == 'mark_all_read') {
                _markAllRead();
              } else if (value == 'clear_all') {
                _clearAll();
              }
            },
            itemBuilder: (context) {
              return <PopupMenuEntry<String>>[
                const PopupMenuItem<String>(
                  value: 'mark_all_read',
                  child: Text('Mark all as read'),
                ),
                const PopupMenuItem<String>(
                  value: 'clear_all',
                  child: Text('Clear all'),
                ),
              ];
            },
          ),
        ],
      ),
      backgroundColor: bg,
      body: notificationArr.isEmpty
          ? const _EmptyState()
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(25, 10, 25, 18),
              itemCount: groups.fold<int>(0, (sum, g) => sum + 1 + g.items.length),
              itemBuilder: (context, index) {
                int cursor = 0;
                for (final g in groups) {
                  if (index == cursor) {
                    return _SectionHeader(title: g.title);
                  }
                  cursor++;
                  final localIndex = index - cursor;
                  if (localIndex >= 0 && localIndex < g.items.length) {
                    final nObj = g.items[localIndex];
                    final createdAt = _createdAtOf(nObj);
                    final id = _idOf(nObj, localIndex);

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Dismissible(
                        key: ValueKey('notif_$id'),
                        direction: DismissDirection.horizontal,
                        confirmDismiss: (direction) async {
                          if (direction == DismissDirection.startToEnd) {
                            _toggleRead(id);
                            return false;
                          }
                          if (direction == DismissDirection.endToStart) {
                            _deleteById(id);
                            return true;
                          }
                          return false;
                        },
                        background: _SwipeBackground(
                          alignment: Alignment.centerLeft,
                          color: primary.withValues(alpha: 0.25),
                          icon: Icons.done_rounded,
                          label: _isReadOf(nObj) ? 'Mark unread' : 'Mark read',
                        ),
                        secondaryBackground: const _SwipeBackground(
                          alignment: Alignment.centerRight,
                          color: Color(0x33EF4444),
                          icon: Icons.delete_outline_rounded,
                          label: 'Delete',
                          foreground: Color(0xFFEF4444),
                        ),
                        child: _NotificationRow(
                          nObj: nObj,
                          cardColor: card,
                          primary: primary,
                          timeAgo: createdAt == null ? '' : _timeAgo(createdAt),
                          createdAt: createdAt,
                          isRead: _isReadOf(nObj),
                        ),
                      ),
                    );
                  }
                  cursor += g.items.length;
                }

                return const SizedBox.shrink();
              },
            ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;

  const _SectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isLight = theme.brightness == Brightness.light;
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 10, 2, 10),
      child: Text(
        title.toUpperCase(),
        style: theme.textTheme.labelMedium?.copyWith(
          color: isLight
              ? const Color(0xFF64748B)
              : theme.colorScheme.onSurface.withValues(alpha: 0.6),
          fontWeight: FontWeight.w800,
          letterSpacing: 1.1,
        ),
      ),
    );
  }
}

class _SwipeBackground extends StatelessWidget {
  final Alignment alignment;
  final Color color;
  final IconData icon;
  final String label;
  final Color? foreground;

  const _SwipeBackground({
    required this.alignment,
    required this.color,
    required this.icon,
    required this.label,
    this.foreground,
  });

  @override
  Widget build(BuildContext context) {
    final fg = foreground ?? Theme.of(context).colorScheme.primary;
    return Container(
      alignment: alignment,
      padding: const EdgeInsets.symmetric(horizontal: 18),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: fg),
          const SizedBox(width: 8),
          Text(
            label,
            style: TextStyle(color: fg, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.notifications_off_outlined,
              size: 44,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 12),
            const Text(
              'All caught up',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'No new notifications right now.',
              style: TextStyle(
                color: Color(0xFF9E9E9E),
                fontSize: 12,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _NotificationRow extends StatelessWidget {
  final Map<String, dynamic> nObj;
  final Color cardColor;
  final Color primary;
  final String timeAgo;
  final DateTime? createdAt;
  final bool isRead;

  const _NotificationRow({
    required this.nObj,
    required this.cardColor,
    required this.primary,
    required this.timeAgo,
    required this.createdAt,
    required this.isRead,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isLight = theme.brightness == Brightness.light;
    final titleColor = isLight ? const Color(0xFF0F172A) : Colors.white;
    final subtitleColor = isLight ? const Color(0xFF64748B) : const Color(0xFF9E9E9E);

    final title = (nObj['title'] as String?) ?? '';
    final time = timeAgo;

    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () {
        showGeneralDialog<void>(
          context: context,
          barrierDismissible: true,
          barrierLabel: 'Notification',
          barrierColor: Colors.black.withValues(alpha: 0.35),
          pageBuilder: (dialogContext, _, __) {
            final theme = Theme.of(dialogContext);
            final isLight = theme.brightness == Brightness.light;
            final modalBg = (isLight ? Colors.white : theme.cardColor)
                .withValues(alpha: isLight ? 0.55 : 0.18);
            final border = Colors.white.withValues(alpha: isLight ? 0.55 : 0.12);
            final onText =
                isLight ? const Color(0xFF0F172A) : theme.colorScheme.onSurface;

            return Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(22),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                    child: Container(
                      width: double.infinity,
                      constraints: const BoxConstraints(maxWidth: 360),
                      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                      decoration: BoxDecoration(
                        color: modalBg,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: border, width: 1),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.18),
                            blurRadius: 22,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Notification',
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    color: onText,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              IconButton(
                                onPressed: () => Navigator.of(dialogContext).pop(),
                                icon: Icon(Icons.close_rounded, color: onText),
                                visualDensity: VisualDensity.compact,
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            title,
                            style: theme.textTheme.bodyLarge?.copyWith(
                              color: onText,
                              fontWeight: FontWeight.w600,
                              height: 1.3,
                            ),
                          ),
                          if (time.trim().isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Icon(
                                  Icons.schedule_rounded,
                                  size: 16,
                                  color: onText.withValues(alpha: 0.75),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  time,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: onText.withValues(alpha: 0.75),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ],
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: onText,
                                    side: BorderSide(
                                      color: onText.withValues(alpha: 0.28),
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                  ),
                                  onPressed: () => Navigator.of(dialogContext).pop(),
                                  child: const Text('Close'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(30),
              child: Image.asset(
                (nObj['image'] as String?) ?? 'assets/img/Workout1.png',
                width: 48,
                height: 48,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(width: 15),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: titleColor.withValues(alpha: isRead ? 0.72 : 1),
                      fontWeight: isRead ? FontWeight.w600 : FontWeight.w800,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    time,
                    style: TextStyle(
                      color: subtitleColor,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              color: primary,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}

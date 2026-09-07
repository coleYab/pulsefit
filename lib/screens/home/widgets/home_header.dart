import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:gym_app/data/in_app_notifications_repository.dart';
import 'package:gym_app/core/navigation/navigation_controller.dart';
import 'package:provider/provider.dart';

class HomeHeader extends StatelessWidget {
  final String greeting;
  final String displayName;
  final String? profileImagePath;
  final VoidCallback? onAvatarTap;
  final int? pendingSyncCount;

  const HomeHeader({
    super.key,
    required this.greeting,
    required this.displayName,
    this.profileImagePath,
    this.onAvatarTap,
    this.pendingSyncCount,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isLight = theme.brightness == Brightness.light;
    final greetingColor = isLight
        ? theme.colorScheme.onSurface.withValues(alpha: 0.65)
        : const Color(0xFF9E9E9E);
    final nameColor = isLight ? theme.colorScheme.onSurface : Colors.white;
    final pending = pendingSyncCount ?? 0;
    final isSynced = pending == 0;

    final path = (profileImagePath ?? '').trim();
    final hasImage = path.isNotEmpty && File(path).existsSync();

    final notifRepo = InAppNotificationsRepository();
    final notifListenable = notifRepo.listenableSync();

    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TweenAnimationBuilder<double>(
                  tween: Tween<double>(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 420),
                  curve: Curves.easeOut,
                  builder: (context, t, child) {
                    return Opacity(
                      opacity: t,
                      child: Transform.translate(
                        offset: Offset(0, 10 * (1 - t)),
                        child: child,
                      ),
                    );
                  },
                  child: Text(
                    '$greeting,',
                    style: TextStyle(
                      color: greetingColor,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                TweenAnimationBuilder<double>(
                  tween: Tween<double>(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 520),
                  curve: Curves.easeOut,
                  builder: (context, t, child) {
                    return Opacity(
                      opacity: t,
                      child: Transform.translate(
                        offset: Offset(0, 12 * (1 - t)),
                        child: child,
                      ),
                    );
                  },
                  child: Text(
                    displayName,
                    style: TextStyle(
                      color: nameColor,
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      letterSpacing: isLight ? -0.6 : null,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: isSynced
                        ? theme.colorScheme.primary.withValues(alpha: 0.14)
                        : Colors.orange.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: isSynced
                          ? theme.colorScheme.primary.withValues(alpha: 0.22)
                          : Colors.orange.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isSynced ? Icons.cloud_done_outlined : Icons.cloud_off_outlined,
                        size: 14,
                        color: isSynced ? theme.colorScheme.primary : Colors.orange,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        isSynced ? 'Synced' : 'Not synced ($pending)',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: isSynced
                              ? theme.colorScheme.primary
                              : Colors.orange,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (notifListenable == null)
            IconButton(
              iconSize: 26,
              padding: const EdgeInsets.all(10),
              constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
              icon: Icon(
                Icons.notifications_outlined,
                color: isLight
                    ? theme.colorScheme.onSurface.withValues(alpha: 0.9)
                    : Colors.white,
              ),
              onPressed: () {
                HapticFeedback.lightImpact();
                context.push('/notifications');
              },
            )
          else
            ValueListenableBuilder(
              valueListenable: notifListenable,
              builder: (context, box, _) {
                int unread = 0;
                for (final v in box.values) {
                  if (v is Map) {
                    final isRead = v['isRead'] == true;
                    if (!isRead) unread++;
                  }
                }

                final showBadge = unread > 0;
                final badgeText = unread > 99 ? '99+' : unread.toString();

                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    IconButton(
                      iconSize: 26,
                      padding: const EdgeInsets.all(10),
                      constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                      icon: Icon(
                        Icons.notifications_outlined,
                        color: isLight
                            ? theme.colorScheme.onSurface.withValues(alpha: 0.9)
                            : Colors.white,
                      ),
                      onPressed: () {
                        HapticFeedback.lightImpact();
                        context.push('/notifications');
                      },
                    ),
                    if (showBadge)
                      Positioned(
                        right: 6,
                        top: 6,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE53935),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: theme.colorScheme.surface,
                              width: 2,
                            ),
                          ),
                          child: Text(
                            badgeText,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          const SizedBox(width: 6),
          GestureDetector(
            onTap: () {
              HapticFeedback.lightImpact();
              if (onAvatarTap != null) {
                onAvatarTap!();
                return;
              }
              context.read<NavigationController>().setIndex(3);
            },
            child: SizedBox(
              width: 44,
              height: 44,
              child: CircleAvatar(
                radius: 22,
                backgroundColor: isLight
                    ? theme.colorScheme.surfaceContainerHighest
                    : const Color(0xFF2C2C2E),
                backgroundImage: hasImage ? FileImage(File(path)) : null,
                child: hasImage
                    ? null
                    : Text(
                        displayName.isNotEmpty
                            ? displayName[0].toUpperCase()
                            : 'A',
                        style: TextStyle(
                          color: isLight
                              ? theme.colorScheme.onSurface
                              : Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

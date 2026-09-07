import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:gym_app/data/workout_data.dart';
import 'package:gym_app/screens/auth/email_verification_screen.dart';
import 'package:gym_app/services/sync_service.dart';
import 'package:gym_app/screens/main_wrapper.dart';
import 'package:gym_app/pages/login_page.dart';
import 'package:gym_app/widgets/auth_loading_view.dart';
import 'package:gym_app/services/notification_service.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:provider/provider.dart';

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  bool _didStartSync = false;
  String? _syncUid;
  Future<void>? _syncFuture;

  bool _didFirePendingWelcome = false;

  Future<void> _firePendingWelcomeIfAny() async {
    if (_didFirePendingWelcome) return;
    _didFirePendingWelcome = true;

    try {
      final settingsBox = await Hive.openBox('settings_box');
      final type = (settingsBox.get('pending_auth_welcome_type_v1') as String?)
          ?.trim();
      if (type == null || type.isEmpty) return;

      await settingsBox.delete('pending_auth_welcome_type_v1');

      if (type == 'welcome') {
        await NotificationService().showInstantNotification(
          id: 800001,
          type: 'system',
          title: 'Welcome to PulseFit',
          body:
              'Your reminders and updates will show up here. Start by creating a plan and scheduling your first workout.',
        );
      } else if (type == 'welcome_back') {
        await NotificationService().showInstantNotification(
          id: 800002,
          type: 'system',
          title: 'Welcome back',
          body: 'Pick up where you left off — your plans and activity are ready.',
        );
      }
    } catch (_) {
      // ignore
    }
  }

  Future<void> _migrateLegacyBoxesIfNeeded(String uid) async {
    final settingsBox = await Hive.openBox('settings_box');
    final key = 'migrated_user_scoped_boxes_v1_$uid';
    final already = settingsBox.get(key) as bool? ?? false;
    if (already) return;

    Future<void> copyAllKeys({
      required String from,
      required String to,
      bool skipIfTargetHasData = true,
    }) async {
      final fromBox = await Hive.openBox(from);
      final toBox = await Hive.openBox(to);

      if (skipIfTargetHasData && toBox.isNotEmpty) {
        return;
      }

      for (final k in fromBox.keys) {
        await toBox.put(k, fromBox.get(k));
      }
    }

    try {
      await copyAllKeys(from: 'workout_box', to: 'workout_box_$uid');
    } catch (_) {
      // ignore - legacy box may not exist
    }

    try {
      await copyAllKeys(from: 'plans_box', to: 'plans_box_$uid');
    } catch (_) {
      // ignore
    }

    try {
      await copyAllKeys(from: 'plan_schedules_box', to: 'plan_schedules_box_$uid');
    } catch (_) {
      // ignore
    }

    try {
      await copyAllKeys(from: 'reminders_box', to: 'reminders_box_$uid');
    } catch (_) {
      // ignore
    }

    await settingsBox.put(key, true);
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.userChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const AuthLoadingView(
            title: 'Getting things ready',
            subtitle: 'Setting up your session…',
          );
        }

        if (snapshot.hasData) {
          final isVerified = (FirebaseAuth.instance.currentUser?.emailVerified == true) ||
              (snapshot.data?.emailVerified == true);

          if (!isVerified) {
            return EmailVerificationScreen(email: snapshot.data?.email);
          }

          final uid = snapshot.data!.uid;
          final boxName = 'workout_box_$uid';

          if (_syncUid != uid) {
            _syncUid = uid;
            _didStartSync = false;
            _syncFuture = null;
          }

          return FutureBuilder<Box>(
            future: () async {
              await _migrateLegacyBoxesIfNeeded(uid);
              return Hive.openBox(boxName);
            }(),
            builder: (context, boxSnap) {
              if (boxSnap.connectionState == ConnectionState.waiting) {
                return const AuthLoadingView(
                  title: 'Loading your data',
                  subtitle: 'Syncing your workouts and activity…',
                );
              }

              if (boxSnap.hasError || boxSnap.data == null) {
                return const Scaffold(
                  body: Center(child: Text('Failed to load local data')),
                );
              }

              if (!_didStartSync) {
                _didStartSync = true;
                _syncFuture = () async {
                  try {
                    await SyncService().initialSync();
                  } catch (_) {
                    // ignore sync errors on boot; app remains usable offline
                  }
                }();
              }

              return FutureBuilder<void>(
                future: _syncFuture,
                builder: (context, syncSnap) {
                  if (syncSnap.connectionState == ConnectionState.waiting) {
                    return const AuthLoadingView(
                      title: 'Signing you in',
                      subtitle: 'Finalizing setup…',
                    );
                  }

                  _firePendingWelcomeIfAny();

                  return ChangeNotifierProvider(
                    create: (_) => WorkoutData(boxSnap.data!),
                    child: const MainWrapper(),
                  );
                },
              );
            },
          );
        }
        return const LoginPage();
      },
    );
  }
}

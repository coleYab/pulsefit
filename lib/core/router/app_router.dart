import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:gym_app/pages/auth_gate.dart';
import 'package:gym_app/screens/notifications/notifications_screen.dart';
import 'package:gym_app/screens/onboarding/welcome_screen.dart';
import 'package:hive_flutter/hive_flutter.dart';

/// Central app router for Phase 1.
///
/// Routes (initial skeleton):
/// - /splash      -> SplashPage (temporary placeholder)
/// - /onboarding  -> OnboardingPage (temporary placeholder)
/// - /auth        -> AuthGate (decides between Login and Home)
/// - /home        -> HomePage
final GoRouter appRouter = GoRouter(
  initialLocation: '/splash',
  routes: <RouteBase>[
    GoRoute(
      path: '/splash',
      name: 'splash',
      builder: (context, state) => const SplashPage(),
    ),
    GoRoute(
      path: '/onboarding',
      name: 'onboarding',
      builder: (context, state) => const WelcomeScreen(),
    ),
    GoRoute(
      path: '/auth',
      name: 'auth',
      builder: (context, state) => const AuthGate(),
    ),
    GoRoute(
      path: '/home',
      name: 'home',
      builder: (context, state) => const AuthGate(),
    ),
    GoRoute(
      path: '/notifications',
      name: 'notifications',
      builder: (context, state) => const NotificationsScreen(),
    ),
  ],
);

/// Very simple placeholder Splash page for Phase 1.
/// Later we will move this into a feature folder and add animations.
class SplashPage extends StatefulWidget {
  const SplashPage({super.key});

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _opacity;

  static const String _settingsBox = 'settings_box';
  static const String _onboardingSeenKey = 'onboarding_seen_v1';

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _opacity = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeIn),
    );
    _controller.forward();

    // Simple navigation for Phase 1: go straight to onboarding after a short delay.
    Future(() async {
      await Future.delayed(const Duration(seconds: 2));
      if (!mounted) return;

      try {
        final box = await Hive.openBox(_settingsBox);
        final seen = box.get(_onboardingSeenKey) as bool? ?? false;
        context.go(seen ? '/auth' : '/onboarding');
      } catch (_) {
        context.go('/onboarding');
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Center(
        child: FadeTransition(
          opacity: _opacity,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: const [
              Icon(
                Icons.fitness_center,
                color: Colors.white,
                size: 72,
              ),
              SizedBox(height: 16),
              Text(
                'PulseFit',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}


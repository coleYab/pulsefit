import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:gym_app/pages/auth_gate.dart';
import 'package:gym_app/screens/main_wrapper.dart';
import 'package:gym_app/screens/notifications/notifications_screen.dart';
import 'package:gym_app/screens/onboarding/welcome_screen.dart';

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
      builder: (context, state) => const MainWrapper(),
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
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) {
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


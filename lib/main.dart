import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:gym_app/core/router/app_router.dart';
import 'package:gym_app/core/navigation/navigation_controller.dart';
import 'package:gym_app/core/theme/theme_controller.dart';
import 'package:gym_app/data/plan_schedule_repository.dart';
import 'package:gym_app/services/hive_service.dart';
import 'package:gym_app/services/notification_service.dart';
import 'package:provider/provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Load environment variables safely so a missing .env
  // cannot crash the app at native splash.
  try {
    await dotenv.load(fileName: ".env");
  } catch (e) {
    debugPrint('dotenv load failed: $e');
  }

  await Firebase.initializeApp();
  
  // Initialize Hive with proper error handling
  try {
    await HiveService.init();
  } catch (e) {
    debugPrint('Failed to initialize Hive: $e');
    // Clear cache if initialization fails to prevent future issues
    await HiveService.clearCache();
    await HiveService.init();
  }

  final themeController = ThemeController();
  await themeController.load();

  await NotificationService().init(
    onNotificationTap: (payload) {
      appRouter.go(payload?.trim().isNotEmpty == true
          ? payload!.trim()
          : '/notifications');
    },
  );

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => NavigationController(),
        ),
        ChangeNotifierProvider.value(
          value: themeController,
        ),
      ],
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    final themeController = context.watch<ThemeController>();
    const accentBlue = Color(0xFF2979FF);

    const primary1 = Color(0xFF92A3FD);
    const slate50 = Color(0xFFF8FAFC);
    const slate900 = Color(0xFF0F172A);
    const slate500 = Color(0xFF64748B);
    const slate200 = Color(0xFFE2E8F0);
    const slate100 = Color(0xFFF1F5F9);

    return _AppLifecycleReminderGate(
      child: MaterialApp.router(
        debugShowCheckedModeBanner: false,
        builder: (context, child) {
          return GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: () {
              final current = FocusManager.instance.primaryFocus;
              if (current != null && !current.hasPrimaryFocus) {
                current.unfocus();
              }
            },
            child: child ?? const SizedBox.shrink(),
          );
        },
        theme: ThemeData(
        brightness: Brightness.light,
        scaffoldBackgroundColor: slate50,
        cardColor: Colors.white,
        colorScheme: const ColorScheme.light(
          primary: primary1,
          secondary: primary1,
          surface: Colors.white,
          onPrimary: Colors.white,
          onSecondary: Colors.white,
          onSurface: slate900,
          onError: Colors.white,
          error: Colors.red,
        ),
        fontFamily: GoogleFonts.poppins().fontFamily,
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.transparent,
          foregroundColor: slate900,
          elevation: 0,
          scrolledUnderElevation: 0,
          surfaceTintColor: Colors.transparent,
          systemOverlayStyle: SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: Brightness.dark,
            statusBarBrightness: Brightness.light,
          ),
        ),
        bottomNavigationBarTheme: const BottomNavigationBarThemeData(
          selectedItemColor: primary1,
          unselectedItemColor: slate500,
          showUnselectedLabels: true,
          type: BottomNavigationBarType.fixed,
        ),
        floatingActionButtonTheme: const FloatingActionButtonThemeData(
          backgroundColor: primary1,
          foregroundColor: Colors.white,
        ),
        inputDecorationTheme: const InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.all(Radius.circular(16)),
            borderSide: BorderSide(color: slate200),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.all(Radius.circular(16)),
            borderSide: BorderSide(color: slate200),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.all(Radius.circular(16)),
            borderSide: BorderSide(color: primary1, width: 1.2),
          ),
          hintStyle: TextStyle(color: slate500, fontWeight: FontWeight.w500),
          labelStyle: TextStyle(color: slate500, fontWeight: FontWeight.w500),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: primary1,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            padding: const EdgeInsets.symmetric(vertical: 16),
            textStyle: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        textTheme: GoogleFonts.poppinsTextTheme(const TextTheme(
          displayLarge: TextStyle(
            fontWeight: FontWeight.w800,
            letterSpacing: -0.8,
            color: slate900,
          ),
          displayMedium: TextStyle(
            fontWeight: FontWeight.w800,
            letterSpacing: -0.6,
            color: slate900,
          ),
          displaySmall: TextStyle(
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4,
            color: slate900,
          ),
          headlineLarge: TextStyle(
            fontWeight: FontWeight.w800,
            letterSpacing: -0.6,
            color: slate900,
          ),
          headlineMedium: TextStyle(
            fontWeight: FontWeight.w700,
            letterSpacing: -0.4,
            color: slate900,
          ),
          headlineSmall: TextStyle(
            fontWeight: FontWeight.w700,
            color: slate900,
          ),
          titleLarge: TextStyle(
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
            color: slate900,
          ),
          titleMedium: TextStyle(
            color: slate900,
            fontWeight: FontWeight.w600,
          ),
          titleSmall: TextStyle(
            color: slate900,
            fontWeight: FontWeight.w600,
          ),
          bodyLarge: TextStyle(
            color: slate900,
            fontWeight: FontWeight.w500,
          ),
          bodyMedium: TextStyle(
            color: slate900,
            fontWeight: FontWeight.w500,
          ),
          bodySmall: TextStyle(
            color: slate500,
            fontWeight: FontWeight.w500,
          ),
          labelLarge: TextStyle(
            color: slate900,
            fontWeight: FontWeight.w600,
          ),
          labelMedium: TextStyle(
            color: slate500,
            fontWeight: FontWeight.w600,
          ),
          labelSmall: TextStyle(
            color: slate500,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.1,
          ),
        )),
        dividerColor: slate200,
        dividerTheme: const DividerThemeData(
          color: slate100,
          thickness: 1,
          space: 1,
        ),
      ),
      darkTheme: ThemeData(
        brightness: Brightness.dark,
        primaryColor: Colors.black,
        scaffoldBackgroundColor: const Color(0xFF121212),
        cardColor: const Color(0xFF1E1E1E),
        colorScheme: ColorScheme.fromSeed(
          seedColor: accentBlue,
          brightness: Brightness.dark,
        ),
        fontFamily: GoogleFonts.poppins().fontFamily,
        textTheme: GoogleFonts.poppinsTextTheme(ThemeData(brightness: Brightness.dark).textTheme),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.transparent,
          foregroundColor: Colors.white,
          elevation: 0,
          scrolledUnderElevation: 0,
          surfaceTintColor: Colors.transparent,
          systemOverlayStyle: SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: Brightness.light,
            statusBarBrightness: Brightness.dark,
          ),
        ),
        bottomNavigationBarTheme: const BottomNavigationBarThemeData(
          selectedItemColor: accentBlue,
          unselectedItemColor: Color(0xFF9E9E9E),
          showUnselectedLabels: true,
          type: BottomNavigationBarType.fixed,
        ),
        floatingActionButtonTheme: const FloatingActionButtonThemeData(
          backgroundColor: accentBlue,
          foregroundColor: Colors.white,
        ),
        inputDecorationTheme: const InputDecorationTheme(
          filled: true,
          fillColor: Color(0xFF1E1E1E),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.all(Radius.circular(16)),
            borderSide: BorderSide.none,
          ),
          hintStyle: TextStyle(color: Color(0xFF9E9E9E)),
          labelStyle: TextStyle(color: Color(0xFF9E9E9E)),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            foregroundColor: const Color(0xFF9E9E9E),
          ),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: accentBlue,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            padding: const EdgeInsets.symmetric(vertical: 16),
            textStyle: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
      themeMode: themeController.themeMode,
      routerConfig: appRouter,
      ),
    );
  }
}

class _AppLifecycleReminderGate extends StatefulWidget {
  final Widget child;

  const _AppLifecycleReminderGate({required this.child});

  @override
  State<_AppLifecycleReminderGate> createState() =>
      _AppLifecycleReminderGateState();
}

class _AppLifecycleReminderGateState extends State<_AppLifecycleReminderGate>
    with WidgetsBindingObserver {
  final PlanScheduleRepository _repo = PlanScheduleRepository();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Future(() async {
      try {
        await _repo.cancelExactFollowUpsOnAppOpen();
      } catch (_) {
        // ignore
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      Future(() async {
        try {
          await _repo.cancelExactFollowUpsOnAppOpen();
        } catch (_) {
          // ignore
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

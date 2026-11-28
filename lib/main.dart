import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'services/wellness_store.dart';
import 'services/notification_service.dart';
import 'services/timer_service.dart';
import 'screens/home_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/tester_recruitment_screen.dart';
import 'screens/health_privacy_screen.dart';
import 'services/step_sync_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Load stored wellness data
  try {
    await WellnessStore.shared.load();
  } catch (e) {
    debugPrint('WellnessStore load error: $e');
  }

  // Load timer settings
  try {
    await TimerService.shared.loadSettings();
  } catch (e) {
    debugPrint('TimerService load error: $e');
  }

  // Notifications
  if (!kIsWeb) {
    try {
      await NotificationService.shared.initialize().timeout(
            const Duration(seconds: 3),
            onTimeout: () => debugPrint('Notification init timed out'),
          );
      if (WellnessStore.shared.hasCompletedOnboarding) {
        // Schedule bedtime reminder based on suggested bedtime
        final bedtime = WellnessStore.shared.suggestedBedtime();
        NotificationService.shared.scheduleDailyReminders();
        NotificationService.shared.scheduleBedtimeReminder(bedtime);
      }
    } catch (e) {
      debugPrint('Notification error: $e');
    }
  }

  runApp(const WellnessApp());
}

class WellnessApp extends StatefulWidget {
  const WellnessApp({super.key});

  @override
  State<WellnessApp> createState() => _WellnessAppState();
}

class _WellnessAppState extends State<WellnessApp> {
  final _navigator = GlobalKey<NavigatorState>();
  static const _brand = Color(0xFF20594A);
  @override
  void initState() {
    super.initState();
    StepSyncService.privacyChannel.setMethodCallHandler((call) async {
      if (call.method == 'openPrivacy') {
        _navigator.currentState?.pushNamed('/health-privacy');
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (await StepSyncService.launchedForPrivacy()) {
        if (mounted) _navigator.currentState?.pushNamed('/health-privacy');
      } else if (mounted && !kIsWeb) {
        NotificationService.shared.requestStartupPermissionsOnce();
      }
    });
  }

  @override
  void dispose() {
    StepSyncService.privacyChannel.setMethodCallHandler(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: _navigator,
      title: 'Holistic Wellness',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: _brand,
          brightness: Brightness.light,
          surface: const Color(0xFFF8F8F4),
        ),
        scaffoldBackgroundColor: const Color(0xFFF8F8F4),
        cardTheme: CardThemeData(
          margin: EdgeInsets.zero,
          elevation: 0,
          color: const Color(0xFFFFFFFF),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
            side: const BorderSide(color: Color(0xFFE3E7E1)),
          ),
        ),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: _brand,
          brightness: Brightness.dark,
        ),
        cardTheme: CardThemeData(
          margin: EdgeInsets.zero,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
            side: const BorderSide(color: Color(0xFF3A4741)),
          ),
        ),
      ),
      themeMode: ThemeMode.system,
      initialRoute: Uri.base.fragment == '/testers' ? '/testers' : '/',
      routes: {
        '/health-privacy': (_) => const HealthPrivacyScreen(),
        '/testers': (_) => const TesterRecruitmentScreen(),
      },
      home: ListenableBuilder(
        listenable: WellnessStore.shared,
        builder: (context, _) {
          if (!WellnessStore.shared.hasCompletedOnboarding) {
            return const OnboardingScreen();
          }
          return const HomeScreen();
        },
      ),
    );
  }
}

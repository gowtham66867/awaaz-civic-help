import 'package:flutter/material.dart';
import '../widgets/connectivity_banner.dart';
import '../widgets/wellness_shell.dart';
import '../services/notification_service.dart';
import 'aayu_chat_screen.dart';
import 'dashboard_tab.dart';
import 'focus_tab.dart';
import 'food_tab.dart';
import 'exercise_tab.dart';
import 'sleep_tab.dart';
import 'screen_tab.dart';
import 'health_tab.dart';
import 'stress_tab.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 0;

  // IndexedStack keeps all tabs alive — fixes tab-switch state loss
  final _tabs = const [
    DashboardTab(),
    AayuChatScreen(),
    FocusTab(),
    FoodTab(),
    ExerciseTab(),
    SleepTab(),
    ScreenTab(),
    StressTab(),
    HealthTab(),
  ];

  @override
  void initState() {
    super.initState();
    NotificationService.shared.onNotificationTap = _selectTab;
    final pending = NotificationService.shared.pendingTabIndex;
    if (pending != null) {
      _currentIndex = pending.clamp(0, _tabs.length - 1);
      NotificationService.shared.pendingTabIndex = null;
    }
  }

  void _selectTab(int index) {
    if (mounted && index >= 0 && index < _tabs.length) {
      setState(() => _currentIndex = index);
    }
  }

  @override
  void dispose() {
    NotificationService.shared.onNotificationTap = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return WellnessShell(
      selectedIndex: _currentIndex,
      onSelected: _selectTab,
      child: ConnectivityBanner(
        child: IndexedStack(
          index: _currentIndex,
          children: _tabs,
        ),
      ),
    );
  }
}

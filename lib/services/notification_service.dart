import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:shared_preferences/shared_preferences.dart';

/// Tab index constants for deep linking
class NotifTab {
  static const int dashboard = 0;
  static const int focus = 2;
  static const int food = 3;
  static const int exercise = 4;
  static const int sleep = 5;
  static const int screen = 6;
  static const int stress = 7;
  static const int health = 8;
}

class NotificationService {
  static final NotificationService shared = NotificationService._();
  NotificationService._();

  final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  // Callback set by HomeScreen to handle deep links
  void Function(int tabIndex)? onNotificationTap;
  int? pendingTabIndex;

  Future<void> initialize() async {
    if (_initialized) return;
    tz_data.initializeTimeZones();
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.macOS) {
      const device = MethodChannel('holistic_wellness/device');
      final zone = await device.invokeMethod<String>('localTimeZone');
      if (zone != null) tz.setLocalLocation(tz.getLocation(zone));
    }

    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    const macSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    const settings = InitializationSettings(
        android: androidSettings, iOS: iosSettings, macOS: macSettings);

    await _notifications.initialize(
      settings,
      onDidReceiveNotificationResponse: (details) {
        final payload = details.payload ?? '';
        final tab = int.tryParse(payload) ?? NotifTab.dashboard;
        if (onNotificationTap != null) {
          onNotificationTap!(tab);
        } else {
          pendingTabIndex = tab;
        }
      },
    );
    _initialized = true;
  }

  Future<void> requestPermissions() async {
    if (!_initialized) await initialize();
    await _notifications
        .resolvePlatformSpecificImplementation<
            MacOSFlutterLocalNotificationsPlugin>()
        ?.requestPermissions(alert: true, badge: true, sound: true);
    final android = _notifications.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (android != null) {
      await android.requestNotificationsPermission();
      await android.requestExactAlarmsPermission();
    }
  }

  Future<void> requestStartupPermissionsOnce() async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool('notificationStartupPermissionsAsked') ?? false) return;
    await requestPermissions();
    await prefs.setBool('notificationStartupPermissionsAsked', true);
  }

  // ─── Notification channels ────────────────────────────────────────

  static const _channelDaily = AndroidNotificationDetails(
    'daily_reminders',
    'Daily Reminders',
    channelDescription: 'Daily wellness reminders',
    importance: Importance.defaultImportance,
    priority: Priority.defaultPriority,
  );

  static const _channelHydration = AndroidNotificationDetails(
    'hydration',
    'Hydration Reminders',
    channelDescription: 'Hydration check-in every 2 hours',
    importance: Importance.low,
    priority: Priority.low,
  );

  static const _channelAlert = AndroidNotificationDetails(
    'alerts',
    'Wellness Alerts',
    channelDescription: 'Important wellness alerts',
    importance: Importance.high,
    priority: Priority.high,
  );

  static const _channelTimer = AndroidNotificationDetails(
    'timer',
    'Focus Timer',
    channelDescription: 'Pomodoro timer progress',
    importance: Importance.low,
    priority: Priority.low,
    ongoing: true,
    playSound: false,
  );

  // ─── Full notification schedule ───────────────────────────────────

  Future<void> scheduleDailyReminders() async {
    final prefs = await SharedPreferences.getInstance();
    final globalEnabled = prefs.getBool('notificationsEnabled') ?? true;
    if (!globalEnabled) return;

    // Refresh routine reminders without deleting doctor appointment reminders.
    for (final id in [
      for (int id = 101; id <= 110; id++) id,
      for (int hour = 8; hour <= 22; hour += 2) 200 + hour,
      for (int hour = 7; hour <= 21; hour += 2) 300 + hour,
    ]) {
      await _notifications.cancel(id);
    }

    final toggles = await _getToggles(prefs);

    // 8:00 AM — Breakfast + photo
    if (toggles['breakfast'] ?? true) {
      await _scheduleDaily(
        id: 101,
        hour: 8,
        minute: 0,
        title: '📸 Log Breakfast',
        body: "What did you have for breakfast? Tap to log + photo estimate",
        payload: '${NotifTab.food}',
        channel: _channelDaily,
      );
    }

    // Every 2h 8AM–10PM — Hydration
    if (toggles['hydration'] ?? true) {
      for (int h = 8; h <= 22; h += 2) {
        await _scheduleDaily(
          id: 200 + h,
          hour: h,
          minute: 0,
          title: '💧 Hydration Check',
          body: 'Have you had water recently? Staying hydrated boosts energy.',
          payload: '${NotifTab.food}',
          channel: _channelHydration,
        );
      }
    }

    // Every 2h 7AM–9PM — Meditation reminder
    if (toggles['meditation'] ?? true) {
      for (int h = 7; h <= 21; h += 2) {
        await _scheduleDaily(
          id: 300 + h,
          hour: h,
          minute: 30,
          title: '🧘 Meditation Reminder',
          body: 'A few minutes of mindfulness can transform your day.',
          payload: '${NotifTab.focus}',
          channel: _channelHydration,
        );
      }
    }

    // 1:00 PM — Lunch
    if (toggles['lunch'] ?? true) {
      await _scheduleDaily(
        id: 102,
        hour: 13,
        minute: 0,
        title: '📸 Log Lunch',
        body: 'Track your lunch for better nutrition insights.',
        payload: '${NotifTab.food}',
        channel: _channelDaily,
      );
    }

    // 5:00 PM — Step check
    if (toggles['stepCheck'] ?? true) {
      await _scheduleDaily(
        id: 103,
        hour: 17,
        minute: 0,
        title: '🚶 Step Check',
        body: "How's your activity today? Check your wellness dashboard.",
        payload: '${NotifTab.dashboard}',
        channel: _channelDaily,
      );
    }

    // 7:30 PM — Dinner
    if (toggles['dinner'] ?? true) {
      await _scheduleDaily(
        id: 104,
        hour: 19,
        minute: 30,
        title: '📸 Log Dinner',
        body: "Don't forget to log dinner for your daily nutrition summary.",
        payload: '${NotifTab.food}',
        channel: _channelDaily,
      );
    }

    // 9:00 PM — Screen time summary
    if (toggles['screenSummary'] ?? true) {
      await _scheduleDaily(
        id: 105,
        hour: 21,
        minute: 0,
        title: '📱 Screen Time Summary',
        body: "Review today's screen time and wind down for sleep.",
        payload: '${NotifTab.screen}',
        channel: _channelDaily,
      );
    }

    // 9:30 PM — Final step count
    await _scheduleDaily(
      id: 106,
      hour: 21,
      minute: 30,
      title: '🏁 Final Step Check',
      body: 'How active were you today? Check your wellness score.',
      payload: '${NotifTab.dashboard}',
      channel: _channelDaily,
    );

    // 10:00 PM — Meditation summary + bedtime
    await _scheduleDaily(
      id: 107,
      hour: 22,
      minute: 0,
      title: '🌙 Wind Down',
      body: 'Time for your evening meditation and sleep preparation.',
      payload: '${NotifTab.sleep}',
      channel: _channelDaily,
    );

    // 10:00 PM — Missed meals warning (conditional, fires always; app checks)
    if (toggles['mealMissed'] ?? true) {
      await _scheduleDaily(
        id: 108,
        hour: 22,
        minute: 0,
        title: '⚠️ Meals Not Logged',
        body:
            "You haven't logged meals today. Track nutrition for better insights.",
        payload: '${NotifTab.food}',
        channel: _channelAlert,
      );
    }

    // Streak reminder 8:00 PM
    if (toggles['streakReminder'] ?? true) {
      await _scheduleDaily(
        id: 109,
        hour: 20,
        minute: 0,
        title: '🔥 Keep Your Streak!',
        body: "Don't forget to log today's wellness data.",
        payload: '${NotifTab.dashboard}',
        channel: _channelDaily,
      );
    }

    debugPrint('[Notifications] Daily schedule configured');
  }

  // ─── Bedtime reminder (dynamic, 30 min before suggested bedtime) ──

  Future<void> scheduleBedtimeReminder(String bedtimeSuggestion) async {
    final prefs = await SharedPreferences.getInstance();
    if (!(prefs.getBool('notificationsEnabled') ?? true) ||
        !(prefs.getBool('notif_bedtime') ?? true)) {
      return;
    }
    // bedtimeSuggestion e.g. "10:45 PM"
    try {
      final parts = bedtimeSuggestion.split(' ');
      final timeParts = parts[0].split(':');
      final period = parts.length > 1 ? parts[1] : 'PM';
      int hour = int.tryParse(timeParts[0]) ?? 22;
      final minute = int.tryParse(timeParts[1]) ?? 0;
      if (period == 'PM' && hour != 12) hour += 12;
      if (period == 'AM' && hour == 12) hour = 0;
      // 30 minutes before
      int reminderMinute = minute - 30;
      int reminderHour = hour;
      if (reminderMinute < 0) {
        reminderMinute += 60;
        reminderHour = (hour - 1) % 24;
      }
      await _scheduleDaily(
        id: 110,
        hour: reminderHour,
        minute: reminderMinute,
        title: '😴 Bedtime Approaching',
        body: 'Suggested bedtime in 30 minutes: $bedtimeSuggestion',
        payload: '${NotifTab.sleep}',
        channel: _channelDaily,
      );
    } catch (e) {
      debugPrint('Bedtime reminder error: $e');
    }
  }

  // ─── Appointment reminders ────────────────────────────────────────

  Future<void> scheduleAppointmentReminder({
    required int id,
    required String doctorName,
    required String type,
    required DateTime appointmentTime,
    required Duration before,
  }) async {
    try {
      final scheduledTime =
          tz.TZDateTime.from(appointmentTime.subtract(before), tz.local);
      if (scheduledTime.isBefore(tz.TZDateTime.now(tz.local))) return;

      final label = before.inHours >= 24 ? '24 hours' : '1 hour';
      await _notifications.zonedSchedule(
        id,
        '🏥 Appointment in $label',
        '$type with $doctorName',
        scheduledTime,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'appointments',
            'Appointment Reminders',
            channelDescription: 'Doctor appointment reminders',
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(),
          macOS: DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        payload: '${NotifTab.health}',
      );
    } catch (e) {
      debugPrint('Appointment reminder error: $e');
    }
  }

  // ─── Timer notification ───────────────────────────────────────────

  Future<void> showTimerNotification(String title, String body) async {
    await _notifications.show(
      999,
      title,
      body,
      const NotificationDetails(
          android: _channelTimer,
          iOS: DarwinNotificationDetails(),
          macOS: DarwinNotificationDetails()),
    );
  }

  Future<void> cancelTimerNotification() async {
    await _notifications.cancel(999);
  }

  // ─── Calorie alert ────────────────────────────────────────────────

  Future<void> showCalorieOverAlert() async {
    await _notifications.show(
      998,
      '⚠️ Calorie Limit Exceeded',
      "You've exceeded 120% of your daily calorie goal.",
      const NotificationDetails(
          android: _channelAlert,
          iOS: DarwinNotificationDetails(),
          macOS: DarwinNotificationDetails()),
    );
  }

  // ─── Achievements ─────────────────────────────────────────────────

  Future<void> sendAchievementNotification(String badge) async {
    await _notifications.show(
      100,
      'Achievement Unlocked! 🏆',
      'You earned the "$badge" badge! Keep it up!',
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'achievements',
          'Achievements',
          channelDescription: 'Badge and achievement notifications',
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(),
        macOS: DarwinNotificationDetails(),
      ),
    );
  }

  // ─── Settings ────────────────────────────────────────────────────

  Future<void> setEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    prefs.setBool('notificationsEnabled', enabled);
    if (enabled) {
      await scheduleDailyReminders();
    } else {
      await cancelAll();
    }
  }

  Future<bool> isEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('notificationsEnabled') ?? true;
  }

  Future<void> setToggle(String key, bool value) async {
    final prefs = await SharedPreferences.getInstance();
    prefs.setBool('notif_$key', value);
    await scheduleDailyReminders(); // re-schedule
  }

  Future<bool> getToggle(String key) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('notif_$key') ?? true;
  }

  Future<Map<String, bool>> _getToggles(SharedPreferences prefs) async {
    return {
      'breakfast': prefs.getBool('notif_breakfast') ?? true,
      'hydration': prefs.getBool('notif_hydration') ?? true,
      'meditation': prefs.getBool('notif_meditation') ?? true,
      'lunch': prefs.getBool('notif_lunch') ?? true,
      'stepCheck': prefs.getBool('notif_stepCheck') ?? true,
      'dinner': prefs.getBool('notif_dinner') ?? true,
      'screenSummary': prefs.getBool('notif_screenSummary') ?? true,
      'bedtime': prefs.getBool('notif_bedtime') ?? true,
      'mealMissed': prefs.getBool('notif_mealMissed') ?? true,
      'streakReminder': prefs.getBool('notif_streakReminder') ?? true,
    };
  }

  Future<void> cancelAll() async {
    await _notifications.cancelAll();
  }

  // ─── Internal helpers ─────────────────────────────────────────────

  Future<void> _scheduleDaily({
    required int id,
    required int hour,
    required int minute,
    required String title,
    required String body,
    required String payload,
    required AndroidNotificationDetails channel,
  }) async {
    final now = tz.TZDateTime.now(tz.local);
    var scheduledDate =
        tz.TZDateTime(tz.local, now.year, now.month, now.day, hour, minute);
    if (scheduledDate.isBefore(now)) {
      scheduledDate = scheduledDate.add(const Duration(days: 1));
    }

    try {
      await _notifications.zonedSchedule(
        id,
        title,
        body,
        scheduledDate,
        NotificationDetails(
            android: channel,
            iOS: const DarwinNotificationDetails(),
            macOS: const DarwinNotificationDetails()),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        payload: payload,
      );
    } catch (e) {
      debugPrint('Schedule notification error (id=$id): $e');
    }
  }
}

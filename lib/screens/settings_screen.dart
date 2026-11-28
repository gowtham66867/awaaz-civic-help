import 'package:flutter/material.dart';
import '../services/notification_service.dart';
import '../services/wellness_store.dart';
import '../services/timer_service.dart';
import 'premium_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _notificationsEnabled = true;
  Map<String, bool> _notifToggles = {};

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final enabled = await NotificationService.shared.isEnabled();
    final toggles = <String, bool>{};
    for (final key in [
      'breakfast',
      'hydration',
      'meditation',
      'lunch',
      'stepCheck',
      'dinner',
      'screenSummary',
      'bedtime',
      'mealMissed',
      'streakReminder'
    ]) {
      toggles[key] = await NotificationService.shared.getToggle(key);
    }
    if (!mounted) return;
    setState(() {
      _notificationsEnabled = enabled;
      _notifToggles = toggles;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final store = WellnessStore.shared;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        children: [
          // ── Profile ───────────────────────────────────────────
          _sectionHeader('Profile', theme),
          ListTile(
            leading: CircleAvatar(
              backgroundColor: theme.colorScheme.primaryContainer,
              child: Text(store.profileEmoji,
                  style: const TextStyle(fontSize: 24)),
            ),
            title: Text(store.profileName),
            subtitle: Text('Goal: ${store.primaryGoal}'),
          ),
          const Divider(),

          // ── Access ────────────────────────────────────────────
          _sectionHeader('Access', theme),
          Card(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Icon(Icons.check_circle_rounded,
                          color: theme.colorScheme.primary),
                      const SizedBox(width: 12),
                      Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                            Text('Free Access',
                                style: theme.textTheme.titleMedium
                                    ?.copyWith(fontWeight: FontWeight.bold)),
                            const Text(
                                'Tracking and daily guidance stay free.'),
                          ])),
                    ]),
                  ]),
            ),
          ),
          ListTile(leading:const Icon(Icons.auto_awesome), title:const Text('Aayu Premium'),
            trailing:const Icon(Icons.chevron_right), onTap:() => Navigator.of(context).push(
              MaterialPageRoute<void>(builder:(_) => const PremiumScreen()))),
          const Divider(),

          // ── Goals ─────────────────────────────────────────────
          _sectionHeader('Daily Goals', theme),
          _goalTile(
              'Focus',
              '${store.goals.dailyFocusMinutes}m',
              Icons.timer,
              theme,
              () => _editGoal('Focus', store.goals.dailyFocusMinutes, 30, 240,
                      (v) {
                    store.goals.dailyFocusMinutes = v;
                    store.save();
                    setState(() {});
                  })),
          _goalTile(
              'Sleep',
              '${store.goals.dailySleepMinutes ~/ 60}h ${store.goals.dailySleepMinutes % 60}m',
              Icons.bedtime,
              theme,
              () => _editGoal(
                      'Sleep (min)', store.goals.dailySleepMinutes, 300, 660,
                      (v) {
                    store.goals.dailySleepMinutes = v;
                    store.save();
                    setState(() {});
                  })),
          _goalTile(
              'Exercise',
              '${store.goals.dailyExerciseMinutes}m',
              Icons.fitness_center,
              theme,
              () => _editGoal(
                      'Exercise', store.goals.dailyExerciseMinutes, 10, 180,
                      (v) {
                    store.goals.dailyExerciseMinutes = v;
                    store.save();
                    setState(() {});
                  })),
          _goalTile(
              'Max Screen',
              '${store.goals.maxScreenMinutes ~/ 60}h',
              Icons.phone_android,
              theme,
              () => _editGoal(
                      'Max Screen (min)', store.goals.maxScreenMinutes, 30, 600,
                      (v) {
                    store.goals.maxScreenMinutes = v;
                    store.save();
                    setState(() {});
                  })),
          _goalTile(
              'Calories',
              '${store.goals.dailyCalorieTarget} kcal',
              Icons.restaurant,
              theme,
              () => _editGoal(
                      'Calories', store.goals.dailyCalorieTarget, 1000, 4000,
                      (v) {
                    store.goals.dailyCalorieTarget = v;
                    store.save();
                    setState(() {});
                  })),
          _goalTile(
              'Water',
              '${store.goals.dailyWaterMl} ml',
              Icons.water_drop,
              theme,
              () => _editGoal(
                      'Water (ml)', store.goals.dailyWaterMl, 1000, 5000, (v) {
                    store.goals.dailyWaterMl = v;
                    store.save();
                    setState(() {});
                  })),
          const Divider(),

          // ── Macro targets ─────────────────────────────────────
          _sectionHeader('Macro Targets', theme),
          _goalTile(
              'Protein',
              '${store.goals.dailyProteinG}g',
              Icons.egg,
              theme,
              () => _editGoal('Protein (g)', store.goals.dailyProteinG, 20, 300,
                      (v) {
                    store.goals.dailyProteinG = v;
                    store.save();
                    setState(() {});
                  })),
          _goalTile(
              'Carbs',
              '${store.goals.dailyCarbsG}g',
              Icons.grain,
              theme,
              () =>
                  _editGoal('Carbs (g)', store.goals.dailyCarbsG, 50, 500, (v) {
                    store.goals.dailyCarbsG = v;
                    store.save();
                    setState(() {});
                  })),
          _goalTile(
              'Fat',
              '${store.goals.dailyFatG}g',
              Icons.opacity,
              theme,
              () => _editGoal('Fat (g)', store.goals.dailyFatG, 20, 200, (v) {
                    store.goals.dailyFatG = v;
                    store.save();
                    setState(() {});
                  })),
          const Divider(),

          // ── Wake time ─────────────────────────────────────────
          _sectionHeader('Sleep Schedule', theme),
          ListTile(
            leading: const Icon(Icons.alarm),
            title: const Text('Wake Time'),
            trailing: Text(
                '${store.goals.wakeHour.toString().padLeft(2, '0')}:${store.goals.wakeMinute.toString().padLeft(2, '0')}',
                style: theme.textTheme.bodyMedium
                    ?.copyWith(fontWeight: FontWeight.bold)),
            onTap: () async {
              final picked = await showTimePicker(
                  context: context,
                  initialTime: TimeOfDay(
                      hour: store.goals.wakeHour,
                      minute: store.goals.wakeMinute));
              if (picked != null) {
                store.goals.wakeHour = picked.hour;
                store.goals.wakeMinute = picked.minute;
                store.save();
                setState(() {});
              }
            },
          ),
          const Divider(),

          // ── Pomodoro ──────────────────────────────────────────
          _sectionHeader('Pomodoro Timer', theme),
          _goalTile(
              'Work Duration',
              '${store.goals.pomodoroWorkMin}m',
              Icons.timer,
              theme,
              () => _editGoal('Work (min)', store.goals.pomodoroWorkMin, 5, 90,
                      (v) {
                    store.goals.pomodoroWorkMin = v;
                    store.save();
                    TimerService.shared.applySettings(
                        workMin: v,
                        shortBreakMin: store.goals.pomodoroShortBreakMin,
                        longBreakMin: store.goals.pomodoroLongBreakMin,
                        sessionsBeforeLong:
                            store.goals.pomodoroSessionsBeforeLong);
                    setState(() {});
                  })),
          _goalTile(
              'Short Break',
              '${store.goals.pomodoroShortBreakMin}m',
              Icons.coffee,
              theme,
              () => _editGoal('Short Break (min)',
                      store.goals.pomodoroShortBreakMin, 1, 15, (v) {
                    store.goals.pomodoroShortBreakMin = v;
                    store.save();
                    TimerService.shared.applySettings(
                        workMin: store.goals.pomodoroWorkMin,
                        shortBreakMin: v,
                        longBreakMin: store.goals.pomodoroLongBreakMin,
                        sessionsBeforeLong:
                            store.goals.pomodoroSessionsBeforeLong);
                    setState(() {});
                  })),
          _goalTile(
              'Long Break',
              '${store.goals.pomodoroLongBreakMin}m',
              Icons.coffee_maker,
              theme,
              () => _editGoal('Long Break (min)',
                      store.goals.pomodoroLongBreakMin, 10, 30, (v) {
                    store.goals.pomodoroLongBreakMin = v;
                    store.save();
                    TimerService.shared.applySettings(
                        workMin: store.goals.pomodoroWorkMin,
                        shortBreakMin: store.goals.pomodoroShortBreakMin,
                        longBreakMin: v,
                        sessionsBeforeLong:
                            store.goals.pomodoroSessionsBeforeLong);
                    setState(() {});
                  })),
          _goalTile(
              'Sessions Before Long Break',
              '${store.goals.pomodoroSessionsBeforeLong}',
              Icons.repeat,
              theme,
              () => _editGoal('Sessions before long break',
                      store.goals.pomodoroSessionsBeforeLong, 2, 6, (v) {
                    store.goals.pomodoroSessionsBeforeLong = v;
                    store.save();
                    TimerService.shared.applySettings(
                        workMin: store.goals.pomodoroWorkMin,
                        shortBreakMin: store.goals.pomodoroShortBreakMin,
                        longBreakMin: store.goals.pomodoroLongBreakMin,
                        sessionsBeforeLong: v);
                    setState(() {});
                  })),
          const Divider(),

          // ── Notifications ─────────────────────────────────────
          _sectionHeader('Notifications', theme),
          SwitchListTile(
            title: const Text('Enable All Notifications'),
            value: _notificationsEnabled,
            onChanged: (v) async {
              setState(() => _notificationsEnabled = v);
              await NotificationService.shared.setEnabled(v);
            },
          ),
          if (_notificationsEnabled) ...[
            ...{
              'breakfast': 'Breakfast reminder (8 AM)',
              'hydration': 'Hydration checks (every 2h)',
              'meditation': 'Meditation reminders',
              'lunch': 'Lunch reminder (1 PM)',
              'dinner': 'Dinner reminder (7:30 PM)',
              'screenSummary': 'Screen time summary (9 PM)',
              'bedtime': 'Bedtime approaching',
              'mealMissed': 'Missed meals alert',
              'streakReminder': 'Streak reminder',
            }.entries.map((e) => SwitchListTile(
                  title: Text(e.value),
                  value: _notifToggles[e.key] ?? true,
                  dense: true,
                  onChanged: (v) async {
                    setState(() => _notifToggles[e.key] = v);
                    await NotificationService.shared.setToggle(e.key, v);
                  },
                )),
          ],
          const Divider(),

          // ── About ─────────────────────────────────────────────
          _sectionHeader('About', theme),
          const ListTile(
              leading: Icon(Icons.info_outline),
              title: Text('Version'),
              trailing: Text('1.0.2')),
          const SizedBox(height: 32),
          const Center(
              child: Column(children: [
            Text('🌿', style: TextStyle(fontSize: 40)),
            SizedBox(height: 8),
            Text('Wellness',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            Text('AI-Powered Health Companion', style: TextStyle(fontSize: 12)),
          ])),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  void _editGoal(
      String label, int current, int min, int max, ValueChanged<int> onSave) {
    int val = current.clamp(min, max);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Set $label'),
        content: StatefulBuilder(
          builder: (ctx, setInner) =>
              Column(mainAxisSize: MainAxisSize.min, children: [
            Text('$val', style: Theme.of(ctx).textTheme.displaySmall),
            Slider(
              value: val.toDouble(),
              min: min.toDouble(),
              max: max.toDouble(),
              divisions: (max - min).clamp(1, 100),
              onChanged: (v) => setInner(() => val = v.round()),
            ),
          ]),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
              onPressed: () {
                onSave(val);
                Navigator.pop(ctx);
              },
              child: const Text('Save')),
        ],
      ),
    );
  }

  Widget _goalTile(String label, String value, IconData icon, ThemeData theme,
      VoidCallback onTap) {
    return ListTile(
      leading: Icon(icon),
      title: Text(label),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        Text(value,
            style: theme.textTheme.bodyMedium
                ?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(width: 4),
        const Icon(Icons.chevron_right, size: 18),
      ]),
      onTap: onTap,
    );
  }

  Widget _sectionHeader(String title, ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Text(title,
          style: theme.textTheme.titleSmall?.copyWith(
              color: theme.colorScheme.primary, fontWeight: FontWeight.bold)),
    );
  }
}

import 'package:flutter/material.dart';
import '../services/wellness_store.dart';
import '../models/wellness_entry.dart';

class PersonalRecordsScreen extends StatelessWidget {
  const PersonalRecordsScreen({super.key});

  static const _workoutTypes = [
    'Walk', 'Run', 'Strength', 'Yoga', 'Cycling', 'HIIT', 'Swimming',
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Personal Records')),
      body: ListenableBuilder(
        listenable: WellnessStore.shared,
        builder: (context, _) {
          final prs = WellnessStore.shared.personalRecords;
          final hasPRs = prs.isNotEmpty;

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (!hasPRs)
                Center(
                  child: Padding(
                    padding: const EdgeInsets.all(48),
                    child: Column(children: [
                      const Text('🏅', style: TextStyle(fontSize: 64)),
                      const SizedBox(height: 16),
                      Text('No personal records yet.', style: theme.textTheme.titleMedium),
                      const SizedBox(height: 8),
                      Text('Log workouts to start tracking your PRs!',
                          style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                          textAlign: TextAlign.center),
                    ]),
                  ),
                ),
              ..._workoutTypes.map((type) {
                final pr = prs[type];
                if (pr == null) return const SizedBox();
                return _prCard(pr, theme);
              }),
            ],
          );
        },
      ),
    );
  }

  Widget _prCard(PersonalRecord pr, ThemeData theme) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(pr.workoutType, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          Row(children: [
            _prStat(Icons.timer_outlined, 'Longest Session',
                pr.longestDurationMin >= 60
                    ? '${pr.longestDurationMin ~/ 60}h ${pr.longestDurationMin % 60}m'
                    : '${pr.longestDurationMin}m',
                Colors.teal, theme),
            const SizedBox(width: 12),
            _prStat(Icons.local_fire_department_outlined, 'Most Calories',
                '${pr.mostCalories} kcal', Colors.orange, theme),
          ]),
        ]),
      ),
    );
  }

  Widget _prStat(IconData icon, String label, String value, Color color, ThemeData theme) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 4),
          Text(value, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold, color: color)),
          Text(label, style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        ]),
      ),
    );
  }
}

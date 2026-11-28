import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import '../services/wellness_store.dart';
import '../services/gemini_service.dart';
import '../models/wellness_entry.dart';
import 'personal_records_screen.dart';
import 'foundations_screen.dart';

class ExerciseTab extends StatefulWidget {
  const ExerciseTab({super.key});
  @override
  State<ExerciseTab> createState() => _ExerciseTabState();
}

class _ExerciseTabState extends State<ExerciseTab> {
  String _selectedWorkout = 'Walk';
  int _logDuration = 30;
  String _insight = '';
  bool _loadingInsight = false;
  bool _generatingPlan = false;

  // Workout plan form
  String _planGoal = 'Weight Loss';
  int _planDays = 3;
  String _planEquipment = 'None';

  static const _workouts = [
    ('Walk', Icons.directions_walk, Colors.green),
    ('Run', Icons.directions_run, Colors.orange),
    ('Strength', Icons.fitness_center, Colors.red),
    ('Yoga', Icons.self_improvement, Colors.purple),
    ('Cycling', Icons.pedal_bike, Colors.blue),
    ('HIIT', Icons.local_fire_department, Colors.pink),
    ('Swimming', Icons.pool, Colors.cyan),
  ];

  static const _metPerMin = {
    'Walk': 4,
    'Run': 10,
    'Strength': 6,
    'Yoga': 3,
    'Cycling': 8,
    'HIIT': 12,
    'Swimming': 9,
  };

  int get _estimatedCalories =>
      _logDuration * (_metPerMin[_selectedWorkout] ?? 5);

  String _formatMin(int m) => m >= 60 ? '${m ~/ 60}h ${m % 60}m' : '${m}m';

  void _logWorkout() {
    final store = WellnessStore.shared;
    final isNewPR =
        store.isNewPR(_selectedWorkout, _logDuration, _estimatedCalories);

    final session = ExerciseSession(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      type: _selectedWorkout,
      durationMin: _logDuration,
      calories: _estimatedCalories,
      time: TimeOfDay.now().format(context),
    );
    store.addExerciseSession(session);
    store.awardXP(15, 'exercise');

    if (isNewPR) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('🏅 New PR! Best $_selectedWorkout session logged!'),
          backgroundColor: Colors.amber.shade700,
        ),
      );
    } else {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('$_selectedWorkout logged!')));
    }
    _fetchInsight();
  }

  Future<void> _fetchInsight() async {
    setState(() => _loadingInsight = true);
    final entry = WellnessStore.shared.today;
    final breakdown = entry.exerciseSessions
        .map((s) => '${s.type}: ${s.durationMin}m')
        .join(', ');
    final insight = await GeminiService.shared
        .getExerciseInsight(entry.exerciseMinutes, breakdown);
    if (mounted) {
      setState(() {
        _insight = insight;
        _loadingInsight = false;
      });
    }
  }

  Future<void> _generatePlan() async {
    setState(() => _generatingPlan = true);
    final plan = await GeminiService.shared.generateWorkoutPlan(
      goal: _planGoal,
      daysPerWeek: _planDays,
      equipment: _planEquipment,
    );
    if (mounted) {
      setState(() => _generatingPlan = false);
      if (plan.isNotEmpty) {
        WellnessStore.shared.setWorkoutPlan(plan);
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Workout plan generated!')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListenableBuilder(
      listenable: WellnessStore.shared,
      builder: (context, _) {
        final store = WellnessStore.shared;
        final entry = store.today;
        final consecutiveEx = store.consecutiveExerciseDays;
        final consecutiveRest = store.consecutiveRestDays;

        return Scaffold(
          appBar: AppBar(
            title: const Text('Exercise'),
            actions: [
              IconButton(
                  tooltip: 'Steps, Strength & Sport',
                  icon: const Icon(Icons.directions_walk),
                  onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                          builder: (_) =>
                              const FoundationsScreen(initialIndex: 1)))),
              IconButton(
                icon: const Icon(Icons.emoji_events_outlined),
                tooltip: 'Personal Records',
                onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const PersonalRecordsScreen())),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // ── Rest day banners ──────────────────────────────────
              if (consecutiveEx >= 4)
                _banner(
                    '😌 Your body may need rest — consider active recovery today',
                    Colors.orange,
                    theme),
              if (consecutiveRest >= 3)
                _banner('💪 Ready to move? Even a 15-min walk counts!',
                    Colors.teal, theme),

              // ── Summary ───────────────────────────────────────────
              Card(
                  child: Padding(
                padding: const EdgeInsets.all(20),
                child: Row(children: [
                  Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                        Text('Today',
                            style: theme.textTheme.titleSmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant)),
                        const SizedBox(height: 4),
                        Text(_formatMin(entry.exerciseMinutes),
                            style: theme.textTheme.displaySmall
                                ?.copyWith(fontWeight: FontWeight.bold)),
                      ])),
                  Column(children: [
                    Text('${entry.exerciseCalories}',
                        style: theme.textTheme.headlineMedium
                            ?.copyWith(fontWeight: FontWeight.bold)),
                    Text('kcal',
                        style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant)),
                  ]),
                ]),
              )),
              const SizedBox(height: 16),

              // ── Workout picker ────────────────────────────────────
              Card(
                  child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Workout Type',
                          style: theme.textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 12),
                      Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: _workouts.map((w) {
                            final selected = _selectedWorkout == w.$1;
                            return ChoiceChip(
                              avatar: Icon(w.$2,
                                  size: 18,
                                  color: selected ? Colors.white : w.$3),
                              label: Text(w.$1),
                              selected: selected,
                              selectedColor: w.$3,
                              onSelected: (_) =>
                                  setState(() => _selectedWorkout = w.$1),
                            );
                          }).toList()),
                    ]),
              )),
              const SizedBox(height: 16),

              // ── Log workout ───────────────────────────────────────
              Card(
                  child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Log Workout',
                          style: theme.textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 12),
                      Row(children: [
                        Text('Duration:',
                            style: theme.textTheme.bodyMedium
                                ?.copyWith(fontWeight: FontWeight.w600)),
                        Expanded(
                            child: Slider(
                          value: _logDuration.toDouble(),
                          min: 5,
                          max: 180,
                          divisions: 35,
                          label: '${_logDuration}m',
                          onChanged: (v) =>
                              setState(() => _logDuration = v.round()),
                        )),
                        Text('${_logDuration}m',
                            style: theme.textTheme.bodyMedium
                                ?.copyWith(fontWeight: FontWeight.bold)),
                      ]),
                      Text('~$_estimatedCalories kcal burned',
                          style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant)),
                      const SizedBox(height: 8),
                      // Show PR potential
                      if (store.isNewPR(
                          _selectedWorkout, _logDuration, _estimatedCalories))
                        Chip(
                          avatar:
                              const Text('🏅', style: TextStyle(fontSize: 14)),
                          label: const Text('Potential new PR!'),
                          backgroundColor: Colors.amber.withValues(alpha: 0.15),
                          visualDensity: VisualDensity.compact,
                        ),
                      const SizedBox(height: 8),
                      FilledButton.icon(
                        onPressed: _logWorkout,
                        icon: const Icon(Icons.add),
                        label: Text('Log $_selectedWorkout'),
                      ),
                    ]),
              )),
              const SizedBox(height: 16),

              // ── Sessions today ────────────────────────────────────
              if (entry.exerciseSessions.isNotEmpty)
                Card(
                    child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text("Today's Sessions",
                            style: theme.textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.bold)),
                        const SizedBox(height: 8),
                        ...entry.exerciseSessions.map((s) => ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: Icon(_workoutIcon(s.type),
                                  color: _workoutColor(s.type)),
                              title: Text(s.type),
                              subtitle: Text(
                                  '${s.durationMin}m • ${s.calories} kcal'),
                              trailing: Text(s.time,
                                  style: theme.textTheme.bodySmall),
                            )),
                      ]),
                )),

              const SizedBox(height: 16),

              // ── Trend chart ───────────────────────────────────────
              _trendChart(theme),
              const SizedBox(height: 16),

              // ── Workout plan generator ────────────────────────────
              _workoutPlanCard(store, theme),
              const SizedBox(height: 16),

              // ── Current plan ──────────────────────────────────────
              if (store.currentWorkoutPlan.isNotEmpty)
                _currentPlanCard(store, theme),

              // ── AI Insight ────────────────────────────────────────
              const SizedBox(height: 16),
              Card(
                  child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Icon(Icons.auto_awesome,
                            color: theme.colorScheme.primary),
                        const SizedBox(width: 8),
                        Text('AI Insights',
                            style: theme.textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.bold)),
                        const Spacer(),
                        if (_loadingInsight)
                          const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2)),
                      ]),
                      const SizedBox(height: 12),
                      Text(
                          _insight.isEmpty
                              ? 'Log a workout to get AI-powered insights.'
                              : _insight,
                          style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant)),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: _loadingInsight ? null : _fetchInsight,
                        icon: const Icon(Icons.refresh, size: 18),
                        label: const Text('Refresh'),
                      ),
                    ]),
              )),
              const SizedBox(height: 32),
            ],
          ),
        );
      },
    );
  }

  Widget _banner(String msg, Color color, ThemeData theme) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child:
          Text(msg, style: theme.textTheme.bodyMedium?.copyWith(color: color)),
    );
  }

  Widget _workoutPlanCard(WellnessStore store, ThemeData theme) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Text('Generate Workout Plan',
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.bold)),
            const Spacer(),
            Icon(Icons.auto_awesome,
                color: theme.colorScheme.primary, size: 20),
          ]),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            value: _planGoal,
            decoration: const InputDecoration(
                labelText: 'Fitness Goal',
                border: OutlineInputBorder(),
                isDense: true),
            items: ['Weight Loss', 'Muscle Gain', 'Endurance', 'Flexibility']
                .map((g) => DropdownMenuItem(value: g, child: Text(g)))
                .toList(),
            onChanged: (v) => setState(() => _planGoal = v ?? _planGoal),
          ),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text('Days/week: $_planDays',
                      style: theme.textTheme.bodySmall),
                  Slider(
                      value: _planDays.toDouble(),
                      min: 2,
                      max: 6,
                      divisions: 4,
                      onChanged: (v) => setState(() => _planDays = v.round())),
                ])),
            const SizedBox(width: 12),
            Expanded(
                child: DropdownButtonFormField<String>(
              value: _planEquipment,
              decoration: const InputDecoration(
                  labelText: 'Equipment',
                  border: OutlineInputBorder(),
                  isDense: true),
              items: ['None', 'Home', 'Gym']
                  .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                  .toList(),
              onChanged: (v) =>
                  setState(() => _planEquipment = v ?? _planEquipment),
            )),
          ]),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _generatingPlan ? null : _generatePlan,
            icon: _generatingPlan
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.auto_awesome),
            label: const Text('Generate My Plan'),
          ),
        ]),
      ),
    );
  }

  Widget _currentPlanCard(WellnessStore store, ThemeData theme) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('My Workout Plan',
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          ...store.currentWorkoutPlan.asMap().entries.map((e) {
            final day = e.value;
            return ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Checkbox(
                value: day.completed,
                onChanged: (v) {
                  if (v == true) {
                    store.markWorkoutPlanDayCompleted(e.key);
                    // Auto-log the workout
                    final session = ExerciseSession(
                      id: DateTime.now().millisecondsSinceEpoch.toString(),
                      type: day.workoutType,
                      durationMin: day.durationMin,
                      calories:
                          day.durationMin * (_metPerMin[day.workoutType] ?? 5),
                      time: TimeOfDay.now().format(context),
                    );
                    if (day.workoutType != 'Rest') {
                      store.addExerciseSession(session);
                    }
                  }
                },
              ),
              title: Text('${day.day}: ${day.workoutType}'),
              subtitle: day.durationMin > 0
                  ? Text(
                      '${day.durationMin} min${day.notes.isNotEmpty ? " • ${day.notes}" : ""}')
                  : Text(day.notes),
              tileColor:
                  day.completed ? Colors.green.withValues(alpha: 0.05) : null,
            );
          }),
        ]),
      ),
    );
  }

  Widget _trendChart(ThemeData theme) {
    final days = WellnessStore.shared.lastSevenDays;
    return Card(
        child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Exercise Trend',
            style: theme.textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 16),
        SizedBox(
          height: 130,
          child: BarChart(BarChartData(
            maxY: 120,
            barGroups: days
                .asMap()
                .entries
                .map((e) => BarChartGroupData(
                      x: e.key,
                      barRods: [
                        BarChartRodData(
                            toY: e.value.exerciseMinutes.toDouble(),
                            color: Colors.green,
                            width: 20,
                            borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(6)))
                      ],
                    ))
                .toList(),
            titlesData: FlTitlesData(
              leftTitles:
                  const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              rightTitles:
                  const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              topTitles:
                  const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (value, meta) {
                        final idx = value.toInt();
                        if (idx < 0 || idx >= days.length) {
                          return const SizedBox();
                        }
                        final date =
                            DateFormat('yyyy-MM-dd').parse(days[idx].date);
                        return Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                                DateFormat('E').format(date).substring(0, 3),
                                style: theme.textTheme.labelSmall));
                      })),
            ),
            borderData: FlBorderData(show: false),
            gridData: const FlGridData(show: false),
          )),
        ),
      ]),
    ));
  }

  IconData _workoutIcon(String type) {
    switch (type) {
      case 'Walk':
        return Icons.directions_walk;
      case 'Run':
        return Icons.directions_run;
      case 'Strength':
        return Icons.fitness_center;
      case 'Yoga':
        return Icons.self_improvement;
      case 'Cycling':
        return Icons.pedal_bike;
      case 'HIIT':
        return Icons.local_fire_department;
      case 'Swimming':
        return Icons.pool;
      default:
        return Icons.sports;
    }
  }

  Color _workoutColor(String type) {
    switch (type) {
      case 'Walk':
        return Colors.green;
      case 'Run':
        return Colors.orange;
      case 'Strength':
        return Colors.red;
      case 'Yoga':
        return Colors.purple;
      case 'Cycling':
        return Colors.blue;
      case 'HIIT':
        return Colors.pink;
      case 'Swimming':
        return Colors.cyan;
      default:
        return Colors.grey;
    }
  }
}

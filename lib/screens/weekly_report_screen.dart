import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../services/wellness_store.dart';
import '../services/gemini_service.dart';

class WeeklyReportScreen extends StatefulWidget {
  const WeeklyReportScreen({super.key});

  @override
  State<WeeklyReportScreen> createState() => _WeeklyReportScreenState();
}

class _WeeklyReportScreenState extends State<WeeklyReportScreen> {
  String _weeklyInsight = '';
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _generateReport();
  }

  Future<void> _generateReport() async {
    setState(() => _loading = true);
    final store = WellnessStore.shared;
    final insight = await GeminiService.shared.getWellnessInsight(store.today, store.lastSevenDays);
    if (mounted) setState(() { _weeklyInsight = insight; _loading = false; });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final store = WellnessStore.shared;
    final days = store.lastSevenDays;

    final avgScore = days.isEmpty ? 0 : days.map((d) => d.wellnessScore).fold(0, (a, b) => a + b) ~/ days.length;
    final totalFocus = days.fold(0, (sum, d) => sum + d.focusMinutes);
    final totalExercise = days.fold(0, (sum, d) => sum + d.exerciseMinutes);
    final avgSleep = days.isEmpty ? 0 : days.fold(0, (sum, d) => sum + d.sleepMinutes) ~/ days.length;
    final totalMeals = days.fold(0, (sum, d) => sum + d.mealsLogged);

    return Scaffold(
      appBar: AppBar(title: const Text('Weekly Report')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Score summary
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(children: [
                Text('Week Average', style: theme.textTheme.titleSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                const SizedBox(height: 8),
                Text('$avgScore', style: theme.textTheme.displayLarge?.copyWith(fontWeight: FontWeight.bold, color: theme.colorScheme.primary)),
                Text('Wellness Score', style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
              ]),
            ),
          ).animate().fadeIn().scale(begin: const Offset(0.9, 0.9)),
          const SizedBox(height: 16),

          // Stats grid
          Row(children: [
            _statCard('Focus', '${totalFocus}m', Icons.timer, Colors.teal, theme),
            const SizedBox(width: 12),
            _statCard('Exercise', '${totalExercise}m', Icons.fitness_center, Colors.green, theme),
          ]).animate().fadeIn(delay: 200.ms).slideY(begin: 0.1),
          const SizedBox(height: 12),
          Row(children: [
            _statCard('Avg Sleep', '${avgSleep ~/ 60}h ${avgSleep % 60}m', Icons.bedtime, Colors.indigo, theme),
            const SizedBox(width: 12),
            _statCard('Meals', '$totalMeals', Icons.restaurant, Colors.orange, theme),
          ]).animate().fadeIn(delay: 300.ms).slideY(begin: 0.1),
          const SizedBox(height: 16),

          // Score trend
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Score Trend', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                const SizedBox(height: 16),
                SizedBox(
                  height: 160,
                  child: LineChart(LineChartData(
                    minY: 0, maxY: 100,
                    lineBarsData: [
                      LineChartBarData(
                        spots: days.asMap().entries.map((e) => FlSpot(e.key.toDouble(), e.value.wellnessScore.toDouble())).toList(),
                        isCurved: true,
                        color: theme.colorScheme.primary,
                        barWidth: 3,
                        dotData: FlDotData(show: true, getDotPainter: (spot, __, ___, ____) => FlDotCirclePainter(radius: 4, color: theme.colorScheme.primary, strokeWidth: 0)),
                        belowBarData: BarAreaData(show: true, color: theme.colorScheme.primary.withValues(alpha: 0.1)),
                      ),
                    ],
                    titlesData: const FlTitlesData(
                      leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                      rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                      topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                      bottomTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    ),
                    borderData: FlBorderData(show: false),
                    gridData: const FlGridData(show: false),
                  )),
                ),
              ]),
            ),
          ).animate().fadeIn(delay: 400.ms),
          const SizedBox(height: 16),

          // Pillar breakdown
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Pillar Performance', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                const SizedBox(height: 16),
                _pillarBar('Focus', store.focusProgress(), Colors.teal, theme),
                _pillarBar('Sleep', store.sleepProgress(), Colors.indigo, theme),
                _pillarBar('Exercise', store.exerciseProgress(), Colors.green, theme),
                _pillarBar('Nutrition', store.nutritionProgress(), Colors.orange, theme),
                _pillarBar('Screen Time', store.screenProgress(), Colors.purple, theme),
                _pillarBar('Meditation', store.meditationProgress(), Colors.amber, theme),
              ]),
            ),
          ).animate().fadeIn(delay: 500.ms),
          const SizedBox(height: 16),

          // AI weekly summary
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Icon(Icons.auto_awesome, color: theme.colorScheme.primary),
                  const SizedBox(width: 8),
                  Text('AI Weekly Summary', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                  const Spacer(),
                  if (_loading) const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                ]),
                const SizedBox(height: 12),
                Text(
                  _weeklyInsight.isEmpty ? 'Generating your weekly report...' : _weeklyInsight,
                  style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant, height: 1.5),
                ),
              ]),
            ),
          ).animate().fadeIn(delay: 600.ms),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  Widget _statCard(String label, String value, IconData icon, Color color, ThemeData theme) {
    return Expanded(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon, color: color, size: 24),
            const SizedBox(height: 8),
            Text(value, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
            Text(label, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          ]),
        ),
      ),
    );
  }

  Widget _pillarBar(String label, double progress, Color color, ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
            Text('${(progress * 100).round()}%', style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold, color: color)),
          ]),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress.clamp(0.0, 1.0),
              minHeight: 8,
              backgroundColor: color.withValues(alpha: 0.12),
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

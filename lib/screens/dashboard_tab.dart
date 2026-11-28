import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import '../services/aayu_program_service.dart';
import '../services/wellness_store.dart';
import '../services/gemini_service.dart';
import '../models/wellness_entry.dart';
import 'aayu_chat_screen.dart';
import 'onboarding_screen.dart';
import 'settings_screen.dart';
import 'weekly_report_screen.dart';
import 'foundations_screen.dart';

class DashboardTab extends StatefulWidget {
  const DashboardTab({super.key});
  @override
  State<DashboardTab> createState() => _DashboardTabState();
}

class _DashboardTabState extends State<DashboardTab> {
  String _insight = '';
  bool _loadingInsight = false;
  String _briefing = '';
  bool _loadingBriefing = false;

  @override
  void initState() {
    super.initState();
    _fetchInsight();
    _maybeLoadDailyBriefing();
  }

  Future<void> _fetchInsight() async {
    setState(() => _loadingInsight = true);
    final store = WellnessStore.shared;
    final insight = await GeminiService.shared
        .getWellnessInsight(store.today, store.lastSevenDays);
    if (mounted) {
      setState(() {
        _insight = insight;
        _loadingInsight = false;
      });
    }
  }

  Future<void> _maybeLoadDailyBriefing() async {
    final store = WellnessStore.shared;
    // Show cached briefing immediately
    if (store.lastDailyBriefing.isNotEmpty) {
      setState(() => _briefing = store.lastDailyBriefing);
    }
    // Refresh only once per day after 6 AM
    if (!store.needsDailyBriefing) return;
    if (DateTime.now().hour < 6) return;

    setState(() => _loadingBriefing = true);
    final yesterday = store.lastSevenDays.first;
    final briefing = await GeminiService.shared.getDailyBriefing(
      name: store.profileName,
      sleepScore: store.today.sleepScore,
      sleepMin: store.today.sleepMinutes,
      yesterdayScore: yesterday.wellnessScore,
      stressLevel: store.today.stressLevel,
      condition: store.aayuCondition,
      baseline: store.aayuBaseline,
      commitmentMinutes: store.aayuCommitmentMinutes,
      scheduledWorkout: store.currentWorkoutPlan.isNotEmpty
          ? store.currentWorkoutPlan
              .firstWhere((d) => !d.completed,
                  orElse: () =>
                      WorkoutPlanDay(day: '', workoutType: '', durationMin: 0))
              .workoutType
          : null,
    );
    store.cacheDailyBriefing(briefing);
    if (mounted) {
      setState(() {
        _briefing = briefing;
        _loadingBriefing = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListenableBuilder(
      listenable: WellnessStore.shared,
      builder: (context, _) {
        final store = WellnessStore.shared;
        return Scaffold(
          body: CustomScrollView(
            slivers: [
              SliverAppBar(
                pinned: true,
                title: const Text('Today'),
                actions: [
                  IconButton(
                    icon: const Icon(Icons.bar_chart_rounded),
                    onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const WeeklyReportScreen())),
                  ),
                  IconButton(
                    icon: const Icon(Icons.settings_rounded),
                    onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const SettingsScreen())),
                  ),
                ],
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    _welcomePanel(store, theme),
                    const SizedBox(height: 18),
                    ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.track_changes),
                        title: const Text('Daily Foundations'),
                        subtitle: const Text(
                            'Diet, steps, strength, sleep, nutrition and community'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute<void>(
                                builder: (_) => const FoundationsScreen()))),
                    const Divider(),
                    _aayuProgramCard(store, theme),
                    const SizedBox(height: 16),
                    // ── AI Briefing ─────────────────────────────────
                    if (_briefing.isNotEmpty || _loadingBriefing)
                      _briefingCard(theme),
                    const SizedBox(height: 16),
                    _scoreCard(store, theme),
                    const SizedBox(height: 16),
                    _readinessCard(store, theme),
                    const SizedBox(height: 16),
                    _goalRings(store, theme),
                    const SizedBox(height: 16),
                    _weeklyChart(store, theme),
                    const SizedBox(height: 16),
                    // ── Habit heatmap ────────────────────────────────
                    _habitHeatmap(store, theme),
                    const SizedBox(height: 16),
                    _streakCard(store, theme),
                    const SizedBox(height: 16),
                    _quickActions(store, theme),
                    const SizedBox(height: 16),
                    _gamificationCard(store, theme),
                    const SizedBox(height: 16),
                    // ── Mood correlation ─────────────────────────────
                    _moodCorrelationCard(store, theme),
                    const SizedBox(height: 16),
                    _insightCard(theme),
                    const SizedBox(height: 32),
                  ]),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _welcomePanel(WellnessStore store, ThemeData theme) {
    final today = store.today;
    final sleep = today.sleepMinutes > 0
        ? '${today.sleepMinutes ~/ 60}h ${today.sleepMinutes % 60}m'
        : 'Not logged';
    final protein = today.proteinG > 0 ? '${today.proteinG} g' : 'Add a meal';
    final movement = today.exerciseMinutes > 0
        ? '${today.exerciseMinutes} min'
        : 'Not logged';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFFEAF1E9),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(DateFormat('EEEE, d MMMM').format(DateTime.now()).toUpperCase(),
            style: theme.textTheme.labelSmall?.copyWith(
              letterSpacing: 0.8,
              color: const Color(0xFF496457),
              fontWeight: FontWeight.w700,
            )),
        const SizedBox(height: 8),
        Text('Good day, ${store.profileName} ${store.profileEmoji}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: const Color(0xFF173D32),
            )),
        const SizedBox(height: 4),
        Text('Small, steady choices add up. Here is your day so far.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: const Color(0xFF496457),
            )),
        const SizedBox(height: 18),
        Wrap(
          spacing: 0,
          runSpacing: 12,
          children: [
            _overviewMetric('WELLNESS', '${today.wellnessScore}/100',
                Icons.favorite_outline_rounded, theme),
            _overviewMetric('SLEEP', sleep, Icons.bedtime_outlined, theme),
            _overviewMetric(
                'PROTEIN', protein, Icons.restaurant_outlined, theme),
            _overviewMetric(
                'MOVEMENT', movement, Icons.directions_walk_rounded, theme),
          ],
        ),
      ]),
    );
  }

  Widget _overviewMetric(
      String label, String value, IconData icon, ThemeData theme) {
    return SizedBox(
      width: 150,
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: 18, color: const Color(0xFF356B58)),
        const SizedBox(width: 8),
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: const Color(0xFF587064),
                  fontWeight: FontWeight.w700,
                )),
            const SizedBox(height: 2),
            Text(value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall?.copyWith(
                  color: const Color(0xFF173D32),
                  fontWeight: FontWeight.w700,
                )),
          ]),
        ),
      ]),
    );
  }

  Widget _briefingCard(ThemeData theme) {
    return Card(
      color: theme.colorScheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.wb_sunny_rounded,
                color: theme.colorScheme.onPrimaryContainer),
            const SizedBox(width: 8),
            Text('Good morning, ${WellnessStore.shared.profileName}',
                style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: theme.colorScheme.onPrimaryContainer)),
            const Spacer(),
            if (_loadingBriefing)
              SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: theme.colorScheme.onPrimaryContainer)),
          ]),
          const SizedBox(height: 8),
          Text(_briefing,
              style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onPrimaryContainer, height: 1.4)),
        ]),
      ),
    );
  }

  Widget _aayuProgramCard(WellnessStore store, ThemeData theme) {
    final condition = store.aayuCondition;
    final hasProgram = condition != null && condition.isNotEmpty;
    final plan = AayuProgramService.todayPlan(store);
    final label = plan.conditionLabel;
    return Card(
      color: theme.colorScheme.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            CircleAvatar(
              backgroundColor: theme.colorScheme.secondary,
              foregroundColor: theme.colorScheme.onSecondary,
              child: const Icon(Icons.eco_rounded),
            ),
            const SizedBox(width: 12),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text('Aayu Program',
                      style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: theme.colorScheme.onSecondaryContainer)),
                  Text(
                      hasProgram
                          ? 'Week ${store.programWeek}, Day ${store.programDay} of your $label reversal'
                          : 'Your personal health coach is ready',
                      style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSecondaryContainer)),
                ])),
          ]),
          const SizedBox(height: 14),
          Text(
            hasProgram
                ? 'Welcome to your first day, ${store.profileName}! Your $label reversal program starts now.'
                : 'Set up Aayu to personalize your daily guidance, readiness briefing, and reversal plan.',
            style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSecondaryContainer, height: 1.35),
          ),
          const SizedBox(height: 12),
          if (hasProgram) ...[
            Text(plan.focus,
                style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSecondaryContainer,
                    fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            ...plan.checklist.map((task) => _programTask(task, theme)),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const AayuChatScreen()),
              ),
              icon: const Icon(Icons.chat_bubble_outline_rounded),
              label: const Text('Chat with Aayu'),
            ),
          ] else
            FilledButton.icon(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const OnboardingScreen()),
              ),
              icon: const Icon(Icons.auto_awesome_rounded),
              label: const Text('Set up Aayu'),
            ),
        ]),
      ),
    );
  }

  Widget _programTask(String label, ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(children: [
        Icon(Icons.check_circle_outline_rounded,
            size: 18, color: theme.colorScheme.onSecondaryContainer),
        const SizedBox(width: 8),
        Expanded(
            child: Text(label,
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.onSecondaryContainer))),
      ]),
    );
  }

  Widget _scoreCard(WellnessStore store, ThemeData theme) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(children: [
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text("Today's Wellness",
                    style: theme.textTheme.titleSmall
                        ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                const SizedBox(height: 4),
                Text('${store.today.wellnessScore}',
                    style: theme.textTheme.displayMedium
                        ?.copyWith(fontWeight: FontWeight.bold)),
              ])),
          SizedBox(
            width: 80,
            height: 80,
            child: Stack(fit: StackFit.expand, children: [
              CircularProgressIndicator(
                value: store.today.wellnessScore / 100.0,
                strokeWidth: 8,
                backgroundColor: theme.colorScheme.surfaceContainerHighest,
                color: theme.colorScheme.primary,
                strokeCap: StrokeCap.round,
              ),
              Center(
                  child: Text('${store.today.wellnessScore}%',
                      style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: theme.colorScheme.primary))),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _readinessCard(WellnessStore store, ThemeData theme) {
    final readiness = store.todayReadiness;
    final Color accent = switch (readiness.status) {
      'Ready' => Colors.green.shade700,
      'Steady' => Colors.teal.shade700,
      'Recover' => Colors.orange.shade700,
      _ => Colors.red.shade700,
    };

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.bolt_rounded, color: accent),
            const SizedBox(width: 8),
            Text('Readiness Briefing',
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.bold)),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                readiness.status,
                style: theme.textTheme.labelMedium
                    ?.copyWith(color: accent, fontWeight: FontWeight.bold),
              ),
            ),
          ]),
          const SizedBox(height: 12),
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text('${readiness.score}',
                style: theme.textTheme.displaySmall
                    ?.copyWith(fontWeight: FontWeight.bold, color: accent)),
            const SizedBox(width: 6),
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text('/100',
                  style: theme.textTheme.titleSmall
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
            ),
          ]),
          const SizedBox(height: 8),
          Text(readiness.recommendation,
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          if (readiness.factors.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: readiness.factors
                  .map((factor) => Chip(
                        avatar: Icon(Icons.check_circle_rounded,
                            size: 16, color: accent),
                        label: Text(factor),
                      ))
                  .toList(),
            ),
          ],
        ]),
      ),
    );
  }

  Widget _goalRings(WellnessStore store, ThemeData theme) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Daily Goals',
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 16),
          Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 18,
              runSpacing: 16,
              children: [
                _goalRing('Focus', store.focusProgress(), Colors.teal,
                    Icons.timer, theme),
                _goalRing('Sleep', store.sleepProgress(), Colors.indigo,
                    Icons.bedtime, theme),
                _goalRing('Exercise', store.exerciseProgress(), Colors.green,
                    Icons.fitness_center, theme),
                _goalRing('Screen', store.screenProgress(), Colors.purple,
                    Icons.phone_android, theme),
                _goalRing('Meditate', store.meditationProgress(), Colors.orange,
                    Icons.self_improvement, theme),
              ]),
        ]),
      ),
    );
  }

  Widget _goalRing(String label, double progress, Color color, IconData icon,
      ThemeData theme) {
    return Column(children: [
      SizedBox(
        width: 48,
        height: 48,
        child: Stack(fit: StackFit.expand, children: [
          CircularProgressIndicator(
            value: progress.clamp(0.0, 1.0),
            strokeWidth: 5,
            backgroundColor: color.withValues(alpha: 0.15),
            color: color,
            strokeCap: StrokeCap.round,
          ),
          Center(child: Icon(icon, size: 18, color: color)),
        ]),
      ),
      const SizedBox(height: 6),
      Text(label, style: theme.textTheme.labelSmall),
    ]);
  }

  Widget _weeklyChart(WellnessStore store, ThemeData theme) {
    final days = store.lastSevenDays;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Weekly Trend',
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 16),
          SizedBox(
            height: 140,
            child: BarChart(BarChartData(
              maxY: 100,
              barGroups: days
                  .asMap()
                  .entries
                  .map((e) => BarChartGroupData(
                        x: e.key,
                        barRods: [
                          BarChartRodData(
                            toY: e.value.wellnessScore.toDouble(),
                            color: theme.colorScheme.primary,
                            width: 20,
                            borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(6)),
                          )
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
      ),
    );
  }

  // ── 12-week habit heatmap ──────────────────────────────────────────
  Widget _habitHeatmap(WellnessStore store, ThemeData theme) {
    final days = store.lastEightyFourDays; // 12 weeks × 7 days
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('12-Week Heatmap',
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text('Tap a day to see summary',
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          const SizedBox(height: 12),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              crossAxisSpacing: 3,
              mainAxisSpacing: 3,
            ),
            itemCount: days.length,
            itemBuilder: (ctx, i) {
              final d = days[i];
              final color = _heatmapColor(d.wellnessScore, theme);
              return GestureDetector(
                onTap: () => _showDaySummary(d, theme),
                child: Container(
                  decoration: BoxDecoration(
                      color: color, borderRadius: BorderRadius.circular(2)),
                ),
              );
            },
          ),
          const SizedBox(height: 8),
          Row(children: [
            Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(2))),
            const SizedBox(width: 4),
            Text('0', style: theme.textTheme.labelSmall),
            const SizedBox(width: 8),
            Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                    color: theme.colorScheme.primary.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(2))),
            const SizedBox(width: 4),
            Text('Low', style: theme.textTheme.labelSmall),
            const SizedBox(width: 8),
            Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                    color: theme.colorScheme.primary,
                    borderRadius: BorderRadius.circular(2))),
            const SizedBox(width: 4),
            Text('High', style: theme.textTheme.labelSmall),
          ]),
        ]),
      ),
    );
  }

  Color _heatmapColor(int score, ThemeData theme) {
    if (score == 0) return theme.colorScheme.surfaceContainerHighest;
    if (score < 30) return theme.colorScheme.primary.withValues(alpha: 0.15);
    if (score < 50) return theme.colorScheme.primary.withValues(alpha: 0.3);
    if (score < 70) return theme.colorScheme.primary.withValues(alpha: 0.55);
    if (score < 85) return theme.colorScheme.primary.withValues(alpha: 0.75);
    return theme.colorScheme.primary;
  }

  void _showDaySummary(DailyWellnessEntry d, ThemeData theme) {
    final date = DateFormat('yyyy-MM-dd').parse(d.date);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(DateFormat('EEEE, MMM d').format(date)),
        content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Wellness Score: ${d.wellnessScore}/100'),
              Text('Sleep: ${d.sleepMinutes ~/ 60}h ${d.sleepMinutes % 60}m'),
              Text('Exercise: ${d.exerciseMinutes}m'),
              Text('Focus: ${d.focusMinutes}m'),
              Text('Meals: ${d.mealsLogged}'),
              if (d.mood.isNotEmpty && d.mood != 'Clear')
                Text('Mood: ${d.mood}'),
            ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Close'))
        ],
      ),
    );
  }

  // ── Mood × Wellness Correlation ────────────────────────────────────
  Widget _moodCorrelationCard(WellnessStore store, ThemeData theme) {
    final correlation = store.moodCorrelation();
    if (correlation.length < 2) return const SizedBox();

    final sorted = correlation.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Mood × Wellness',
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text('How your mood correlates with wellness score',
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          const SizedBox(height: 12),
          SizedBox(
            height: 120,
            child: BarChart(BarChartData(
              maxY: 100,
              barGroups: sorted
                  .asMap()
                  .entries
                  .map((e) => BarChartGroupData(
                        x: e.key,
                        barRods: [
                          BarChartRodData(
                            toY: e.value.value.toDouble(),
                            color: theme.colorScheme.tertiary,
                            width: 32,
                            borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(6)),
                          )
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
                          if (idx < 0 || idx >= sorted.length) {
                            return const SizedBox();
                          }
                          return Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(sorted[idx].key,
                                  style: const TextStyle(fontSize: 18)));
                        })),
              ),
              borderData: FlBorderData(show: false),
              gridData: const FlGridData(show: false),
            )),
          ),
          const SizedBox(height: 8),
          if (sorted.isNotEmpty)
            Text(
                'On days you felt ${sorted.first.key}, your avg score was ${sorted.first.value}.',
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        ]),
      ),
    );
  }

  Widget _streakCard(WellnessStore store, ThemeData theme) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(children: [
          Icon(Icons.local_fire_department_rounded,
              size: 40, color: Colors.orange.shade700),
          const SizedBox(width: 16),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${store.currentStreak}-Day Streak',
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.bold)),
            Text('Keep it going!',
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          ]),
        ]),
      ),
    );
  }

  Widget _quickActions(WellnessStore store, ThemeData theme) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Quick Log',
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            _actionChip(
                '+ 8h Sleep',
                Icons.bedtime,
                Colors.indigo,
                () => store.updateToday(
                    sleepMinutes: store.today.sleepMinutes + 480)),
            _actionChip('+ 25m Focus', Icons.timer, Colors.teal,
                () => store.updateToday(focus: store.today.focusMinutes + 25)),
            _actionChip('+ 1 Meal', Icons.restaurant, Colors.green, () {
              final meal = MealEntry(
                  id: DateTime.now().millisecondsSinceEpoch.toString(),
                  name: 'Quick Meal',
                  time: TimeOfDay.now().format(context),
                  calories: 500);
              store.addMeal(meal);
            }),
            _actionChip(
                '+ 15m Exercise', Icons.fitness_center, Colors.green.shade700,
                () {
              final session = ExerciseSession(
                  id: DateTime.now().millisecondsSinceEpoch.toString(),
                  type: 'Walk',
                  durationMin: 15,
                  calories: 60,
                  time: TimeOfDay.now().format(context));
              store.addExerciseSession(session);
            }),
            _actionChip(
                '+ 5m Meditate',
                Icons.self_improvement,
                Colors.orange,
                () => store.updateToday(
                    meditation: store.today.meditationMinutes + 5)),
            _actionChip('+ 250ml Water', Icons.water_drop, Colors.blue,
                () => store.addWater(250)),
          ]),
        ]),
      ),
    );
  }

  Widget _actionChip(
      String label, IconData icon, Color color, VoidCallback onTap) {
    return ActionChip(
      avatar: Icon(icon, size: 18, color: color),
      label: Text(label),
      onPressed: onTap,
    );
  }

  Widget _gamificationCard(WellnessStore store, ThemeData theme) {
    final gam = store.gamification;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Text('Level ${gam.level}',
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(width: 8),
            Text(gam.levelTitle,
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: theme.colorScheme.primary)),
            const Spacer(),
            Text('${gam.totalXP} XP',
                style: theme.textTheme.labelLarge
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          ]),
          const SizedBox(height: 12),
          LinearProgressIndicator(
              value: gam.levelProgress,
              borderRadius: BorderRadius.circular(4),
              minHeight: 8),
        ]),
      ),
    );
  }

  Widget _insightCard(ThemeData theme) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.auto_awesome, color: theme.colorScheme.primary),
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
                  ? 'Tap refresh to get AI-powered wellness insights.'
                  : _insight,
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _loadingInsight ? null : _fetchInsight,
            icon: const Icon(Icons.refresh, size: 18),
            label: const Text('Refresh'),
          ),
        ]),
      ),
    );
  }
}

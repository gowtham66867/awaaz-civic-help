import 'dart:async';
import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import '../services/wellness_store.dart';
import '../models/wellness_entry.dart';

class ScreenTab extends StatefulWidget {
  const ScreenTab({super.key});
  @override
  State<ScreenTab> createState() => _ScreenTabState();
}

class _ScreenTabState extends State<ScreenTab> {
  String _selectedCategory = 'Social';
  int _logMinutes = 30;

  // 20-20-20 rule
  late Timer _appUsageTimer;
  int _appUsageSeconds = 0;
  bool _showEyeBreak = false;
  int _eyeBreakCountdown = 20;
  Timer? _eyeBreakTimer;

  // Detox challenge selection
  static const _predefinedChallenges = [
    ('no_social_am', 'No social media before 9 AM', 7),
    ('under_2h', 'Under 2h screen time daily', 30),
    ('no_phone_pm', 'No phone after 9 PM', 14),
  ];

  static const _catIcons = {
    'Social': Icons.people, 'Entertainment': Icons.movie,
    'Productivity': Icons.work, 'News': Icons.newspaper,
    'Gaming': Icons.sports_esports, 'Other': Icons.apps,
  };
  static const _catColors = {
    'Social': Colors.blue, 'Entertainment': Colors.red,
    'Productivity': Colors.green, 'News': Colors.orange,
    'Gaming': Colors.purple, 'Other': Colors.grey,
  };

  @override
  void initState() {
    super.initState();
    _startAppUsageTimer();
  }

  @override
  void dispose() {
    _appUsageTimer.cancel();
    _eyeBreakTimer?.cancel();
    super.dispose();
  }

  void _startAppUsageTimer() {
    _appUsageTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      _appUsageSeconds++;
      // 20 minutes = 1200 seconds
      if (_appUsageSeconds >= 1200 && !_showEyeBreak) {
        setState(() { _showEyeBreak = true; _eyeBreakCountdown = 20; });
        _startEyeBreakCountdown();
      }
    });
  }

  void _startEyeBreakCountdown() {
    _eyeBreakTimer?.cancel();
    _eyeBreakTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_eyeBreakCountdown > 0) {
        setState(() => _eyeBreakCountdown--);
      } else {
        _dismissEyeBreak(completed: true);
      }
    });
  }

  void _dismissEyeBreak({bool completed = false}) {
    _eyeBreakTimer?.cancel();
    setState(() { _showEyeBreak = false; _appUsageSeconds = 0; });
    if (completed) {
      WellnessStore.shared.updateToday(eyeBreaks: WellnessStore.shared.today.eyeBreaks + 1);
    }
  }

  void _logScreen() {
    final store = WellnessStore.shared;
    store.updateToday(screen: store.today.screenMinutes + _logMinutes);
    store.awardXP(5, 'screen_log');
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Logged ${_logMinutes}m $_selectedCategory')));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListenableBuilder(
      listenable: WellnessStore.shared,
      builder: (context, _) {
        final store = WellnessStore.shared;
        return Stack(
          children: [
            Scaffold(
              appBar: AppBar(title: const Text('Screen Time')),
              body: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  // ── Summary ─────────────────────────────────────────
                  Card(child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Row(children: [
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('Today', style: theme.textTheme.titleSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                        const SizedBox(height: 4),
                        Text(_formatMin(store.today.screenMinutes), style: theme.textTheme.displaySmall?.copyWith(fontWeight: FontWeight.bold)),
                      ])),
                      Column(children: [
                        Icon(
                          store.today.screenMinutes <= store.goals.maxScreenMinutes
                              ? Icons.check_circle : Icons.warning,
                          size: 40,
                          color: store.today.screenMinutes <= store.goals.maxScreenMinutes
                              ? Colors.green : Colors.red,
                        ),
                        const SizedBox(height: 4),
                        Text(store.today.screenMinutes <= store.goals.maxScreenMinutes
                            ? 'On Track' : 'Over Limit',
                            style: theme.textTheme.labelSmall),
                      ]),
                    ]),
                  )),
                  const SizedBox(height: 12),

                  // ── Eye breaks ────────────────────────────────────
                  Card(
                    color: Colors.teal.withValues(alpha: 0.08),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(children: [
                        const Text('👁️', style: TextStyle(fontSize: 24)),
                        const SizedBox(width: 12),
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('Eye Breaks Today: ${store.today.eyeBreaks}',
                              style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
                          Text('20-20-20 rule active', style: theme.textTheme.bodySmall),
                        ])),
                      ]),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // ── Log screen time ───────────────────────────────
                  Card(child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Log Screen Time', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 12),
                      Wrap(spacing: 8, runSpacing: 8, children: _catIcons.keys.map((c) {
                        final selected = _selectedCategory == c;
                        return ChoiceChip(
                          avatar: Icon(_catIcons[c], size: 18, color: selected ? Colors.white : _catColors[c]),
                          label: Text(c), selected: selected,
                          selectedColor: _catColors[c],
                          onSelected: (_) => setState(() => _selectedCategory = c),
                        );
                      }).toList()),
                      const SizedBox(height: 12),
                      Row(children: [
                        Text('Duration:', style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                        Expanded(child: Slider(
                          value: _logMinutes.toDouble(), min: 5, max: 300, divisions: 59,
                          label: '${_logMinutes}m',
                          onChanged: (v) => setState(() => _logMinutes = v.round()),
                        )),
                        Text('${_logMinutes}m', style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold)),
                      ]),
                      const SizedBox(height: 8),
                      FilledButton.icon(
                          onPressed: _logScreen,
                          icon: const Icon(Icons.add),
                          label: Text('Log $_selectedCategory')),
                    ]),
                  )),
                  const SizedBox(height: 16),

                  // ── Digital detox challenges ──────────────────────
                  _detoxChallengesCard(store, theme),
                  const SizedBox(height: 16),

                  // ── Trend ─────────────────────────────────────────
                  _trendChart(theme),
                  const SizedBox(height: 32),
                ],
              ),
            ),

            // ── 20-20-20 overlay ─────────────────────────────────
            if (_showEyeBreak)
              Positioned.fill(
                child: Container(
                  color: Colors.black.withValues(alpha: 0.85),
                  child: SafeArea(
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      const Text('👀', style: TextStyle(fontSize: 80)),
                      const SizedBox(height: 24),
                      Text('Eye Break!', style: Theme.of(context).textTheme.displaySmall?.copyWith(color: Colors.white, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 12),
                      Text('Look at something 20 feet away for 20 seconds',
                          style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: Colors.white70),
                          textAlign: TextAlign.center),
                      const SizedBox(height: 32),
                      SizedBox(
                        width: 120, height: 120,
                        child: Stack(fit: StackFit.expand, children: [
                          CircularProgressIndicator(
                            value: _eyeBreakCountdown / 20.0,
                            strokeWidth: 10,
                            backgroundColor: Colors.white24,
                            color: Colors.teal,
                            strokeCap: StrokeCap.round,
                          ),
                          Center(child: Text('$_eyeBreakCountdown',
                              style: const TextStyle(fontSize: 48, color: Colors.white, fontWeight: FontWeight.bold))),
                        ]),
                      ),
                      const SizedBox(height: 32),
                      TextButton(
                        onPressed: () => _dismissEyeBreak(completed: false),
                        child: const Text('Skip', style: TextStyle(color: Colors.white54)),
                      ),
                    ]),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _detoxChallengesCard(WellnessStore store, ThemeData theme) {
    final active = store.detoxChallenges.where((c) => !c.completed).toList();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Digital Detox Challenges', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),

          // Active challenges
          ...active.map((c) => _activeChallengeRow(c, store, theme)),

          // Available challenges to enroll
          if (active.length < _predefinedChallenges.length) ...[
            if (active.isNotEmpty) const Divider(),
            Text('Available Challenges', style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
            const SizedBox(height: 8),
            ..._predefinedChallenges
                .where((p) => !store.detoxChallenges.any((c) => c.id == p.$1))
                .map((p) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(p.$2, style: theme.textTheme.bodyMedium),
                  subtitle: Text('${p.$3} days', style: theme.textTheme.bodySmall),
                  trailing: TextButton(
                    onPressed: () {
                      store.enrollDetoxChallenge(DetoxChallenge(
                        id: p.$1, title: p.$2, targetDays: p.$3,
                        startDateIso: DateTime.now().toIso8601String(),
                      ));
                    },
                    child: const Text('Start'),
                  ),
                )),
          ],
        ]),
      ),
    );
  }

  Widget _activeChallengeRow(DetoxChallenge c, WellnessStore store, ThemeData theme) {
    final lastCheckIn = c.lastCheckInIso.isEmpty
        ? null : DateTime.tryParse(c.lastCheckInIso);
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final checkedToday = lastCheckIn != null &&
        DateFormat('yyyy-MM-dd').format(lastCheckIn) == today;

    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(c.title, style: theme.textTheme.bodyMedium),
      subtitle: Text('${c.currentStreak}/${c.targetDays} days  🔥 ${c.currentStreak} streak'),
      trailing: checkedToday
          ? const Icon(Icons.check_circle, color: Colors.green)
          : FilledButton.tonal(
              onPressed: () => store.checkInDetoxChallenge(c.id),
              child: const Text('Check In'),
            ),
    );
  }

  Widget _trendChart(ThemeData theme) {
    final days = WellnessStore.shared.lastSevenDays;
    return Card(child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Screen Time Trend', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 16),
        SizedBox(
          height: 130,
          child: BarChart(BarChartData(
            maxY: 600,
            barGroups: days.asMap().entries.map((e) => BarChartGroupData(
              x: e.key,
              barRods: [BarChartRodData(toY: e.value.screenMinutes.toDouble(), color: Colors.purple, width: 20, borderRadius: const BorderRadius.vertical(top: Radius.circular(6)))],
            )).toList(),
            titlesData: FlTitlesData(
              leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              bottomTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, getTitlesWidget: (value, meta) {
                final idx = value.toInt();
                if (idx < 0 || idx >= days.length) return const SizedBox();
                final date = DateFormat('yyyy-MM-dd').parse(days[idx].date);
                return Padding(padding: const EdgeInsets.only(top: 6), child: Text(DateFormat('E').format(date).substring(0, 3), style: theme.textTheme.labelSmall));
              })),
            ),
            borderData: FlBorderData(show: false),
            gridData: const FlGridData(show: false),
          )),
        ),
      ]),
    ));
  }

  String _formatMin(int m) => m >= 60 ? '${m ~/ 60}h ${m % 60}m' : '${m}m';
}

import 'package:flutter/material.dart';
import 'foundations_screen.dart';
import 'package:fl_chart/fl_chart.dart';
import '../services/wellness_store.dart';
import '../services/gemini_service.dart';
import '../models/wellness_entry.dart';

class StressTab extends StatefulWidget {
  const StressTab({super.key});
  @override
  State<StressTab> createState() => _StressTabState();
}

class _StressTabState extends State<StressTab> {
  int _stressLevel = 5;
  final _noteCtrl = TextEditingController();
  String _insight = '';
  bool _loadingInsight = false;

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _logStress() async {
    WellnessStore.shared.logStress(_stressLevel, _noteCtrl.text.trim());
    _noteCtrl.clear();
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Stress level $_stressLevel logged')));
    _fetchInsight();
  }

  Future<void> _fetchInsight() async {
    setState(() => _loadingInsight = true);
    final insight = await GeminiService.shared
        .getStressInsight(WellnessStore.shared.recentStress);
    if (mounted) {
      setState(() {
        _insight = insight;
        _loadingInsight = false;
      });
    }
  }

  Color _stressColor(int level) {
    if (level <= 3) return Colors.green;
    if (level <= 6) return Colors.orange;
    return Colors.red;
  }

  String _stressLabel(int level) {
    if (level <= 2) return 'Very Low';
    if (level <= 4) return 'Low';
    if (level <= 6) return 'Moderate';
    if (level <= 8) return 'High';
    return 'Very High';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListenableBuilder(
      listenable: WellnessStore.shared,
      builder: (context, _) {
        final store = WellnessStore.shared;
        final recent = store.recentStress;

        return Scaffold(
          appBar: AppBar(title: const Text('Stress Tracker'), actions: [
            IconButton(
                tooltip: 'Daily Meditation',
                icon: const Icon(Icons.self_improvement),
                onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                        builder: (_) =>
                            const FoundationsScreen(initialIndex: 4)))),
          ]),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // ── Today's stress level ──────────────────────────────
              if (store.today.stressLevel > 0)
                Card(
                  color: _stressColor(store.today.stressLevel)
                      .withValues(alpha: 0.08),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(children: [
                      Text('${store.today.stressLevel}',
                          style: theme.textTheme.displayMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: _stressColor(store.today.stressLevel))),
                      const SizedBox(width: 16),
                      Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text("Today's Stress",
                                style: theme.textTheme.labelSmall),
                            Text(_stressLabel(store.today.stressLevel),
                                style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.bold,
                                    color:
                                        _stressColor(store.today.stressLevel))),
                          ]),
                    ]),
                  ),
                ),

              if (store.today.stressLevel > 0) const SizedBox(height: 12),

              // ── Log form ──────────────────────────────────────────
              Card(
                  child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Log Stress Level',
                          style: theme.textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 16),
                      Row(children: [
                        Text('1', style: theme.textTheme.bodySmall),
                        Expanded(
                            child: Slider(
                          value: _stressLevel.toDouble(),
                          min: 1,
                          max: 10,
                          divisions: 9,
                          activeColor: _stressColor(_stressLevel),
                          label:
                              '$_stressLevel — ${_stressLabel(_stressLevel)}',
                          onChanged: (v) =>
                              setState(() => _stressLevel = v.round()),
                        )),
                        Text('10', style: theme.textTheme.bodySmall),
                      ]),
                      Center(
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Text('$_stressLevel',
                            style: theme.textTheme.displaySmall?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: _stressColor(_stressLevel))),
                        const SizedBox(width: 8),
                        Text(_stressLabel(_stressLevel),
                            style: theme.textTheme.titleMedium
                                ?.copyWith(color: _stressColor(_stressLevel))),
                      ])),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _noteCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Note (optional)',
                          hintText: 'e.g. work deadline, family',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.edit_note),
                        ),
                        maxLines: 2,
                      ),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: _logStress,
                        icon: const Icon(Icons.psychology),
                        label: const Text('Log Stress'),
                      ),
                    ]),
              )),
              const SizedBox(height: 16),

              // ── 7-day trend ───────────────────────────────────────
              if (recent.isNotEmpty) _stressTrendChart(recent, theme),

              const SizedBox(height: 16),

              // ── Stress pattern heatmap (days of week) ─────────────
              if (recent.isNotEmpty) _stressPatternCard(recent, theme),

              const SizedBox(height: 16),

              // ── Correlation insight ───────────────────────────────
              if (recent.length >= 3) _correlationCard(store, theme),

              const SizedBox(height: 16),

              // ── AI Insight ────────────────────────────────────────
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
                        Text('AI Stress Insights',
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
                              ? 'Log stress to get personalized insights.'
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

  Widget _stressTrendChart(List<StressEntry> recent, ThemeData theme) {
    final sorted = List<StressEntry>.from(recent)
      ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
    final last7 = sorted.take(14).toList();

    return Card(
        child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Stress Trend',
            style: theme.textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 16),
        SizedBox(
          height: 130,
          child: LineChart(LineChartData(
            minY: 0,
            maxY: 10,
            lineBarsData: [
              LineChartBarData(
                spots: last7
                    .asMap()
                    .entries
                    .map((e) =>
                        FlSpot(e.key.toDouble(), e.value.level.toDouble()))
                    .toList(),
                isCurved: true,
                gradient: const LinearGradient(
                    colors: [Colors.green, Colors.orange, Colors.red]),
                barWidth: 3,
                dotData: const FlDotData(show: false),
                belowBarData: BarAreaData(
                    show: true, color: Colors.orange.withValues(alpha: 0.1)),
              )
            ],
            titlesData: const FlTitlesData(
              leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
              rightTitles:
                  AxisTitles(sideTitles: SideTitles(showTitles: false)),
              topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
              bottomTitles:
                  AxisTitles(sideTitles: SideTitles(showTitles: false)),
            ),
            borderData: FlBorderData(show: false),
            gridData: const FlGridData(show: false),
          )),
        ),
      ]),
    ));
  }

  Widget _stressPatternCard(List<StressEntry> recent, ThemeData theme) {
    // Average stress per weekday
    final Map<int, List<int>> byDay = {};
    for (final e in recent) {
      final dt = DateTime.tryParse(e.timestamp);
      if (dt == null) continue;
      byDay.putIfAbsent(dt.weekday, () => []).add(e.level);
    }
    final days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

    return Card(
        child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Stress by Day of Week',
            style: theme.textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        SizedBox(
          height: 100,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: List.generate(7, (i) {
              final dayNum = i + 1;
              final levels = byDay[dayNum] ?? [];
              final avg = levels.isEmpty
                  ? 0.0
                  : levels.reduce((a, b) => a + b) / levels.length;
              final color = _stressColor(avg.round());
              return Column(mainAxisSize: MainAxisSize.min, children: [
                Container(
                  width: 28,
                  height: avg > 0 ? (avg / 10 * 70).clamp(4, 70) : 4,
                  decoration: BoxDecoration(
                    color: avg > 0 ? color : Colors.grey.shade200,
                    borderRadius:
                        const BorderRadius.vertical(top: Radius.circular(4)),
                  ),
                ),
                const SizedBox(height: 4),
                Text(days[i], style: theme.textTheme.labelSmall),
              ]);
            }),
          ),
        ),
      ]),
    ));
  }

  Widget _correlationCard(WellnessStore store, ThemeData theme) {
    // Find highest stress day
    final recent = store.recentStress;
    if (recent.isEmpty) return const SizedBox();

    final byDay = <int, double>{};
    final Map<int, List<int>> byDayRaw = {};
    for (final e in recent) {
      final dt = DateTime.tryParse(e.timestamp);
      if (dt == null) continue;
      byDayRaw.putIfAbsent(dt.weekday, () => []).add(e.level);
    }
    byDayRaw.forEach((day, levels) {
      byDay[day] = levels.reduce((a, b) => a + b) / levels.length;
    });

    if (byDay.isEmpty) return const SizedBox();
    final peakDay = byDay.entries.reduce((a, b) => a.value > b.value ? a : b);
    final days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final dayName = days[(peakDay.key - 1) % 7];

    return Card(
      color: theme.colorScheme.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(children: [
          Icon(Icons.insights, color: theme.colorScheme.onSecondaryContainer),
          const SizedBox(width: 12),
          Expanded(
              child: Text(
            'Your stress tends to peak on ${dayName}s (avg: ${peakDay.value.toStringAsFixed(1)}/10). Consider a brief meditation then.',
            style: theme.textTheme.bodyMedium
                ?.copyWith(color: theme.colorScheme.onSecondaryContainer),
          )),
        ]),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import '../services/wellness_store.dart';
import '../services/gemini_service.dart';
import 'foundations_screen.dart';

class SleepTab extends StatefulWidget {
  const SleepTab({super.key});
  @override
  State<SleepTab> createState() => _SleepTabState();
}

class _SleepTabState extends State<SleepTab> {
  TimeOfDay _bedTime = const TimeOfDay(hour: 23, minute: 0);
  TimeOfDay _wakeTime = const TimeOfDay(hour: 7, minute: 0);
  String _insight = '';
  bool _loadingInsight = false;
  String _chronotypeInsight = '';

  int get _sleepMinutes {
    final bed = _bedTime.hour * 60 + _bedTime.minute;
    final wake = _wakeTime.hour * 60 + _wakeTime.minute;
    return wake > bed ? wake - bed : (1440 - bed) + wake;
  }

  int get _sleepScore {
    final hours = _sleepMinutes / 60.0;
    if (hours >= 7 && hours <= 9) return 90;
    if (hours >= 6) return 70;
    if (hours >= 5) return 50;
    return 30;
  }

  String _fmt(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  void _logSleep() {
    final store = WellnessStore.shared;
    store.updateToday(
      sleepMinutes: _sleepMinutes,
      sleepScore: _sleepScore,
      bedTimeStr: _fmt(_bedTime),
      wakeTimeStr: _fmt(_wakeTime),
    );
    store.awardXP(10, 'sleep');
    _fetchInsight();
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Sleep logged!')));
  }

  Future<void> _fetchInsight() async {
    setState(() => _loadingInsight = true);
    final insight =
        await GeminiService.shared.getSleepInsight(_sleepMinutes, 0, 0);
    if (mounted) {
      setState(() {
        _insight = insight;
        _loadingInsight = false;
      });
    }
  }

  Future<void> _fetchChronotypeInsight(String type) async {
    final insight = await GeminiService.shared.getChronotypeInsight(type);
    if (mounted) setState(() => _chronotypeInsight = insight);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListenableBuilder(
      listenable: WellnessStore.shared,
      builder: (context, _) {
        final store = WellnessStore.shared;
        final debtMin = store.sleepDebtMinutes();
        final chronotype = store.chronotype;
        final suggestedBed = store.suggestedBedtime();

        if (chronotype.isNotEmpty && _chronotypeInsight.isEmpty) {
          _fetchChronotypeInsight(chronotype);
        }

        return Scaffold(
          appBar: AppBar(title: const Text('Sleep'), actions: [
            IconButton(
                tooltip: 'Log Sleep Stages',
                icon: const Icon(Icons.stacked_bar_chart),
                onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                        builder: (_) =>
                            const FoundationsScreen(initialIndex: 2)))),
          ]),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // ── Sleep debt / surplus ──────────────────────────────
              _sleepDebtCard(debtMin, theme),
              const SizedBox(height: 12),

              // ── Chronotype ───────────────────────────────────────
              if (chronotype.isNotEmpty) _chronotypeCard(chronotype, theme),
              if (chronotype.isNotEmpty) const SizedBox(height: 12),

              // ── Smart bedtime ─────────────────────────────────────
              _bedtimeSuggestionCard(store, suggestedBed, theme),
              const SizedBox(height: 12),

              // ── Today summary ─────────────────────────────────────
              Card(
                  child: Padding(
                padding: const EdgeInsets.all(20),
                child: Row(children: [
                  Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                        Text('Last Night',
                            style: theme.textTheme.titleSmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant)),
                        const SizedBox(height: 4),
                        Text(
                            '${store.today.sleepMinutes ~/ 60}h ${store.today.sleepMinutes % 60}m',
                            style: theme.textTheme.displaySmall
                                ?.copyWith(fontWeight: FontWeight.bold)),
                      ])),
                  SizedBox(
                    width: 70,
                    height: 70,
                    child: Stack(fit: StackFit.expand, children: [
                      CircularProgressIndicator(
                        value: store.today.sleepScore / 100.0,
                        strokeWidth: 8,
                        backgroundColor:
                            theme.colorScheme.surfaceContainerHighest,
                        color: Colors.indigo,
                        strokeCap: StrokeCap.round,
                      ),
                      Center(
                          child: Text('${store.today.sleepScore}',
                              style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.indigo))),
                    ]),
                  ),
                ]),
              )),
              const SizedBox(height: 16),

              // ── Log form ──────────────────────────────────────────
              Card(
                  child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Log Sleep',
                          style: theme.textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 16),
                      Row(children: [
                        Expanded(
                            child: _timePicker('Bedtime', _bedTime,
                                (t) => setState(() => _bedTime = t), theme)),
                        const SizedBox(width: 12),
                        Expanded(
                            child: _timePicker('Wake Up', _wakeTime,
                                (t) => setState(() => _wakeTime = t), theme)),
                      ]),
                      const SizedBox(height: 12),
                      Text(
                          'Duration: ${_sleepMinutes ~/ 60}h ${_sleepMinutes % 60}m  •  Score: $_sleepScore',
                          style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant)),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                          onPressed: _logSleep,
                          icon: const Icon(Icons.bedtime),
                          label: const Text('Log Sleep')),
                    ]),
              )),
              const SizedBox(height: 16),

              // ── Sleep stages ──────────────────────────────────────
              Card(
                  child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Sleep Stages',
                          style: theme.textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: SizedBox(
                          height: 14,
                          child: store.today.sleepMinutes > 0
                              ? Row(children: [
                                  if (store.today.deepMinutes > 0)
                                    Expanded(
                                        flex: store.today.deepMinutes,
                                        child: Container(
                                            color: Colors.indigo.shade800)),
                                  if (store.today.remMinutes > 0)
                                    Expanded(
                                        flex: store.today.remMinutes,
                                        child: Container(color: Colors.blue)),
                                  if (store.today.coreMinutes > 0)
                                    Expanded(
                                        flex: store.today.coreMinutes,
                                        child:
                                            Container(color: Colors.lightBlue)),
                                  if (store.today.awakeMinutes > 0)
                                    Expanded(
                                        flex: store.today.awakeMinutes,
                                        child: Container(color: Colors.orange)),
                                ])
                              : Container(
                                  color: theme
                                      .colorScheme.surfaceContainerHighest),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(spacing: 8, runSpacing: 8, children: [
                        _stageChip('Deep', store.today.deepMinutes,
                            Colors.indigo.shade800),
                        _stageChip('REM', store.today.remMinutes, Colors.blue),
                        _stageChip(
                            'Core', store.today.coreMinutes, Colors.lightBlue),
                        _stageChip(
                            'Awake', store.today.awakeMinutes, Colors.orange),
                      ]),
                    ]),
              )),
              const SizedBox(height: 16),

              // ── 14-day debt trend ─────────────────────────────────
              _debtTrendChart(store, theme),
              const SizedBox(height: 16),

              // ── 7-day sleep trend ─────────────────────────────────
              _trendChart(theme),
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
                        Text('Sleep Insights',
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
                              ? 'Log your sleep to get AI insights.'
                              : _insight,
                          style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant)),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                          onPressed: _loadingInsight ? null : _fetchInsight,
                          icon: const Icon(Icons.refresh, size: 18),
                          label: const Text('Refresh')),
                    ]),
              )),
              const SizedBox(height: 32),
            ],
          ),
        );
      },
    );
  }

  Widget _sleepDebtCard(int debtMin, ThemeData theme) {
    if (debtMin == 0) return const SizedBox();
    final isDebt = debtMin > 0;
    final absMin = debtMin.abs();
    final h = absMin ~/ 60;
    final m = absMin % 60;
    final label = isDebt ? 'Sleep Debt' : 'Sleep Surplus';
    final color = isDebt ? Colors.red : Colors.green;
    final icon = isDebt ? Icons.battery_alert : Icons.battery_full;

    return Card(
      color: color.withValues(alpha: 0.08),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(children: [
          Icon(icon, color: color, size: 32),
          const SizedBox(width: 12),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label,
                style: theme.textTheme.titleSmall
                    ?.copyWith(color: color, fontWeight: FontWeight.bold)),
            Text('${h}h ${m}m over last 7 days',
                style: theme.textTheme.bodyMedium?.copyWith(color: color)),
          ]),
        ]),
      ),
    );
  }

  Widget _chronotypeCard(String chronotype, ThemeData theme) {
    final icons = {
      'Early Bird': '🐦',
      'Intermediate': '🌤️',
      'Night Owl': '🦉'
    };
    final colors = {
      'Early Bird': Colors.amber,
      'Intermediate': Colors.teal,
      'Night Owl': Colors.indigo
    };
    final icon = icons[chronotype] ?? '😴';
    final color = colors[chronotype] ?? theme.colorScheme.primary;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Text(icon, style: const TextStyle(fontSize: 28)),
            const SizedBox(width: 12),
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Your Chronotype',
                  style: theme.textTheme.labelSmall
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
              Text(chronotype,
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.bold, color: color)),
            ]),
          ]),
          if (_chronotypeInsight.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(_chronotypeInsight,
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          ],
        ]),
      ),
    );
  }

  Widget _bedtimeSuggestionCard(
      WellnessStore store, String suggestedBed, ThemeData theme) {
    final wakeH = store.goals.wakeHour;
    final wakeM = store.goals.wakeMinute;
    final wakePeriod = wakeH < 12 ? 'AM' : 'PM';
    final displayHour = wakeH == 0 ? 12 : (wakeH > 12 ? wakeH - 12 : wakeH);
    final wakeStr =
        '$displayHour:${wakeM.toString().padLeft(2, '0')} $wakePeriod';

    final avgSleep = () {
      final days =
          store.lastSevenDays.where((d) => d.sleepMinutes > 0).toList();
      if (days.isEmpty) return store.goals.dailySleepMinutes;
      return days.fold(0, (s, d) => s + d.sleepMinutes) ~/ days.length;
    }();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(children: [
          Icon(Icons.lightbulb_outline, color: Colors.amber.shade700, size: 28),
          const SizedBox(width: 12),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text('Suggested Bedtime',
                    style: theme.textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.bold)),
                Text(
                    '$suggestedBed to get ${avgSleep ~/ 60}h ${avgSleep % 60}m before your $wakeStr alarm',
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
              ])),
          Text(suggestedBed,
              style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: theme.colorScheme.primary)),
        ]),
      ),
    );
  }

  Widget _debtTrendChart(WellnessStore store, ThemeData theme) {
    final days = store.lastFourteenDays;
    final goalMin = store.goals.dailySleepMinutes;
    // Running debt accumulation
    double running = 0;
    final spots = <FlSpot>[];
    for (int i = 0; i < days.length; i++) {
      running += (goalMin - days[i].sleepMinutes) / 60.0;
      spots.add(FlSpot(i.toDouble(), running));
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('14-Day Sleep Debt Trend',
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 16),
          SizedBox(
            height: 130,
            child: LineChart(LineChartData(
              lineBarsData: [
                LineChartBarData(
                  spots: spots,
                  isCurved: true,
                  color: Colors.red,
                  barWidth: 2,
                  belowBarData: BarAreaData(
                      show: true, color: Colors.red.withValues(alpha: 0.1)),
                  dotData: const FlDotData(show: false),
                )
              ],
              titlesData: const FlTitlesData(
                leftTitles:
                    AxisTitles(sideTitles: SideTitles(showTitles: false)),
                rightTitles:
                    AxisTitles(sideTitles: SideTitles(showTitles: false)),
                topTitles:
                    AxisTitles(sideTitles: SideTitles(showTitles: false)),
                bottomTitles:
                    AxisTitles(sideTitles: SideTitles(showTitles: false)),
              ),
              borderData: FlBorderData(show: false),
              gridData: const FlGridData(show: false),
            )),
          ),
          const SizedBox(height: 4),
          Text('Positive = debt (hours), Negative = surplus',
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        ]),
      ),
    );
  }

  Widget _timePicker(String label, TimeOfDay time,
      ValueChanged<TimeOfDay> onChanged, ThemeData theme) {
    return OutlinedButton(
      onPressed: () async {
        final picked =
            await showTimePicker(context: context, initialTime: time);
        if (picked != null) onChanged(picked);
      },
      child: Column(children: [
        Text(label, style: theme.textTheme.labelSmall),
        const SizedBox(height: 4),
        Text(time.format(context),
            style: theme.textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.bold)),
      ]),
    );
  }

  Widget _stageChip(String label, int min, Color color) {
    return Chip(
      avatar: CircleAvatar(backgroundColor: color, radius: 6),
      label: Text('$label: ${min}m'),
      visualDensity: VisualDensity.compact,
    );
  }

  Widget _trendChart(ThemeData theme) {
    final days = WellnessStore.shared.lastSevenDays;
    return Card(
        child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Sleep Trend (7 days)',
            style: theme.textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 16),
        SizedBox(
          height: 130,
          child: BarChart(BarChartData(
            maxY: 600,
            barGroups: days
                .asMap()
                .entries
                .map((e) => BarChartGroupData(
                      x: e.key,
                      barRods: [
                        BarChartRodData(
                            toY: e.value.sleepMinutes.toDouble(),
                            color: Colors.indigo,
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
}

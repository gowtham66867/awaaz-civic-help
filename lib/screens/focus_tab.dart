import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import '../services/wellness_store.dart';
import '../services/timer_service.dart';
import '../services/audio_service.dart';

class FocusTab extends StatefulWidget {
  const FocusTab({super.key});
  @override
  State<FocusTab> createState() => _FocusTabState();
}

class _FocusTabState extends State<FocusTab> {
  String _selectedSound = 'Silence';
  bool _showSessionSummary = false;
  int _lastDistractions = 0;
  int _lastDuration = 0;
  int _lastFlowScore = 10;

  @override
  void initState() {
    super.initState();
    // Load pomodoro settings from store goals
    final goals = WellnessStore.shared.goals;
    TimerService.shared.applySettings(
      workMin: goals.pomodoroWorkMin,
      shortBreakMin: goals.pomodoroShortBreakMin,
      longBreakMin: goals.pomodoroLongBreakMin,
      sessionsBeforeLong: goals.pomodoroSessionsBeforeLong,
    );
    TimerService.shared.addListener(_onTimerChange);
  }

  @override
  void dispose() {
    TimerService.shared.removeListener(_onTimerChange);
    super.dispose();
  }

  void _onTimerChange() {
    // Detect session completion to show summary
    final ts = TimerService.shared;
    if (ts.phase == TimerPhase.shortBreak || ts.phase == TimerPhase.longBreak) {
      if (!_showSessionSummary) {
        final history = ts.sessionHistory;
        if (history.isNotEmpty) {
          final last = history.first;
          if (!last.isMeditation) {
            setState(() {
              _showSessionSummary = true;
              _lastDistractions = last.distractionCount;
              _lastDuration = last.durationMin;
              _lastFlowScore = last.flowScore;
            });
          }
        }
      }
    } else {
      if (mounted) setState(() {});
    }
  }

  void _start() {
    _showSessionSummary = false;
    AudioService.shared.play(_selectedSound);
    TimerService.shared.startWork(meditation: TimerService.shared.isMeditationMode);
  }

  void _stop() {
    TimerService.shared.stop();
    AudioService.shared.fadeOut();
    // Award XP
    final ts = TimerService.shared;
    final elapsed = (ts.workMin * 60 - ts.remainingSeconds) ~/ 60;
    if (elapsed > 0) {
      final store = WellnessStore.shared;
      if (ts.isMeditationMode) {
        store.updateToday(meditation: store.today.meditationMinutes + elapsed);
        store.awardXP(10, 'meditation');
      } else {
        store.updateToday(focus: store.today.focusMinutes + elapsed);
        store.awardXP(15, 'focus');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListenableBuilder(
      listenable: TimerService.shared,
      builder: (context, _) {
        final ts = TimerService.shared;
        final store = WellnessStore.shared;

        return Scaffold(
          appBar: AppBar(title: const Text('Focus & Meditate')),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // ── Session summary banner ────────────────────────────
              if (_showSessionSummary)
                _sessionSummaryCard(theme),

              // ── Mode toggle ───────────────────────────────────────
              Card(child: Padding(
                padding: const EdgeInsets.all(12),
                child: SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: false, label: Text('Focus'), icon: Icon(Icons.timer)),
                    ButtonSegment(value: true, label: Text('Meditate'), icon: Icon(Icons.self_improvement)),
                  ],
                  selected: {ts.isMeditationMode},
                  onSelectionChanged: ts.isActive ? null : (s) {
                    ts.isMeditationMode = s.first;
                  },
                ),
              )),
              const SizedBox(height: 16),

              // ── Timer ─────────────────────────────────────────────
              Card(child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(children: [
                  // Phase label
                  Text(ts.phaseLabel, style: theme.textTheme.titleSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: 200, height: 200,
                    child: Stack(fit: StackFit.expand, children: [
                      CircularProgressIndicator(
                        value: ts.isActive ? ts.progress : 1.0,
                        strokeWidth: 12,
                        backgroundColor: theme.colorScheme.surfaceContainerHighest,
                        color: ts.isMeditationMode ? Colors.orange : Colors.teal,
                        strokeCap: StrokeCap.round,
                      ),
                      Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Text(ts.isActive ? ts.timeDisplay : '${ts.workMin}:00',
                            style: theme.textTheme.displaySmall?.copyWith(fontWeight: FontWeight.bold)),
                        if (ts.isActive && !ts.isMeditationMode)
                          Text('${ts.distractionTimestamps.length} distractions',
                              style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                      ])),
                    ]),
                  ),
                  const SizedBox(height: 8),
                  // Sessions counter
                  if (ts.completedSessions > 0)
                    Text('${ts.completedSessions} sessions completed today',
                        style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                  const SizedBox(height: 24),

                  if (!ts.isActive) ...[
                    // Sound selector
                    DropdownButtonFormField<String>(
                      value: _selectedSound,
                      decoration: const InputDecoration(
                        labelText: 'Ambient Sound',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.music_note),
                        isDense: true,
                      ),
                      items: AudioService.sounds.map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
                      onChanged: (v) => setState(() => _selectedSound = v ?? 'Silence'),
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: _start,
                      icon: const Icon(Icons.play_arrow),
                      label: Text('Start ${ts.isMeditationMode ? "Meditation" : "Focus"}'),
                    ),
                  ] else ...[
                    // Running controls
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      if (ts.phase == TimerPhase.work && !ts.isMeditationMode)
                        FilledButton.tonal(
                          onPressed: () { ts.logDistraction(); setState(() {}); },
                          child: const Text('Distraction'),
                        ),
                      const SizedBox(width: 12),
                      if (ts.isPaused)
                        FilledButton.icon(
                          onPressed: () { ts.resume(); setState(() {}); },
                          icon: const Icon(Icons.play_arrow),
                          label: const Text('Resume'),
                        )
                      else
                        FilledButton.tonal(
                          onPressed: () { ts.pause(); setState(() {}); },
                          child: const Text('Pause'),
                        ),
                      const SizedBox(width: 12),
                      OutlinedButton(
                        onPressed: _stop,
                        child: const Text('Stop'),
                      ),
                    ]),
                  ],
                ]),
              )),
              const SizedBox(height: 16),

              // ── Stats ─────────────────────────────────────────────
              ListenableBuilder(
                listenable: WellnessStore.shared,
                builder: (context, _) {
                  return Card(child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text("Today's Stats", style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 12),
                      Row(children: [
                        _stat('Focus', '${store.today.focusMinutes}m', Icons.timer, Colors.teal, theme),
                        const SizedBox(width: 16),
                        _stat('Meditation', '${store.today.meditationMinutes}m', Icons.self_improvement, Colors.orange, theme),
                      ]),
                    ]),
                  ));
                },
              ),
              const SizedBox(height: 16),

              // ── Mood tracker ──────────────────────────────────────
              Card(child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('How are you feeling?', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  ListenableBuilder(
                    listenable: WellnessStore.shared,
                    builder: (context, _) {
                      return Wrap(
                        spacing: 12,
                        children: ['😊', '😌', '😤', '😴', '🧠', '😐'].map((m) => GestureDetector(
                          onTap: () {
                            WellnessStore.shared.updateToday(mood: m);
                          },
                          child: Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: (WellnessStore.shared.today.mood == m)
                                  ? theme.colorScheme.primaryContainer
                                  : theme.colorScheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(m, style: const TextStyle(fontSize: 26)),
                          ),
                        )).toList(),
                      );
                    },
                  ),
                ]),
              )),
              const SizedBox(height: 16),

              // ── Distraction trend ─────────────────────────────────
              if (ts.sessionHistory.isNotEmpty) _distractionChart(ts, theme),
              const SizedBox(height: 32),
            ],
          ),
        );
      },
    );
  }

  Widget _sessionSummaryCard(ThemeData theme) {
    final flowColor = _lastFlowScore >= 8 ? Colors.green
        : _lastFlowScore >= 5 ? Colors.orange
        : Colors.red;
    return Card(
      color: theme.colorScheme.primaryContainer,
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(children: [
          Text('Session Complete! 🎉', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Text('$_lastDuration min session  •  $_lastDistractions distractions', style: theme.textTheme.bodyMedium),
          const SizedBox(height: 4),
          Text('Flow Score: $_lastFlowScore/10', style: theme.textTheme.titleSmall?.copyWith(color: flowColor, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          TextButton(onPressed: () => setState(() => _showSessionSummary = false), child: const Text('Dismiss')),
        ]),
      ),
    );
  }

  Widget _distractionChart(TimerService ts, ThemeData theme) {
    final sessions = ts.sessionHistory.take(7).toList().reversed.toList();
    if (sessions.isEmpty) return const SizedBox();

    return Card(child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Distraction Trend', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 16),
        SizedBox(
          height: 120,
          child: BarChart(BarChartData(
            maxY: 10,
            barGroups: sessions.asMap().entries.map((e) => BarChartGroupData(
              x: e.key,
              barRods: [BarChartRodData(
                toY: e.value.distractionCount.toDouble(),
                color: Colors.teal,
                width: 20,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
              )],
            )).toList(),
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
        const SizedBox(height: 4),
        Text('Recent sessions distraction count', style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
      ]),
    ));
  }

  Widget _stat(String label, String value, IconData icon, Color color, ThemeData theme) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          Icon(icon, color: color),
          const SizedBox(width: 12),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(value, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
            Text(label, style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          ]),
        ]),
      ),
    );
  }
}

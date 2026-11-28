import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/wellness_entry.dart';

enum TimerPhase { idle, work, shortBreak, longBreak }

class TimerService extends ChangeNotifier {
  static final TimerService shared = TimerService._();
  TimerService._();

  // ── State ──
  TimerPhase phase = TimerPhase.idle;
  int remainingSeconds = 0;
  int completedSessions = 0;
  bool isMeditationMode = false;
  bool isPaused = false;
  List<DateTime> distractionTimestamps = [];
  List<FocusSession> sessionHistory = [];

  // ── Internal ──
  Timer? _timer;
  int _sessionStartSeconds = 0;
  DateTime? _sessionStartTime;

  // ── Getters ──
  bool get isRunning => _timer != null && !isPaused;
  bool get isActive => phase != TimerPhase.idle;

  int get workMin => _workMin;
  int get shortBreakMin => _shortBreakMin;
  int get longBreakMin => _longBreakMin;
  int get sessionsBeforeLong => _sessionsBeforeLong;

  int _workMin = 25;
  int _shortBreakMin = 5;
  int _longBreakMin = 15;
  int _sessionsBeforeLong = 4;

  String get phaseLabel {
    switch (phase) {
      case TimerPhase.work:
        return isMeditationMode ? 'Meditation' : 'Focus';
      case TimerPhase.shortBreak:
        return 'Short Break';
      case TimerPhase.longBreak:
        return 'Long Break';
      case TimerPhase.idle:
        return 'Ready';
    }
  }

  String get timeDisplay {
    final m = remainingSeconds ~/ 60;
    final s = remainingSeconds % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  double get progress {
    if (_sessionStartSeconds == 0) return 1.0;
    return remainingSeconds / _sessionStartSeconds;
  }

  int get flowScore {
    if (distractionTimestamps.isEmpty) return 10;
    final rate = distractionTimestamps.length / (_workMin / 25.0);
    return (10 - rate * 2).round().clamp(1, 10);
  }

  // ── Load settings ──
  Future<void> loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    _workMin = prefs.getInt('pomodoroWork') ?? 25;
    _shortBreakMin = prefs.getInt('pomodoroShortBreak') ?? 5;
    _longBreakMin = prefs.getInt('pomodoroLongBreak') ?? 15;
    _sessionsBeforeLong = prefs.getInt('pomodoroSessionsBeforeLong') ?? 4;

    final savedHistory = prefs.getString('focusSessionHistory');
    if (savedHistory != null) {
      try {
        final list = jsonDecode(savedHistory) as List<dynamic>;
        sessionHistory = list
            .map((e) => FocusSession.fromJson(e as Map<String, dynamic>))
            .toList();
      } catch (_) {}
    }
    notifyListeners();
  }

  void applySettings({
    required int workMin,
    required int shortBreakMin,
    required int longBreakMin,
    required int sessionsBeforeLong,
  }) {
    _workMin = workMin;
    _shortBreakMin = shortBreakMin;
    _longBreakMin = longBreakMin;
    _sessionsBeforeLong = sessionsBeforeLong;
    _saveSettings();
    notifyListeners();
  }

  Future<void> _saveSettings() async {
    final prefs = await SharedPreferences.getInstance();
    prefs.setInt('pomodoroWork', _workMin);
    prefs.setInt('pomodoroShortBreak', _shortBreakMin);
    prefs.setInt('pomodoroLongBreak', _longBreakMin);
    prefs.setInt('pomodoroSessionsBeforeLong', _sessionsBeforeLong);
    prefs.setString(
      'focusSessionHistory',
      jsonEncode(sessionHistory.map((s) => s.toJson()).toList()),
    );
  }

  // ── Controls ──
  void startWork({bool meditation = false}) {
    isMeditationMode = meditation;
    phase = TimerPhase.work;
    distractionTimestamps = [];
    _sessionStartTime = DateTime.now();
    _setTimer(meditation ? _workMin : _workMin);
    isPaused = false;
    _startTicking();
    notifyListeners();
  }

  void startBreak() {
    completedSessions++;
    if (completedSessions % _sessionsBeforeLong == 0) {
      phase = TimerPhase.longBreak;
      _setTimer(_longBreakMin);
    } else {
      phase = TimerPhase.shortBreak;
      _setTimer(_shortBreakMin);
    }
    isPaused = false;
    _startTicking();
    notifyListeners();
  }

  void pause() {
    _timer?.cancel();
    isPaused = true;
    notifyListeners();
  }

  void resume() {
    isPaused = false;
    _startTicking();
    notifyListeners();
  }

  void stop() {
    _recordSession();
    _timer?.cancel();
    _timer = null;
    phase = TimerPhase.idle;
    isPaused = false;
    remainingSeconds = 0;
    _sessionStartSeconds = 0;
    notifyListeners();
  }

  void reset() {
    stop();
    distractionTimestamps = [];
    notifyListeners();
  }

  void logDistraction() {
    distractionTimestamps.add(DateTime.now());
    notifyListeners();
  }

  // ── Internal ──
  void _setTimer(int minutes) {
    remainingSeconds = minutes * 60;
    _sessionStartSeconds = remainingSeconds;
  }

  void _startTicking() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (remainingSeconds > 0) {
        remainingSeconds--;
        notifyListeners();
      } else {
        _onTimerComplete();
      }
    });
  }

  void _onTimerComplete() {
    _timer?.cancel();
    _timer = null;
    if (phase == TimerPhase.work) {
      _recordSession();
      // Auto-start break
      startBreak();
    } else {
      // Break done, return to idle
      phase = TimerPhase.idle;
      remainingSeconds = 0;
      _sessionStartSeconds = 0;
      notifyListeners();
    }
  }

  void _recordSession() {
    if (_sessionStartTime == null || phase != TimerPhase.work) return;
    final elapsed =
        DateTime.now().difference(_sessionStartTime!).inSeconds;
    final actualMin = (elapsed / 60).round();
    if (actualMin < 1) return;

    final session = FocusSession(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      dateIso: DateTime.now().toIso8601String(),
      durationMin: actualMin,
      distractionCount: distractionTimestamps.length,
      flowScore: flowScore,
      isMeditation: isMeditationMode,
    );
    sessionHistory.insert(0, session);
    if (sessionHistory.length > 100) sessionHistory = sessionHistory.take(100).toList();
    _sessionStartTime = null;
    _saveSettings();
    notifyListeners();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

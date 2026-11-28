import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';
import '../models/wellness_entry.dart';

class WellnessStore extends ChangeNotifier {
  static final WellnessStore shared = WellnessStore._();
  WellnessStore._();

  // ── Core state ──
  List<DailyWellnessEntry> history = [];
  WellnessGoals goals = WellnessGoals();
  GamificationState gamification = GamificationState();
  bool hasCompletedOnboarding = false;
  String profileName = '';
  String profileEmoji = '🧘';
  String primaryGoal = 'Balance';
  String? aayuCondition;
  String? aayuDuration;
  String? aayuBaseline;
  List<String> aayuTried = [];
  int? aayuCommitmentMinutes;
  String? aayuGoal;
  int programWeek = 1;
  int programDay = 1;
  String programStartDate = '';

  // ── Extended state ──
  List<StressEntry> stressLog = [];
  List<DoctorAppointment> appointments = [];
  List<DetoxChallenge> detoxChallenges = [];
  Map<String, PersonalRecord> personalRecords = {};
  List<HealthReport> healthReports = [];
  String healthAge = '';
  String healthHeightCm = '';
  String healthWeightKg = '';
  String healthGender = 'Male';
  List<String> healthConditions = [];
  List<WorkoutPlanDay> currentWorkoutPlan = [];
  String lastDailyBriefing = '';
  String lastBriefingDate = '';

  // ── Keys ──
  String get todayKey => DateFormat('yyyy-MM-dd').format(DateTime.now());

  // ── Today ──
  DailyWellnessEntry get today {
    final idx = history.indexWhere((e) => e.date == todayKey);
    if (idx >= 0) return history[idx];
    final entry = DailyWellnessEntry(date: todayKey);
    history.add(entry);
    return entry;
  }

  set today(DailyWellnessEntry entry) {
    final idx = history.indexWhere((e) => e.date == todayKey);
    if (idx >= 0) {
      history[idx] = entry;
    } else {
      history.add(entry);
    }
    save();
    notifyListeners();
  }

  // ── Progress ──
  double focusProgress() {
    if (goals.dailyFocusMinutes <= 0) return 0;
    return (today.focusMinutes / goals.dailyFocusMinutes).clamp(0.0, 1.5);
  }

  double sleepProgress() {
    if (goals.dailySleepMinutes <= 0) return 0;
    return (today.sleepMinutes / goals.dailySleepMinutes).clamp(0.0, 1.5);
  }

  double screenProgress() {
    if (goals.maxScreenMinutes <= 0) return 0;
    final ratio = today.screenMinutes / goals.maxScreenMinutes;
    return (1.0 - (ratio - 1.0)).clamp(0.0, 1.5);
  }

  double meditationProgress() {
    if (goals.dailyMeditationMinutes <= 0) return 0;
    return (today.meditationMinutes / goals.dailyMeditationMinutes)
        .clamp(0.0, 1.5);
  }

  double exerciseProgress() {
    if (goals.dailyExerciseMinutes <= 0) return 0;
    return (today.exerciseMinutes / goals.dailyExerciseMinutes).clamp(0.0, 1.5);
  }

  double calorieProgress() {
    if (goals.dailyCalorieTarget <= 0) return 0;
    return (today.caloriesLogged / goals.dailyCalorieTarget).clamp(0.0, 1.5);
  }

  double nutritionProgress() {
    if (today.mealsLogged <= 0) return 0;
    return (today.mealsLogged / 3.0).clamp(0.0, 1.0);
  }

  double waterProgress() {
    if (goals.dailyWaterMl <= 0) return 0;
    return (today.waterMl / goals.dailyWaterMl).clamp(0.0, 1.5);
  }

  // ── Update today ──
  void updateToday({
    int? focus,
    int? meditation,
    int? sleepScore,
    int? sleepMinutes,
    int? deep,
    int? rem,
    int? core,
    int? awake,
    int? screen,
    int? screenQuality,
    int? calories,
    int? meals,
    int? exercise,
    int? exerciseCals,
    String? exerciseType,
    String? mood,
    int? water,
    int? stressLevel,
    String? stressNote,
    int? eyeBreaks,
    String? bedTimeStr,
    String? wakeTimeStr,
  }) {
    var entry = today;
    if (focus != null) entry.focusMinutes = focus;
    if (meditation != null) entry.meditationMinutes = meditation;
    if (sleepScore != null) entry.sleepScore = sleepScore;
    if (sleepMinutes != null) entry.sleepMinutes = sleepMinutes;
    if (deep != null) entry.deepMinutes = deep;
    if (rem != null) entry.remMinutes = rem;
    if (core != null) entry.coreMinutes = core;
    if (awake != null) entry.awakeMinutes = awake;
    if (screen != null) entry.screenMinutes = screen;
    if (screenQuality != null) entry.screenQuality = screenQuality;
    if (calories != null) entry.caloriesLogged = calories;
    if (meals != null) entry.mealsLogged = meals;
    if (exercise != null) entry.exerciseMinutes = exercise;
    if (exerciseCals != null) entry.exerciseCalories = exerciseCals;
    if (exerciseType != null) entry.exerciseType = exerciseType;
    if (mood != null) entry.mood = mood;
    if (water != null) entry.waterMl = water;
    if (stressLevel != null) entry.stressLevel = stressLevel;
    if (stressNote != null) entry.stressNote = stressNote;
    if (eyeBreaks != null) entry.eyeBreaks = eyeBreaks;
    if (bedTimeStr != null) entry.bedTimeStr = bedTimeStr;
    if (wakeTimeStr != null) entry.wakeTimeStr = wakeTimeStr;
    entry.wellnessScore = computeWellnessScore(entry);
    today = entry;
  }

  // ── Meal management ──
  void addMeal(MealEntry meal) {
    final entry = today;
    entry.meals.add(meal);
    entry.caloriesLogged = entry.meals.fold(0, (s, m) => s + m.calories);
    entry.mealsLogged = entry.meals.length;
    entry.proteinG = entry.meals.fold(0, (s, m) => s + m.proteinG);
    entry.carbsG = entry.meals.fold(0, (s, m) => s + m.carbsG);
    entry.fatG = entry.meals.fold(0, (s, m) => s + m.fatG);
    // Track eating window
    if (entry.meals.isNotEmpty) {
      final sorted = List<MealEntry>.from(entry.meals)
        ..sort((a, b) => a.time.compareTo(b.time));
      entry.firstMealTime = sorted.first.time;
      entry.lastMealTime = sorted.last.time;
    }
    entry.wellnessScore = computeWellnessScore(entry);
    today = entry;
  }

  void removeMeal(String mealId) {
    final entry = today;
    entry.meals.removeWhere((m) => m.id == mealId);
    entry.caloriesLogged = entry.meals.fold(0, (s, m) => s + m.calories);
    entry.mealsLogged = entry.meals.length;
    entry.proteinG = entry.meals.fold(0, (s, m) => s + m.proteinG);
    entry.carbsG = entry.meals.fold(0, (s, m) => s + m.carbsG);
    entry.fatG = entry.meals.fold(0, (s, m) => s + m.fatG);
    if (entry.meals.isNotEmpty) {
      final sorted = List<MealEntry>.from(entry.meals)
        ..sort((a, b) => a.time.compareTo(b.time));
      entry.firstMealTime = sorted.first.time;
      entry.lastMealTime = sorted.last.time;
    } else {
      entry.firstMealTime = '';
      entry.lastMealTime = '';
    }
    entry.wellnessScore = computeWellnessScore(entry);
    today = entry;
  }

  void addWater(int ml) {
    final entry = today;
    entry.waterMl += ml;
    today = entry;
  }

  // ── Exercise session management ──
  void addExerciseSession(ExerciseSession session) {
    final entry = today;
    entry.exerciseSessions.add(session);
    entry.exerciseMinutes =
        entry.exerciseSessions.fold(0, (s, e) => s + e.durationMin);
    entry.exerciseCalories =
        entry.exerciseSessions.fold(0, (s, e) => s + e.calories);
    if (entry.exerciseSessions.isNotEmpty) {
      entry.exerciseType = entry.exerciseSessions.last.type;
    }
    entry.wellnessScore = computeWellnessScore(entry);
    today = entry;
    // Update personal records
    _checkPersonalRecord(session);
  }

  void removeExerciseSession(String id) {
    final entry = today;
    final removed = entry.exerciseSessions.where((s) => s.id == id).firstOrNull;
    if (removed == null) return;
    entry.exerciseSessions.removeWhere((s) => s.id == id);
    entry.exerciseMinutes =
        entry.exerciseSessions.fold(0, (n, s) => n + s.durationMin);
    entry.exerciseCalories =
        entry.exerciseSessions.fold(0, (n, s) => n + s.calories);
    entry.exerciseType = entry.exerciseSessions.lastOrNull?.type ?? '';
    final remaining = history
        .expand((d) => d.exerciseSessions)
        .where((s) => s.type == removed.type)
        .toList();
    if (remaining.isEmpty) {
      personalRecords.remove(removed.type);
    } else {
      personalRecords[removed.type] = PersonalRecord(
          workoutType: removed.type,
          longestDurationMin: remaining
              .map((s) => s.durationMin)
              .reduce((a, b) => a > b ? a : b),
          mostCalories:
              remaining.map((s) => s.calories).reduce((a, b) => a > b ? a : b),
          longestStreak: personalRecords[removed.type]?.longestStreak ?? 0);
    }
    entry.wellnessScore = computeWellnessScore(entry);
    today = entry;
  }

  void _checkPersonalRecord(ExerciseSession session) {
    final pr = personalRecords[session.type] ??
        PersonalRecord(workoutType: session.type);
    bool newPR = false;
    if (session.durationMin > pr.longestDurationMin) {
      pr.longestDurationMin = session.durationMin;
      newPR = true;
    }
    if (session.calories > pr.mostCalories) {
      pr.mostCalories = session.calories;
      newPR = true;
    }
    personalRecords[session.type] = pr;
    if (newPR) {
      saveExtended();
      notifyListeners();
    }
  }

  bool isNewPR(String type, int durationMin, int calories) {
    final pr = personalRecords[type];
    if (pr == null) return true;
    return durationMin > pr.longestDurationMin || calories > pr.mostCalories;
  }

  // ── Stress management ──
  void logStress(int level, String note) {
    final entry = today;
    entry.stressLevel = level;
    entry.stressNote = note;
    today = entry;

    stressLog.add(StressEntry(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      level: level,
      timestamp: DateTime.now().toIso8601String(),
      note: note,
    ));
    saveExtended();
    notifyListeners();
  }

  List<StressEntry> get recentStress {
    final cutoff = DateTime.now().subtract(const Duration(days: 7));
    return stressLog
        .where((s) => DateTime.parse(s.timestamp).isAfter(cutoff))
        .toList();
  }

  // ── Appointments ──
  void addAppointment(DoctorAppointment apt) {
    appointments.add(apt);
    saveExtended();
    notifyListeners();
  }

  void removeAppointment(String id) {
    appointments.removeWhere((a) => a.id == id);
    saveExtended();
    notifyListeners();
  }

  void markAppointmentCompleted(String id) {
    final idx = appointments.indexWhere((a) => a.id == id);
    if (idx >= 0) {
      appointments[idx].completed = true;
      saveExtended();
      notifyListeners();
    }
  }

  // ── Detox challenges ──
  void enrollDetoxChallenge(DetoxChallenge challenge) {
    detoxChallenges.add(challenge);
    saveExtended();
    notifyListeners();
  }

  void checkInDetoxChallenge(String id) {
    final idx = detoxChallenges.indexWhere((c) => c.id == id);
    if (idx < 0) return;
    final c = detoxChallenges[idx];
    final lastCheckIn =
        c.lastCheckInIso.isEmpty ? null : DateTime.tryParse(c.lastCheckInIso);
    final now = DateTime.now();
    final today = DateFormat('yyyy-MM-dd').format(now);
    if (lastCheckIn != null &&
        DateFormat('yyyy-MM-dd').format(lastCheckIn) == today) {
      return; // already checked in today
    }
    c.currentStreak++;
    c.lastCheckInIso = now.toIso8601String();
    if (c.currentStreak >= c.targetDays) c.completed = true;
    saveExtended();
    notifyListeners();
  }

  // ── Health reports ──
  void addHealthReport(HealthReport report) {
    healthReports.insert(0, report);
    saveExtended();
    notifyListeners();
  }

  // ── Workout plan ──
  void setWorkoutPlan(List<WorkoutPlanDay> plan) {
    currentWorkoutPlan = plan;
    saveExtended();
    notifyListeners();
  }

  void markWorkoutPlanDayCompleted(int index) {
    if (index < 0 || index >= currentWorkoutPlan.length) return;
    currentWorkoutPlan[index].completed = true;
    saveExtended();
    notifyListeners();
  }

  // ── Daily briefing cache ──
  bool get needsDailyBriefing {
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    return lastBriefingDate != today;
  }

  void cacheDailyBriefing(String briefing) {
    lastDailyBriefing = briefing;
    lastBriefingDate = DateFormat('yyyy-MM-dd').format(DateTime.now());
    saveExtended();
    notifyListeners();
  }

  // ── Wellness Score ──
  int computeWellnessScore(DailyWellnessEntry entry) {
    int score = 0;
    final g = goals;

    if (g.dailyFocusMinutes > 0) {
      score += (20.0 * entry.focusMinutes / g.dailyFocusMinutes)
          .clamp(0, 20)
          .toInt();
    }
    if (g.dailySleepMinutes > 0) {
      score += (20.0 * entry.sleepMinutes / g.dailySleepMinutes)
          .clamp(0, 20)
          .toInt();
    }
    if (g.maxScreenMinutes > 0) {
      final ratio = entry.screenMinutes / g.maxScreenMinutes;
      score +=
          ratio <= 1.0 ? 20 : (20 - ((ratio - 1.0) * 40)).clamp(0, 20).toInt();
    }
    if (g.dailyExerciseMinutes > 0) {
      score += (15.0 * entry.exerciseMinutes / g.dailyExerciseMinutes)
          .clamp(0, 15)
          .toInt();
    }
    if (g.dailyMeditationMinutes > 0) {
      score += (15.0 * entry.meditationMinutes / g.dailyMeditationMinutes)
          .clamp(0, 15)
          .toInt();
    }
    if (entry.mealsLogged > 0) {
      score += (entry.mealsLogged * 5).clamp(0, 10);
    }
    return score.clamp(0, 100);
  }

  // ── Streak ──
  int get currentStreak {
    int streak = 0;
    final fmt = DateFormat('yyyy-MM-dd');
    for (int i = 0; i < 365; i++) {
      final key = fmt.format(DateTime.now().subtract(Duration(days: i)));
      final entry = history.where((e) => e.date == key).firstOrNull;
      if (entry != null && entry.wellnessScore > 0) {
        streak++;
      } else {
        break;
      }
    }
    return streak;
  }

  // ── Rest day detection ──
  int get consecutiveExerciseDays {
    int count = 0;
    final fmt = DateFormat('yyyy-MM-dd');
    for (int i = 0; i < 30; i++) {
      final key = fmt.format(DateTime.now().subtract(Duration(days: i)));
      final entry = history.firstWhere((e) => e.date == key,
          orElse: () => DailyWellnessEntry(date: key));
      if (entry.exerciseMinutes > 0) {
        count++;
      } else {
        break;
      }
    }
    return count;
  }

  int get consecutiveRestDays {
    int count = 0;
    final fmt = DateFormat('yyyy-MM-dd');
    for (int i = 0; i < 30; i++) {
      final key = fmt.format(DateTime.now().subtract(Duration(days: i)));
      final entry = history.firstWhere((e) => e.date == key,
          orElse: () => DailyWellnessEntry(date: key));
      if (entry.exerciseMinutes == 0) {
        count++;
      } else {
        break;
      }
    }
    return count;
  }

  // ── Sleep debt ──
  int sleepDebtMinutes() {
    final days = List.generate(7, (i) {
      final key = DateFormat('yyyy-MM-dd')
          .format(DateTime.now().subtract(Duration(days: i)));
      return history.firstWhere((e) => e.date == key,
          orElse: () => DailyWellnessEntry(date: key));
    });
    final logged = days.fold(0, (s, d) => s + d.sleepMinutes);
    final target = goals.dailySleepMinutes * 7;
    return target - logged; // positive = debt, negative = surplus
  }

  // ── Chronotype ──
  String get chronotype {
    final days = lastSevenDays.where((d) => d.sleepMinutes > 0).toList();
    if (days.length < 7) return '';
    double totalMidpointHour = 0;
    int count = 0;
    for (final d in days) {
      if (d.bedTimeStr.isEmpty || d.wakeTimeStr.isEmpty) continue;
      final bedParts = d.bedTimeStr.split(':');
      final wakeParts = d.wakeTimeStr.split(':');
      if (bedParts.length < 2 || wakeParts.length < 2) continue;
      final bedH = int.tryParse(bedParts[0]) ?? 23;
      final bedM = int.tryParse(bedParts[1]) ?? 0;
      final wakeH = int.tryParse(wakeParts[0]) ?? 7;
      final wakeM = int.tryParse(wakeParts[1]) ?? 0;
      final bedMinutes = bedH * 60 + bedM;
      final wakeMinutes = wakeH * 60 + wakeM;
      final sleepMin =
          wakeMinutes > bedMinutes ? wakeMinutes : wakeMinutes + 1440;
      final midpoint = ((bedMinutes + sleepMin) / 2.0) % 1440;
      totalMidpointHour += midpoint / 60.0;
      count++;
    }
    if (count == 0) return '';
    final avg = totalMidpointHour / count;
    if (avg < 2) return 'Early Bird';
    if (avg < 4) return 'Intermediate';
    return 'Night Owl';
  }

  // ── Suggested bedtime ──
  String suggestedBedtime() {
    final days = lastSevenDays.where((d) => d.sleepMinutes > 0).toList();
    int avgSleep = goals.dailySleepMinutes;
    if (days.isNotEmpty) {
      avgSleep = days.fold(0, (s, d) => s + d.sleepMinutes) ~/ days.length;
    }
    final wakeMinutes = goals.wakeHour * 60 + goals.wakeMinute;
    int bedMinutes = wakeMinutes - avgSleep;
    if (bedMinutes < 0) bedMinutes += 1440;
    final hour = bedMinutes ~/ 60;
    final min = bedMinutes % 60;
    final period = hour < 12 ? 'AM' : 'PM';
    final displayHour = hour == 0 ? 12 : (hour > 12 ? hour - 12 : hour);
    return '$displayHour:${min.toString().padLeft(2, '0')} $period';
  }

  // ── Last 7/14 days ──
  List<DailyWellnessEntry> get lastSevenDays {
    final fmt = DateFormat('yyyy-MM-dd');
    return List.generate(7, (i) {
      final key = fmt.format(DateTime.now().subtract(Duration(days: 6 - i)));
      return history.firstWhere((e) => e.date == key,
          orElse: () => DailyWellnessEntry(date: key));
    });
  }

  List<DailyWellnessEntry> get lastFourteenDays {
    final fmt = DateFormat('yyyy-MM-dd');
    return List.generate(14, (i) {
      final key = fmt.format(DateTime.now().subtract(Duration(days: 13 - i)));
      return history.firstWhere((e) => e.date == key,
          orElse: () => DailyWellnessEntry(date: key));
    });
  }

  List<DailyWellnessEntry> get lastEightyFourDays {
    final fmt = DateFormat('yyyy-MM-dd');
    return List.generate(84, (i) {
      final key = fmt.format(DateTime.now().subtract(Duration(days: 83 - i)));
      return history.firstWhere((e) => e.date == key,
          orElse: () => DailyWellnessEntry(date: key));
    });
  }

  int get weeklyAvgWellnessScore {
    final days = lastSevenDays.where((e) => e.wellnessScore > 0).toList();
    if (days.isEmpty) return 0;
    return (days.map((e) => e.wellnessScore).reduce((a, b) => a + b) /
            days.length)
        .round();
  }

  // ── Readiness briefing ──
  ReadinessBriefing get todayReadiness => readinessFor(today);

  ReadinessBriefing readinessFor(DailyWellnessEntry entry) {
    int score = 50;
    final factors = <String>[];

    if (goals.dailySleepMinutes > 0 && entry.sleepMinutes > 0) {
      final sleepRatio = entry.sleepMinutes / goals.dailySleepMinutes;
      if (sleepRatio >= 0.9) {
        score += 18;
        factors.add('Sleep is close to target');
      } else if (sleepRatio >= 0.7) {
        score += 8;
        factors.add('Sleep is a little short');
      } else {
        score -= 16;
        factors.add('Sleep is well below target');
      }
    } else {
      score -= 8;
      factors.add('Sleep has not been logged');
    }

    if (entry.stressLevel > 0) {
      if (entry.stressLevel <= 3) {
        score += 12;
        factors.add('Stress is low');
      } else if (entry.stressLevel <= 6) {
        factors.add('Stress is moderate');
      } else {
        score -= 18;
        factors.add('Stress is elevated');
      }
    }

    if (goals.maxScreenMinutes > 0 && entry.screenMinutes > 0) {
      final screenRatio = entry.screenMinutes / goals.maxScreenMinutes;
      if (screenRatio <= 0.8) {
        score += 8;
        factors.add('Screen time is controlled');
      } else if (screenRatio > 1.2) {
        score -= 12;
        factors.add('Screen time is high');
      }
    }

    if (goals.dailyExerciseMinutes > 0 && entry.exerciseMinutes > 0) {
      final exerciseRatio = entry.exerciseMinutes / goals.dailyExerciseMinutes;
      if (exerciseRatio >= 1) {
        score += 10;
        factors.add('Exercise goal is complete');
      } else {
        score += 4;
        factors.add('Some movement logged');
      }
    }

    if (entry.mood.isNotEmpty && entry.mood != 'Clear') {
      if (['Happy', 'Calm', 'Energized'].contains(entry.mood)) {
        score += 7;
        factors.add('Mood is positive');
      } else if (['Tired', 'Anxious', 'Sad'].contains(entry.mood)) {
        score -= 8;
        factors.add('Mood may need attention');
      }
    }

    final readiness = score.clamp(0, 100);
    final status = readiness >= 80
        ? 'Ready'
        : readiness >= 60
            ? 'Steady'
            : readiness >= 40
                ? 'Recover'
                : 'Rest';
    final recommendation = switch (status) {
      'Ready' => 'Good day for deep work or a harder workout.',
      'Steady' => 'Keep the plan, but leave buffer between demanding tasks.',
      'Recover' =>
        'Prioritize hydration, lighter movement, and an earlier night.',
      _ => 'Scale back today and protect rest.',
    };

    return ReadinessBriefing(
      score: readiness,
      status: status,
      recommendation: recommendation,
      factors: factors.take(3).toList(),
    );
  }

  // ── Mood correlation ──
  Map<String, int> moodCorrelation() {
    final result = <String, List<int>>{};
    for (final d in history) {
      if (d.mood.isEmpty || d.mood == 'Clear' || d.wellnessScore == 0) continue;
      result.putIfAbsent(d.mood, () => []);
      result[d.mood]!.add(d.wellnessScore);
    }
    return result.map((mood, scores) => MapEntry(
        mood, (scores.reduce((a, b) => a + b) / scores.length).round()));
  }

  // ── Gamification ──
  void awardXP(int amount, String reason) {
    gamification.totalXP += amount;
    while (gamification.totalXP >=
        gamification.xpNeededForLevel(gamification.level + 1)) {
      gamification.level++;
    }
    save();
    notifyListeners();
  }

  // ── Persistence ──
  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    hasCompletedOnboarding = prefs.getBool('hasCompletedOnboarding') ?? false;
    profileName = prefs.getString('profileName') ?? '';
    profileEmoji = prefs.getString('profileEmoji') ?? '🧘';
    primaryGoal = prefs.getString('primaryGoal') ?? 'Balance';
    aayuCondition = prefs.getString('aayuCondition');
    aayuDuration = prefs.getString('aayuDuration');
    aayuBaseline = prefs.getString('aayuBaseline');
    aayuTried = prefs.getStringList('aayuTried') ?? [];
    aayuCommitmentMinutes = prefs.getInt('aayuCommitmentMinutes');
    aayuGoal = prefs.getString('aayuGoal');
    programWeek = prefs.getInt('programWeek') ?? 1;
    programDay = prefs.getInt('programDay') ?? 1;
    programStartDate = prefs.getString('programStartDate') ?? '';

    final goalsJson = prefs.getString('goals');
    if (goalsJson != null) {
      try {
        goals = WellnessGoals.fromJson(
            jsonDecode(goalsJson) as Map<String, dynamic>);
      } catch (_) {}
    }

    final historyJson = prefs.getString('history');
    if (historyJson != null) {
      try {
        final list = jsonDecode(historyJson) as List;
        history = list
            .map((e) => DailyWellnessEntry.fromJson(e as Map<String, dynamic>))
            .toList();
      } catch (_) {}
    }

    final gamJson = prefs.getString('gamification');
    if (gamJson != null) {
      try {
        gamification = GamificationState.fromJson(
            jsonDecode(gamJson) as Map<String, dynamic>);
      } catch (_) {}
    }

    await _loadExtended(prefs);
    notifyListeners();
  }

  Future<void> _loadExtended(SharedPreferences prefs) async {
    try {
      final stressJson = prefs.getString('stressLog');
      if (stressJson != null) {
        stressLog = (jsonDecode(stressJson) as List)
            .map((e) => StressEntry.fromJson(e as Map<String, dynamic>))
            .toList();
      }
    } catch (_) {}

    try {
      final aptJson = prefs.getString('appointments');
      if (aptJson != null) {
        appointments = (jsonDecode(aptJson) as List)
            .map((e) => DoctorAppointment.fromJson(e as Map<String, dynamic>))
            .toList();
      }
    } catch (_) {}

    try {
      final challengeJson = prefs.getString('detoxChallenges');
      if (challengeJson != null) {
        detoxChallenges = (jsonDecode(challengeJson) as List)
            .map((e) => DetoxChallenge.fromJson(e as Map<String, dynamic>))
            .toList();
      }
    } catch (_) {}

    try {
      final prJson = prefs.getString('personalRecords');
      if (prJson != null) {
        final map = jsonDecode(prJson) as Map<String, dynamic>;
        personalRecords = map.map((k, v) =>
            MapEntry(k, PersonalRecord.fromJson(v as Map<String, dynamic>)));
      }
    } catch (_) {}

    try {
      final reportsJson = prefs.getString('healthReports');
      if (reportsJson != null) {
        healthReports = (jsonDecode(reportsJson) as List)
            .map((e) => HealthReport.fromJson(e as Map<String, dynamic>))
            .toList();
      }
    } catch (_) {}

    healthAge = prefs.getString('healthAge') ?? '';
    healthHeightCm = prefs.getString('healthHeightCm') ?? '';
    healthWeightKg = prefs.getString('healthWeightKg') ?? '';
    healthGender = prefs.getString('healthGender') ?? 'Male';
    healthConditions = prefs.getStringList('healthConditions') ?? [];

    try {
      final planJson = prefs.getString('workoutPlan');
      if (planJson != null) {
        currentWorkoutPlan = (jsonDecode(planJson) as List)
            .map((e) => WorkoutPlanDay.fromJson(e as Map<String, dynamic>))
            .toList();
      }
    } catch (_) {}

    lastDailyBriefing = prefs.getString('lastDailyBriefing') ?? '';
    lastBriefingDate = prefs.getString('lastBriefingDate') ?? '';
  }

  Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    prefs.setBool('hasCompletedOnboarding', hasCompletedOnboarding);
    prefs.setString('profileName', profileName);
    prefs.setString('profileEmoji', profileEmoji);
    prefs.setString('primaryGoal', primaryGoal);
    if (aayuCondition != null) {
      prefs.setString('aayuCondition', aayuCondition!);
    }
    if (aayuDuration != null) {
      prefs.setString('aayuDuration', aayuDuration!);
    }
    if (aayuBaseline != null) {
      prefs.setString('aayuBaseline', aayuBaseline!);
    }
    prefs.setStringList('aayuTried', aayuTried);
    if (aayuCommitmentMinutes != null) {
      prefs.setInt('aayuCommitmentMinutes', aayuCommitmentMinutes!);
    }
    if (aayuGoal != null) {
      prefs.setString('aayuGoal', aayuGoal!);
    }
    prefs.setInt('programWeek', programWeek);
    prefs.setInt('programDay', programDay);
    prefs.setString('programStartDate', programStartDate);
    prefs.setString('goals', jsonEncode(goals.toJson()));
    prefs.setString(
        'history', jsonEncode(history.map((e) => e.toJson()).toList()));
    prefs.setString('gamification', jsonEncode(gamification.toJson()));
  }

  Future<void> saveExtended() async {
    // Snapshot before the first await so rapid edits cannot change an in-flight save.
    final values = <String, String>{
      'stressLog': jsonEncode(stressLog.map((e) => e.toJson()).toList()),
      'appointments': jsonEncode(appointments.map((e) => e.toJson()).toList()),
      'detoxChallenges':
          jsonEncode(detoxChallenges.map((e) => e.toJson()).toList()),
      'personalRecords':
          jsonEncode(personalRecords.map((k, v) => MapEntry(k, v.toJson()))),
      'healthReports':
          jsonEncode(healthReports.map((e) => e.toJson()).toList()),
      'healthAge': healthAge,
      'healthHeightCm': healthHeightCm,
      'healthWeightKg': healthWeightKg,
      'healthGender': healthGender,
      'workoutPlan':
          jsonEncode(currentWorkoutPlan.map((e) => e.toJson()).toList()),
      'lastDailyBriefing': lastDailyBriefing,
      'lastBriefingDate': lastBriefingDate,
    };
    final conditions = List<String>.from(healthConditions);
    final prefs = await SharedPreferences.getInstance();
    await Future.wait([
      for (final entry in values.entries)
        prefs.setString(entry.key, entry.value),
      prefs.setStringList('healthConditions', conditions),
    ]);
  }

  Future<void> updateHealthProfile({
    String? age,
    String? heightCm,
    String? weightKg,
    String? gender,
    List<String>? conditions,
  }) async {
    if (age != null) healthAge = age;
    if (heightCm != null) healthHeightCm = heightCm;
    if (weightKg != null) healthWeightKg = weightKg;
    if (gender != null) healthGender = gender;
    if (conditions != null) healthConditions = List<String>.from(conditions);
    final saved = saveExtended();
    notifyListeners();
    await saved;
  }

  void completeOnboarding({
    required String name,
    required String emoji,
    required String goal,
    required WellnessGoals newGoals,
  }) {
    profileName = name;
    profileEmoji = emoji;
    primaryGoal = goal;
    goals = newGoals;
    hasCompletedOnboarding = true;
    save();
    notifyListeners();
  }

  void completeAayuOnboarding(Map<String, dynamic> userData) {
    final name = (userData['name'] as String?)?.trim();
    final commitment = userData['commitment'];
    final tried = userData['tried'];

    profileName = name == null || name.isEmpty ? 'Friend' : name;
    profileEmoji = '🌿';
    primaryGoal = userData['goalLabel'] as String? ?? 'Reversal';
    aayuCondition = userData['condition'] as String?;
    aayuDuration = userData['duration'] as String?;
    aayuBaseline = userData['baseline'] as String?;
    aayuTried = tried is List ? tried.map((e) => '$e').toList() : [];
    aayuCommitmentMinutes = commitment is int ? commitment : null;
    aayuGoal = userData['goal'] as String?;
    programWeek = 1;
    programDay = 1;
    programStartDate = DateFormat('yyyy-MM-dd').format(DateTime.now());
    hasCompletedOnboarding = true;

    if (aayuCommitmentMinutes != null) {
      goals.dailyFocusMinutes = aayuCommitmentMinutes!.clamp(5, 120);
      goals.dailyMeditationMinutes = aayuCommitmentMinutes! >= 15 ? 10 : 5;
    }

    save();
    notifyListeners();
  }
}

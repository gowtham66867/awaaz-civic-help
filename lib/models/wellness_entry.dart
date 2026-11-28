// ─────────────────────────────────────────────
// MEAL ENTRY
// ─────────────────────────────────────────────
class MealEntry {
  final String id;
  String name;
  int calories;
  int proteinG;
  int carbsG;
  int fatG;
  String time; // HH:mm
  String? photoPath;
  String aiConfidence; // 'high' | 'medium' | 'low' | ''

  MealEntry({
    required this.id,
    required this.name,
    required this.time,
    this.calories = 0,
    this.proteinG = 0,
    this.carbsG = 0,
    this.fatG = 0,
    this.photoPath,
    this.aiConfidence = '',
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'calories': calories,
        'proteinG': proteinG,
        'carbsG': carbsG,
        'fatG': fatG,
        'time': time,
        'photoPath': photoPath,
        'aiConfidence': aiConfidence,
      };

  factory MealEntry.fromJson(Map<String, dynamic> j) => MealEntry(
        id: j['id'] ?? '',
        name: j['name'] ?? '',
        time: j['time'] ?? '',
        calories: j['calories'] ?? 0,
        proteinG: j['proteinG'] ?? 0,
        carbsG: j['carbsG'] ?? 0,
        fatG: j['fatG'] ?? 0,
        photoPath: j['photoPath'],
        aiConfidence: j['aiConfidence'] ?? '',
      );
}

// ─────────────────────────────────────────────
// EXERCISE SESSION
// ─────────────────────────────────────────────
class ExerciseSession {
  final String id;
  String type;
  int durationMin;
  int calories;
  String time;

  ExerciseSession({
    required this.id,
    required this.type,
    required this.durationMin,
    required this.calories,
    required this.time,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type,
        'durationMin': durationMin,
        'calories': calories,
        'time': time,
      };

  factory ExerciseSession.fromJson(Map<String, dynamic> j) => ExerciseSession(
        id: j['id'] ?? '',
        type: j['type'] ?? '',
        durationMin: j['durationMin'] ?? 0,
        calories: j['calories'] ?? 0,
        time: j['time'] ?? '',
      );
}

// ─────────────────────────────────────────────
// STRESS ENTRY
// ─────────────────────────────────────────────
class StressEntry {
  final String id;
  int level; // 1-10
  String note;
  String timestamp; // ISO8601

  StressEntry({
    required this.id,
    required this.level,
    required this.timestamp,
    this.note = '',
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'level': level,
        'note': note,
        'timestamp': timestamp,
      };

  factory StressEntry.fromJson(Map<String, dynamic> j) => StressEntry(
        id: j['id'] ?? '',
        level: j['level'] ?? 5,
        timestamp: j['timestamp'] ?? '',
        note: j['note'] ?? '',
      );
}

// ─────────────────────────────────────────────
// DOCTOR APPOINTMENT
// ─────────────────────────────────────────────
class DoctorAppointment {
  final String id;
  String doctorName;
  String type;
  String notes;
  String dateTimeIso;
  bool notified24h;
  bool notified1h;
  bool completed;

  DoctorAppointment({
    required this.id,
    required this.doctorName,
    required this.type,
    required this.dateTimeIso,
    this.notes = '',
    this.notified24h = false,
    this.notified1h = false,
    this.completed = false,
  });

  DateTime get dateTime => DateTime.parse(dateTimeIso);

  Map<String, dynamic> toJson() => {
        'id': id,
        'doctorName': doctorName,
        'type': type,
        'notes': notes,
        'dateTimeIso': dateTimeIso,
        'notified24h': notified24h,
        'notified1h': notified1h,
        'completed': completed,
      };

  factory DoctorAppointment.fromJson(Map<String, dynamic> j) =>
      DoctorAppointment(
        id: j['id'] ?? '',
        doctorName: j['doctorName'] ?? '',
        type: j['type'] ?? 'General',
        dateTimeIso: j['dateTimeIso'] ?? DateTime.now().toIso8601String(),
        notes: j['notes'] ?? '',
        notified24h: j['notified24h'] ?? false,
        notified1h: j['notified1h'] ?? false,
        completed: j['completed'] ?? false,
      );
}

// ─────────────────────────────────────────────
// WORKOUT PLAN DAY
// ─────────────────────────────────────────────
class WorkoutPlanDay {
  String day;
  String workoutType;
  int durationMin;
  String notes;
  bool completed;

  WorkoutPlanDay({
    required this.day,
    required this.workoutType,
    required this.durationMin,
    this.notes = '',
    this.completed = false,
  });

  Map<String, dynamic> toJson() => {
        'day': day,
        'workoutType': workoutType,
        'durationMin': durationMin,
        'notes': notes,
        'completed': completed,
      };

  factory WorkoutPlanDay.fromJson(Map<String, dynamic> j) => WorkoutPlanDay(
        day: j['day'] ?? '',
        workoutType: j['workoutType'] ?? '',
        durationMin: j['durationMin'] ?? 30,
        notes: j['notes'] ?? '',
        completed: j['completed'] ?? false,
      );
}

// ─────────────────────────────────────────────
// DIGITAL DETOX CHALLENGE
// ─────────────────────────────────────────────
class DetoxChallenge {
  final String id;
  String title;
  int targetDays;
  String startDateIso;
  int currentStreak;
  String lastCheckInIso;
  bool completed;

  DetoxChallenge({
    required this.id,
    required this.title,
    required this.targetDays,
    required this.startDateIso,
    this.currentStreak = 0,
    this.lastCheckInIso = '',
    this.completed = false,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'targetDays': targetDays,
        'startDateIso': startDateIso,
        'currentStreak': currentStreak,
        'lastCheckInIso': lastCheckInIso,
        'completed': completed,
      };

  factory DetoxChallenge.fromJson(Map<String, dynamic> j) => DetoxChallenge(
        id: j['id'] ?? '',
        title: j['title'] ?? '',
        targetDays: j['targetDays'] ?? 7,
        startDateIso: j['startDateIso'] ?? DateTime.now().toIso8601String(),
        currentStreak: j['currentStreak'] ?? 0,
        lastCheckInIso: j['lastCheckInIso'] ?? '',
        completed: j['completed'] ?? false,
      );
}

// ─────────────────────────────────────────────
// PERSONAL RECORD
// ─────────────────────────────────────────────
class PersonalRecord {
  String workoutType;
  int longestDurationMin;
  int mostCalories;
  int longestStreak;

  PersonalRecord({
    required this.workoutType,
    this.longestDurationMin = 0,
    this.mostCalories = 0,
    this.longestStreak = 0,
  });

  Map<String, dynamic> toJson() => {
        'workoutType': workoutType,
        'longestDurationMin': longestDurationMin,
        'mostCalories': mostCalories,
        'longestStreak': longestStreak,
      };

  factory PersonalRecord.fromJson(Map<String, dynamic> j) => PersonalRecord(
        workoutType: j['workoutType'] ?? '',
        longestDurationMin: j['longestDurationMin'] ?? 0,
        mostCalories: j['mostCalories'] ?? 0,
        longestStreak: j['longestStreak'] ?? 0,
      );
}

// ─────────────────────────────────────────────
// LAB VALUE
// ─────────────────────────────────────────────
class LabValue {
  String name;
  double value;
  String unit;
  String dateIso;
  double? refMin;
  double? refMax;

  LabValue({
    required this.name,
    required this.value,
    required this.unit,
    required this.dateIso,
    this.refMin,
    this.refMax,
  });

  bool get isNormal {
    if (refMin == null && refMax == null) return true;
    if (refMin != null && value < refMin!) return false;
    if (refMax != null && value > refMax!) return false;
    return true;
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'value': value,
        'unit': unit,
        'dateIso': dateIso,
        'refMin': refMin,
        'refMax': refMax,
      };

  factory LabValue.fromJson(Map<String, dynamic> j) => LabValue(
        name: j['name'] ?? '',
        value: (j['value'] ?? 0).toDouble(),
        unit: j['unit'] ?? '',
        dateIso: j['dateIso'] ?? '',
        refMin: j['refMin'] != null ? (j['refMin'] as num).toDouble() : null,
        refMax: j['refMax'] != null ? (j['refMax'] as num).toDouble() : null,
      );
}

// ─────────────────────────────────────────────
// HEALTH REPORT
// ─────────────────────────────────────────────
class HealthReport {
  final String id;
  String type;
  String dateIso;
  String rawText;
  String aiSummary;
  String aiFullAnalysis;
  List<LabValue> labValues;

  HealthReport({
    required this.id,
    required this.type,
    required this.dateIso,
    this.rawText = '',
    this.aiSummary = '',
    this.aiFullAnalysis = '',
    List<LabValue>? labValues,
  }) : labValues = labValues ?? [];

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type,
        'dateIso': dateIso,
        'rawText': rawText,
        'aiSummary': aiSummary,
        'aiFullAnalysis': aiFullAnalysis,
        'labValues': labValues.map((l) => l.toJson()).toList(),
      };

  factory HealthReport.fromJson(Map<String, dynamic> j) => HealthReport(
        id: j['id'] ?? '',
        type: j['type'] ?? 'Other',
        dateIso: j['dateIso'] ?? '',
        rawText: j['rawText'] ?? '',
        aiSummary: j['aiSummary'] ?? '',
        aiFullAnalysis: j['aiFullAnalysis'] ?? '',
        labValues: (j['labValues'] as List? ?? [])
            .map((e) => LabValue.fromJson(e))
            .toList(),
      );
}

// ─────────────────────────────────────────────
// FOCUS SESSION
// ─────────────────────────────────────────────
class FocusSession {
  final String id;
  String dateIso;
  int durationMin;
  int distractionCount;
  int flowScore;
  bool isMeditation;

  FocusSession({
    required this.id,
    required this.dateIso,
    required this.durationMin,
    this.distractionCount = 0,
    this.flowScore = 10,
    this.isMeditation = false,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'dateIso': dateIso,
        'durationMin': durationMin,
        'distractionCount': distractionCount,
        'flowScore': flowScore,
        'isMeditation': isMeditation,
      };

  factory FocusSession.fromJson(Map<String, dynamic> j) => FocusSession(
        id: j['id'] ?? '',
        dateIso: j['dateIso'] ?? '',
        durationMin: j['durationMin'] ?? 0,
        distractionCount: j['distractionCount'] ?? 0,
        flowScore: j['flowScore'] ?? 10,
        isMeditation: j['isMeditation'] ?? false,
      );
}

// ─────────────────────────────────────────────
// DAILY WELLNESS ENTRY (extended, backward-compatible)
// ─────────────────────────────────────────────
class DailyWellnessEntry {
  final String date;
  int focusMinutes;
  int meditationMinutes;
  int sleepScore;
  int sleepMinutes;
  int deepMinutes;
  int remMinutes;
  int coreMinutes;
  int awakeMinutes;
  int screenMinutes;
  int screenQuality;
  int caloriesLogged;
  int mealsLogged;
  int exerciseMinutes;
  int exerciseCalories;
  String exerciseType;
  String mood;
  int wellnessScore;

  // Extended fields
  List<MealEntry> meals;
  List<ExerciseSession> exerciseSessions;
  int waterMl;
  int proteinG;
  int carbsG;
  int fatG;
  int stressLevel;
  String stressNote;
  int eyeBreaks;
  String firstMealTime;
  String lastMealTime;
  String bedTimeStr;
  String wakeTimeStr;

  DailyWellnessEntry({
    required this.date,
    this.focusMinutes = 0,
    this.meditationMinutes = 0,
    this.sleepScore = 0,
    this.sleepMinutes = 0,
    this.deepMinutes = 0,
    this.remMinutes = 0,
    this.coreMinutes = 0,
    this.awakeMinutes = 0,
    this.screenMinutes = 0,
    this.screenQuality = 50,
    this.caloriesLogged = 0,
    this.mealsLogged = 0,
    this.exerciseMinutes = 0,
    this.exerciseCalories = 0,
    this.exerciseType = '',
    this.mood = 'Clear',
    this.wellnessScore = 0,
    List<MealEntry>? meals,
    List<ExerciseSession>? exerciseSessions,
    this.waterMl = 0,
    this.proteinG = 0,
    this.carbsG = 0,
    this.fatG = 0,
    this.stressLevel = 0,
    this.stressNote = '',
    this.eyeBreaks = 0,
    this.firstMealTime = '',
    this.lastMealTime = '',
    this.bedTimeStr = '',
    this.wakeTimeStr = '',
  })  : meals = meals ?? [],
        exerciseSessions = exerciseSessions ?? [];

  Map<String, dynamic> toJson() => {
        'date': date,
        'focusMinutes': focusMinutes,
        'meditationMinutes': meditationMinutes,
        'sleepScore': sleepScore,
        'sleepMinutes': sleepMinutes,
        'deepMinutes': deepMinutes,
        'remMinutes': remMinutes,
        'coreMinutes': coreMinutes,
        'awakeMinutes': awakeMinutes,
        'screenMinutes': screenMinutes,
        'screenQuality': screenQuality,
        'caloriesLogged': caloriesLogged,
        'mealsLogged': mealsLogged,
        'exerciseMinutes': exerciseMinutes,
        'exerciseCalories': exerciseCalories,
        'exerciseType': exerciseType,
        'mood': mood,
        'wellnessScore': wellnessScore,
        'meals': meals.map((m) => m.toJson()).toList(),
        'exerciseSessions': exerciseSessions.map((s) => s.toJson()).toList(),
        'waterMl': waterMl,
        'proteinG': proteinG,
        'carbsG': carbsG,
        'fatG': fatG,
        'stressLevel': stressLevel,
        'stressNote': stressNote,
        'eyeBreaks': eyeBreaks,
        'firstMealTime': firstMealTime,
        'lastMealTime': lastMealTime,
        'bedTimeStr': bedTimeStr,
        'wakeTimeStr': wakeTimeStr,
      };

  factory DailyWellnessEntry.fromJson(Map<String, dynamic> json) {
    return DailyWellnessEntry(
      date: json['date'] ?? '',
      focusMinutes: json['focusMinutes'] ?? 0,
      meditationMinutes: json['meditationMinutes'] ?? 0,
      sleepScore: json['sleepScore'] ?? 0,
      sleepMinutes: json['sleepMinutes'] ?? 0,
      deepMinutes: json['deepMinutes'] ?? 0,
      remMinutes: json['remMinutes'] ?? 0,
      coreMinutes: json['coreMinutes'] ?? 0,
      awakeMinutes: json['awakeMinutes'] ?? 0,
      screenMinutes: json['screenMinutes'] ?? 0,
      screenQuality: json['screenQuality'] ?? 50,
      caloriesLogged: json['caloriesLogged'] ?? 0,
      mealsLogged: json['mealsLogged'] ?? 0,
      exerciseMinutes: json['exerciseMinutes'] ?? 0,
      exerciseCalories: json['exerciseCalories'] ?? 0,
      exerciseType: json['exerciseType'] ?? '',
      mood: json['mood'] ?? 'Clear',
      wellnessScore: json['wellnessScore'] ?? 0,
      meals: (json['meals'] as List? ?? [])
          .map((e) => MealEntry.fromJson(e as Map<String, dynamic>))
          .toList(),
      exerciseSessions: (json['exerciseSessions'] as List? ?? [])
          .map((e) => ExerciseSession.fromJson(e as Map<String, dynamic>))
          .toList(),
      waterMl: json['waterMl'] ?? 0,
      proteinG: json['proteinG'] ?? 0,
      carbsG: json['carbsG'] ?? 0,
      fatG: json['fatG'] ?? 0,
      stressLevel: json['stressLevel'] ?? 0,
      stressNote: json['stressNote'] ?? '',
      eyeBreaks: json['eyeBreaks'] ?? 0,
      firstMealTime: json['firstMealTime'] ?? '',
      lastMealTime: json['lastMealTime'] ?? '',
      bedTimeStr: json['bedTimeStr'] ?? '',
      wakeTimeStr: json['wakeTimeStr'] ?? '',
    );
  }
}

// ─────────────────────────────────────────────
// READINESS BRIEFING
// ─────────────────────────────────────────────
class ReadinessBriefing {
  const ReadinessBriefing({
    required this.score,
    required this.status,
    required this.recommendation,
    required this.factors,
  });

  final int score;
  final String status;
  final String recommendation;
  final List<String> factors;
}

// ─────────────────────────────────────────────
// WELLNESS GOALS (extended)
// ─────────────────────────────────────────────
class WellnessGoals {
  int dailyFocusMinutes;
  int dailySleepMinutes;
  int maxScreenMinutes;
  int dailyCalorieTarget;
  int dailyMeditationMinutes;
  int dailyExerciseMinutes;
  int dailyWaterMl;
  int dailyProteinG;
  int dailyCarbsG;
  int dailyFatG;
  int wakeHour;
  int wakeMinute;
  int pomodoroWorkMin;
  int pomodoroShortBreakMin;
  int pomodoroLongBreakMin;
  int pomodoroSessionsBeforeLong;
  Map<String, bool> notificationToggles;

  WellnessGoals({
    this.dailyFocusMinutes = 120,
    this.dailySleepMinutes = 480,
    this.maxScreenMinutes = 240,
    this.dailyCalorieTarget = 2000,
    this.dailyMeditationMinutes = 10,
    this.dailyExerciseMinutes = 30,
    this.dailyWaterMl = 2500,
    this.dailyProteinG = 150,
    this.dailyCarbsG = 250,
    this.dailyFatG = 65,
    this.wakeHour = 7,
    this.wakeMinute = 0,
    this.pomodoroWorkMin = 25,
    this.pomodoroShortBreakMin = 5,
    this.pomodoroLongBreakMin = 15,
    this.pomodoroSessionsBeforeLong = 4,
    Map<String, bool>? notificationToggles,
  }) : notificationToggles = notificationToggles ??
            {
              'breakfast': true,
              'hydration': true,
              'meditation': true,
              'lunch': true,
              'stepCheck': true,
              'dinner': true,
              'screenSummary': true,
              'bedtime': true,
              'mealMissed': true,
              'streakReminder': true,
            };

  Map<String, dynamic> toJson() => {
        'dailyFocusMinutes': dailyFocusMinutes,
        'dailySleepMinutes': dailySleepMinutes,
        'maxScreenMinutes': maxScreenMinutes,
        'dailyCalorieTarget': dailyCalorieTarget,
        'dailyMeditationMinutes': dailyMeditationMinutes,
        'dailyExerciseMinutes': dailyExerciseMinutes,
        'dailyWaterMl': dailyWaterMl,
        'dailyProteinG': dailyProteinG,
        'dailyCarbsG': dailyCarbsG,
        'dailyFatG': dailyFatG,
        'wakeHour': wakeHour,
        'wakeMinute': wakeMinute,
        'pomodoroWorkMin': pomodoroWorkMin,
        'pomodoroShortBreakMin': pomodoroShortBreakMin,
        'pomodoroLongBreakMin': pomodoroLongBreakMin,
        'pomodoroSessionsBeforeLong': pomodoroSessionsBeforeLong,
        'notificationToggles': notificationToggles,
      };

  factory WellnessGoals.fromJson(Map<String, dynamic> json) {
    return WellnessGoals(
      dailyFocusMinutes: json['dailyFocusMinutes'] ?? 120,
      dailySleepMinutes: json['dailySleepMinutes'] ?? 480,
      maxScreenMinutes: json['maxScreenMinutes'] ?? 240,
      dailyCalorieTarget: json['dailyCalorieTarget'] ?? 2000,
      dailyMeditationMinutes: json['dailyMeditationMinutes'] ?? 10,
      dailyExerciseMinutes: json['dailyExerciseMinutes'] ?? 30,
      dailyWaterMl: json['dailyWaterMl'] ?? 2500,
      dailyProteinG: json['dailyProteinG'] ?? 150,
      dailyCarbsG: json['dailyCarbsG'] ?? 250,
      dailyFatG: json['dailyFatG'] ?? 65,
      wakeHour: json['wakeHour'] ?? 7,
      wakeMinute: json['wakeMinute'] ?? 0,
      pomodoroWorkMin: json['pomodoroWorkMin'] ?? 25,
      pomodoroShortBreakMin: json['pomodoroShortBreakMin'] ?? 5,
      pomodoroLongBreakMin: json['pomodoroLongBreakMin'] ?? 15,
      pomodoroSessionsBeforeLong: json['pomodoroSessionsBeforeLong'] ?? 4,
      notificationToggles: json['notificationToggles'] != null
          ? Map<String, bool>.from(json['notificationToggles'] as Map)
          : null,
    );
  }
}

// ─────────────────────────────────────────────
// GAMIFICATION STATE (unchanged)
// ─────────────────────────────────────────────
class GamificationState {
  int totalXP;
  int level;
  Map<String, String> earnedBadgeIDs;

  GamificationState({
    this.totalXP = 0,
    this.level = 1,
    Map<String, String>? earnedBadgeIDs,
  }) : earnedBadgeIDs = earnedBadgeIDs ?? {};

  String get levelTitle {
    if (level >= 25) return 'Legend';
    if (level >= 20) return 'Sage';
    if (level >= 15) return 'Master';
    if (level >= 10) return 'Achiever';
    if (level >= 5) return 'Explorer';
    return 'Beginner';
  }

  double get levelProgress {
    final currentLevelXP = xpNeededForLevel(level);
    final nextLevelXP = xpNeededForLevel(level + 1);
    final range = nextLevelXP - currentLevelXP;
    if (range <= 0) return 0;
    return ((totalXP - currentLevelXP) / range).clamp(0.0, 1.0);
  }

  int xpNeededForLevel(int lvl) {
    if (lvl <= 1) return 0;
    int total = 0;
    for (int i = 2; i <= lvl; i++) {
      total += 100 + 50 * (i - 2);
    }
    return total;
  }

  Map<String, dynamic> toJson() => {
        'totalXP': totalXP,
        'level': level,
        'earnedBadgeIDs': earnedBadgeIDs,
      };

  factory GamificationState.fromJson(Map<String, dynamic> json) {
    return GamificationState(
      totalXP: json['totalXP'] ?? 0,
      level: json['level'] ?? 1,
      earnedBadgeIDs: Map<String, String>.from(json['earnedBadgeIDs'] ?? {}),
    );
  }
}

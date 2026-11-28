import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wellness_app/models/wellness_entry.dart';
import 'package:wellness_app/services/export_service.dart';
import 'package:wellness_app/services/timer_service.dart';
import 'package:wellness_app/services/wellness_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    _resetStore();
  });

  group('QA: onboarding and profile', () {
    test('completeOnboarding stores profile and custom goals', () {
      final store = WellnessStore.shared;

      store.completeOnboarding(
        name: 'Maya',
        emoji: ':)',
        goal: 'Better Sleep',
        newGoals: WellnessGoals(
          dailyFocusMinutes: 90,
          dailySleepMinutes: 540,
          dailyExerciseMinutes: 45,
        ),
      );

      expect(store.hasCompletedOnboarding, isTrue);
      expect(store.profileName, 'Maya');
      expect(store.profileEmoji, ':)');
      expect(store.primaryGoal, 'Better Sleep');
      expect(store.goals.dailySleepMinutes, 540);
      expect(store.goals.dailyExerciseMinutes, 45);
    });
  });

  group('QA: daily tracking workflows', () {
    test('quick updates recalculate wellness score', () {
      final store = WellnessStore.shared;

      store.updateToday(
        focus: 120,
        meditation: 10,
        sleepMinutes: 480,
        screen: 120,
        exercise: 30,
        meals: 3,
      );

      expect(store.today.focusMinutes, 120);
      expect(store.today.sleepMinutes, 480);
      expect(store.today.exerciseMinutes, 30);
      expect(store.today.mealsLogged, 3);
      expect(store.today.wellnessScore, 100);
    });

    test('meal add and remove keeps calories macros and eating window in sync',
        () {
      final store = WellnessStore.shared;
      final breakfast = MealEntry(
        id: 'meal-1',
        name: 'Breakfast',
        time: '08:30',
        calories: 400,
        proteinG: 25,
        carbsG: 45,
        fatG: 12,
      );
      final lunch = MealEntry(
        id: 'meal-2',
        name: 'Lunch',
        time: '13:15',
        calories: 650,
        proteinG: 35,
        carbsG: 70,
        fatG: 20,
      );

      store.addMeal(lunch);
      store.addMeal(breakfast);

      expect(store.today.mealsLogged, 2);
      expect(store.today.caloriesLogged, 1050);
      expect(store.today.proteinG, 60);
      expect(store.today.carbsG, 115);
      expect(store.today.fatG, 32);
      expect(store.today.firstMealTime, '08:30');
      expect(store.today.lastMealTime, '13:15');

      store.removeMeal('meal-1');

      expect(store.today.mealsLogged, 1);
      expect(store.today.caloriesLogged, 650);
      expect(store.today.firstMealTime, '13:15');
      expect(store.today.lastMealTime, '13:15');
    });

    test('hydration progress follows the configured water target', () {
      final store = WellnessStore.shared;

      store.addWater(500);
      store.addWater(750);

      expect(store.today.waterMl, 1250);
      expect(store.waterProgress(), 0.5);
    });
  });

  group('QA: exercise and plans', () {
    test('exercise sessions update totals and personal records', () {
      final store = WellnessStore.shared;

      store.addExerciseSession(ExerciseSession(
        id: 'run-1',
        type: 'Run',
        durationMin: 20,
        calories: 180,
        time: '07:00',
      ));
      store.addExerciseSession(ExerciseSession(
        id: 'run-2',
        type: 'Run',
        durationMin: 35,
        calories: 260,
        time: '18:00',
      ));

      expect(store.today.exerciseMinutes, 55);
      expect(store.today.exerciseCalories, 440);
      expect(store.today.exerciseType, 'Run');
      expect(store.personalRecords['Run']?.longestDurationMin, 35);
      expect(store.personalRecords['Run']?.mostCalories, 260);
      expect(store.isNewPR('Run', 30, 200), isFalse);
      expect(store.isNewPR('Run', 40, 200), isTrue);
    });

    test('workout plan can be stored and days marked complete', () {
      final store = WellnessStore.shared;

      store.setWorkoutPlan([
        WorkoutPlanDay(day: 'Monday', workoutType: 'Strength', durationMin: 45),
        WorkoutPlanDay(day: 'Tuesday', workoutType: 'Rest', durationMin: 0),
      ]);
      store.markWorkoutPlanDayCompleted(0);
      store.markWorkoutPlanDayCompleted(99);

      expect(store.currentWorkoutPlan, hasLength(2));
      expect(store.currentWorkoutPlan.first.completed, isTrue);
      expect(store.currentWorkoutPlan.last.completed, isFalse);
    });
  });

  group('QA: sleep and recovery', () {
    test('sleep debt is based on the last seven days against the sleep goal',
        () {
      final store = WellnessStore.shared;
      final fmt = DateFormat('yyyy-MM-dd');
      for (int i = 0; i < 7; i++) {
        store.history.add(DailyWellnessEntry(
          date: fmt.format(DateTime.now().subtract(Duration(days: i))),
          sleepMinutes: 420,
        ));
      }

      expect(store.sleepDebtMinutes(), 420);
    });

    test(
        'chronotype identifies an early sleep midpoint after seven logged days',
        () {
      final store = WellnessStore.shared;
      final fmt = DateFormat('yyyy-MM-dd');
      for (int i = 0; i < 7; i++) {
        store.history.add(DailyWellnessEntry(
          date: fmt.format(DateTime.now().subtract(Duration(days: i))),
          sleepMinutes: 480,
          bedTimeStr: '21:00',
          wakeTimeStr: '05:00',
        ));
      }

      expect(store.chronotype, 'Early Bird');
    });

    test('suggestedBedtime uses average logged sleep and wake goal', () {
      final store = WellnessStore.shared;
      final fmt = DateFormat('yyyy-MM-dd');
      store.goals = WellnessGoals(wakeHour: 7, wakeMinute: 30);
      store.history.add(DailyWellnessEntry(
        date: fmt.format(DateTime.now()),
        sleepMinutes: 450,
      ));

      expect(store.suggestedBedtime(), '12:00 AM');
    });
  });

  group('QA: screen, stress, health, and reports', () {
    test('detox challenge check-in counts once per day and completes at target',
        () {
      final store = WellnessStore.shared;
      store.enrollDetoxChallenge(DetoxChallenge(
        id: 'detox-1',
        title: 'No phone at dinner',
        targetDays: 1,
        startDateIso: DateTime.now().toIso8601String(),
      ));

      store.checkInDetoxChallenge('detox-1');
      store.checkInDetoxChallenge('detox-1');

      expect(store.detoxChallenges.first.currentStreak, 1);
      expect(store.detoxChallenges.first.completed, isTrue);
    });

    test('stress logging updates today and recent stress filters old entries',
        () {
      final store = WellnessStore.shared;
      store.stressLog.add(StressEntry(
        id: 'old',
        level: 8,
        timestamp:
            DateTime.now().subtract(const Duration(days: 10)).toIso8601String(),
      ));

      store.logStress(4, 'Client deadline');

      expect(store.today.stressLevel, 4);
      expect(store.today.stressNote, 'Client deadline');
      expect(store.recentStress, hasLength(1));
      expect(store.recentStress.first.note, 'Client deadline');
    });

    test('appointments can be added, completed, and removed', () {
      final store = WellnessStore.shared;
      final appointment = DoctorAppointment(
        id: 'apt-1',
        doctorName: 'Dr Rao',
        type: 'Dental',
        dateTimeIso:
            DateTime.now().add(const Duration(days: 3)).toIso8601String(),
      );

      store.addAppointment(appointment);
      store.markAppointmentCompleted('apt-1');

      expect(store.appointments.single.completed, isTrue);

      store.removeAppointment('apt-1');

      expect(store.appointments, isEmpty);
    });

    test('health reports preserve lab values and normal-range flags', () {
      final report = HealthReport(
        id: 'report-1',
        type: 'Blood Test',
        dateIso: '2026-06-05',
        aiSummary: 'CBC reviewed',
        labValues: [
          LabValue(
            name: 'Hemoglobin',
            value: 14.2,
            unit: 'g/dL',
            dateIso: '2026-06-05',
            refMin: 12,
            refMax: 17.5,
          ),
          LabValue(
            name: 'Vitamin D',
            value: 12,
            unit: 'ng/mL',
            dateIso: '2026-06-05',
            refMin: 30,
          ),
        ],
      );

      final restored = HealthReport.fromJson(report.toJson());

      expect(restored.labValues.first.isNormal, isTrue);
      expect(restored.labValues.last.isNormal, isFalse);
      expect(restored.aiSummary, 'CBC reviewed');
    });

    test('export stats summarize tracked history without file IO', () {
      final store = WellnessStore.shared;
      store.history.addAll([
        DailyWellnessEntry(
          date: '2026-06-04',
          wellnessScore: 70,
          focusMinutes: 60,
          exerciseMinutes: 30,
          sleepMinutes: 420,
          mealsLogged: 2,
        ),
        DailyWellnessEntry(
          date: '2026-06-05',
          wellnessScore: 90,
          focusMinutes: 120,
          exerciseMinutes: 45,
          sleepMinutes: 480,
          mealsLogged: 3,
        ),
      ]);

      final stats = ExportService.getStats();

      expect(stats['totalDays'], 2);
      expect(stats['avgScore'], 80);
      expect(stats['bestScore'], 90);
      expect(stats['totalFocus'], 180);
      expect(stats['totalExercise'], 75);
      expect(stats['totalSleep'], 900);
      expect(stats['totalMeals'], 5);
    });
  });

  group('QA: mood, gamification, timer, and subscription', () {
    test('mood correlation averages wellness scores by mood', () {
      final store = WellnessStore.shared;
      store.history.addAll([
        DailyWellnessEntry(
            date: '2026-06-03', mood: 'Happy', wellnessScore: 80),
        DailyWellnessEntry(
            date: '2026-06-04', mood: 'Happy', wellnessScore: 90),
        DailyWellnessEntry(
            date: '2026-06-05', mood: 'Tired', wellnessScore: 50),
      ]);

      expect(store.moodCorrelation(), {'Happy': 85, 'Tired': 50});
    });

    test('XP awards can level up gamification state', () {
      final store = WellnessStore.shared;

      store.awardXP(260, 'qa');

      expect(store.gamification.totalXP, 260);
      expect(store.gamification.level, 3);
      expect(store.gamification.levelTitle, 'Beginner');
    });

    test('timer settings, labels, display, and flow score work', () {
      final timer = TimerService.shared;

      timer.stop();
      timer.applySettings(
        workMin: 50,
        shortBreakMin: 7,
        longBreakMin: 20,
        sessionsBeforeLong: 3,
      );
      timer.remainingSeconds = 65;
      timer.logDistraction();
      timer.logDistraction();

      expect(timer.workMin, 50);
      expect(timer.shortBreakMin, 7);
      expect(timer.longBreakMin, 20);
      expect(timer.sessionsBeforeLong, 3);
      expect(timer.phaseLabel, 'Ready');
      expect(timer.timeDisplay, '01:05');
      expect(timer.flowScore, 8);
    });
  });
}

void _resetStore() {
  final store = WellnessStore.shared;
  store.history.clear();
  store.goals = WellnessGoals();
  store.gamification = GamificationState();
  store.hasCompletedOnboarding = false;
  store.profileName = '';
  store.profileEmoji = ':)';
  store.primaryGoal = 'Balance';
  store.stressLog.clear();
  store.appointments.clear();
  store.detoxChallenges.clear();
  store.personalRecords.clear();
  store.healthReports.clear();
  store.currentWorkoutPlan.clear();
  store.lastDailyBriefing = '';
  store.lastBriefingDate = '';
}

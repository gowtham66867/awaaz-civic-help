import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wellness_app/models/wellness_entry.dart';
import 'package:wellness_app/services/timer_service.dart';
import 'package:wellness_app/services/wellness_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('WellnessStore', () {
    test('singleton instance works', () {
      final store1 = WellnessStore.shared;
      final store2 = WellnessStore.shared;
      expect(identical(store1, store2), isTrue);
    });

    test('computeWellnessScore gives screen bonus for zero screen time', () {
      final store = WellnessStore.shared;
      final entry = DailyWellnessEntry(date: '2025-05-25');
      // Zero screen time is below max, so gets full 20 screen points
      expect(store.computeWellnessScore(entry), 20);
    });

    test('computeWellnessScore caps at 100', () {
      final store = WellnessStore.shared;
      final entry = DailyWellnessEntry(
        date: '2025-05-25',
        focusMinutes: 500,
        sleepMinutes: 1000,
        exerciseMinutes: 200,
        meditationMinutes: 100,
        screenMinutes: 10,
        mealsLogged: 10,
      );
      expect(store.computeWellnessScore(entry), lessThanOrEqualTo(100));
    });

    test('computeWellnessScore respects goal ratios', () {
      final store = WellnessStore.shared;
      final entry = DailyWellnessEntry(
        date: '2025-05-25',
        focusMinutes: 120,
        sleepMinutes: 480,
        exerciseMinutes: 30,
        meditationMinutes: 10,
        screenMinutes: 240,
        mealsLogged: 3,
      );
      final score = store.computeWellnessScore(entry);
      expect(score, greaterThan(80));
    });

    test('focusProgress returns 0 for zero goal', () {
      final store = WellnessStore.shared;
      store.goals = WellnessGoals(dailyFocusMinutes: 0);
      expect(store.focusProgress(), 0.0);
      store.goals = WellnessGoals(); // reset
    });

    test('sleepProgress returns 0 for zero goal', () {
      final store = WellnessStore.shared;
      store.goals = WellnessGoals(dailySleepMinutes: 0);
      expect(store.sleepProgress(), 0.0);
      store.goals = WellnessGoals(); // reset
    });

    test('exerciseProgress returns 0 for zero goal', () {
      final store = WellnessStore.shared;
      store.goals = WellnessGoals(dailyExerciseMinutes: 0);
      expect(store.exerciseProgress(), 0.0);
      store.goals = WellnessGoals(); // reset
    });

    test('nutritionProgress returns 0 for zero meals', () {
      final store = WellnessStore.shared;
      expect(store.nutritionProgress(), 0.0);
    });

    test('currentStreak is 0 when no history', () {
      final store = WellnessStore.shared;
      store.history.clear();
      expect(store.currentStreak, 0);
    });

    test('lastSevenDays returns 7 entries', () {
      final store = WellnessStore.shared;
      expect(store.lastSevenDays.length, 7);
    });

    test('weeklyAvgWellnessScore returns 0 with no data', () {
      final store = WellnessStore.shared;
      store.history.clear();
      expect(store.weeklyAvgWellnessScore, 0);
    });

    test('readinessFor returns Ready for strong recovery signals', () {
      final store = WellnessStore.shared;
      store.goals = WellnessGoals();
      final entry = DailyWellnessEntry(
        date: '2026-06-05',
        sleepMinutes: 480,
        stressLevel: 2,
        screenMinutes: 120,
        exerciseMinutes: 30,
        mood: 'Happy',
      );

      final readiness = store.readinessFor(entry);

      expect(readiness.score, greaterThanOrEqualTo(80));
      expect(readiness.status, 'Ready');
      expect(readiness.recommendation, contains('deep work'));
      expect(readiness.factors, contains('Sleep is close to target'));
    });

    test('readinessFor recommends rest when sleep and stress are poor', () {
      final store = WellnessStore.shared;
      store.goals = WellnessGoals();
      final entry = DailyWellnessEntry(
        date: '2026-06-05',
        sleepMinutes: 240,
        stressLevel: 9,
        screenMinutes: 360,
        mood: 'Anxious',
      );

      final readiness = store.readinessFor(entry);

      expect(readiness.score, lessThan(40));
      expect(readiness.status, 'Rest');
      expect(readiness.recommendation, contains('Scale back'));
      expect(readiness.factors, contains('Sleep is well below target'));
    });
  });

  group('GamificationState advanced', () {
    test('level up occurs at correct XP', () {
      final gam = GamificationState();
      // Level 2 needs 100 XP
      expect(gam.xpNeededForLevel(2), 100);
      // Level 3 needs 100 + 150 = 250
      expect(gam.xpNeededForLevel(3), 250);
    });

    test('levelTitle changes with level', () {
      final gam = GamificationState(level: 5);
      expect(gam.levelTitle, 'Explorer');

      final gam2 = GamificationState(level: 10);
      expect(gam2.levelTitle, 'Achiever');

      final gam3 = GamificationState(level: 15);
      expect(gam3.levelTitle, 'Master');

      final gam4 = GamificationState(level: 20);
      expect(gam4.levelTitle, 'Sage');

      final gam5 = GamificationState(level: 25);
      expect(gam5.levelTitle, 'Legend');
    });
  });

  group('TimerService', () {
    test('loads persisted focus session history', () async {
      SharedPreferences.setMockInitialValues({
        'focusSessionHistory': '''
[
  {
    "id": "session-1",
    "dateIso": "2026-06-02T08:00:00.000",
    "durationMin": 25,
    "distractionCount": 2,
    "flowScore": 8,
    "isMeditation": false
  }
]
''',
      });

      await TimerService.shared.loadSettings();

      expect(TimerService.shared.sessionHistory, hasLength(1));
      expect(TimerService.shared.sessionHistory.first.id, 'session-1');
      expect(TimerService.shared.sessionHistory.first.durationMin, 25);
      expect(TimerService.shared.sessionHistory.first.flowScore, 8);
    });
  });
}

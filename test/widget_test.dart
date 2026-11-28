import 'package:flutter_test/flutter_test.dart';
import 'package:wellness_app/models/wellness_entry.dart';

void main() {
  group('DailyWellnessEntry', () {
    test('initializes with zero values', () {
      final entry = DailyWellnessEntry(date: '2025-05-24');
      expect(entry.focusMinutes, 0);
      expect(entry.sleepMinutes, 0);
      expect(entry.exerciseMinutes, 0);
      expect(entry.meditationMinutes, 0);
      expect(entry.screenMinutes, 0);
      expect(entry.caloriesLogged, 0);
      expect(entry.mealsLogged, 0);
    });

    test('wellness score is 0 for empty entry', () {
      final entry = DailyWellnessEntry(date: '2025-05-24');
      expect(entry.wellnessScore, 0);
    });

    test('wellness score stores provided value', () {
      final entry = DailyWellnessEntry(
        date: '2025-05-24',
        focusMinutes: 120,
        sleepMinutes: 480,
        exerciseMinutes: 30,
        meditationMinutes: 15,
        screenMinutes: 100,
        caloriesLogged: 2000,
        mealsLogged: 3,
        wellnessScore: 85,
      );
      expect(entry.wellnessScore, 85);
    });

    test('JSON serialization roundtrip', () {
      final entry = DailyWellnessEntry(
        date: '2025-05-24',
        focusMinutes: 60,
        sleepMinutes: 420,
        exerciseMinutes: 45,
      );
      final json = entry.toJson();
      final restored = DailyWellnessEntry.fromJson(json);
      expect(restored.date, entry.date);
      expect(restored.focusMinutes, entry.focusMinutes);
      expect(restored.sleepMinutes, entry.sleepMinutes);
      expect(restored.exerciseMinutes, entry.exerciseMinutes);
    });
  });

  group('WellnessGoals', () {
    test('initializes with defaults', () {
      final goals = WellnessGoals();
      expect(goals.dailyFocusMinutes, 120);
      expect(goals.dailySleepMinutes, 480);
      expect(goals.maxScreenMinutes, 240);
      expect(goals.dailyExerciseMinutes, 30);
    });

    test('JSON serialization roundtrip', () {
      final goals =
          WellnessGoals(dailyFocusMinutes: 90, dailySleepMinutes: 540);
      final json = goals.toJson();
      final restored = WellnessGoals.fromJson(json);
      expect(restored.dailyFocusMinutes, 90);
      expect(restored.dailySleepMinutes, 540);
    });
  });

  group('GamificationState', () {
    test('initializes at level 1', () {
      final gam = GamificationState();
      expect(gam.level, 1);
      expect(gam.totalXP, 0);
      expect(gam.earnedBadgeIDs, isEmpty);
    });

    test('level title returns correct value', () {
      final gam = GamificationState();
      expect(gam.levelTitle, 'Beginner');
    });

    test('levelProgress is 0 at start', () {
      final gam = GamificationState();
      expect(gam.levelProgress, 0.0);
    });
  });
}

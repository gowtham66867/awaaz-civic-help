import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wellness_app/models/foundation_entry.dart';
import 'package:wellness_app/models/wellness_entry.dart';
import 'package:wellness_app/services/foundation_store.dart';
import 'package:wellness_app/services/wellness_store.dart';
import 'package:wellness_app/screens/foundations_screen.dart';
import 'package:wellness_app/services/step_sync_service.dart';

class FakeStepSync extends StepSyncService {
  FakeStepSync(this.value);
  final int? value;
  @override
  bool get supported => true;
  @override
  Future<StepSnapshot> readToday() async {
    if (value == null) {
      throw StateError('No step total is available. Existing count kept.');
    }
    return StepSnapshot(value!, 'Health Connect', DateTime.now());
  }
}

void main() {
  final now = DateTime(2026, 11, 27, 12);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test(
      'plate defaults are food weights, raw vegetables or fruit, not macro protein',
      () async {
    final f = FoundationStore(clock: () => now);
    await f.load();
    expect(f.plateTemplate, defaultPlate);
    expect(plateLabels['rawProduce'], 'Raw vegetables / fruit');
    await f.addPlate(Map.of(defaultPlate));
    expect(f.today.plates.single.totalGrams, 700);
    expect(f.proteinTarget(70), 70);
    expect(f.proteinTarget(null), isNull);
  });
  test('plate, step source, goals and micronutrients survive restart',
      () async {
    final first = FoundationStore(clock: () => now);
    await first.load();
    await first.addPlate(Map.of(defaultPlate));
    await first.setSteps(8500, source: 'Health Connect', observedAt: now);
    await first.setSteps(9000, source: 'Health Connect', observedAt: now);
    await first.setNutrient('Fiber', 24);
    await first.setNutrient('Vitamin B12', 2.4);
    await first.setGoals(10000, 2, 1);
    final restored = FoundationStore(clock: () => now);
    await restored.load();
    expect(restored.today.steps, 9000,
        reason: 'Sync replaces totals, never adds them');
    expect(restored.today.stepsSource, 'Health Connect');
    expect(restored.today.plates.single.grams, defaultPlate);
    expect(restored.today.nutrients['Vitamin B12'], 2.4);
    expect(restored.strengthGoal, 2);
    await restored.clearSteps();
    await restored.removePlate(restored.today.plates.single.id);
    final deleted = FoundationStore(clock: () => now);
    await deleted.load();
    expect(deleted.today.steps, isNull);
    expect(deleted.today.plates, isEmpty);
  });
  test('unknown stays unknown; invalid values never replace saved data',
      () async {
    final f = FoundationStore(clock: () => now);
    await f.load();
    expect(f.today.steps, isNull);
    expect(f.today.nutrients.containsKey('Fiber'), isFalse);
    await f.setSteps(0);
    expect(f.today.steps, 0);
    expect(() => f.setSteps(-1), throwsArgumentError);
    expect(
        () => f.setSteps(30, observedAt: now.subtract(const Duration(days: 1))),
        throwsArgumentError);
    expect(() => f.addPlate({...defaultPlate, 'proteinFood': -10}),
        throwsArgumentError);
    expect(() => f.setNutrient('Vitamin D', double.nan), throwsArgumentError);
    expect(() => FoundationStore.sleepStageTotal(300, -1, 60),
        throwsArgumentError);
    expect(() => FoundationStore.sleepStageTotal(1000, 400, 100),
        throwsArgumentError);
    expect(FoundationStore.sleepStageTotal(300, 90, 60), 450);
    expect(f.today.steps, 0);
  });
  test('new local day has no inherited steps or nutrient totals', () async {
    var date = now;
    final f = FoundationStore(clock: () => date);
    await f.load();
    await f.setSteps(10000);
    await f.setNutrient('Fiber', 20);
    date = now.add(const Duration(days: 1));
    expect(f.today.steps, isNull);
    expect(f.today.nutrients, isEmpty);
    expect(f.days.length, 2);
    expect(() => f.setSteps(999, observedAt: now), throwsArgumentError);
  });
  test('weekly strength counts only logged sessions this week through today',
      () {
    final f = FoundationStore(clock: () => now);
    ExerciseSession session(String type) => ExerciseSession(
        id: type, type: type, durationMin: 30, calories: 0, time: '10:00');
    final history = [
      DailyWellnessEntry(
          date: '2026-11-22', exerciseSessions: [session('Strength')]),
      DailyWellnessEntry(
          date: '2026-11-23', exerciseSessions: [session('Strength')]),
      DailyWellnessEntry(date: '2026-11-27', exerciseSessions: [
        session('Weight training'),
        session('Sport: Tennis')
      ]),
      DailyWellnessEntry(
          date: '2026-11-28', exerciseSessions: [session('Strength')])
    ];
    expect(f.strengthSessionsThisWeek(history), 2);
  });

  test('deleting a workout updates totals and the affected personal record',
      () async {
    final w = WellnessStore.shared;
    w.history = [];
    w.personalRecords = {};
    for (final item in [('one', 30), ('two', 60)]) {
      w.addExerciseSession(ExerciseSession(
          id: item.$1,
          type: 'Strength',
          durationMin: item.$2,
          calories: 0,
          time: '10:00'));
    }
    expect(w.today.exerciseMinutes, 90);
    expect(w.personalRecords['Strength']!.longestDurationMin, 60);
    w.removeExerciseSession('two');
    expect(w.today.exerciseMinutes, 30);
    expect(w.personalRecords['Strength']!.longestDurationMin, 30);
    w.removeExerciseSession('one');
    expect(w.today.exerciseMinutes, 0);
    expect(w.personalRecords.containsKey('Strength'), isFalse);
    await w.save();
    await w.saveExtended();
    await w.load();
    expect(w.today.exerciseSessions, isEmpty);
  });

  for (final imported in [6000, null]) {
    testWidgets('step sync preserves or replaces manual total: $imported',
        (tester) async {
      final f = FoundationStore();
      await f.load();
      await f.setSteps(5000);
      WellnessStore.shared.history = [];
      await tester.pumpWidget(MaterialApp(
          home: FoundationsScreen(
              initialIndex: 1, store: f, sync: FakeStepSync(imported))));
      await tester.pumpAndSettle();
      for (var i = 0; i < 2; i++) {
        await tester.ensureVisible(find.text('Sync Steps'));
        await tester.tap(find.text('Sync Steps'));
        await tester.pumpAndSettle();
        expect(find.text("Read Today's Steps?"), findsOneWidget);
        await tester.tap(find.text('Continue'));
        await tester.pumpAndSettle();
      }
      expect(f.today.steps, imported ?? 5000);
      expect(
          f.today.stepsSource, imported == null ? 'Manual' : 'Health Connect');
      expect(tester.takeException(), isNull);
    });
  }

  for (final width in [320.0, 1200.0]) {
    testWidgets('foundations log and tabs fit width $width', (tester) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final w = WellnessStore.shared;
      w.history = [];
      w.healthWeightKg = '70';
      w.goals = WellnessGoals();
      final f = FoundationStore();
      await tester.pumpWidget(MaterialApp(home: FoundationsScreen(store: f)));
      await tester.pumpAndSettle();
      void checkLayout(String step) {
        final error = tester.takeException();
        if (error is FlutterError) {
          debugPrint(
              '$step: ${error.diagnostics.map((d) => d.toStringDeep()).join('\n')}');
        }
        expect(error, isNull, reason: step);
      }

      checkLayout('Initial diet page');
      expect(find.text('Daily Foundations'), findsOneWidget);
      await tester.ensureVisible(find.text('Log Plate'));
      await tester.tap(find.text('Log Plate'));
      await tester.pumpAndSettle();
      expect(f.today.plates.length, 1);
      checkLayout('Plate logged');
      await tester.tap(find.text('Activity', skipOffstage: false).first);
      await tester.pumpAndSettle();
      expect(find.text('Not logged / 10000 step goal'), findsOneWidget);
      checkLayout('Activity');
      await tester.ensureVisible(find.text('Sleep').first);
      await tester.tap(find.text('Sleep').first);
      await tester.pumpAndSettle();
      expect(find.text('Sleep stages not logged.'), findsOneWidget);
      checkLayout('Sleep');
      await tester.ensureVisible(find.text('Nutrition').first);
      await tester.tap(find.text('Nutrition').first);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Apply Protein Target'));
      await tester.tap(find.text('Apply Protein Target'));
      await tester.pumpAndSettle();
      expect(w.goals.dailyProteinG, 70);
      w.healthWeightKg = '';
      await w.load();
      expect(double.parse(w.healthWeightKg), 70);
      expect(w.goals.dailyProteinG, 70);
      checkLayout('Nutrition');
      await tester.ensureVisible(find.text('Mind').first);
      await tester.tap(find.text('Mind').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save Meditation'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save Meditation'));
      await tester.pumpAndSettle();
      expect(w.today.meditationMinutes, 10);
      checkLayout('Mind');
      await tester.ensureVisible(find.text('Community').first);
      await tester.tap(find.text('Community').first);
      await tester.pumpAndSettle();
      expect(find.text('Together we grow stronger'), findsOneWidget);
      expect(find.textContaining('Access is not available or being sold yet'),
          findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}

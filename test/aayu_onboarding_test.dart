import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wellness_app/models/wellness_entry.dart';
import 'package:wellness_app/screens/onboarding_screen.dart';
import 'package:wellness_app/services/wellness_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    _resetStore();
  });

  testWidgets('Aayu speaks first and sign-up is hidden before exchange 8',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: OnboardingScreen()));
    await _waitForBot(tester);

    expect(find.text('Aayu'), findsOneWidget);
    expect(find.textContaining("I'm Aayu"), findsOneWidget);
    expect(find.text('Continue with Google'), findsNothing);

    await tester.enterText(find.byType(TextField), 'Maya');
    await tester.tap(find.byIcon(Icons.send_rounded));
    await _waitForBot(tester);

    expect(find.textContaining('Nice to meet you, Maya'), findsOneWidget);
    expect(find.text('Continue with Google'), findsNothing);
    expect(
        find.widgetWithText(OutlinedButton, 'Type 2 diabetes'), findsOneWidget);
  });

  testWidgets('Aayu completes all 8 exchanges and saves program profile',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: OnboardingScreen()));
    await _waitForBot(tester);

    await tester.enterText(find.byType(TextField), 'Maya');
    await tester.tap(find.byIcon(Icons.send_rounded));
    await _waitForBot(tester);

    await _tapChip(tester, 'Type 2 diabetes');
    await _waitForBot(tester);

    await _tapChip(tester, '1 - 3 years');
    await _waitForBot(tester);

    await _tapChip(tester, '7% - 9%');
    await _waitForBot(tester);

    await _tapChip(tester, 'Diet changes');
    await _tapChip(tester, 'Medication');
    await _tapChip(tester, 'Done');
    await _waitForBot(tester);

    await _tapChip(tester, '30 minutes');
    await _waitForBot(tester);

    await _tapChip(tester, 'HbA1c below 7%');
    await _waitForBot(tester);

    expect(find.text('Health profile'), findsOneWidget);
    expect(find.text('Continue with Google'), findsOneWidget);

    await tester.ensureVisible(find.text('Continue with Google'));
    await tester.tap(find.text('Continue with Google'));
    await tester.pump();

    final store = WellnessStore.shared;
    expect(store.hasCompletedOnboarding, isTrue);
    expect(store.profileName, 'Maya');
    expect(store.aayuCondition, 'diabetes');
    expect(store.aayuDuration, 'established');
    expect(store.aayuBaseline, '7% - 9%');
    expect(store.aayuTried, containsAll(['Diet changes', 'Medication']));
    expect(store.aayuCommitmentMinutes, 30);
    expect(store.aayuGoal, 'hba1c_below_7');
    expect(store.programWeek, 1);
    expect(store.programDay, 1);
    expect(store.programStartDate, isNotEmpty);
  });
}

Future<void> _waitForBot(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 50));
  await tester.pump(const Duration(milliseconds: 1500));
  await tester.pump(const Duration(milliseconds: 500));
}

Future<void> _tapChip(WidgetTester tester, String label) async {
  final finder = find.byKey(Key('aayu_chip_$label'));
  final scrollable = find.byType(Scrollable).first;
  await tester.drag(scrollable, const Offset(0, -500));
  await tester.pump(const Duration(milliseconds: 300));
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pump(const Duration(milliseconds: 100));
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
  store.aayuCondition = null;
  store.aayuDuration = null;
  store.aayuBaseline = null;
  store.aayuTried = [];
  store.aayuCommitmentMinutes = null;
  store.aayuGoal = null;
  store.programWeek = 1;
  store.programDay = 1;
  store.programStartDate = '';
}

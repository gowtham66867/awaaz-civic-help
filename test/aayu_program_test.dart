import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wellness_app/models/wellness_entry.dart';
import 'package:wellness_app/services/aayu_program_service.dart';
import 'package:wellness_app/services/wellness_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    final store = WellnessStore.shared;
    store.history.clear();
    store.goals = WellnessGoals();
    store.profileName = 'Maya';
    store.aayuCondition = null;
    store.aayuBaseline = null;
    store.aayuCommitmentMinutes = null;
    store.programWeek = 1;
    store.programDay = 1;
    store.programStartDate = '';
  });

  test('todayPlan creates a diabetes reversal checklist from onboarding data',
      () {
    final store = WellnessStore.shared;
    store.aayuCondition = 'diabetes';
    store.aayuBaseline = '7% - 9%';
    store.aayuCommitmentMinutes = 30;

    final plan = AayuProgramService.todayPlan(store);

    expect(plan.conditionLabel, 'type 2 diabetes');
    expect(plan.title, 'Week 1, Day 1');
    expect(plan.focus, contains('7% - 9%'));
    expect(plan.checklist, hasLength(3));
    expect(plan.checklist.join(' '), contains('glucose'));
    expect(plan.checklist.join(' '), contains('30 minutes'));
  });

  test('coachReply answers plan questions with the current program task', () {
    final store = WellnessStore.shared;
    store.aayuCondition = 'pcos';
    store.aayuCommitmentMinutes = 15;

    final reply = AayuProgramService.coachReply(
      store: store,
      userMessage: 'What is my plan today?',
    );

    expect(reply, contains('Week 1, Day 1'));
    expect(reply, contains('Reduce insulin resistance'));
    expect(reply, contains('Track cycle status'));
  });

  test('coachReply gives condition-specific nutrition guidance', () {
    final store = WellnessStore.shared;
    store.aayuCondition = 'diabetes';

    final reply = AayuProgramService.coachReply(
      store: store,
      userMessage: 'What should I eat for dinner?',
    );

    expect(reply, contains('protein'));
    expect(reply, contains('fiber'));
    expect(reply, contains('short walk'));
  });

  test('coachReply escalates urgent medical risk instead of coaching', () {
    final reply = AayuProgramService.coachReply(
      store: WellnessStore.shared,
      userMessage: 'I have chest pain and I cannot breathe',
    );

    expect(reply, contains('urgent symptoms'));
    expect(reply, contains('emergency care'));
  });
}

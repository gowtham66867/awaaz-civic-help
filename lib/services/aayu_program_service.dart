import 'wellness_store.dart';

class AayuProgramDay {
  const AayuProgramDay({
    required this.conditionLabel,
    required this.title,
    required this.focus,
    required this.checklist,
    required this.coachMessage,
  });

  final String conditionLabel;
  final String title;
  final String focus;
  final List<String> checklist;
  final String coachMessage;
}

class AayuProgramService {
  const AayuProgramService._();

  static AayuProgramDay todayPlan(WellnessStore store) {
    final label = conditionLabel(store.aayuCondition);
    final commitment = store.aayuCommitmentMinutes ?? 15;
    final baseline = store.aayuBaseline;

    switch (store.aayuCondition) {
      case 'diabetes':
        return AayuProgramDay(
          conditionLabel: label,
          title: 'Week ${store.programWeek}, Day ${store.programDay}',
          focus: baseline == null
              ? 'Build your glucose baseline'
              : 'Stabilize post-meal glucose from $baseline',
          checklist: [
            'Log fasting or latest glucose/HbA1c context',
            'Take a 10-minute walk after your largest meal',
            'Do $commitment minutes of low-glycemic meal planning',
          ],
          coachMessage:
              'Today is about lowering glucose spikes, not perfection. Start with one meal and one short walk.',
        );
      case 'pcos':
        return AayuProgramDay(
          conditionLabel: label,
          title: 'Week ${store.programWeek}, Day ${store.programDay}',
          focus: 'Reduce insulin resistance and symptom load',
          checklist: [
            'Track cycle status and energy level',
            'Add protein to your first meal',
            'Complete $commitment minutes of strength or mobility work',
          ],
          coachMessage:
              'PCOS progress is built through rhythm. We will track cycle, energy, food, and movement together.',
        );
      case 'thyroid':
        return AayuProgramDay(
          conditionLabel: label,
          title: 'Week ${store.programWeek}, Day ${store.programDay}',
          focus: 'Support energy, sleep, and thyroid routine consistency',
          checklist: [
            'Log medication/supplement timing if relevant',
            'Track energy and sleep quality',
            'Do $commitment minutes of gentle movement',
          ],
          coachMessage:
              'For thyroid health, consistency matters. We will watch energy, recovery, and routines closely.',
        );
      case 'weight':
        return AayuProgramDay(
          conditionLabel: label,
          title: 'Week ${store.programWeek}, Day ${store.programDay}',
          focus: 'Create a simple calorie-awareness loop',
          checklist: [
            'Log your first meal with calories or a photo',
            'Drink water before one snack or meal',
            'Complete $commitment minutes of movement',
          ],
          coachMessage:
              'Weight loss PMF starts with effortless logging. Today, capture just enough data to learn from it.',
        );
      default:
        return AayuProgramDay(
          conditionLabel: label,
          title: 'Week ${store.programWeek}, Day ${store.programDay}',
          focus: 'Build your daily wellness baseline',
          checklist: [
            'Log sleep, mood, and stress',
            'Complete $commitment minutes of guided action',
            'Review your readiness score tonight',
          ],
          coachMessage:
              'We will keep this practical: one check-in, one healthy action, one review.',
        );
    }
  }

  static String coachReply({
    required WellnessStore store,
    required String userMessage,
  }) {
    final text = userMessage.toLowerCase();
    final plan = todayPlan(store);
    final readiness = store.todayReadiness;

    if (_mentionsRisk(text)) {
      return 'I can help with habits and tracking, but urgent symptoms need a clinician. If you have chest pain, fainting, severe breathlessness, very high/low glucose symptoms, or thoughts of self-harm, seek emergency care now.';
    }

    if (text.contains('today') || text.contains('plan')) {
      return '${plan.title}: ${plan.focus}. Start with: ${plan.checklist.first}.';
    }

    if (text.contains('food') ||
        text.contains('meal') ||
        text.contains('eat') ||
        text.contains('diet')) {
      return switch (store.aayuCondition) {
        'diabetes' =>
          'For diabetes, build the plate around protein, fiber, and slower carbs. After the meal, a short walk is your highest-leverage action.',
        'pcos' =>
          'For PCOS, prioritize protein at breakfast and avoid long gaps that trigger cravings. Log the meal so we can spot patterns.',
        'thyroid' =>
          'For thyroid support, keep meals regular and watch energy after eating. If medication timing applies, follow your clinician guidance.',
        _ =>
          'Keep food logging friction low: capture the meal, estimate portions, and move on. The pattern matters more than perfect numbers.',
      };
    }

    if (text.contains('stress') ||
        text.contains('anxious') ||
        text.contains('tired')) {
      return 'Your readiness is ${readiness.status} at ${readiness.score}/100. Do a 2-minute breathing reset, drink water, and choose the lightest useful action from today’s checklist.';
    }

    return '${plan.coachMessage} Your current readiness is ${readiness.status} (${readiness.score}/100).';
  }

  static String conditionLabel(String? condition) {
    switch (condition) {
      case 'diabetes':
        return 'type 2 diabetes';
      case 'pcos':
        return 'PCOS / PCOD';
      case 'thyroid':
        return 'thyroid';
      case 'weight':
        return 'weight loss';
      default:
        return 'wellness';
    }
  }

  static bool _mentionsRisk(String text) {
    return text.contains('chest pain') ||
        text.contains('faint') ||
        text.contains('suicide') ||
        text.contains('self harm') ||
        text.contains('can not breathe') ||
        text.contains("can't breathe") ||
        text.contains('emergency');
  }
}

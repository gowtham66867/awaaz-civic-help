import 'dart:convert';
import 'dart:typed_data';
import 'package:google_generative_ai/google_generative_ai.dart';
import '../models/wellness_entry.dart';

// Legacy insight callers retain their local fallback; remote AI uses the paid API.
class _ServerOnlyModel {
  Future<GenerateContentResponse> generateContent(Iterable<Content> _) async {
    throw StateError('Use Aayu Premium for verified, server-authorized AI');
  }
}

class GeminiService {
  static GeminiService? _instance;
  final _model = _ServerOnlyModel();
  final _visionModel = _ServerOnlyModel();

  GeminiService._();

  static GeminiService get shared {
    _instance ??= GeminiService._();
    return _instance!;
  }

  // ─── Existing methods ───────────────────────────────────────────

  Future<String> getWellnessInsight(
      DailyWellnessEntry today, List<DailyWellnessEntry> week) async {
    try {
      final prompt = '''
You are a friendly wellness coach. Analyze this user's wellness data and give 2-3 concise, actionable insights.

Today's data:
- Focus: ${today.focusMinutes} min (goal: 120)
- Sleep: ${today.sleepMinutes} min (goal: 480)
- Exercise: ${today.exerciseMinutes} min (goal: 30)
- Screen Time: ${today.screenMinutes} min (limit: 240)
- Meditation: ${today.meditationMinutes} min (goal: 10)
- Meals logged: ${today.mealsLogged}
- Water: ${today.waterMl} ml
- Mood: ${today.mood}
- Stress: ${today.stressLevel > 0 ? '${today.stressLevel}/10' : 'not logged'}
- Wellness Score: ${today.wellnessScore}/100

Weekly average scores: ${week.map((e) => e.wellnessScore).join(', ')}

Keep response under 150 words. Be encouraging but honest. Use emoji sparingly.
''';
      final response = await _model.generateContent([Content.text(prompt)]);
      return response.text ?? 'Keep tracking your wellness journey!';
    } catch (e) {
      return 'Stay consistent with your wellness habits. Every small step counts! 💪';
    }
  }

  Future<String> getExerciseInsight(int totalMin, String breakdown) async {
    try {
      final prompt =
          'You are a fitness coach. The user exercised $totalMin minutes today. Breakdown: $breakdown. Give 2-3 short, specific tips. Under 100 words. Be encouraging.';
      final response = await _model.generateContent([Content.text(prompt)]);
      return response.text ?? 'Great job moving today!';
    } catch (e) {
      return 'Keep moving! Consistency is key to building lasting fitness habits.';
    }
  }

  Future<String> getSleepInsight(int sleepMin, int deepMin, int remMin) async {
    try {
      final prompt =
          'You are a sleep specialist. The user slept $sleepMin minutes (deep: $deepMin, REM: $remMin). Give 2-3 short sleep tips. Under 100 words.';
      final response = await _model.generateContent([Content.text(prompt)]);
      return response.text ?? 'Aim for 7-9 hours of quality sleep.';
    } catch (e) {
      return 'Good sleep hygiene starts with a consistent bedtime routine.';
    }
  }

  // ─── New: Meal photo analysis ────────────────────────────────────

  /// Sends a meal photo to Gemini Vision and returns estimated macros.
  /// Returns Map with keys: calories, protein_g, carbs_g, fat_g, meal_name, confidence
  Future<Map<String, dynamic>> analyzeMealPhoto(Uint8List imageBytes) async {
    try {
      const prompt =
          'Estimate the calories, protein, carbs, and fat in this meal. '
          'Return JSON only, no markdown, no explanation: '
          '{"calories": 0, "protein_g": 0, "carbs_g": 0, "fat_g": 0, "meal_name": "", "confidence": "medium"}. '
          'confidence must be one of: high, medium, low.';

      final imagePart = DataPart('image/jpeg', imageBytes);
      final textPart = TextPart(prompt);
      final response = await _visionModel.generateContent([
        Content.multi([imagePart, textPart])
      ]);

      final raw = response.text ?? '';
      // Strip any markdown code fences
      final cleaned =
          raw.replaceAll('```json', '').replaceAll('```', '').trim();
      return jsonDecode(cleaned) as Map<String, dynamic>;
    } catch (e) {
      return {
        'calories': 0,
        'protein_g': 0,
        'carbs_g': 0,
        'fat_g': 0,
        'meal_name': 'Unknown Meal',
        'confidence': 'low',
      };
    }
  }

  // ─── New: Workout plan generator ─────────────────────────────────

  Future<List<WorkoutPlanDay>> generateWorkoutPlan({
    required String goal,
    required int daysPerWeek,
    required String equipment,
  }) async {
    try {
      final prompt =
          'Create a weekly workout plan for goal: "$goal" with $daysPerWeek training days. '
          'Equipment available: $equipment. '
          'Return a JSON array only, no markdown: '
          '[{"day":"Monday","workout_type":"Run","duration_min":30,"notes":"Easy jog"},...]. '
          'Include rest days as {"day":"...","workout_type":"Rest","duration_min":0,"notes":"Active recovery"}. '
          'Cover all 7 days of the week.';

      final response = await _model.generateContent([Content.text(prompt)]);
      final raw = response.text ?? '[]';
      final cleaned =
          raw.replaceAll('```json', '').replaceAll('```', '').trim();
      final list = jsonDecode(cleaned) as List;
      return list.map((e) {
        final m = e as Map<String, dynamic>;
        return WorkoutPlanDay(
          day: m['day'] ?? '',
          workoutType: m['workout_type'] ?? '',
          durationMin: (m['duration_min'] as num?)?.toInt() ?? 0,
          notes: m['notes'] ?? '',
        );
      }).toList();
    } catch (e) {
      return [];
    }
  }

  // ─── New: Health report analysis ────────────────────────────────

  /// Analyzes a health report text and returns summary + extracted lab values.
  Future<Map<String, dynamic>> analyzeHealthReport(String reportText) async {
    try {
      final prompt = 'Analyze this medical report and return JSON only: '
          '{"summary": "1-line summary", "full_analysis": "3-5 sentence analysis", '
          '"lab_values": [{"name":"Hemoglobin","value":14.2,"unit":"g/dL","ref_min":12.0,"ref_max":17.5}]}. '
          'Extract all numeric lab values found. If no lab values, return empty array.\n\nReport:\n$reportText';

      final response = await _model.generateContent([Content.text(prompt)]);
      final raw = response.text ?? '{}';
      final cleaned =
          raw.replaceAll('```json', '').replaceAll('```', '').trim();
      return jsonDecode(cleaned) as Map<String, dynamic>;
    } catch (e) {
      return {
        'summary': 'Analysis unavailable',
        'full_analysis': 'Could not analyze this report at this time.',
        'lab_values': <dynamic>[],
      };
    }
  }

  // ─── New: Daily AI briefing ──────────────────────────────────────

  Future<String> getDailyBriefing({
    required String name,
    required int sleepScore,
    required int sleepMin,
    required int yesterdayScore,
    required int stressLevel,
    String? condition,
    String? baseline,
    int? commitmentMinutes,
    String? scheduledWorkout,
  }) async {
    try {
      final prompt =
          'You are a personal wellness coach. Write a personalized 2-3 sentence morning briefing for $name. '
          'Last night sleep score: $sleepScore/100, duration: ${sleepMin ~/ 60}h ${sleepMin % 60}m. '
          'Yesterday wellness score: $yesterdayScore/100. '
          '${stressLevel > 0 ? "Last stress level: $stressLevel/10." : ""} '
          '${condition != null ? "Primary condition program: $condition." : ""} '
          '${baseline != null ? "Starting baseline: $baseline." : ""} '
          '${commitmentMinutes != null ? "Daily commitment: $commitmentMinutes minutes." : ""} '
          '${scheduledWorkout != null ? "Planned workout today: $scheduledWorkout." : ""} '
          'Be warm, specific, and encouraging. Under 60 words.';

      final response = await _model.generateContent([Content.text(prompt)]);
      return response.text ?? 'Good morning! Have a great wellness day.';
    } catch (e) {
      return 'Good morning, $name! Ready to have a great wellness day? 🌟';
    }
  }

  // ─── New: Stress insight ─────────────────────────────────────────

  Future<String> getStressInsight(List<StressEntry> recentStress) async {
    try {
      if (recentStress.isEmpty) {
        return 'Log your stress levels to get personalized insights.';
      }
      final summary = recentStress
          .take(7)
          .map((s) =>
              'Level ${s.level}${s.note.isNotEmpty ? " (${s.note})" : ""}')
          .join(', ');
      final prompt =
          'You are a wellness coach. Recent stress levels (last 7 entries): $summary. '
          'Give 2 short, actionable tips to manage stress. Under 80 words. Be empathetic.';
      final response = await _model.generateContent([Content.text(prompt)]);
      return response.text ??
          'Try a 5-minute breathing exercise to reduce stress.';
    } catch (e) {
      return 'Deep breathing and short walks are proven stress reducers.';
    }
  }

  // ─── New: Chronotype insight ─────────────────────────────────────

  Future<String> getChronotypeInsight(String chronotype) async {
    try {
      final prompt =
          'Give a 2-sentence description and one actionable tip for a "$chronotype" chronotype. '
          'Under 60 words. Be informative and positive.';
      final response = await _model.generateContent([Content.text(prompt)]);
      return response.text ?? '';
    } catch (e) {
      return '';
    }
  }
}

import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:intl/intl.dart';
import 'wellness_store.dart';
import 'foundation_store.dart';

class ExportService {
  static Future<String> exportToJson() async {
    final store = WellnessStore.shared;
    await FoundationStore.shared.load();
    final data = {
      'exportDate': DateFormat('yyyy-MM-dd HH:mm:ss').format(DateTime.now()),
      'appVersion': '1.0.2',
      'profile': {
        'name': store.profileName,
        'emoji': store.profileEmoji,
        'primaryGoal': store.primaryGoal,
      },
      'goals': store.goals.toJson(),
      'history': store.history.map((e) => e.toJson()).toList(),
      'gamification': store.gamification.toJson(),
      'foundations': FoundationStore.shared.toJson(),
    };

    final json = const JsonEncoder.withIndent('  ').convert(data);
    final dir = await getApplicationDocumentsDirectory();
    final file = File(
        '${dir.path}/wellness_export_${DateFormat('yyyyMMdd').format(DateTime.now())}.json');
    await file.writeAsString(json);
    debugPrint('Exported to: ${file.path}');
    return file.path;
  }

  static Future<String> exportToCsv() async {
    final store = WellnessStore.shared;
    final buffer = StringBuffer();

    buffer.writeln(
        'Date,Wellness Score,Focus (min),Meditation (min),Sleep (min),Sleep Score,Exercise (min),Screen (min),Calories,Meals,Mood');
    for (final entry in store.history) {
      buffer.writeln(
          '${entry.date},${entry.wellnessScore},${entry.focusMinutes},${entry.meditationMinutes},'
          '${entry.sleepMinutes},${entry.sleepScore},${entry.exerciseMinutes},'
          '${entry.screenMinutes},${entry.caloriesLogged},${entry.mealsLogged},${entry.mood}');
    }

    final dir = await getApplicationDocumentsDirectory();
    final file = File(
        '${dir.path}/wellness_export_${DateFormat('yyyyMMdd').format(DateTime.now())}.csv');
    await file.writeAsString(buffer.toString());
    debugPrint('Exported CSV to: ${file.path}');
    return file.path;
  }

  static Map<String, dynamic> getStats() {
    final store = WellnessStore.shared;
    final history = store.history;
    if (history.isEmpty) {
      return {
        'totalDays': 0,
        'avgScore': 0,
        'bestScore': 0,
        'totalFocus': 0,
        'totalExercise': 0
      };
    }

    final scores =
        history.map((e) => e.wellnessScore).where((s) => s > 0).toList();
    return {
      'totalDays': history.length,
      'avgScore': scores.isEmpty
          ? 0
          : (scores.reduce((a, b) => a + b) / scores.length).round(),
      'bestScore': scores.isEmpty ? 0 : scores.reduce((a, b) => a > b ? a : b),
      'totalFocus': history.fold(0, (sum, e) => sum + e.focusMinutes),
      'totalExercise': history.fold(0, (sum, e) => sum + e.exerciseMinutes),
      'totalSleep': history.fold(0, (sum, e) => sum + e.sleepMinutes),
      'totalMeals': history.fold(0, (sum, e) => sum + e.mealsLogged),
    };
  }
}

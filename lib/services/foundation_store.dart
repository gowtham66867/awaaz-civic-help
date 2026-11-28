import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/foundation_entry.dart';
import '../models/wellness_entry.dart';

class FoundationStore extends ChangeNotifier {
  FoundationStore({DateTime Function()? clock}) : clock = clock ?? DateTime.now;
  static final shared = FoundationStore();
  static const storageKey = 'wellness_foundations_v1';
  final DateTime Function() clock;
  final Map<String, FoundationDay> days = {};
  Map<String, int> plateTemplate = Map.of(defaultPlate);
  int stepGoal = 10000;
  int strengthGoal = 3;
  double proteinPerKg = 1;
  String get dateKey => clock().toIso8601String().split('T').first;
  FoundationDay get today =>
      days.putIfAbsent(dateKey, () => FoundationDay(date: dateKey));
  bool _loaded = false;
  Future<void>? _loading;
  Future<void> _pending = Future.value();

  Future<void> load() async {
    try {
      await (_loading ??= _load());
    } catch (_) {
      _loading = null;
      rethrow;
    }
  }

  Future<void> _load() async {
    if (_loaded) return;
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(storageKey);
    if (raw != null) {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      final loadedDays = <String, FoundationDay>{};
      for (final record in json['days'] as List? ?? []) {
        final day = FoundationDay.fromJson(Map<String, dynamic>.from(record));
        loadedDays[day.date] = day;
      }
      days.addAll(loadedDays);
      plateTemplate = {
        ...defaultPlate,
        ...(json['plateTemplate'] as Map? ?? {})
            .map((k, v) => MapEntry(k as String, (v as num).toInt()))
      };
      stepGoal = (json['stepGoal'] as num?)?.toInt() ?? 10000;
      strengthGoal = (json['strengthGoal'] as num?)?.toInt() ?? 3;
      proteinPerKg = (json['proteinPerKg'] as num?)?.toDouble() ?? 1;
    }
    _loaded = true;
    notifyListeners();
  }

  Map<String, dynamic> toJson() => {
        'version': 1,
        'plateTemplate': plateTemplate,
        'stepGoal': stepGoal,
        'strengthGoal': strengthGoal,
        'proteinPerKg': proteinPerKg,
        'days': days.values.map((d) => d.toJson()).toList()
      };

  Future<void> save() {
    final snapshot = jsonEncode(toJson());
    final result = _pending.then((_) async {
      final prefs = await SharedPreferences.getInstance();
      if (!await prefs.setString(storageKey, snapshot)) {
        throw StateError('Could not save tracking data');
      }
    });
    _pending = result.catchError((Object _) {});
    notifyListeners();
    return result;
  }

  static void validatePlate(Map<String, int> grams) {
    if (grams.length != defaultPlate.length ||
        !grams.keys.every(defaultPlate.containsKey) ||
        grams.values.any((v) => v < 0 || v > 3000) ||
        grams.values.every((v) => v == 0)) {
      throw ArgumentError(
          'Enter portions between 0 and 3000 g, with at least one portion');
    }
  }

  Future<void> setTemplate(Map<String, int> grams) {
    validatePlate(grams);
    plateTemplate = Map.of(grams);
    return save();
  }

  Future<void> addPlate(Map<String, int> grams) {
    validatePlate(grams);
    final now = clock();
    today.plates.add(PlateEntry(
        id: now.microsecondsSinceEpoch.toString(),
        time: now.toIso8601String(),
        grams: Map.of(grams)));
    return save();
  }

  Future<void> removePlate(String id) {
    today.plates.removeWhere((p) => p.id == id);
    return save();
  }

  Future<void> setSteps(int value,
      {String source = 'Manual', DateTime? observedAt}) {
    if (value < 0 || value > 150000) {
      throw ArgumentError('Steps must be between 0 and 150000');
    }
    if (observedAt != null &&
        observedAt.toLocal().toIso8601String().split('T').first != dateKey) {
      throw ArgumentError('The step total belongs to another day; sync again');
    }
    today.steps = value;
    today.stepsSource = source;
    today.stepsUpdated = clock().toIso8601String();
    return save();
  }

  Future<void> clearSteps() {
    today.steps = null;
    today.stepsSource = '';
    today.stepsUpdated = null;
    return save();
  }

  Future<void> setGoals(int steps, int strength, double factor) {
    if (steps < 1 ||
        steps > 100000 ||
        strength < 1 ||
        strength > 7 ||
        !factor.isFinite ||
        factor < .1 ||
        factor > 3) {
      throw ArgumentError('Check your personal goals');
    }
    stepGoal = steps;
    strengthGoal = strength;
    proteinPerKg = factor;
    return save();
  }

  Future<void> setNutrient(String name, double value) {
    if (!nutrientUnits.containsKey(name) ||
        !value.isFinite ||
        value < 0 ||
        value > 100000) {
      throw ArgumentError('Check the nutrient and amount');
    }
    today.nutrients[name] = value;
    return save();
  }

  Future<void> removeNutrient(String name) {
    today.nutrients.remove(name);
    return save();
  }

  double? proteinTarget(double? weightKg) =>
      weightKg != null && weightKg.isFinite && weightKg > 0 && weightKg <= 500
          ? weightKg * proteinPerKg
          : null;

  static int sleepStageTotal(int core, int rem, int deep) {
    if ([core, rem, deep].any((v) => v < 0) ||
        core + rem + deep <= 0 ||
        core + rem + deep > 1440) {
      throw ArgumentError('Sleep stages must total between 1 and 1440 minutes');
    }
    return core + rem + deep;
  }

  int strengthSessionsThisWeek(List<DailyWellnessEntry> history) {
    final now = clock();
    final start = DateTime(now.year, now.month, now.day - now.weekday + 1)
        .toIso8601String()
        .split('T')
        .first;
    return history
        .where((d) =>
            d.date.compareTo(start) >= 0 && d.date.compareTo(dateKey) <= 0)
        .fold(
            0,
            (sum, day) =>
                sum +
                day.exerciseSessions
                    .where(
                        (s) => ['Strength', 'Weight training'].contains(s.type))
                    .length);
  }
}

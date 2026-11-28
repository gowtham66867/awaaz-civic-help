import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import '../services/wellness_store.dart';
import '../services/notification_service.dart';
import '../models/wellness_entry.dart';
import 'foundations_screen.dart';

class FoodTab extends StatefulWidget {
  const FoodTab({super.key});
  @override
  State<FoodTab> createState() => _FoodTabState();
}

class _FoodTabState extends State<FoodTab> {
  final _nameCtrl = TextEditingController();
  int _calories = 0;
  int _proteinG = 0;
  int _carbsG = 0;
  int _fatG = 0;
  File? _pickedImage;
  Uint8List? _pickedBytes;
  bool _analyzing = false;
  String _aiConfidence = '';

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  // ── AI Photo analysis ──────────────────────────────────────────────
  Future<void> _pickAndAnalyzePhoto(ImageSource source) async {
    try {
      final picker = ImagePicker();
      final xfile = await picker.pickImage(source: source, imageQuality: 70);
      if (xfile == null) return;
      final bytes = await xfile.readAsBytes();
      if (!mounted) return;
      setState(() {
        _pickedImage = kIsWeb ? null : File(xfile.path);
        _pickedBytes = bytes;
        _aiConfidence = '';
      });
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text(
              'Photo added. Enter calories and nutrients manually; AI photo estimates are not connected yet.')));
    } catch (e) {
      if (mounted) setState(() => _analyzing = false);
    }
  }

  // ── Log meal ──────────────────────────────────────────────────────
  void _logMeal() {
    if (_calories <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Enter a calorie estimate before logging this meal.')));
      return;
    }
    final name = _nameCtrl.text.isEmpty ? 'Meal' : _nameCtrl.text;
    final loggedCalories = _calories;
    final now = TimeOfDay.now();
    final timeStr =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    final meal = MealEntry(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      name: name,
      time: timeStr,
      calories: _calories,
      proteinG: _proteinG,
      carbsG: _carbsG,
      fatG: _fatG,
      photoPath: _pickedImage?.path,
      aiConfidence: _aiConfidence,
    );

    WellnessStore.shared.addMeal(meal);
    WellnessStore.shared.awardXP(5, 'meal');

    // Check calorie alarms
    _checkCalorieAlarm();

    _nameCtrl.clear();
    setState(() {
      _calories = 0;
      _proteinG = 0;
      _carbsG = 0;
      _fatG = 0;
      _pickedImage = null;
      _pickedBytes = null;
      _aiConfidence = '';
    });

    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Logged $name — $loggedCalories kcal')));
  }

  void _checkCalorieAlarm() {
    final store = WellnessStore.shared;
    final ratio = store.today.caloriesLogged / store.goals.dailyCalorieTarget;
    if (ratio >= 1.2) {
      HapticFeedback.heavyImpact();
      if (!kIsWeb) NotificationService.shared.showCalorieOverAlert();
    } else if (ratio >= 1.0) {
      HapticFeedback.mediumImpact();
    }
  }

  // ── Eating window ─────────────────────────────────────────────────
  String _eatingWindowLabel(DailyWellnessEntry entry) {
    if (entry.firstMealTime.isEmpty || entry.lastMealTime.isEmpty) return '';
    try {
      final first = _parseHHMM(entry.firstMealTime);
      final last = _parseHHMM(entry.lastMealTime);
      int diff = last - first;
      if (diff < 0) diff += 1440;
      final hours = diff ~/ 60;
      final mins = diff % 60;
      return '${hours}h ${mins}m window';
    } catch (_) {
      return '';
    }
  }

  int _parseHHMM(String t) {
    final p = t.split(':');
    return (int.tryParse(p[0]) ?? 0) * 60 + (int.tryParse(p[1]) ?? 0);
  }

  int _eatingWindowMinutes(DailyWellnessEntry entry) {
    if (entry.firstMealTime.isEmpty || entry.lastMealTime.isEmpty) return -1;
    try {
      final first = _parseHHMM(entry.firstMealTime);
      final last = _parseHHMM(entry.lastMealTime);
      int diff = last - first;
      if (diff < 0) diff += 1440;
      return diff;
    } catch (_) {
      return -1;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListenableBuilder(
      listenable: WellnessStore.shared,
      builder: (context, _) {
        final store = WellnessStore.shared;
        final entry = store.today;
        final calorieRatio = store.goals.dailyCalorieTarget > 0
            ? entry.caloriesLogged / store.goals.dailyCalorieTarget
            : 0.0;

        return Scaffold(
          appBar: AppBar(title: const Text('Food & Nutrition'), actions: [
            IconButton(
                tooltip: 'Plate Portions & Nutrition',
                icon: const Icon(Icons.dinner_dining),
                onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                        builder: (_) => const FoundationsScreen()))),
          ]),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // ── Calorie alarm banners ──────────────────────────────
              if (calorieRatio >= 1.2)
                _alarmBanner(
                    '🔴 Over calorie limit! (${(calorieRatio * 100).round()}%)',
                    Colors.red,
                    theme)
              else if (calorieRatio >= 1.0)
                _alarmBanner('🟠 Reached calorie limit', Colors.orange, theme)
              else if (calorieRatio >= 0.8)
                _alarmBanner(
                    '🟡 Getting close to your calorie limit (${(calorieRatio * 100).round()}%)',
                    Colors.amber,
                    theme),

              // ── Summary ────────────────────────────────────────────
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Expanded(
                            child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Today',
                                style: theme.textTheme.titleSmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant)),
                            const SizedBox(height: 4),
                            Text('${entry.caloriesLogged}',
                                style: theme.textTheme.displaySmall
                                    ?.copyWith(fontWeight: FontWeight.bold)),
                            Text('/ ${store.goals.dailyCalorieTarget} kcal',
                                style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant)),
                          ],
                        )),
                        Column(children: [
                          Text('${entry.mealsLogged}',
                              style: theme.textTheme.headlineMedium
                                  ?.copyWith(fontWeight: FontWeight.bold)),
                          Text('meals',
                              style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant)),
                        ]),
                      ]),
                      const SizedBox(height: 12),
                      // Calorie progress bar
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: calorieRatio.clamp(0.0, 1.0),
                          minHeight: 10,
                          backgroundColor:
                              theme.colorScheme.surfaceContainerHighest,
                          color: calorieRatio >= 1.0
                              ? Colors.red
                              : calorieRatio >= 0.8
                                  ? Colors.orange
                                  : theme.colorScheme.primary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      // Macro bar
                      if (entry.proteinG + entry.carbsG + entry.fatG > 0)
                        _macroBar(entry, theme),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // ── Eating window ──────────────────────────────────────
              _eatingWindowCard(entry, theme),
              const SizedBox(height: 12),

              // ── Hydration ──────────────────────────────────────────
              _hydrationCard(store, theme),
              const SizedBox(height: 16),

              // ── Log form ───────────────────────────────────────────
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Log Meal',
                          style: theme.textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 12),

                      // Photo picker row
                      Row(children: [
                        if (_pickedBytes != null)
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.memory(_pickedBytes!,
                                width: 60, height: 60, fit: BoxFit.cover),
                          ),
                        if (_pickedBytes != null) const SizedBox(width: 8),
                        FilledButton.tonal(
                          onPressed: () => _showPhotoOptions(),
                          child: _analyzing
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child:
                                      CircularProgressIndicator(strokeWidth: 2))
                              : const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                      Icon(Icons.camera_alt, size: 18),
                                      SizedBox(width: 6),
                                      Text('Add meal photo'),
                                    ]),
                        ),
                        if (_aiConfidence.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          _confidenceChip(_aiConfidence, theme),
                        ],
                      ]),
                      const SizedBox(height: 12),

                      TextField(
                        controller: _nameCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Meal description',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.restaurant),
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Calories
                      _labeledSlider(
                          'Calories',
                          _calories,
                          0,
                          1500,
                          29,
                          '$_calories kcal',
                          (v) => setState(() => _calories = v.round()),
                          theme),
                      // Protein
                      _labeledSlider(
                          'Protein',
                          _proteinG,
                          0,
                          150,
                          30,
                          '${_proteinG}g',
                          (v) => setState(() => _proteinG = v.round()),
                          theme),
                      // Carbs
                      _labeledSlider(
                          'Carbs',
                          _carbsG,
                          0,
                          300,
                          30,
                          '${_carbsG}g',
                          (v) => setState(() => _carbsG = v.round()),
                          theme),
                      // Fat
                      _labeledSlider('Fat', _fatG, 0, 100, 20, '${_fatG}g',
                          (v) => setState(() => _fatG = v.round()), theme),

                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: _logMeal,
                        icon: const Icon(Icons.add),
                        label: const Text('Log Meal'),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // ── Macro daily totals ─────────────────────────────────
              if (entry.proteinG + entry.carbsG + entry.fatG > 0)
                _macroSummaryCard(store, entry, theme),

              // ── Meal list ──────────────────────────────────────────
              if (entry.meals.isNotEmpty) ...[
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text("Today's Meals",
                            style: theme.textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.bold)),
                        const SizedBox(height: 8),
                        ...entry.meals.map((m) => _mealTile(m, theme)),
                      ],
                    ),
                  ),
                ),
              ],

              // ── Weekly eating window trend ─────────────────────────
              const SizedBox(height: 16),
              _weeklyEatingWindowChart(store, theme),
              const SizedBox(height: 32),
            ],
          ),
        );
      },
    );
  }

  void _showPhotoOptions() {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (!kIsWeb)
            ListTile(
              leading: const Icon(Icons.camera_alt),
              title: const Text('Take Photo'),
              onTap: () {
                Navigator.pop(ctx);
                _pickAndAnalyzePhoto(ImageSource.camera);
              },
            ),
          ListTile(
            leading: const Icon(Icons.photo_library),
            title: const Text('Choose from Gallery'),
            onTap: () {
              Navigator.pop(ctx);
              _pickAndAnalyzePhoto(ImageSource.gallery);
            },
          ),
        ]),
      ),
    );
  }

  Widget _alarmBanner(String message, Color color, ThemeData theme) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(message,
          style: theme.textTheme.bodyMedium
              ?.copyWith(color: color, fontWeight: FontWeight.w600)),
    );
  }

  Widget _macroBar(DailyWellnessEntry entry, ThemeData theme) {
    final total = entry.proteinG + entry.carbsG + entry.fatG;
    if (total == 0) return const SizedBox();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Macros',
            style: theme.textTheme.labelMedium
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: SizedBox(
            height: 12,
            child: Row(children: [
              Expanded(
                  flex: entry.proteinG, child: Container(color: Colors.blue)),
              Expanded(
                  flex: entry.carbsG, child: Container(color: Colors.amber)),
              Expanded(
                  flex: entry.fatG,
                  child: Container(color: const Color(0xFFFF6B6B))),
            ]),
          ),
        ),
        const SizedBox(height: 6),
        Row(children: [
          _macroLegend('Protein', '${entry.proteinG}g', Colors.blue),
          const SizedBox(width: 12),
          _macroLegend('Carbs', '${entry.carbsG}g', Colors.amber),
          const SizedBox(width: 12),
          _macroLegend('Fat', '${entry.fatG}g', const Color(0xFFFF6B6B)),
        ]),
      ],
    );
  }

  Widget _macroLegend(String label, String value, Color color) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
      const SizedBox(width: 4),
      Text('$label $value', style: const TextStyle(fontSize: 11)),
    ]);
  }

  Widget _eatingWindowCard(DailyWellnessEntry entry, ThemeData theme) {
    final windowMin = _eatingWindowMinutes(entry);
    if (windowMin < 0) return const SizedBox();

    final windowLabel = _eatingWindowLabel(entry);
    Color? badgeColor;
    String? badgeText;
    if (windowMin <= 480) {
      badgeColor = Colors.green;
      badgeText = '✅ Intermittent fasting window achieved';
    } else if (windowMin > 720) {
      badgeColor = Colors.orange;
      badgeText = '⚠️ Wide eating window detected';
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Eating Window',
                style: theme.textTheme.titleSmall
                    ?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Row(children: [
              Icon(Icons.schedule,
                  size: 16, color: theme.colorScheme.onSurfaceVariant),
              const SizedBox(width: 6),
              Text('${entry.firstMealTime} – ${entry.lastMealTime}',
                  style: theme.textTheme.bodyMedium),
              const Spacer(),
              Text(windowLabel,
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(fontWeight: FontWeight.bold)),
            ]),
            if (badgeText != null) ...[
              const SizedBox(height: 6),
              Text(badgeText,
                  style: theme.textTheme.bodySmall?.copyWith(
                      color: badgeColor, fontWeight: FontWeight.w600)),
            ],
          ],
        ),
      ),
    );
  }

  Widget _hydrationCard(WellnessStore store, ThemeData theme) {
    final current = store.today.waterMl;
    final goal = store.goals.dailyWaterMl;
    final progress = goal > 0 ? (current / goal).clamp(0.0, 1.0) : 0.0;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('💧 Hydration',
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
              SizedBox(
                width: 64,
                height: 64,
                child: Stack(fit: StackFit.expand, children: [
                  CircularProgressIndicator(
                    value: progress,
                    strokeWidth: 7,
                    backgroundColor: Colors.blue.withValues(alpha: 0.15),
                    color: Colors.blue,
                    strokeCap: StrokeCap.round,
                  ),
                  Center(
                      child: Text('${(progress * 100).round()}%',
                          style: theme.textTheme.labelSmall?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: Colors.blue))),
                ]),
              ),
              const SizedBox(width: 16),
              Expanded(
                  child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('$current ml / $goal ml',
                      style: theme.textTheme.bodyMedium),
                  const SizedBox(height: 8),
                  Wrap(spacing: 8, children: [
                    _waterBtn('+250ml', () => store.addWater(250), theme),
                    _waterBtn('+500ml', () => store.addWater(500), theme),
                    _waterBtn('Custom', () => _showCustomWater(), theme),
                  ]),
                ],
              )),
            ]),
          ],
        ),
      ),
    );
  }

  Widget _waterBtn(String label, VoidCallback onTap, ThemeData theme) {
    return ActionChip(
      label: Text(label, style: const TextStyle(fontSize: 12)),
      onPressed: onTap,
      visualDensity: VisualDensity.compact,
    );
  }

  void _showCustomWater() {
    int custom = 330;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Custom Amount'),
        content: StatefulBuilder(
          builder: (ctx, setInner) =>
              Column(mainAxisSize: MainAxisSize.min, children: [
            Text('$custom ml', style: Theme.of(ctx).textTheme.displaySmall),
            Slider(
              value: custom.toDouble(),
              min: 50,
              max: 1000,
              divisions: 19,
              onChanged: (v) => setInner(() => custom = v.round()),
            ),
          ]),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              WellnessStore.shared.addWater(custom);
              Navigator.pop(ctx);
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }

  Widget _macroSummaryCard(
      WellnessStore store, DailyWellnessEntry entry, ThemeData theme) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Daily Macros',
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            _macroProgressRow('Protein', entry.proteinG,
                store.goals.dailyProteinG, Colors.blue, theme),
            _macroProgressRow('Carbs', entry.carbsG, store.goals.dailyCarbsG,
                Colors.amber, theme),
            _macroProgressRow('Fat', entry.fatG, store.goals.dailyFatG,
                const Color(0xFFFF6B6B), theme),
          ],
        ),
      ),
    );
  }

  Widget _macroProgressRow(
      String label, int current, int goal, Color color, ThemeData theme) {
    final ratio = goal > 0 ? (current / goal).clamp(0.0, 1.0) : 0.0;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text(label, style: theme.textTheme.bodyMedium),
          const Spacer(),
          Text('${current}g / ${goal}g',
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        ]),
        const SizedBox(height: 3),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: ratio,
            minHeight: 7,
            backgroundColor: color.withValues(alpha: 0.15),
            color: color,
          ),
        ),
      ]),
    );
  }

  Widget _mealTile(MealEntry m, ThemeData theme) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: m.photoPath != null && !kIsWeb
          ? ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: Image.file(File(m.photoPath!),
                  width: 44, height: 44, fit: BoxFit.cover))
          : const Icon(Icons.restaurant),
      title: Text(m.name),
      subtitle: Text(
          '${m.calories} kcal  •  P:${m.proteinG}g C:${m.carbsG}g F:${m.fatG}g'),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        Text(m.time, style: theme.textTheme.bodySmall),
        IconButton(
          icon: const Icon(Icons.delete_outline, size: 18),
          onPressed: () => WellnessStore.shared.removeMeal(m.id),
        ),
      ]),
    );
  }

  Widget _confidenceChip(String confidence, ThemeData theme) {
    final colors = {
      'high': Colors.green,
      'medium': Colors.orange,
      'low': Colors.red,
    };
    final color = colors[confidence] ?? Colors.grey;
    return Chip(
      label: Text(confidence,
          style: TextStyle(
              color: color, fontSize: 11, fontWeight: FontWeight.bold)),
      backgroundColor: color.withValues(alpha: 0.1),
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
    );
  }

  Widget _labeledSlider(
      String label,
      int value,
      double min,
      double max,
      int divisions,
      String displayVal,
      ValueChanged<double> onChanged,
      ThemeData theme) {
    return Row(children: [
      SizedBox(
          width: 64,
          child: Text(label,
              style: theme.textTheme.bodySmall
                  ?.copyWith(fontWeight: FontWeight.w600))),
      Expanded(
          child: Slider(
              value: value.toDouble().clamp(min, max),
              min: min,
              max: max,
              divisions: divisions,
              onChanged: onChanged)),
      SizedBox(
          width: 56,
          child: Text(displayVal,
              style: theme.textTheme.bodySmall, textAlign: TextAlign.end)),
    ]);
  }

  Widget _weeklyEatingWindowChart(WellnessStore store, ThemeData theme) {
    final days = store.lastSevenDays;
    final hasData = days
        .any((d) => d.firstMealTime.isNotEmpty && d.lastMealTime.isNotEmpty);
    if (!hasData) return const SizedBox();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Weekly Eating Window',
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            SizedBox(
              height: 120,
              child: BarChart(BarChartData(
                maxY: 24,
                barGroups: days.asMap().entries.map((e) {
                  final win = _eatingWindowMinutes(e.value);
                  return BarChartGroupData(x: e.key, barRods: [
                    BarChartRodData(
                      toY: win > 0 ? win / 60.0 : 0,
                      color: win <= 0
                          ? Colors.grey.shade300
                          : win <= 480
                              ? Colors.green
                              : win > 720
                                  ? Colors.orange
                                  : theme.colorScheme.primary,
                      width: 20,
                      borderRadius:
                          const BorderRadius.vertical(top: Radius.circular(6)),
                    ),
                  ]);
                }).toList(),
                titlesData: FlTitlesData(
                  leftTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                  rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                  topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                  bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                          showTitles: true,
                          getTitlesWidget: (value, meta) {
                            final idx = value.toInt();
                            if (idx < 0 || idx >= days.length) {
                              return const SizedBox();
                            }
                            final date =
                                DateFormat('yyyy-MM-dd').parse(days[idx].date);
                            return Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text(
                                    DateFormat('E')
                                        .format(date)
                                        .substring(0, 3),
                                    style: theme.textTheme.labelSmall));
                          })),
                ),
                borderData: FlBorderData(show: false),
                gridData: const FlGridData(show: false),
              )),
            ),
          ],
        ),
      ),
    );
  }
}

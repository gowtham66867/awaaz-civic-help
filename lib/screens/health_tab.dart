import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import '../services/wellness_store.dart';
import '../services/gemini_service.dart';
import '../services/notification_service.dart';
import '../models/wellness_entry.dart';

class HealthTab extends StatefulWidget {
  const HealthTab({super.key});
  @override
  State<HealthTab> createState() => _HealthTabState();
}

class _HealthTabState extends State<HealthTab> {
  final _ageController = TextEditingController();
  final _heightController = TextEditingController();
  final _weightController = TextEditingController();
  String _gender = 'Male';
  final _conditions = <String>[];
  final _conditionController = TextEditingController();

  // Report filter
  String _reportFilter = 'All';

  // Add appointment form
  final _doctorNameCtrl = TextEditingController();
  String _aptType = 'General';
  DateTime _aptDate = DateTime.now().add(const Duration(days: 7));
  final _aptNotesCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    final store = WellnessStore.shared;
    _ageController.text = store.healthAge;
    _heightController.text = store.healthHeightCm;
    _weightController.text = store.healthWeightKg;
    _gender = store.healthGender;
    _conditions.addAll(store.healthConditions);
  }

  double get _bmi {
    final h = double.tryParse(_heightController.text) ?? 0;
    final w = double.tryParse(_weightController.text) ?? 0;
    if (h <= 0 || w <= 0) return 0;
    final hm = h / 100.0;
    return w / (hm * hm);
  }

  String get _bmiCategory {
    final b = _bmi;
    if (b <= 0) return '';
    if (b < 18.5) return 'Underweight';
    if (b < 25) return 'Normal';
    if (b < 30) return 'Overweight';
    return 'Obese';
  }

  Color get _bmiColor {
    final b = _bmi;
    if (b < 18.5) return Colors.blue;
    if (b < 25) return Colors.green;
    if (b < 30) return Colors.orange;
    return Colors.red;
  }

  @override
  void dispose() {
    _ageController.dispose();
    _heightController.dispose();
    _weightController.dispose();
    _conditionController.dispose();
    _doctorNameCtrl.dispose();
    _aptNotesCtrl.dispose();
    super.dispose();
  }

  void _addCondition() {
    final text = _conditionController.text.trim();
    if (text.isNotEmpty) {
      setState(() => _conditions.add(text));
      _persistHealthProfile();
      _conditionController.clear();
    }
  }

  void _persistHealthProfile() {
    WellnessStore.shared.updateHealthProfile(
      age: _ageController.text,
      heightCm: _heightController.text,
      weightKg: _weightController.text,
      gender: _gender,
      conditions: _conditions,
    );
  }

  Future<void> _addAppointment() async {
    if (_doctorNameCtrl.text.trim().isEmpty) return;
    final apt = DoctorAppointment(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      doctorName: _doctorNameCtrl.text.trim(),
      type: _aptType,
      dateTimeIso: _aptDate.toIso8601String(),
      notes: _aptNotesCtrl.text.trim(),
    );
    WellnessStore.shared.addAppointment(apt);

    // Schedule notifications
    final notifBase = int.parse(apt.id) % 100000;
    await NotificationService.shared.scheduleAppointmentReminder(
      id: notifBase,
      doctorName: apt.doctorName,
      type: apt.type,
      appointmentTime: _aptDate,
      before: const Duration(hours: 24),
    );
    await NotificationService.shared.scheduleAppointmentReminder(
      id: notifBase + 1,
      doctorName: apt.doctorName,
      type: apt.type,
      appointmentTime: _aptDate,
      before: const Duration(hours: 1),
    );

    _doctorNameCtrl.clear();
    _aptNotesCtrl.clear();
    if (!mounted) return;
    Navigator.pop(context);
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Appointment added!')));
  }

  void _showAddAppointmentSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
          builder: (ctx, setInner) => Padding(
                padding: EdgeInsets.only(
                    bottom: MediaQuery.of(ctx).viewInsets.bottom,
                    left: 16,
                    right: 16,
                    top: 24),
                child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Add Appointment',
                          style: Theme.of(ctx)
                              .textTheme
                              .titleLarge
                              ?.copyWith(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 16),
                      TextField(
                          controller: _doctorNameCtrl,
                          decoration: const InputDecoration(
                              labelText: 'Doctor Name',
                              border: OutlineInputBorder())),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        value: _aptType,
                        decoration: const InputDecoration(
                            labelText: 'Type', border: OutlineInputBorder()),
                        items: [
                          'General',
                          'Specialist',
                          'Dental',
                          'Eye',
                          'Other'
                        ]
                            .map((t) =>
                                DropdownMenuItem(value: t, child: Text(t)))
                            .toList(),
                        onChanged: (v) =>
                            setInner(() => _aptType = v ?? _aptType),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: () async {
                          final picked =
                              await showDateTimePicker(ctx, _aptDate);
                          if (!ctx.mounted) return;
                          if (picked != null) setInner(() => _aptDate = picked);
                        },
                        icon: const Icon(Icons.calendar_today),
                        label: Text(
                            DateFormat('MMM d, y h:mm a').format(_aptDate)),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                          controller: _aptNotesCtrl,
                          decoration: const InputDecoration(
                              labelText: 'Notes (optional)',
                              border: OutlineInputBorder())),
                      const SizedBox(height: 16),
                      Row(children: [
                        Expanded(
                            child: FilledButton(
                                onPressed: _addAppointment,
                                child: const Text('Add'))),
                        const SizedBox(width: 12),
                        Expanded(
                            child: OutlinedButton(
                                onPressed: () => Navigator.pop(ctx),
                                child: const Text('Cancel'))),
                      ]),
                      const SizedBox(height: 24),
                    ]),
              )),
    );
  }

  Future<DateTime?> showDateTimePicker(
      BuildContext ctx, DateTime initial) async {
    final date = await showDatePicker(
        context: ctx,
        initialDate: initial,
        firstDate: DateTime.now(),
        lastDate: DateTime.now().add(const Duration(days: 365)));
    if (date == null) return null;
    if (!ctx.mounted) return null;
    final time = await showTimePicker(
        context: ctx, initialTime: TimeOfDay.fromDateTime(initial));
    if (time == null) return null;
    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Health'),
        actions: [
          IconButton(
              icon: const Icon(Icons.add_circle_outline),
              tooltip: 'Add Appointment',
              onPressed: _showAddAppointmentSheet),
        ],
      ),
      body: ListenableBuilder(
        listenable: WellnessStore.shared,
        builder: (context, _) {
          final store = WellnessStore.shared;
          final upcoming = store.appointments
              .where((a) => !a.completed && a.dateTime.isAfter(DateTime.now()))
              .toList()
            ..sort((a, b) => a.dateTime.compareTo(b.dateTime));
          final filteredReports = _reportFilter == 'All'
              ? store.healthReports
              : store.healthReports
                  .where((r) => r.type == _reportFilter)
                  .toList();

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // ── Profile ───────────────────────────────────────────
              Card(
                  child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Basic Info',
                          style: theme.textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 16),
                      Row(children: [
                        Expanded(
                            child: TextField(
                                controller: _ageController,
                                decoration: const InputDecoration(
                                    labelText: 'Age',
                                    border: OutlineInputBorder()),
                                keyboardType: TextInputType.number,
                                onChanged: (_) {
                                  setState(() {});
                                  _persistHealthProfile();
                                })),
                        const SizedBox(width: 12),
                        Expanded(
                            child: DropdownButtonFormField<String>(
                          value: _gender,
                          decoration: const InputDecoration(
                              labelText: 'Gender',
                              border: OutlineInputBorder()),
                          items: ['Male', 'Female', 'Other']
                              .map((g) =>
                                  DropdownMenuItem(value: g, child: Text(g)))
                              .toList(),
                          onChanged: (v) {
                            setState(() => _gender = v ?? 'Male');
                            _persistHealthProfile();
                          },
                        )),
                      ]),
                      const SizedBox(height: 12),
                      Row(children: [
                        Expanded(
                            child: TextField(
                                controller: _heightController,
                                decoration: const InputDecoration(
                                    labelText: 'Height (cm)',
                                    border: OutlineInputBorder()),
                                keyboardType: TextInputType.number,
                                onChanged: (_) {
                                  setState(() {});
                                  _persistHealthProfile();
                                })),
                        const SizedBox(width: 12),
                        Expanded(
                            child: TextField(
                                controller: _weightController,
                                decoration: const InputDecoration(
                                    labelText: 'Weight (kg)',
                                    border: OutlineInputBorder()),
                                keyboardType: TextInputType.number,
                                onChanged: (_) {
                                  setState(() {});
                                  _persistHealthProfile();
                                })),
                      ]),
                    ]),
              )),

              // ── BMI ───────────────────────────────────────────────
              if (_bmi > 0) ...[
                const SizedBox(height: 12),
                Card(
                  color: _bmiColor.withValues(alpha: 0.08),
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Row(children: [
                      Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                            Text('BMI',
                                style: theme.textTheme.titleSmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant)),
                            Text(_bmi.toStringAsFixed(1),
                                style: theme.textTheme.displaySmall?.copyWith(
                                    fontWeight: FontWeight.bold,
                                    color: _bmiColor)),
                          ])),
                      Chip(
                          label: Text(_bmiCategory),
                          backgroundColor: _bmiColor.withValues(alpha: 0.15)),
                    ]),
                  ),
                ),
              ],

              // ── Medical conditions ────────────────────────────────
              const SizedBox(height: 12),
              Card(
                  child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Medical Conditions',
                          style: theme.textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 12),
                      Row(children: [
                        Expanded(
                            child: TextField(
                                controller: _conditionController,
                                decoration: const InputDecoration(
                                    labelText: 'Add condition',
                                    border: OutlineInputBorder(),
                                    isDense: true))),
                        const SizedBox(width: 8),
                        IconButton.filled(
                            onPressed: _addCondition,
                            icon: const Icon(Icons.add)),
                      ]),
                      if (_conditions.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: _conditions
                                .map((c) => Chip(
                                    label: Text(c),
                                    onDeleted: () {
                                      setState(() => _conditions.remove(c));
                                      _persistHealthProfile();
                                    }))
                                .toList()),
                      ],
                    ]),
              )),

              // ── Doctor appointments ───────────────────────────────
              const SizedBox(height: 16),
              Card(
                  child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Text('Upcoming Appointments',
                            style: theme.textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.bold)),
                        const Spacer(),
                        TextButton.icon(
                            onPressed: _showAddAppointmentSheet,
                            icon: const Icon(Icons.add, size: 18),
                            label: const Text('Add')),
                      ]),
                      if (upcoming.isEmpty)
                        Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Text('No upcoming appointments',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant)))
                      else
                        ...upcoming.map((a) => ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading:
                                  const Icon(Icons.local_hospital_outlined),
                              title: Text(a.doctorName),
                              subtitle: Text(
                                  '${a.type} • ${DateFormat('MMM d, y h:mm a').format(a.dateTime)}'),
                              trailing: IconButton(
                                  icon: const Icon(Icons.check_circle_outline),
                                  onPressed: () =>
                                      store.markAppointmentCompleted(a.id)),
                            )),
                    ]),
              )),

              // ── Health reports ────────────────────────────────────
              const SizedBox(height: 16),
              Card(
                  child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Text('Health Reports',
                            style: theme.textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.bold)),
                        const Spacer(),
                        TextButton.icon(
                            onPressed: _showAddReportSheet,
                            icon: const Icon(Icons.upload, size: 18),
                            label: const Text('Upload')),
                      ]),
                      // Filter chips
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                            children: [
                          'All',
                          'Blood Test',
                          'ECG',
                          'X-Ray',
                          'Other'
                        ]
                                .map((f) => Padding(
                                      padding: const EdgeInsets.only(right: 6),
                                      child: ChoiceChip(
                                          label: Text(f),
                                          selected: _reportFilter == f,
                                          onSelected: (_) => setState(
                                              () => _reportFilter = f)),
                                    ))
                                .toList()),
                      ),
                      const SizedBox(height: 8),
                      if (filteredReports.isEmpty)
                        Text('No reports uploaded',
                            style: theme.textTheme.bodyMedium?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant))
                      else
                        ...filteredReports.map((r) => _reportTile(r, theme)),
                    ]),
              )),

              // ── Lab value trends ──────────────────────────────────
              ..._buildLabTrends(store.healthReports, theme),

              // ── Health tips ───────────────────────────────────────
              const SizedBox(height: 16),
              Card(
                  child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Icon(Icons.tips_and_updates,
                            color: theme.colorScheme.primary),
                        const SizedBox(width: 8),
                        Text('Health Tips',
                            style: theme.textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.bold))
                      ]),
                      const SizedBox(height: 12),
                      _tip(
                          Icons.water_drop,
                          'Stay hydrated — drink at least 8 glasses daily',
                          theme),
                      _tip(
                          Icons.directions_walk,
                          'Walk 10,000 steps daily for cardiovascular health',
                          theme),
                      _tip(Icons.bedtime,
                          'Maintain a consistent sleep schedule', theme),
                      _tip(
                          Icons.restaurant,
                          'Eat a balanced diet rich in fruits and vegetables',
                          theme),
                    ]),
              )),
              const SizedBox(height: 32),
            ],
          );
        },
      ),
    );
  }

  Widget _reportTile(HealthReport r, ThemeData theme) {
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      title: Text(r.type,
          style: theme.textTheme.bodyMedium
              ?.copyWith(fontWeight: FontWeight.w600)),
      subtitle: Text(DateFormat('MMM d, y').format(DateTime.parse(r.dateIso))),
      children: [
        if (r.aiSummary.isNotEmpty)
          Padding(
              padding: const EdgeInsets.only(bottom: 8, left: 16, right: 16),
              child: Text(r.aiSummary, style: theme.textTheme.bodySmall)),
        if (r.aiFullAnalysis.isNotEmpty)
          Padding(
              padding: const EdgeInsets.only(bottom: 8, left: 16, right: 16),
              child: Text(r.aiFullAnalysis,
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant))),
        if (r.labValues.isNotEmpty) ...[
          Padding(
              padding: const EdgeInsets.only(left: 16, right: 16, bottom: 8),
              child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: r.labValues
                      .map((lv) => Chip(
                            label: Text('${lv.name}: ${lv.value} ${lv.unit}',
                                style: const TextStyle(fontSize: 11)),
                            backgroundColor: lv.isNormal
                                ? Colors.green.withValues(alpha: 0.1)
                                : Colors.red.withValues(alpha: 0.1),
                            side: BorderSide(
                                color: lv.isNormal ? Colors.green : Colors.red,
                                width: 0.5),
                          ))
                      .toList())),
        ],
      ],
    );
  }

  List<Widget> _buildLabTrends(List<HealthReport> reports, ThemeData theme) {
    // Collect all lab values grouped by name
    final Map<String, List<LabValue>> grouped = {};
    for (final r in reports) {
      for (final lv in r.labValues) {
        grouped.putIfAbsent(lv.name, () => []).add(lv);
      }
    }
    if (grouped.isEmpty) return [];

    return [
      const SizedBox(height: 16),
      Card(
          child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Lab Value Trends',
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          ...grouped.entries
              .take(4)
              .map((e) => _labTrendChart(e.key, e.value, theme)),
        ]),
      )),
    ];
  }

  Widget _labTrendChart(String name, List<LabValue> values, ThemeData theme) {
    final sorted = List<LabValue>.from(values)
      ..sort((a, b) => a.dateIso.compareTo(b.dateIso));
    final latest = sorted.last;
    final isNormal = latest.isNormal;

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text(name,
              style: theme.textTheme.titleSmall
                  ?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(width: 8),
          Text('${latest.value} ${latest.unit}',
              style: theme.textTheme.bodyMedium?.copyWith(
                  color: isNormal ? Colors.green : Colors.red,
                  fontWeight: FontWeight.bold)),
          if (!isNormal) const SizedBox(width: 4),
          if (!isNormal)
            const Icon(Icons.warning_amber, color: Colors.red, size: 16),
        ]),
        const SizedBox(height: 6),
        SizedBox(
          height: 80,
          child: LineChart(LineChartData(
            minY: (values.map((v) => v.value).reduce((a, b) => a < b ? a : b) *
                0.9),
            maxY: (values.map((v) => v.value).reduce((a, b) => a > b ? a : b) *
                1.1),
            lineBarsData: [
              LineChartBarData(
                spots: sorted
                    .asMap()
                    .entries
                    .map((e) => FlSpot(e.key.toDouble(), e.value.value))
                    .toList(),
                isCurved: true,
                color: isNormal ? Colors.green : Colors.red,
                barWidth: 2,
                dotData: const FlDotData(show: true),
              ),
            ],
            titlesData: const FlTitlesData(
              leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
              rightTitles:
                  AxisTitles(sideTitles: SideTitles(showTitles: false)),
              topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
              bottomTitles:
                  AxisTitles(sideTitles: SideTitles(showTitles: false)),
            ),
            borderData: FlBorderData(show: false),
            gridData: const FlGridData(show: false),
          )),
        ),
      ]),
    );
  }

  void _showAddReportSheet() {
    final textCtrl = TextEditingController();
    String type = 'Blood Test';
    bool analyzing = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
          builder: (ctx, setInner) => Padding(
                padding: EdgeInsets.only(
                    bottom: MediaQuery.of(ctx).viewInsets.bottom,
                    left: 16,
                    right: 16,
                    top: 24),
                child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Upload Health Report',
                          style: Theme.of(ctx)
                              .textTheme
                              .titleLarge
                              ?.copyWith(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 16),
                      DropdownButtonFormField<String>(
                        value: type,
                        decoration: const InputDecoration(
                            labelText: 'Report Type',
                            border: OutlineInputBorder()),
                        items: ['Blood Test', 'ECG', 'X-Ray', 'Other']
                            .map((t) =>
                                DropdownMenuItem(value: t, child: Text(t)))
                            .toList(),
                        onChanged: (v) => setInner(() => type = v ?? type),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                          controller: textCtrl,
                          maxLines: 6,
                          decoration: const InputDecoration(
                              labelText: 'Paste report text here',
                              border: OutlineInputBorder(),
                              hintText: 'Paste lab results or report text...')),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: analyzing
                              ? null
                              : () async {
                                  if (textCtrl.text.trim().isEmpty) return;
                                  setInner(() => analyzing = true);
                                  final result = await GeminiService.shared
                                      .analyzeHealthReport(textCtrl.text);
                                  if (!ctx.mounted) return;
                                  final labValuesList =
                                      (result['lab_values'] as List? ?? [])
                                          .map((e) {
                                    final m = e as Map<String, dynamic>;
                                    return LabValue(
                                      name: m['name'] ?? '',
                                      value:
                                          (m['value'] as num?)?.toDouble() ?? 0,
                                      unit: m['unit'] ?? '',
                                      dateIso: DateTime.now().toIso8601String(),
                                      refMin:
                                          (m['ref_min'] as num?)?.toDouble(),
                                      refMax:
                                          (m['ref_max'] as num?)?.toDouble(),
                                    );
                                  }).toList();
                                  final report = HealthReport(
                                    id: DateTime.now()
                                        .millisecondsSinceEpoch
                                        .toString(),
                                    type: type,
                                    dateIso: DateTime.now().toIso8601String(),
                                    rawText: textCtrl.text,
                                    aiSummary:
                                        result['summary'] as String? ?? '',
                                    aiFullAnalysis:
                                        result['full_analysis'] as String? ??
                                            '',
                                    labValues: labValuesList,
                                  );
                                  WellnessStore.shared.addHealthReport(report);
                                  Navigator.pop(ctx);
                                },
                          icon: analyzing
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2, color: Colors.white))
                              : const Icon(Icons.auto_awesome),
                          label: const Text('Analyze with AI'),
                        ),
                      ),
                      const SizedBox(height: 24),
                    ]),
              )),
    );
  }

  Widget _tip(IconData icon, String text, ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(children: [
        Icon(icon, size: 18, color: theme.colorScheme.primary),
        const SizedBox(width: 12),
        Expanded(
            child: Text(text,
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant))),
      ]),
    );
  }
}

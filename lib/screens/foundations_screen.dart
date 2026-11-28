import 'package:flutter/material.dart';
import '../models/foundation_entry.dart';
import '../models/wellness_entry.dart';
import '../services/foundation_store.dart';
import '../services/step_sync_service.dart';
import '../services/wellness_store.dart';
import 'health_privacy_screen.dart';
import 'premium_screen.dart';

class FoundationsScreen extends StatefulWidget {
  const FoundationsScreen(
      {super.key,
      this.initialIndex = 0,
      this.loadWellness = false,
      this.store,
      this.sync});
  final int initialIndex;
  final bool loadWellness;
  final FoundationStore? store;
  final StepSyncService? sync;
  @override
  State<FoundationsScreen> createState() => _FoundationsScreenState();
}

class _FoundationsScreenState extends State<FoundationsScreen> {
  late final f = widget.store ?? FoundationStore.shared;
  late final sync = widget.sync ?? StepSyncService();
  final w = WellnessStore.shared;
  final portions = {
    for (final key in defaultPlate.keys) key: TextEditingController()
  };
  final steps = TextEditingController(),
      weight = TextEditingController(),
      factor = TextEditingController();
  final nutrientAmount = TextEditingController(),
      duration = TextEditingController(text: '30');
  final meditation = TextEditingController(text: '10');
  final stages = List.generate(3, (_) => TextEditingController());
  String nutrient = 'Fiber', activity = 'Strength', sport = 'Badminton';
  String? error;
  String editingDate = '';
  bool loading = true, busy = false, initialized = false;

  @override
  void initState() {
    super.initState();
    initialize();
  }

  Future<void> initialize() async {
    setState(() => loading = true);
    try {
      if (widget.loadWellness) await w.load();
      await f.load();
      if (!mounted) return;
      for (final key in portions.keys) {
        portions[key]!.text = f.plateTemplate[key].toString();
      }
      steps.text = f.today.steps?.toString() ?? '';
      weight.text = w.healthWeightKg;
      factor.text = f.proteinPerKg.toString();
      meditation.text = w.goals.dailyMeditationMinutes.toString();
      final values = [
        w.today.coreMinutes,
        w.today.remMinutes,
        w.today.deepMinutes
      ];
      for (var i = 0; i < 3; i++) {
        stages[i].text = values.any((v) => v > 0) ? values[i].toString() : '';
      }
      editingDate = f.dateKey;
      initialized = true;
      error = null;
    } catch (_) {
      error =
          'Saved tracking data could not be loaded. No records were replaced.';
    }
    if (mounted) setState(() => loading = false);
  }

  @override
  void dispose() {
    for (final field in [
      ...portions.values,
      steps,
      weight,
      factor,
      nutrientAmount,
      duration,
      meditation,
      ...stages
    ]) {
      field.dispose();
    }
    super.dispose();
  }

  Future<void> run(Future<void> Function() action) async {
    if (busy || !initialized) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (f.dateKey != editingDate) {
        throw StateError(
            'A new day has started. Reopen this screen before logging.');
      }
      await action();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Saved on this device')));
      }
    } catch (e) {
      if (mounted) {
        error = e is ArgumentError
            ? e.message.toString()
            : e is StateError
                ? e.message.toString()
                : 'Could not complete this action. Your existing records were kept where possible.';
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  int number(TextEditingController field, {int min = 0, int max = 3000}) {
    final value = int.tryParse(field.text.trim());
    if (value == null || value < min || value > max) {
      throw ArgumentError('Enter a whole number between $min and $max');
    }
    return value;
  }

  Map<String, int> get plate =>
      {for (final entry in portions.entries) entry.key: number(entry.value)};
  Widget heading(String title) => Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 12),
      child: Text(title, style: Theme.of(context).textTheme.titleLarge));
  Widget field(TextEditingController control, String label,
          {bool decimal = false}) =>
      SizedBox(
          width: 230,
          child: TextField(
              controller: control,
              enabled: !busy,
              keyboardType: TextInputType.numberWithOptions(decimal: decimal),
              decoration: InputDecoration(labelText: label)));
  Widget command(String label, IconData icon, Future<void> Function() action) =>
      FilledButton.icon(
          onPressed: busy ? null : () => run(action),
          icon: Icon(icon),
          label: Text(label));
  Widget page(List<Widget> children) => Center(
      child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child:
              ListView(padding: const EdgeInsets.all(20), children: children)));

  Widget diet() => page([
        heading('Your plate, by food weight'),
        const Text(
            'Editable per-meal template. Protein-rich food weight is not grams of dietary protein. Raw means vegetables or fruit. Food weights do not automatically calculate calories or nutrients.'),
        const SizedBox(height: 12),
        Wrap(spacing: 16, runSpacing: 12, children: [
          for (final key in portions.keys)
            field(portions[key]!, '${plateLabels[key]} (g)')
        ]),
        const SizedBox(height: 20),
        Wrap(spacing: 12, runSpacing: 8, children: [
          command('Log Plate', Icons.add, () => f.addPlate(plate)),
          OutlinedButton.icon(
              onPressed: busy ? null : () => run(() => f.setTemplate(plate)),
              icon: const Icon(Icons.bookmark_outline),
              label: const Text('Save Template'))
        ]),
        heading('Today\'s plates'),
        if (f.today.plates.isEmpty) const Text('No plates logged today.'),
        for (final entry in f.today.plates.reversed)
          Card(
              margin: const EdgeInsets.symmetric(vertical: 6),
              child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          Expanded(
                              child: Text(
                                  '${TimeOfDay.fromDateTime(DateTime.parse(entry.time)).format(context)} / ${entry.totalGrams} g')),
                          IconButton(
                              tooltip: 'Delete Plate',
                              onPressed: busy
                                  ? null
                                  : () => run(() => f.removePlate(entry.id)),
                              icon: const Icon(Icons.delete_outline))
                        ]),
                        SizedBox(
                            height: 14,
                            child: Row(children: [
                              for (var i = 0; i < defaultPlate.length; i++)
                                if ((entry.grams[
                                            defaultPlate.keys.elementAt(i)] ??
                                        0) >
                                    0)
                                  Expanded(
                                      flex: entry.grams[
                                          defaultPlate.keys.elementAt(i)]!,
                                      child: ColoredBox(
                                          color: [
                                            Colors.teal,
                                            Colors.green,
                                            Colors.amber,
                                            Colors.deepOrange,
                                            Colors.blue
                                          ][i],
                                          child: const SizedBox.expand()))
                            ])),
                        const SizedBox(height: 8),
                        for (final key in defaultPlate.keys)
                          Text(
                              '${plateLabels[key]}: ${entry.grams[key] ?? 0} g (${entry.totalGrams > 0 ? (100 * (entry.grams[key] ?? 0) / entry.totalGrams).toStringAsFixed(0) : "0"}% of plate weight)'),
                      ]))),
      ]);

  Widget movement() => page([
        heading('Daily steps'),
        Text(
            '${f.today.steps?.toString() ?? 'Not logged'} / ${f.stepGoal} step goal',
            style: Theme.of(context).textTheme.titleMedium),
        if (f.today.steps != null) ...[
          const SizedBox(height: 8),
          LinearProgressIndicator(
              value: (f.today.steps! / f.stepGoal).clamp(0.0, 1.0)),
          Text(
              'Source: ${f.today.stepsSource} / ${f.today.stepsUpdated ?? ''}'),
        ],
        const SizedBox(height: 12),
        field(steps, 'Today\'s total steps'),
        const SizedBox(height: 12),
        Wrap(spacing: 12, runSpacing: 8, children: [
          command('Save Step Total', Icons.save_outlined,
              () => f.setSteps(number(steps, max: 150000))),
          OutlinedButton.icon(
              onPressed: busy || !sync.supported
                  ? null
                  : () async {
                      final accepted = await showDialog<bool>(
                          context: context,
                          builder: (context) => AlertDialog(
                                  title: const Text('Read Today\'s Steps?'),
                                  content: const Text(
                                      'Read-only access to today\'s Health Connect or Apple Health total. It stays on this device and replaces, rather than adds to, the current count. Health-service totals may include other apps or manual records.'),
                                  actions: [
                                    TextButton(
                                        onPressed: () =>
                                            Navigator.pop(context, false),
                                        child: const Text('Cancel')),
                                    TextButton(
                                        onPressed: () =>
                                            Navigator.pop(context, true),
                                        child: const Text('Continue'))
                                  ]));
                      if (accepted != true || !mounted) return;
                      await run(() async {
                        final snapshot = await sync.readToday();
                        if (!mounted) return;
                        await f.setSteps(snapshot.steps,
                            source: snapshot.source,
                            observedAt: snapshot.observedAt);
                        if (mounted) steps.text = snapshot.steps.toString();
                      });
                    },
              icon: const Icon(Icons.sync),
              label: const Text('Sync Steps')),
          if (f.today.steps != null)
            IconButton(
                tooltip: 'Delete Step Record',
                onPressed: busy
                    ? null
                    : () => run(() async {
                          await f.clearSteps();
                          steps.clear();
                        }),
                icon: const Icon(Icons.delete_outline)),
        ]),
        if (!sync.supported)
          const Text(
              'Smartphone sync requires the Android or iPhone app. Manual tracking works here.'),
        TextButton.icon(
            onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                    builder: (_) => const HealthPrivacyScreen())),
            icon: const Icon(Icons.privacy_tip_outlined),
            label: const Text('Step Data Privacy')),
        heading('Strength and sport'),
        Text(
            '${f.strengthSessionsThisWeek(w.history)} / ${f.strengthGoal} strength sessions logged this week (Monday to today). Your starting goal is 2-3 sessions per week; adjust it in Goals.'),
        const SizedBox(height: 12),
        SegmentedButton<String>(
            style: const ButtonStyle(
                padding: WidgetStatePropertyAll(
                    EdgeInsets.symmetric(horizontal: 12))),
            segments: const [
              ButtonSegment(
                  value: 'Strength',
                  icon: Icon(Icons.fitness_center),
                  label: Text('Weights')),
              ButtonSegment(
                  value: 'Sport',
                  icon: Icon(Icons.sports_tennis),
                  label: Text('Sport'))
            ],
            selected: {activity},
            onSelectionChanged: busy
                ? null
                : (value) => setState(() => activity = value.first)),
        if (activity == 'Sport')
          DropdownButtonFormField<String>(
              isExpanded: true,
              value: sport,
              decoration: const InputDecoration(labelText: 'Sport played'),
              items: [
                for (final name in [
                  'Badminton',
                  'Tennis',
                  'Football',
                  'Cricket',
                  'Basketball',
                  'Swimming',
                  'Other'
                ])
                  DropdownMenuItem(value: name, child: Text(name))
              ],
              onChanged:
                  busy ? null : (value) => setState(() => sport = value!)),
        const SizedBox(height: 12),
        field(duration, 'Duration (minutes)'),
        const SizedBox(height: 12),
        Align(
            alignment: Alignment.centerLeft,
            child: command('Log Session', Icons.add, () async {
              w.addExerciseSession(ExerciseSession(
                  id: DateTime.now().microsecondsSinceEpoch.toString(),
                  type: activity == 'Strength' ? 'Strength' : 'Sport: $sport',
                  durationMin: number(duration, min: 1, max: 720),
                  calories: 0,
                  time: TimeOfDay.now().format(context)));
              await w.save();
            })),
        for (final session in w.today.exerciseSessions)
          ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(session.type),
              subtitle:
                  Text('${session.durationMin} minutes / ${session.time}'),
              trailing: IconButton(
                  tooltip: 'Delete Session',
                  onPressed: busy
                      ? null
                      : () => run(() async {
                            w.removeExerciseSession(session.id);
                            await w.save();
                            await w.saveExtended();
                          }),
                  icon: const Icon(Icons.delete_outline))),
        const Text(
            'Duration-only entries do not estimate calories. Your step goal is a personal goal, not a requirement for everyone.'),
      ]);

  Widget sleep() => page([
        heading('Sleep stages'),
        const Text(
            'Enter measured stages from a sleep tracker or report, in minutes. A phone alone does not measure REM, core or deep sleep. No stages are inferred from your bedtime.'),
        const SizedBox(height: 12),
        Wrap(spacing: 16, runSpacing: 12, children: [
          for (var i = 0; i < 3; i++)
            field(stages[i], '${['Core', 'REM', 'Deep'][i]} (minutes)')
        ]),
        const SizedBox(height: 20),
        Align(
            alignment: Alignment.centerLeft,
            child: command('Save Sleep Stages', Icons.save_outlined, () async {
              final values =
                  stages.map((field) => number(field, max: 1440)).toList();
              final total = FoundationStore.sleepStageTotal(
                  values[0], values[1], values[2]);
              w.updateToday(
                  core: values[0],
                  rem: values[1],
                  deep: values[2],
                  sleepMinutes: total);
              await w.save();
            })),
        heading('Today\'s logged sleep'),
        if (w.today.coreMinutes + w.today.remMinutes + w.today.deepMinutes == 0)
          const Text('Sleep stages not logged.'),
        if (w.today.coreMinutes + w.today.remMinutes + w.today.deepMinutes >
            0) ...[
          for (final item in [
            ('Core', w.today.coreMinutes),
            ('REM', w.today.remMinutes),
            ('Deep', w.today.deepMinutes)
          ])
            ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(item.$1),
                trailing: Text('${item.$2} min')),
          Text(
              'Asleep: ${w.today.coreMinutes + w.today.remMinutes + w.today.deepMinutes} minutes / manually entered'),
          if (w.today.coreMinutes + w.today.remMinutes + w.today.deepMinutes !=
              w.today.sleepMinutes)
            const Text(
                'The stage total differs from the separately logged duration. Review both entries.'),
        ],
        const SizedBox(height: 12),
        const Text(
            'Sleep stages are estimates from their source device, not a diagnosis.'),
      ]);

  Widget nutrition() => page([
        heading('Daily protein target'),
        const Text(
            'Your chosen starting formula is 1 g of dietary protein per kg of body weight per day. This is separate from the weight of protein-rich food on your plate.'),
        const SizedBox(height: 12),
        Wrap(spacing: 16, runSpacing: 12, children: [
          field(weight, 'Body weight (kg)', decimal: true),
          field(factor, 'Protein (g per kg)', decimal: true)
        ]),
        const SizedBox(height: 12),
        Align(
            alignment: Alignment.centerLeft,
            child: command('Apply Protein Target', Icons.check, () async {
              final kg = double.tryParse(weight.text),
                  ratio = double.tryParse(factor.text);
              if (kg == null ||
                  !kg.isFinite ||
                  kg <= 0 ||
                  kg > 500 ||
                  ratio == null) {
                throw ArgumentError('Check body weight and protein factor');
              }
              await f.setGoals(f.stepGoal, f.strengthGoal, ratio);
              w.healthWeightKg = kg.toString();
              w.goals.dailyProteinG = f.proteinTarget(kg)!.round();
              await w.save();
              await w.saveExtended();
            })),
        const SizedBox(height: 12),
        ListenableBuilder(
            listenable: Listenable.merge([weight, factor]),
            builder: (context, _) {
              final kg = double.tryParse(weight.text),
                  ratio = double.tryParse(factor.text);
              final valid = kg != null &&
                  kg.isFinite &&
                  kg > 0 &&
                  kg <= 500 &&
                  ratio != null &&
                  ratio.isFinite &&
                  ratio >= .1 &&
                  ratio <= 3;
              return Text(valid
                  ? 'Calculated goal: ${(kg * ratio).round()} g/day (rounded)'
                  : 'Body weight is needed to calculate your protein goal.');
            }),
        Text(
            'Meal-log protein today: ${w.today.proteinG} g / existing app goal ${w.goals.dailyProteinG} g'),
        const Text(
            'Goals are editable, not a diet prescription. For kidney disease, pregnancy or a prescribed diet, use your clinician\'s or dietitian\'s target.'),
        heading('Fiber, vitamins and minerals'),
        const Text(
            'Manual intake totals from your food labels or nutrition records. These entries do not diagnose deficiencies or recommend supplements.'),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
            isExpanded: true,
            value: nutrient,
            decoration: const InputDecoration(labelText: 'Nutrient'),
            items: [
              for (final name in nutrientUnits.keys)
                DropdownMenuItem(
                    value: name,
                    child: Text('$name (${nutrientUnits[name]})',
                        maxLines: 1, overflow: TextOverflow.ellipsis))
            ],
            onChanged:
                busy ? null : (value) => setState(() => nutrient = value!)),
        const SizedBox(height: 12),
        field(nutrientAmount, 'Daily total (${nutrientUnits[nutrient]})',
            decimal: true),
        const SizedBox(height: 12),
        Align(
            alignment: Alignment.centerLeft,
            child: command('Set Daily Total', Icons.save_outlined, () async {
              final value = double.tryParse(nutrientAmount.text);
              if (value == null) {
                throw ArgumentError('Enter a valid intake total');
              }
              await f.setNutrient(nutrient, value);
              if (mounted) nutrientAmount.clear();
            })),
        if (f.today.nutrients.isEmpty)
          const Padding(
              padding: EdgeInsets.only(top: 16),
              child: Text(
                  'No micronutrients or fiber logged today. Missing entries are unknown, not zero.')),
        for (final entry in f.today.nutrients.entries)
          ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(entry.key),
              subtitle: Text(
                  '${entry.value} ${nutrientUnits[entry.key]} / manual total'),
              trailing: IconButton(
                  tooltip: 'Delete ${entry.key}',
                  onPressed: busy
                      ? null
                      : () => run(() => f.removeNutrient(entry.key)),
                  icon: const Icon(Icons.delete_outline))),
      ]);

  Widget mind() => page([
        heading('Daily meditation'),
        Text(
            '${w.today.meditationMinutes} / ${w.goals.dailyMeditationMinutes} minutes logged today'),
        const SizedBox(height: 12),
        field(meditation, 'Today\'s meditation total (min)'),
        const SizedBox(height: 12),
        Align(
            alignment: Alignment.centerLeft,
            child: command('Save Meditation', Icons.self_improvement, () async {
              w.updateToday(meditation: number(meditation, max: 1440));
              await w.save();
            })),
        const SizedBox(height: 12),
        const Text(
            'Logging replaces today\'s total, so repeated saves do not add duplicate minutes. Your existing meditation timer and stress check-ins remain free.'),
        heading('This week'),
        for (var i = 0; i < 7; i++)
          Builder(builder: (context) {
            final now = f.clock();
            final date =
                DateTime(now.year, now.month, now.day - now.weekday + 1 + i);
            final key = date.toIso8601String().split('T').first;
            final minutes = w.history
                .where((d) => d.date == key)
                .firstOrNull
                ?.meditationMinutes;
            return ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(minutes != null && minutes > 0
                    ? Icons.check_circle_outline
                    : Icons.radio_button_unchecked),
                title: Text('${[
                  'Mon',
                  'Tue',
                  'Wed',
                  'Thu',
                  'Fri',
                  'Sat',
                  'Sun'
                ][i]} / $key'),
                subtitle: Text(minutes != null && minutes > 0
                    ? '$minutes minutes logged'
                    : 'Not logged'));
          }),
      ]);

  Widget community() => page([
        Image.asset('assets/images/wellness_icon.png',
            height: 64, alignment: Alignment.centerLeft),
        heading('Together we grow stronger'),
        Text('Together we are stronger.',
            style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 12),
        const Text(
            'Existing WhatsApp wellness group / admin-led announcements. Intended as the free community entry point. No health records, logs or contact details are shared from this app.'),
        const SizedBox(height: 12),
        const ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.link_off),
            title: Text('Invitation link pending')),
        const Divider(height: 32),
        heading('Professional circle'),
        const Text(
            'Planned for Pro and Max: a separate, moderated circle for professionals focused on shared wellness goals and accountability. The group, invitation and membership approval process have not been configured. Access is not available or being sold yet.'),
        const SizedBox(height: 12),
        const Text(
            'This is not a clinical service. No human coaching, professional verification or medical supervision is promised.'),
        const SizedBox(height: 12),
        Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
                onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                        builder: (_) => const PremiumScreen())),
                icon: const Icon(Icons.workspace_premium_outlined),
                label: const Text('View Plans'))),
      ]);

  Future<void> goals() async {
    final stepGoal = TextEditingController(text: f.stepGoal.toString());
    var strength = f.strengthGoal;
    try {
      final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => StatefulBuilder(
              builder: (context, setDialog) => AlertDialog(
                      title: const Text('Personal Goals'),
                      content:
                          Column(mainAxisSize: MainAxisSize.min, children: [
                        TextField(
                            controller: stepGoal,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                                labelText: 'Daily step goal')),
                        const SizedBox(height: 16),
                        Row(children: [
                          const Expanded(
                              child: Text('Strength sessions / week')),
                          IconButton(
                              tooltip: 'Fewer sessions',
                              onPressed: strength > 1
                                  ? () => setDialog(() => strength--)
                                  : null,
                              icon: const Icon(Icons.remove)),
                          Text('$strength'),
                          IconButton(
                              tooltip: 'More sessions',
                              onPressed: strength < 7
                                  ? () => setDialog(() => strength++)
                                  : null,
                              icon: const Icon(Icons.add))
                        ]),
                      ]),
                      actions: [
                        TextButton(
                            onPressed: () => Navigator.pop(context, false),
                            child: const Text('Cancel')),
                        TextButton(
                            onPressed: () => Navigator.pop(context, true),
                            child: const Text('Save'))
                      ])));
      if (confirmed == true) {
        await run(() => f.setGoals(
            number(stepGoal, min: 1, max: 100000), strength, f.proteinPerKg));
      }
    } finally {
      stepGoal.dispose();
    }
  }

  @override
  Widget build(BuildContext context) => DefaultTabController(
      length: 6,
      initialIndex: widget.initialIndex,
      child: Scaffold(
        appBar: AppBar(
            title: const Text('Daily Foundations'),
            actions: [
              IconButton(
                  tooltip: 'Personal Goals',
                  onPressed: initialized && !busy ? goals : null,
                  icon: const Icon(Icons.tune))
            ],
            bottom: const TabBar(isScrollable: true, tabs: [
              Tab(text: 'Diet'),
              Tab(text: 'Activity'),
              Tab(text: 'Sleep'),
              Tab(text: 'Nutrition'),
              Tab(text: 'Mind'),
              Tab(text: 'Community')
            ])),
        body: loading
            ? const Center(child: CircularProgressIndicator())
            : !initialized
                ? Center(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(error ?? 'Could not load records'),
                    TextButton(
                        onPressed: initialize, child: const Text('Retry'))
                  ]))
                : ListenableBuilder(
                    listenable: Listenable.merge([f, w]),
                    builder: (context, _) => Column(children: [
                          if (busy) const LinearProgressIndicator(),
                          if (error != null)
                            Padding(
                                padding: const EdgeInsets.all(12),
                                child: Text(error!,
                                    style: TextStyle(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .error))),
                          Expanded(
                              child: TabBarView(children: [
                            diet(),
                            movement(),
                            sleep(),
                            nutrition(),
                            mind(),
                            community()
                          ])),
                        ])),
      ));
}

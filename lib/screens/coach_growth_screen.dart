import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

class CoachGrowthScreen extends StatefulWidget {
  const CoachGrowthScreen({super.key, this.client});
  final http.Client? client;

  @override
  State<CoachGrowthScreen> createState() => _CoachGrowthScreenState();
}

class _CoachGrowthScreenState extends State<CoachGrowthScreen> {
  late final http.Client _client = widget.client ?? http.Client();
  final Map<String, int> _members = {'plus': 20, 'pro': 8, 'max': 2};
  Map<String, dynamic>? _catalog;
  Map<String, dynamic>? _result;
  String _tier = 'plus';
  String _practice = 'fitness';
  String _tool = 'offer_architect';
  bool _consent = false;
  bool _loading = true;
  bool _busy = false;
  String? _error;

  Uri _url(String path) {
    const override = String.fromEnvironment('COACH_API_BASE');
    final origin = ['http', 'https'].contains(Uri.base.scheme)
        ? Uri.base.origin
        : 'http://127.0.0.1:8787';
    return Uri.parse(override.isEmpty ? origin : override).resolve(path);
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _client.close();
    super.dispose();
  }

  List<Map<String, dynamic>> get _tiers =>
      (_catalog?['tiers'] as List? ?? const []).cast<Map<String, dynamic>>();

  Map<String, dynamic>? get _selectedTier {
    for (final tier in _tiers) {
      if (tier['id'] == _tier) return tier;
    }
    return null;
  }

  List<Map<String, dynamic>> get _tools =>
      (_selectedTier?['tools'] as List? ?? const [])
          .cast<Map<String, dynamic>>();

  Future<void> _load() async {
    try {
      final response = await _client.get(_url('/api/coach-studio/catalog'));
      if (response.statusCode != 200) throw Exception();
      if (mounted) {
        setState(() {
          _catalog = jsonDecode(response.body) as Map<String, dynamic>;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Coach Studio could not load. Please refresh and retry.';
        });
      }
    }
  }

  Future<void> _generate() async {
    if (!_consent || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
      _result = null;
    });
    try {
      final response = await _client
          .post(_url('/api/coach-studio/generate'),
              headers: {'Content-Type': 'application/json'},
              body: jsonEncode({
                'tier': _tier,
                'tool_id': _tool,
                'practice': _practice,
                'consent': true,
              }))
          .timeout(const Duration(seconds: 45));
      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode != 200) {
        throw StateError(decoded['detail'] is String
            ? decoded['detail'] as String
            : 'Gemini could not create this draft. Please retry.');
      }
      if (mounted) setState(() => _result = decoded);
    } catch (e) {
      if (mounted) {
        setState(() => _error = e is StateError
            ? e.message.toString()
            : 'Gemini could not create this draft. Please retry.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  int get _grossMonthly => _tiers.fold<int>(0, (sum, tier) {
        final price = tier['price'] as int;
        return sum + price * (_members[tier['id']] ?? 0);
      });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Coach Growth Studio')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1120),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 36),
                  children: [
                    Text('Build a coaching business clients can grow with',
                        style: theme.textTheme.headlineMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: const Color(0xff164d43))),
                    const SizedBox(height: 8),
                    Text(
                        'Use Gemini to turn your expertise into clear offers, repeatable client experiences, and thoughtful next steps.',
                        style: theme.textTheme.titleMedium),
                    const SizedBox(height: 20),
                    _revenuePanel(theme),
                    const SizedBox(height: 24),
                    Text('Choose your growth layer',
                        style: theme.textTheme.titleLarge
                            ?.copyWith(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 12),
                    _tierSelector(theme),
                    const SizedBox(height: 24),
                    _toolBuilder(theme),
                    if (_busy)
                      const Padding(
                          padding: EdgeInsets.symmetric(vertical: 22),
                          child: Column(children: [
                            LinearProgressIndicator(),
                            SizedBox(height: 10),
                            Text('Gemini is shaping your coach-ready draft...')
                          ])),
                    if (_error != null)
                      Padding(
                          padding: const EdgeInsets.only(top: 16),
                          child: Text(_error!,
                              style: TextStyle(color: theme.colorScheme.error))),
                    if (_result != null) _resultPanel(theme),
                    const SizedBox(height: 20),
                    const Text(
                        'Research-informed design: adaptive, goal-oriented coaching; useful context before recommendations; and human review. These are design principles, not evidence that Aayu has proven health or business outcomes.',
                        style: TextStyle(fontSize: 12, color: Color(0xff596b64))),
                    if (_error != null && _catalog == null)
                      Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                              onPressed: _load,
                              icon: const Icon(Icons.refresh),
                              label: const Text('Retry'))),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _revenuePanel(ThemeData theme) => Card(
        color: const Color(0xff143f37),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Illustrative monthly offer mix',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            const Text('Adjust client counts to model gross recurring revenue.',
                style: TextStyle(color: Color(0xffd7e9e1))),
            const SizedBox(height: 12),
            for (final tier in _tiers)
              Row(children: [
                Expanded(
                    child: Text('${tier['name']} · ₹${tier['price']}/mo',
                        style: const TextStyle(color: Colors.white))),
                IconButton(
                    tooltip: 'Remove one ${tier['name']} client',
                    onPressed: (_members[tier['id']] ?? 0) == 0
                        ? null
                        : () => setState(() => _members[tier['id']] =
                            (_members[tier['id']] ?? 0) - 1),
                    icon: const Icon(Icons.remove_circle_outline,
                        color: Colors.white)),
                SizedBox(
                    width: 34,
                    child: Text('${_members[tier['id']]}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white))),
                IconButton(
                    tooltip: 'Add one ${tier['name']} client',
                    onPressed: () => setState(() => _members[tier['id']] =
                        (_members[tier['id']] ?? 0) + 1),
                    icon: const Icon(Icons.add_circle_outline,
                        color: Colors.white)),
              ]),
            const Divider(color: Color(0xff66867c)),
            Row(children: [
              const Expanded(
                  child: Text('Illustrative gross / month',
                      style: TextStyle(
                          color: Colors.white, fontWeight: FontWeight.w700))),
              Text('₹${_grossMonthly.toString()}',
                  style: const TextStyle(
                      color: Color(0xffd9f26a),
                      fontSize: 22,
                      fontWeight: FontWeight.w800)),
            ]),
            const SizedBox(height: 4),
            const Text(
                'Before costs, taxes, payment fees, refunds, churn, and delivery capacity. No earnings are guaranteed.',
                style: TextStyle(color: Color(0xffd7e9e1), fontSize: 11)),
          ]),
        ),
      );

  Widget _tierSelector(ThemeData theme) => Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          for (final tier in _tiers)
            ChoiceChip(
              selected: _tier == tier['id'],
              label: Text('${tier['name']}  ·  ₹${tier['price']}'),
              onSelected: (_) => setState(() {
                _tier = tier['id'] as String;
                _tool = (tier['tools'] as List).first['id'] as String;
                _result = null;
              }),
            )
        ],
      );

  Widget _toolBuilder(ThemeData theme) => Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Icon(Icons.auto_awesome, color: Color(0xff16735f)),
              const SizedBox(width: 8),
              Expanded(
                  child: Text('Gemini business workbench',
                      style: theme.textTheme.titleLarge
                          ?.copyWith(fontWeight: FontWeight.w700))),
              const Chip(label: Text('Live AI demo')),
            ]),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _tool,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Coach workflow'),
              items: _tools
                  .map((tool) => DropdownMenuItem<String>(
                      value: tool['id'] as String,
                      child: Text(tool['title'] as String,
                          overflow: TextOverflow.ellipsis)))
                  .toList(),
              onChanged: _busy
                  ? null
                  : (value) => setState(() {
                        if (value != null) {
                          _tool = value;
                          _result = null;
                        }
                      }),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _practice,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Your specialty'),
              items: (_catalog?['practices'] as List? ?? const [])
                  .cast<Map<String, dynamic>>()
                  .map((practice) => DropdownMenuItem<String>(
                      value: practice['id'] as String,
                      child: Text(practice['label'] as String)))
                  .toList(),
              onChanged: _busy
                  ? null
                  : (value) => setState(() {
                        if (value != null) _practice = value;
                      }),
            ),
            const SizedBox(height: 10),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _consent,
              onChanged: _busy
                  ? null
                  : (value) => setState(() => _consent = value ?? false),
              title: const Text('Send only this specialty and tool choice to Gemini'),
              subtitle: const Text(
                  'No client names, health records, or contact details are included.'),
            ),
            FilledButton.icon(
                onPressed: _consent && !_busy ? _generate : null,
                icon: const Icon(Icons.auto_awesome),
                label: const Text('Create coach-ready draft')),
          ]),
        ),
      );

  Widget _resultPanel(ThemeData theme) {
    final data = _result!;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
                child: Text(data['title'] as String,
                    style: theme.textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.w700))),
            const Chip(label: Text('Gemini generated')),
          ]),
          const SizedBox(height: 6),
          Text(data['positioning'] as String),
          _listSection('What clients receive', data['deliverables'] as List),
          _listSection('Coach delivery rhythm', data['workflow'] as List),
          const SizedBox(height: 8),
          Text('Natural next offer',
              style: theme.textTheme.titleSmall
                  ?.copyWith(fontWeight: FontWeight.w700)),
          Text(data['next_offer'] as String),
          const SizedBox(height: 10),
          Text('Keep it responsible',
              style: theme.textTheme.titleSmall
                  ?.copyWith(fontWeight: FontWeight.w700)),
          Text(data['guardrail'] as String),
          const SizedBox(height: 12),
          Text(data['notice'] as String,
              style: const TextStyle(fontSize: 12, color: Color(0xff596b64))),
        ]),
      ),
    );
  }

  Widget _listSection(String title, List items) => Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
          for (final item in items)
            Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('•  '),
                  Expanded(child: Text(item as String)),
                ])),
        ]),
      );
}

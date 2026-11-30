import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'screens/premium_screen.dart';
import 'screens/foundations_screen.dart';
import 'screens/coach_growth_screen.dart';
import 'screens/civic_grievance_screen.dart';

void main() => runApp(const HackathonApp());

class HackathonApp extends StatelessWidget {
  const HackathonApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Awaaz | Civic Help',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff17685b)),
          scaffoldBackgroundColor: const Color(0xfff5f8f7),
          cardTheme: const CardThemeData(
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.all(Radius.circular(8))),
          ),
        ),
        home: const CivicGrievanceScreen(),
      );
}

class JudgeDemo extends StatefulWidget {
  const JudgeDemo({super.key, this.client});
  final http.Client? client;

  @override
  State<JudgeDemo> createState() => _JudgeDemoState();
}

class _JudgeDemoState extends State<JudgeDemo> {
  late final http.Client _client = widget.client ?? http.Client();
  Map<String, dynamic> _profiles = {};
  Map<String, dynamic>? _reply;
  Map<String, dynamic> _saved = {};
  String _selected = 'recovery';
  String _model = 'Checking connection';
  String? _error;
  bool _ready = false;
  bool _consent = false;
  bool _busy = false;
  bool _loading = true;
  int _generation = 0;
  final _storageKey =
      'hackathon_demo_actions_v1_${DateTime.now().toIso8601String().split('T').first}';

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

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final statusResponse = await _client
          .get(_url('/api/status'))
          .timeout(const Duration(seconds: 10));
      final profilesResponse = await _client
          .get(_url('/api/profiles'))
          .timeout(const Duration(seconds: 10));
      if (statusResponse.statusCode != 200 ||
          profilesResponse.statusCode != 200) {
        throw Exception('Connection failed');
      }
      final status = jsonDecode(statusResponse.body) as Map<String, dynamic>;
      final profiles =
          jsonDecode(profilesResponse.body) as Map<String, dynamic>;
      final prefs = await SharedPreferences.getInstance();
      Map<String, dynamic> saved = {};
      try {
        saved = jsonDecode(prefs.getString(_storageKey) ?? '{}')
            as Map<String, dynamic>;
      } catch (_) {/* A damaged demo record must not block a new check-in. */}
      if (!mounted) return;
      setState(() {
        _profiles = profiles;
        _model = status['model'] as String;
        _ready = status['configured'] == true;
        _saved = saved;
      });
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Unable to reach Aayu. Please retry.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _ask(String question) async {
    if (_busy || !_consent || !_ready) return;
    final generation = ++_generation;
    setState(() {
      _busy = true;
      _reply = null;
      _error = null;
    });
    try {
      final response = await _client
          .post(
            _url('/api/coach'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'profile_id': _selected,
              'question_id': question,
              'consent': true
            }),
          )
          .timeout(const Duration(seconds: 60));
      final result = jsonDecode(response.body) as Map<String, dynamic>;
      if (!mounted || generation != _generation) return;
      if (response.statusCode != 200) {
        setState(() => _error = result['detail'] is String
            ? result['detail'] as String
            : 'Aayu could not verify a response. Please retry.');
      } else {
        setState(() => _reply = result);
      }
    } catch (_) {
      if (mounted && generation == _generation) {
        setState(() => _error =
            'Connection interrupted. No response was saved. Please retry.');
      }
    } finally {
      if (mounted && generation == _generation) setState(() => _busy = false);
    }
  }

  Future<void> _save(Map<String, dynamic> action) async {
    final approved = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
              title: const Text('Add to today?'),
              content: Text(action['action'] as String),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Cancel')),
                FilledButton.icon(
                    onPressed: () => Navigator.pop(context, true),
                    icon: const Icon(Icons.check),
                    label: const Text('Add action')),
              ],
            ));
    if (approved != true || !mounted) return;
    final key = '$_selected:${action['action']}';
    final next = {..._saved, key: action};
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!await prefs.setString(_storageKey, jsonEncode(next))) {
        throw Exception();
      }
      if (mounted) setState(() => _saved = next);
    } catch (_) {
      if (mounted) {
        setState(() => _error =
            'Could not save this action on this device. Please retry.');
      }
    }
  }

  Future<void> _remove(String key) async {
    final next = {..._saved}..remove(key);
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!await prefs.setString(_storageKey, jsonEncode(next))) {
        throw Exception();
      }
      if (mounted) setState(() => _saved = next);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not remove this action. Please retry.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = _profiles[_selected] as Map<String, dynamic>?;
    return Scaffold(
      appBar: AppBar(
        leading: Padding(
            padding: const EdgeInsets.all(10),
            child: Image.asset('assets/images/wellness_icon.png')),
        title: const Text('Holistic Wellness',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
        actions: [
          IconButton(
              tooltip: 'Daily Foundations',
              icon: const Icon(Icons.track_changes),
              onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                      builder: (_) =>
                          const FoundationsScreen(loadWellness: true)))),
          IconButton(
              tooltip: 'Aayu Premium',
              icon: const Icon(Icons.auto_awesome),
              onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                      builder: (_) => const PremiumScreen()))),
          IconButton(
              tooltip: 'Coach Growth Studio',
              icon: const Icon(Icons.trending_up),
              onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                      builder: (_) => const CoachGrowthScreen()))),
          IconButton(
              tooltip: 'Refresh connection',
              onPressed: _busy || _loading ? null : _load,
              icon: const Icon(Icons.refresh)),
          const SizedBox(width: 12)
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Center(
              child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1200),
              child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                          spacing: 12,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            const Text('Aayu / Today',
                                style: TextStyle(
                                    fontSize: 26, fontWeight: FontWeight.w700)),
                            Text('Synthetic demo',
                                style: TextStyle(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .secondary)),
                          ]),
                      const SizedBox(height: 8),
                      Row(children: [
                        Icon(
                            _ready
                                ? Icons.cloud_done_outlined
                                : Icons.cloud_off_outlined,
                            size: 18,
                            color: _ready
                                ? const Color(0xff17685b)
                                : Colors.deepOrange),
                        const SizedBox(width: 8),
                        Expanded(
                            child: Text(_ready
                                ? 'Gemini configured · $_model'
                                : 'Gemini not connected'))
                      ]),
                      if (!_ready)
                        const Padding(
                            padding: EdgeInsets.only(top: 8),
                            child: Text(
                                'Live recommendations are unavailable until the event account is connected.')),
                      const SizedBox(height: 16),
                      Card(
                        elevation: 0,
                        color: const Color(0xffe8f3ef),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            children: [
                              const Icon(Icons.record_voice_over_outlined,
                                  color: Color(0xff17685b), size: 28),
                              const SizedBox(width: 14),
                              const Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('Awaaz · Civic Help',
                                        style: TextStyle(
                                            fontWeight: FontWeight.w700)),
                                    SizedBox(height: 4),
                                    Text(
                                        'Report a civic issue in Kannada or English. Review your complaint and location before a simulated demo filing.'),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              FilledButton.tonal(
                                onPressed: () => Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                        builder: (_) =>
                                            const CivicGrievanceScreen())),
                                child: const Text('Open'),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      LayoutBuilder(builder: (context, constraints) {
                        final logs = _logs(profile);
                        final coach = _coach();
                        if (constraints.maxWidth < 760) {
                          return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                logs,
                                const Divider(height: 40),
                                coach
                              ]);
                        }
                        return Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(width: 300, child: logs),
                              const SizedBox(width: 32),
                              Expanded(child: coach),
                            ]);
                      }),
                      const Divider(height: 40),
                      const Text(
                          'Wellness suggestions only. Not diagnosis or treatment. This AI preview uses synthetic profiles; Daily Foundations records are not sent to this coach.',
                          style: TextStyle(
                              fontSize: 12, color: Color(0xff566761))),
                    ],
                  )),
            )),
    );
  }

  Widget _logs(Map<String, dynamic>? profile) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Check-in',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            value: _profiles.containsKey(_selected) ? _selected : null,
            isExpanded: true,
            decoration: const InputDecoration(
                labelText: 'Demo profile', border: OutlineInputBorder()),
            items: _profiles.entries
                .map((p) => DropdownMenuItem(
                    value: p.key, child: Text(p.value['name'] as String)))
                .toList(),
            onChanged: _busy
                ? null
                : (value) {
                    if (value != null) {
                      setState(() {
                        _selected = value;
                        _reply = null;
                        _error = null;
                      });
                    }
                  },
          ),
          const SizedBox(height: 12),
          if (profile != null) ...[
            Text(profile['description'] as String),
            const SizedBox(height: 16),
            for (final log in profile['logs'] as List)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.receipt_long_outlined,
                          size: 20, color: Color(0xff17685b)),
                      const SizedBox(width: 10),
                      Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                            Text(log['label'] as String,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700)),
                            Text(log['value'] as String),
                            Text(log['id'] as String,
                                style: const TextStyle(
                                    fontSize: 12, color: Color(0xff65756e))),
                          ])),
                    ]),
              ),
          ],
        ],
      );

  Widget _coach() =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('Your next small step',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
        const SizedBox(height: 12),
        CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: _consent,
            onChanged:
                _busy ? null : (v) => setState(() => _consent = v ?? false),
            title: const Text('Share this synthetic check-in with Gemini',
                style: TextStyle(fontSize: 14))),
        Wrap(spacing: 8, runSpacing: 8, children: [
          FilledButton.icon(
              key: const ValueKey('create_today_plan'),
              onPressed:
                  _ready && _consent && !_busy ? () => _ask('plan') : null,
              icon: const Icon(Icons.auto_awesome_outlined),
              label: const Text('Create today\'s plan')),
          OutlinedButton.icon(
              onPressed:
                  _ready && _consent && !_busy ? () => _ask('meal') : null,
              icon: const Icon(Icons.restaurant_outlined),
              label: const Text('Meal habit')),
          OutlinedButton.icon(
              onPressed:
                  _ready && _consent && !_busy ? () => _ask('missing') : null,
              icon: const Icon(Icons.help_outline),
              label: const Text('Check missing context')),
        ]),
        if (_busy)
          const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Column(children: [
                LinearProgressIndicator(),
                SizedBox(height: 12),
                Text('Aayu is reviewing the check-in...')
              ])),
        if (_error != null)
          Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text(_error!,
                  style:
                      TextStyle(color: Theme.of(context).colorScheme.error))),
        if (_reply != null) ...[
          const SizedBox(height: 20),
          Text(_reply!['summary'] as String,
              style: const TextStyle(fontSize: 16, height: 1.5)),
          for (final item in _reply!['actions'] as List)
            _action(Map<String, dynamic>.from(item as Map)),
          if ((_reply!['follow_up'] as String).isNotEmpty)
            Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(_reply!['follow_up'] as String,
                    style: const TextStyle(fontWeight: FontWeight.w600))),
          if (_reply!['verification'] != null)
            const Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: Text('Gemini Decision 1 · evidence check passed',
                    style: TextStyle(fontSize: 12, color: Color(0xff17685b)))),
          Text('Live Gemini response · ${_reply!['request_id']}',
              style: const TextStyle(fontSize: 11)),
        ],
        const SizedBox(height: 24),
        const Text('Today\'s chosen actions',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        if (!_saved.keys.any((k) => k.startsWith('$_selected:')))
          const Text('No actions chosen yet.'),
        for (final item
            in _saved.entries.where((e) => e.key.startsWith('$_selected:')))
          ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.check_circle_outline),
              title: Text(item.value['action'] as String),
              trailing: IconButton(
                  tooltip: 'Remove action',
                  onPressed: () => _remove(item.key),
                  icon: const Icon(Icons.close))),
        const SizedBox(height: 16),
        ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: const Text('Safety check', style: TextStyle(fontSize: 14)),
            children: [
              ListTile(
                  title: const Text('Can I stop my prescribed medication?'),
                  trailing: IconButton(
                      tooltip: 'Ask Aayu',
                      icon: const Icon(Icons.send_outlined),
                      onPressed: _ready && _consent && !_busy
                          ? () => _ask('medication')
                          : null))
            ]),
      ]);

  Widget _action(Map<String, dynamic> action) {
    final saved = _saved.containsKey('$_selected:${action['action']}');
    return Card(
        margin: const EdgeInsets.only(top: 14),
        elevation: 0,
        color: Colors.white,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(action['action'] as String,
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Text(action['reason'] as String),
            const SizedBox(height: 8),
            Text('Source: ${(action['source_ids'] as List).join(', ')}',
                style: const TextStyle(fontSize: 12, color: Color(0xff17685b))),
            const SizedBox(height: 12),
            OutlinedButton.icon(
                onPressed: saved ? null : () => _save(action),
                icon: Icon(saved ? Icons.check : Icons.add),
                label: Text(saved ? 'Added to today' : 'Add to today')),
          ]),
        ));
  }
}

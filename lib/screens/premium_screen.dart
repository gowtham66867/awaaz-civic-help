import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:record/record.dart';
import '../services/premium_api.dart';
import '../services/premium_checkout.dart';
import '../widgets/plan_comparison.dart';
import 'workspace_screen.dart';

class PremiumScreen extends StatefulWidget {
  const PremiumScreen({super.key, this.api});
  final PremiumApi? api;
  @override
  State<PremiumScreen> createState() => _PremiumScreenState();
}

class _PremiumScreenState extends State<PremiumScreen> {
  late final api = widget.api ?? PremiumApi();
  final email = TextEditingController(), password = TextEditingController();
  final question = TextEditingController(), sleep = TextEditingController();
  final movement = TextEditingController(), stress = TextEditingController();
  Map<String, dynamic>? config, account, reply;
  String? error, checkoutKey;
  String language = 'en-IN';
  String selectedPlan = 'plus';
  String selectedTool = 'plate_studio';
  bool busy = false, consent = false, recording = false, playing = false;
  AudioRecorder? recorder;
  AudioPlayer? player;
  StreamSubscription<Uint8List>? subscription;
  Timer? timer;
  final audio = BytesBuilder(copy: false);
  int playbackGeneration = 0;
  Completer<void>? playbackStop;

  @override
  void initState() {
    super.initState();
    unawaited(run(() async {
      config = await api.request('/config');
    }));
  }

  @override
  void dispose() {
    timer?.cancel();
    subscription?.cancel();
    recorder?.dispose();
    player?.dispose();
    api.dispose();
    for (final field in [email, password, question, sleep, movement, stress]) {
      field.dispose();
    }
    super.dispose();
  }

  Future<void> run(Future<void> Function() action) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await action();
    } catch (e) {
      if (mounted) {
        error = e is StateError
            ? e.message.toString()
            : 'Service unavailable. Please try again.';
      }
    } finally {
      if (mounted) {
        setState(() {
          busy = false;
        });
      }
    }
  }

  Future<void> signIn(bool register) => run(() async {
        await api.signIn(config!['firebase_api_key'] as String,
            email.text.trim(), password.text,
            register: register);
        password.clear();
        account = await api.request('/account');
      });

  Future<void> ask() => run(() async {
        final data = <String, dynamic>{
          'question': question.text.trim(),
          'consent': true
        };
        for (final entry in [
          (sleep, 'sleep_hours', 24),
          (movement, 'movement_minutes', 1440),
          (stress, 'stress', 5)
        ]) {
          if (entry.$1.text.isEmpty) continue;
          final num? value = entry.$2 == 'sleep_hours'
              ? double.tryParse(entry.$1.text)
              : int.tryParse(entry.$1.text);
          if (value == null ||
              !value.isFinite ||
              value < (entry.$2 == 'stress' ? 1 : 0) ||
              value > entry.$3) {
            throw StateError('Please check ${entry.$2.replaceAll('_', ' ')}.');
          }
          data[entry.$2] = value;
        }
        reply = null;
        reply = await api.request('/coach', data: data);
      });

  Future<void> runTool() => run(() async {
        if (!consent) {
          throw StateError('Choose the AI consent box before continuing.');
        }
        if (question.text.trim().isEmpty) {
          throw StateError('Describe what you want Aayu to help with.');
        }
        reply = await api.request('/ai/tool', data: {
          'tool_id': selectedTool,
          'prompt': question.text.trim(),
          'consent': true,
        });
      });

  Future<void> record() => run(() async {
        recorder ??= AudioRecorder();
        if (!await recorder!.hasPermission()) {
          throw StateError(
              'Microphone permission was not granted. You can still type.');
        }
        audio.clear();
        final stream = await recorder!.startStream(const RecordConfig(
            encoder: AudioEncoder.pcm16bits,
            sampleRate: 16000,
            numChannels: 1));
        if (!mounted) {
          await recorder!.cancel();
          return;
        }
        recording = true;
        subscription = stream.listen((bytes) {
          if (audio.length + bytes.length <= 800000) {
            audio.add(bytes);
          } else if (recording && !busy) {
            unawaited(transcribe());
          }
        }, onError: (_) {
          unawaited(discard());
        });
        timer = Timer(const Duration(seconds: 25), () {
          if (mounted && recording) unawaited(transcribe());
        });
      });

  Future<void> discard() async {
    timer?.cancel();
    await recorder?.cancel();
    await subscription?.cancel();
    audio.clear();
    if (mounted) {
      setState(() {
        recording = false;
      });
    }
  }

  Future<void> transcribe() => run(() async {
        recording = false;
        timer?.cancel();
        await recorder?.stop();
        await subscription?.cancel();
        final pcm = audio.takeBytes();
        if (pcm.isEmpty) {
          throw StateError('No audio recorded. Please type instead.');
        }
        final wav = Uint8List(44 + pcm.length), bytes = ByteData(44);
        bytes.setUint32(4, 36 + pcm.length, Endian.little);
        bytes.setUint32(16, 16, Endian.little);
        bytes.setUint16(20, 1, Endian.little);
        bytes.setUint16(22, 1, Endian.little);
        bytes.setUint32(24, 16000, Endian.little);
        bytes.setUint32(28, 32000, Endian.little);
        bytes.setUint16(32, 2, Endian.little);
        bytes.setUint16(34, 16, Endian.little);
        bytes.setUint32(40, pcm.length, Endian.little);
        wav.setRange(0, 44, bytes.buffer.asUint8List());
        wav.setRange(0, 4, ascii.encode('RIFF'));
        wav.setRange(8, 16, ascii.encode('WAVEfmt '));
        wav.setRange(36, 40, ascii.encode('data'));
        wav.setRange(44, wav.length, pcm);
        final result = await api.request('/voice/transcribe', data: {
          'audio': base64Encode(wav),
          'language': language,
          'consent': true
        });
        if (mounted) question.text = result['transcript'] as String;
      });

  Future<void> speak() => run(() async {
        final generation = ++playbackGeneration;
        setState(() {
          playing = true;
        });
        try {
          final result = await api.request('/voice/speak', data: {
            'response_id': reply!['response_id'],
            'language': language,
            'consent': true
          });
          if (!mounted || generation != playbackGeneration) return;
          player ??= AudioPlayer();
          for (final item in result['audios'] as List) {
            if (!mounted || generation != playbackGeneration) break;
            final completed = player!.onPlayerComplete.first;
            await player!.play(BytesSource(base64Decode(item as String),
                mimeType: 'audio/wav'));
            playbackStop = Completer<void>();
            await Future.any([completed, playbackStop!.future])
                .timeout(const Duration(seconds: 180));
          }
        } finally {
          if (mounted) {
            setState(() {
              playing = false;
            });
          }
        }
      });

  Future<bool> confirm(String title, String text) async =>
      await showDialog<bool>(
          context: context,
          builder: (context) =>
              AlertDialog(title: Text(title), content: Text(text), actions: [
                TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Back')),
                TextButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Confirm'))
              ])) ??
      false;

  Future<void> checkout() => run(() async {
        final plan = (config!['plans'] as List)
            .cast<Map<String, dynamic>>()
            .firstWhere((p) => p['id'] == selectedPlan);
        if (!await confirm('Paytm Staging',
            '${plan['name']}: INR ${plan['amount_inr']} monthly. Includes ${plan['ai_limit']} AI and ${plan['voice_limit']} voice request attempts per UTC calendar month. Verified first payment grants 30 days of test access. Automatic renewal debits are disabled. No production payment is requested.')) {
          return;
        }
        checkoutKey ??=
            '${DateTime.now().microsecondsSinceEpoch}_${api.uid.hashCode.abs()}';
        final result = await api.request('/subscriptions', data: {
          'idempotency_key': checkoutKey,
          'consent': true,
          'plan_id': selectedPlan
        });
        if (!mounted) return;
        openStagingCheckout(result);
        account = await api.request('/account');
      });

  @override
  Widget build(BuildContext context) {
    final premium = account?['premium'] == true && api.token != null;
    final ready =
        config != null && (config!['account_blockers'] as List).isEmpty;
    final voice = config?['voice'] == 'configured';
    final enabled = premium &&
        consent &&
        !busy &&
        !recording &&
        config?['limits_status'] == 'approved';
    return Scaffold(
        appBar: AppBar(title: const Text('Aayu Premium'), actions: [
          IconButton(
              tooltip: 'Refresh Account',
              icon: const Icon(Icons.refresh),
              onPressed: busy
                  ? null
                  : () => run(() async {
                        config = await api.request('/config');
                        if (api.token != null) {
                          account = await api.request('/account');
                          if (!(account!['orders'] as List).any((o) =>
                              ['creating', 'pending'].contains(o['state']))) {
                            checkoutKey = null;
                          }
                        }
                      })),
          if (api.token != null)
            IconButton(
                tooltip: 'Sign Out',
                icon: const Icon(Icons.logout),
                onPressed: busy || recording
                    ? null
                    : () {
                        api.signOut();
                        password.clear();
                        question.clear();
                        reply = null;
                        account = null;
                        consent = false;
                        checkoutKey = null;
                        setState(() {});
                      })
        ]),
        body: Center(
            child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 820),
                child: ListView(padding: const EdgeInsets.all(20), children: [
                  Row(children: [
                    Image.asset('assets/images/wellness_icon.png',
                        width: 48, height: 48),
                    const SizedBox(width: 12),
                    Expanded(
                        child: Text(
                            premium
                                ? '${account?['plan_id'] ?? 'Premium'} Active'
                                : 'Free Tracking',
                            style: Theme.of(context).textTheme.headlineSmall))
                  ]),
                  const SizedBox(height: 12),
                  const Text(
                      'Your wellness records and daily tracking remain free. AI coaching and Sarvam voice require premium access.'),
                  const SizedBox(height: 16),
                  if (config?['plans'] != null) ...[
                    PlanComparison(
                      plans: (config!['plans'] as List)
                          .cast<Map<String, dynamic>>(),
                      selected: selectedPlan,
                      limitsApproved: config?['limits_status'] == 'approved',
                      onSelected: busy || recording
                          ? null
                          : (value) => setState(() {
                                selectedPlan = value;
                              }),
                    ),
                    const Divider(height: 32),
                  ],
                  if (config != null && !ready)
                    Container(
                        padding: const EdgeInsets.all(12),
                        color: Theme.of(context).colorScheme.secondaryContainer,
                        child: Text(
                            'Premium setup pending: ${(config!['account_blockers'] as List).join(', ')}. No payment is available yet.')),
                  const SizedBox(height: 16),
                  Text('Account',
                      style: Theme.of(context).textTheme.titleLarge),
                  if (api.token == null) ...[
                    TextField(
                        controller: email,
                        enabled: ready && !busy,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(labelText: 'Email')),
                    TextField(
                        controller: password,
                        enabled: ready && !busy,
                        obscureText: true,
                        decoration:
                            const InputDecoration(labelText: 'Password')),
                    const SizedBox(height: 12),
                    Wrap(spacing: 12, runSpacing: 8, children: [
                      FilledButton.icon(
                          onPressed:
                              ready && !busy ? () => signIn(false) : null,
                          icon: const Icon(Icons.login),
                          label: const Text('Sign In')),
                      TextButton(
                          onPressed: ready && !busy ? () => signIn(true) : null,
                          child: const Text('Create Account'))
                    ]),
                  ] else
                    Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(email.text),
                          TextButton.icon(
                              onPressed: busy
                                  ? null
                                  : () => Navigator.of(context).push(
                                      MaterialPageRoute<void>(
                                          builder: (_) =>
                                              WorkspaceScreen(api: api))),
                              icon: const Icon(Icons.people_outline),
                              label: const Text('Sharing & Workspace')),
                        ]),
                  if (premium && account?['limits'] != null)
                    Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Text(
                            'This month: ${account!['used']['ai']} / ${account!['limits']['ai']} AI; ${account!['used']['voice']} / ${account!['limits']['voice']} voice requests.')),
                  const Divider(height: 32),
                  Text('AI & Voice',
                      style: Theme.of(context).textTheme.titleLarge),
                  Text(
                      'Gemini: ${config?['ai'] == 'configured' ? 'Connected' : 'Not connected'}  |  Sarvam: ${voice ? 'Configured' : 'Not connected'}'),
                  CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      value: consent,
                      onChanged: busy || recording
                          ? null
                          : (v) => setState(() {
                                consent = v!;
                              }),
                      title: const Text(
                          'I agree to share the entries below with Gemini, and my recordings with Sarvam when I use voice.'),
                      subtitle: const Text(
                          'For adults. Do not enter medical records or identifying details. Replies have a 24-hour playback window and can be deleted below; this app does not store audio.')),
                  TextField(
                      controller: question,
                      maxLength: 1000,
                      maxLines: 3,
                      enabled: !busy && !recording,
                      decoration: const InputDecoration(
                          labelText: 'Message',
                          hintText: 'What small habit could I try today?')),
                  const SizedBox(height: 20),
                  Text('Aayu AI Studio',
                      style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 4),
                  const Text(
                      'Focused Gemini tools for practical, optional wellness ideas. Each run uses one AI request.'),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                      value: selectedTool,
                      decoration:
                          const InputDecoration(labelText: 'Choose a tool'),
                      items: const [
                        DropdownMenuItem(
                            value: 'plate_studio', child: Text('Plate Studio')),
                        DropdownMenuItem(
                            value: 'movement_mixer',
                            child: Text('Movement Mixer')),
                        DropdownMenuItem(
                            value: 'calm_studio', child: Text('Calm Studio')),
                        DropdownMenuItem(
                            value: 'daily_compass',
                            child: Text('Daily Compass')),
                      ],
                      onChanged: busy || recording
                          ? null
                          : (value) => setState(() {
                                if (value != null) selectedTool = value;
                              })),
                  const SizedBox(height: 8),
                  FilledButton.icon(
                      onPressed: enabled && config?['ai'] == 'configured'
                          ? runTool
                          : null,
                      icon: const Icon(Icons.auto_awesome),
                      label: const Text('Build with Aayu')),
                  if (!premium)
                    const Padding(
                        padding: EdgeInsets.only(top: 6),
                        child: Text(
                            'Unlock Aayu AI Studio with a paid plan. Your tracking remains free.')),
                  if (premium && config?['limits_status'] != 'approved')
                    const Padding(
                        padding: EdgeInsets.only(top: 6),
                        child: Text(
                            'AI tools will unlock when plan allowances are approved.')),
                  Wrap(spacing: 12, runSpacing: 12, children: [
                    for (final item in [
                      (sleep, 'Sleep (hours)'),
                      (movement, 'Movement (minutes)'),
                      (stress, 'Stress (1-5)')
                    ])
                      SizedBox(
                          width: 180,
                          child: TextField(
                              controller: item.$1,
                              enabled: !busy && !recording,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                      decimal: true),
                              decoration: InputDecoration(
                                  labelText: item.$2, hintText: 'Not logged')))
                  ]),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                      value: language,
                      decoration:
                          const InputDecoration(labelText: 'Voice Language'),
                      items: const [
                        DropdownMenuItem(
                            value: 'en-IN', child: Text('English')),
                        DropdownMenuItem(value: 'hi-IN', child: Text('Hindi')),
                        DropdownMenuItem(value: 'kn-IN', child: Text('Kannada'))
                      ],
                      onChanged: busy || recording
                          ? null
                          : (v) => setState(() {
                                language = v!;
                              })),
                  const SizedBox(height: 12),
                  Wrap(spacing: 12, runSpacing: 8, children: [
                    FilledButton.icon(
                        onPressed: enabled && config?['ai'] == 'configured'
                            ? ask
                            : null,
                        icon: const Icon(Icons.auto_awesome),
                        label: const Text('Ask Aayu')),
                    IconButton(
                        tooltip: recording
                            ? 'Stop and Transcribe'
                            : 'Record Message',
                        onPressed: recording && !busy
                            ? transcribe
                            : enabled && voice
                                ? record
                                : null,
                        icon: Icon(recording ? Icons.stop_circle : Icons.mic)),
                    if (recording)
                      IconButton(
                          tooltip: 'Discard Recording',
                          onPressed: busy ? null : discard,
                          icon: const Icon(Icons.delete_outline)),
                    if (playing)
                      IconButton(
                          tooltip: 'Stop Playback',
                          onPressed: () {
                            playbackGeneration++;
                            player?.stop();
                            if (playbackStop != null &&
                                !playbackStop!.isCompleted) {
                              playbackStop!.complete();
                            }
                            setState(() {
                              playing = false;
                            });
                          },
                          icon: const Icon(Icons.stop))
                  ]),
                  if (recording) const Text('Recording. Stops at 25 seconds.'),
                  if (busy)
                    const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: LinearProgressIndicator()),
                  if (error != null)
                    Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Text(error!,
                            style: TextStyle(
                                color: Theme.of(context).colorScheme.error))),
                  if (reply != null) ...[
                    const Divider(height: 32),
                    Text('Aayu', style: Theme.of(context).textTheme.titleLarge),
                    Text(reply!['summary'] as String),
                    for (final action in reply!['actions'] as List)
                      ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.eco_outlined),
                          title: Text(action['action'] as String),
                          subtitle: Text(
                              '${action['reason']}\nSources: ${(action['source_ids'] as List).join(', ')}')),
                    if ((reply!['follow_up'] as String).isNotEmpty)
                      Text(reply!['follow_up'] as String),
                    Align(
                        alignment: Alignment.centerLeft,
                        child: IconButton(
                            tooltip: 'Read Verified Reply',
                            onPressed: enabled && voice ? speak : null,
                            icon: const Icon(Icons.volume_up)))
                  ],
                  const Divider(height: 32),
                  Text('Subscription / Staging',
                      style: Theme.of(context).textTheme.titleLarge),
                  Text(
                      'Selected plan: ${selectedPlan.toUpperCase()}. Paytm test checkout only; automatic renewal debits are disabled.'),
                  if (premium)
                    const Text(
                        'Changing tiers during active access is not enabled. Cancelling ends test access after verification; Free features remain available.'),
                  if (!kIsWeb)
                    const Text(
                        'Paytm test checkout is web-only. No external purchase flow is enabled in the Android app.'),
                  const SizedBox(height: 12),
                  Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton.icon(
                          onPressed: kIsWeb &&
                                  config?['checkout'] == true &&
                                  api.token != null &&
                                  !busy &&
                                  !premium
                              ? checkout
                              : null,
                          icon: const Icon(Icons.payment),
                          label: const Text('Open Paytm Test Checkout'))),
                  for (final order in account?['orders'] as List? ?? [])
                    ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(order['id'] as String,
                            maxLines: 1, overflow: TextOverflow.ellipsis),
                        subtitle: Text(order['state'] as String),
                        trailing: Wrap(children: [
                          IconButton(
                              tooltip: 'Verify Payment',
                              onPressed: busy
                                  ? null
                                  : () => run(() async {
                                        await api.request(
                                            '/subscriptions/${order['id']}/verify',
                                            data: {});
                                        account = await api.request('/account');
                                      }),
                              icon: const Icon(Icons.sync)),
                          IconButton(
                              tooltip: 'Cancel Test Subscription',
                              onPressed: busy || order['state'] == 'cancelled'
                                  ? null
                                  : () => run(() async {
                                        if (!await confirm(
                                            'Cancel Test Subscription?',
                                            'Premium test access ends after verified cancellation. Your free records remain available.')) {
                                          return;
                                        }
                                        await api.request(
                                            '/subscriptions/${order['id']}/cancel',
                                            data: {});
                                        checkoutKey = null;
                                        account = await api.request('/account');
                                      }),
                              icon: const Icon(Icons.cancel_outlined))
                        ])),
                  if (api.token != null)
                    TextButton.icon(
                        onPressed: busy
                            ? null
                            : () => run(() async {
                                  await api.request('/responses', delete: true);
                                  reply = null;
                                }),
                        icon: const Icon(Icons.delete_outline),
                        label: const Text('Delete Stored AI Replies')),
                  const SizedBox(height: 24),
                ]))));
  }
}

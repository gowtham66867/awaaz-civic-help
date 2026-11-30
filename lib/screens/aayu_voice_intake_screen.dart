import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:speech_to_text/speech_to_text.dart' as speech;

/// Formats only user-provided text. No health interpretation is performed.
String? formatAayuIntakeSummary(Map<String, String> fields) {
  final lines = fields.entries
      .where((entry) => entry.value.trim().isNotEmpty)
      .map((entry) => '${entry.key}: ${entry.value.trim()}')
      .toList();
  return lines.isEmpty ? null : lines.join('\n');
}

List<Map<String, dynamic>> parseAayuDrafts(String serializedDrafts) {
  final decoded = jsonDecode(serializedDrafts);
  if (decoded is! List) throw const FormatException('draft_list_required');
  return decoded.map<Map<String, dynamic>>((entry) {
    if (entry is! Map) throw const FormatException('draft_object_required');
    final draft = Map<String, dynamic>.from(entry);
    final fields = draft['fields'];
    if (draft['id'] is! String ||
        draft['created_at'] is! String ||
        draft['language'] is! String ||
        fields is! Map ||
        fields.entries
            .any((field) => field.key is! String || field.value is! String)) {
      throw const FormatException('invalid_draft_shape');
    }
    return draft;
  }).toList();
}

/// An empty locale list means the platform could not enumerate its options;
/// in that case let the recognizer attempt the requested locale.
bool aayuRecognitionLocaleAvailable(
    Iterable<String> supportedLocaleIds, String requestedLocale) {
  final locales = supportedLocaleIds.toList();
  if (locales.isEmpty) return true;
  final requested = requestedLocale.toLowerCase().replaceAll('_', '-');
  return locales
      .any((locale) => locale.toLowerCase().replaceAll('_', '-') == requested);
}

abstract interface class AayuIntakeRecognizer {
  Future<bool> initialize({
    required void Function(String status) onStatus,
    required void Function() onError,
  });

  Future<List<String>> locales();

  Future<void> listen({
    required String localeId,
    required void Function(String words, bool isFinal) onResult,
  });

  Future<void> stop();
}

abstract interface class AayuIntakeSpeaker {
  Future<void> speak(String text, String localeId);
  Future<void> stop();
}

abstract interface class AayuIntakeDraftStore {
  Future<String?> read();
  Future<bool> write(String serializedDrafts);
}

class DeviceAayuIntakeRecognizer implements AayuIntakeRecognizer {
  final speech.SpeechToText _speech = speech.SpeechToText();

  @override
  Future<bool> initialize({
    required void Function(String status) onStatus,
    required void Function() onError,
  }) =>
      _speech.initialize(
        onStatus: onStatus,
        onError: (_) => onError(),
      );

  @override
  Future<List<String>> locales() async =>
      (await _speech.locales()).map((locale) => locale.localeId).toList();

  @override
  Future<void> listen({
    required String localeId,
    required void Function(String words, bool isFinal) onResult,
  }) async {
    await _speech.listen(
      listenOptions: speech.SpeechListenOptions(
        localeId: localeId,
        listenFor: const Duration(seconds: 25),
        pauseFor: const Duration(seconds: 4),
        partialResults: true,
        cancelOnError: true,
      ),
      onResult: (result) =>
          onResult(result.recognizedWords, result.finalResult),
    );
  }

  @override
  Future<void> stop() async {
    await _speech.stop();
  }
}

class DeviceAayuIntakeSpeaker implements AayuIntakeSpeaker {
  final FlutterTts _tts = FlutterTts();
  int _generation = 0;

  @override
  Future<void> speak(String text, String localeId) async {
    final generation = ++_generation;
    await _tts.setLanguage(localeId);
    if (generation != _generation) return;
    await _tts.setSpeechRate(0.88);
    if (generation != _generation) return;
    final available = await _tts.isLanguageAvailable(localeId);
    if (available == false) throw StateError('language_unavailable');
    if (generation != _generation) return;
    await _tts.awaitSpeakCompletion(true);
    if (generation != _generation) return;
    await _tts.speak(text);
  }

  @override
  Future<void> stop() async {
    _generation++;
    await _tts.stop();
  }
}

class SharedPreferencesAayuIntakeDraftStore implements AayuIntakeDraftStore {
  static const key = 'aayu_voice_intake_drafts_v1';

  @override
  Future<String?> read() async =>
      (await SharedPreferences.getInstance()).getString(key);

  @override
  Future<bool> write(String serializedDrafts) async =>
      (await SharedPreferences.getInstance()).setString(key, serializedDrafts);
}

/// A local, user-controlled voice intake prototype. It formats the user's own
/// words and does not send them to Gemini, a coach, or a clinician.
class AayuVoiceIntakeScreen extends StatefulWidget {
  const AayuVoiceIntakeScreen({
    super.key,
    this.recognizer,
    this.speaker,
    this.draftStore,
  });

  final AayuIntakeRecognizer? recognizer;
  final AayuIntakeSpeaker? speaker;
  final AayuIntakeDraftStore? draftStore;

  @override
  State<AayuVoiceIntakeScreen> createState() => _AayuVoiceIntakeScreenState();
}

class _AayuVoiceIntakeScreenState extends State<AayuVoiceIntakeScreen> {
  late final AayuIntakeRecognizer _speech =
      widget.recognizer ?? DeviceAayuIntakeRecognizer();
  late final AayuIntakeSpeaker _speaker =
      widget.speaker ?? DeviceAayuIntakeSpeaker();
  late final AayuIntakeDraftStore _draftStore =
      widget.draftStore ?? SharedPreferencesAayuIntakeDraftStore();
  final _fields = <String, TextEditingController>{
    'Concern': TextEditingController(),
    'When did it start?': TextEditingController(),
    'How does it affect your day?': TextEditingController(),
    'What would you like help explaining?': TextEditingController(),
  };
  final _fieldFocus = <String, FocusNode>{};
  final _localeLabels = const {
    'en-IN': 'English (India)',
    'hi-IN': 'Hindi',
    'kn-IN': 'Kannada',
  };

  String _locale = 'en-IN';
  String? _activeField;
  String? _message;
  bool _consentToVoice = false;
  bool _listening = false;
  bool _speechReady = false;
  bool _speaking = false;
  bool _saving = false;
  bool _draftsReadable = true;
  int _speakerGeneration = 0;
  List<Map<String, dynamic>> _drafts = [];

  @override
  void initState() {
    super.initState();
    for (final key in _fields.keys) {
      _fieldFocus[key] = FocusNode();
      _fields[key]!.addListener(_onDraftChanged);
    }
    unawaited(_loadDrafts());
  }

  @override
  void dispose() {
    unawaited(() async {
      try {
        await _speech.stop();
      } catch (_) {}
    }());
    unawaited(() async {
      try {
        await _speaker.stop();
      } catch (_) {}
    }());
    for (final controller in _fields.values) {
      controller.removeListener(_onDraftChanged);
      controller.dispose();
    }
    for (final focus in _fieldFocus.values) {
      focus.dispose();
    }
    super.dispose();
  }

  void _onDraftChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _loadDrafts() async {
    try {
      final raw = await _draftStore.read();
      if (raw == null) return;
      final decoded = parseAayuDrafts(raw);
      if (!mounted) return;
      setState(() => _drafts = decoded);
    } catch (_) {
      if (mounted) {
        setState(() {
          _draftsReadable = false;
          _message =
              'Saved drafts could not be read. Existing data was kept; saving is disabled to prevent overwriting it.';
        });
      }
    }
  }

  String? get _summary {
    return formatAayuIntakeSummary({
      for (final entry in _fields.entries) entry.key: entry.value.text,
    });
  }

  Future<void> _toggleListening(String field) async {
    if (_listening) {
      try {
        await _speech.stop();
      } catch (_) {
        if (mounted) {
          setState(() {
            _listening = false;
            _message =
                'Could not stop voice recognition cleanly. You can continue typing.';
          });
        }
        return;
      }
      if (!mounted) return;
      setState(() => _listening = false);
      if (_activeField == field) return;
    }
    if (!_consentToVoice) {
      setState(() => _message =
          'Review and accept the voice recognition notice before using the microphone.');
      return;
    }
    try {
      final available = _speechReady ||
          await _speech.initialize(
            onStatus: (status) {
              if (!mounted) return;
              setState(() => _listening = status == 'listening');
            },
            onError: () {
              if (!mounted) return;
              setState(() {
                _listening = false;
                _message =
                    'Voice recognition stopped. Check microphone and language support, or type your words.';
              });
            },
          );
      if (!mounted) return;
      _speechReady = available;
      if (!available) {
        setState(() => _message =
            'Voice input is unavailable in this browser or device. You can still type.');
        return;
      }

      final locales = await _speech.locales();
      if (!mounted) return;
      if (!aayuRecognitionLocaleAvailable(locales, _locale)) {
        setState(() => _message =
            '${_localeLabels[_locale]} speech recognition is not listed by this device. Choose another language or type instead.');
        return;
      }

      final existingText = _fields[field]!.text.trimRight();
      _fieldFocus[field]?.requestFocus();
      setState(() {
        _activeField = field;
        _message = null;
        _listening = true;
      });
      await _speech.listen(
        localeId: _locale,
        onResult: (words, isFinal) {
          if (!mounted) return;
          final controller = _fields[field]!;
          final remaining =
              (600 - existingText.length - (existingText.isEmpty ? 0 : 1))
                  .clamp(0, 600)
                  .toInt();
          final recognized =
              words.length > remaining ? words.substring(0, remaining) : words;
          final normalized = recognized.trimLeft();
          final transcript = normalized.isEmpty
              ? existingText
              : existingText.isEmpty
                  ? normalized
                  : '$existingText $normalized';
          controller.value = TextEditingValue(
            text: transcript,
            selection: TextSelection.collapsed(offset: transcript.length),
          );
          if (!mounted) return;
          setState(() {
            _listening = !isFinal;
            _message = isFinal
                ? 'Transcript ready. Review and edit it before saving.'
                : null;
          });
        },
      );
    } catch (_) {
      if (mounted) {
        setState(() {
          _listening = false;
          _message =
              'Could not start voice input. Check microphone access or type your words instead.';
        });
      }
    }
  }

  Future<void> _readBack() async {
    final text = _summary;
    if (text == null) {
      setState(
          () => _message = 'Add at least one detail before reading it back.');
      return;
    }
    final generation = ++_speakerGeneration;
    try {
      if (_speaking) {
        await _speaker.stop();
        if (mounted && generation == _speakerGeneration) {
          setState(() => _speaking = false);
        }
        return;
      }
      if (mounted) setState(() => _speaking = true);
      await _speaker.speak(text, _locale);
    } catch (_) {
      if (mounted && generation == _speakerGeneration) {
        setState(() => _message =
            'Spoken read-back is unavailable for this language on this device. Review the summary on screen.');
      }
    } finally {
      if (mounted && generation == _speakerGeneration) {
        setState(() => _speaking = false);
      }
    }
  }

  Future<void> _saveDraft() async {
    if (_saving) return;
    if (!_draftsReadable) {
      setState(() => _message =
          'Saved drafts could not be read. Saving is disabled to protect existing data.');
      return;
    }
    final entries = <String, String>{};
    for (final item in _fields.entries) {
      final value = item.value.text.trim();
      if (value.isNotEmpty) entries[item.key] = value;
    }
    if (entries.isEmpty) {
      setState(() => _message = 'Add at least one detail before saving.');
      return;
    }
    setState(() {
      _saving = true;
      _message = null;
    });
    try {
      final draft = <String, dynamic>{
        'id': DateTime.now().microsecondsSinceEpoch.toString(),
        'created_at': DateTime.now().toIso8601String(),
        'language': _locale,
        'fields': entries,
      };
      final next = [draft, ..._drafts];
      if (!await _draftStore.write(jsonEncode(next))) {
        throw StateError('save_failed');
      }
      if (mounted) {
        setState(() {
          _drafts = next;
          _message =
              'Draft saved on this device. It was not sent to Aayu’s AI service or to a clinician.';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _message = 'Could not save the draft. Please retry.');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _deleteDraft(String id) async {
    final next = _drafts.where((draft) => draft['id'] != id).toList();
    try {
      if (!mounted) return;
      if (!await _draftStore.write(jsonEncode(next))) {
        throw StateError('delete_failed');
      }
      if (mounted) {
        setState(() {
          _drafts = next;
          _message = 'Draft deleted from this device.';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _message = 'Could not delete this draft. Please retry.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final summary = _summary;
    return Scaffold(
      appBar: AppBar(title: const Text('Aayu Voice Intake')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text('Tell it in your own words',
                  style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 8),
              const Text(
                  'Aayu formats what you say into a draft you can review. It does not interpret symptoms, diagnose, or recommend treatment.'),
              const SizedBox(height: 18),
              Card(
                elevation: 0,
                color: Theme.of(context).colorScheme.secondaryContainer,
                child: const Padding(
                  padding: EdgeInsets.all(14),
                  child: Text(
                      'Voice privacy: microphone recognition is provided by your device or browser. Its speech provider may process audio under its own privacy terms. Wispr Flow dictation is handled by Wispr under its own terms. Aayu does not send audio or transcripts to its server. Saved drafts stay in local preferences, not encrypted medical-record storage. Avoid names and contact details.'),
                ),
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: _consentToVoice,
                onChanged: _listening
                    ? null
                    : (value) =>
                        setState(() => _consentToVoice = value ?? false),
                title: const Text(
                    'I consent to device or browser speech recognition for dictation'),
                subtitle: const Text(
                    'The speech provider may process microphone audio under its own terms. Aayu does not upload it. Typing is always available.'),
              ),
              const SizedBox(height: 8),
              const Text(
                  'If installed, Wispr Flow can dictate into focused fields. That is system-wide dictation; Aayu does not connect to a Wispr API.'),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: _locale,
                decoration: const InputDecoration(
                    labelText: 'Speech and read-back language',
                    border: OutlineInputBorder()),
                items: _localeLabels.entries
                    .map((item) => DropdownMenuItem(
                        value: item.key, child: Text(item.value)))
                    .toList(),
                onChanged: _listening
                    ? null
                    : (value) {
                        if (value != null) setState(() => _locale = value);
                      },
              ),
              const SizedBox(height: 18),
              for (final item in _fields.entries) ...[
                TextField(
                  controller: item.value,
                  focusNode: _fieldFocus[item.key],
                  maxLength: 600,
                  minLines: 1,
                  maxLines: 3,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    labelText: item.key,
                    hintText: 'Speak or type. Use your own words.',
                    alignLabelWithHint: true,
                    border: const OutlineInputBorder(),
                    suffixIcon: IconButton(
                      tooltip: _listening && _activeField == item.key
                          ? 'Stop listening'
                          : 'Speak ${item.key.toLowerCase()}',
                      onPressed: !_consentToVoice
                          ? null
                          : () => _toggleListening(item.key),
                      icon: Icon(_listening && _activeField == item.key
                          ? Icons.stop_circle_outlined
                          : Icons.mic_none_outlined),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
              ],
              if (_message != null) ...[
                const SizedBox(height: 4),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    _message!,
                    style: TextStyle(
                        color: _message!.toLowerCase().contains('could not') ||
                                _message!
                                    .toLowerCase()
                                    .contains('unavailable') ||
                                _message!
                                    .toLowerCase()
                                    .contains('not listed') ||
                                _message!.toLowerCase().contains('disabled')
                            ? Theme.of(context).colorScheme.error
                            : Theme.of(context).colorScheme.primary),
                  ),
                ),
              ],
              const SizedBox(height: 18),
              Text('Review your summary',
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              Card(
                elevation: 0,
                color: Colors.white,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(summary ??
                      'Your reviewed details will appear here. Aayu only adds section labels; it does not generate medical advice.'),
                ),
              ),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: summary == null ? null : _readBack,
                    icon: Icon(_speaking ? Icons.stop : Icons.volume_up),
                    label: Text(_speaking ? 'Stop read-back' : 'Read it aloud'),
                  ),
                  FilledButton.icon(
                    onPressed: _saving ? null : _saveDraft,
                    icon: const Icon(Icons.save_outlined),
                    label: Text(_saving ? 'Saving…' : 'Save on this device'),
                  ),
                  TextButton.icon(
                    onPressed: _listening || _speaking
                        ? null
                        : () {
                            for (final controller in _fields.values) {
                              controller.clear();
                            }
                            setState(() => _message = 'Draft cleared.');
                          },
                    icon: const Icon(Icons.clear_all),
                    label: const Text('Clear form'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const Text(
                  'Nothing is shared from this screen. To prepare for a visit, review the words with the person who will receive them and choose how to share them outside Aayu.',
                  style: TextStyle(fontSize: 12, color: Color(0xff566761))),
              if (_drafts.isNotEmpty) ...[
                const Divider(height: 36),
                Text('Saved on this device',
                    style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 6),
                const Text(
                    'These drafts may contain sensitive information. Delete them when they are no longer needed, especially on a shared device.'),
                for (final draft in _drafts)
                  Card(
                    elevation: 0,
                    child: ListTile(
                      title: Text(_draftSummary(draft),
                          maxLines: 2, overflow: TextOverflow.ellipsis),
                      subtitle: Text(
                          'Language: ${draft['language'] ?? 'not recorded'}'),
                      trailing: IconButton(
                        tooltip: 'Delete saved draft',
                        onPressed: () => _deleteDraft(draft['id'] as String),
                        icon: const Icon(Icons.delete_outline),
                      ),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  String _draftSummary(Map<String, dynamic> draft) {
    final rawFields = draft['fields'];
    if (rawFields is! Map) return 'Voice intake draft';
    final fields = Map<String, dynamic>.from(rawFields);
    final concern = fields['Concern']?.toString().trim();
    return concern == null || concern.isEmpty ? 'Voice intake draft' : concern;
  }
}

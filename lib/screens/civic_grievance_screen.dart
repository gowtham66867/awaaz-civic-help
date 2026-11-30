import 'package:flutter/material.dart';
import 'dart:async';
import 'aayu_voice_intake_screen.dart';

/// Voice-first civic complaint prototype. Filing produces a local demo receipt
/// only; no government or municipal authority receives the complaint.
class CivicGrievanceScreen extends StatefulWidget {
  const CivicGrievanceScreen({super.key, this.recognizer, this.speaker});

  final AayuIntakeRecognizer? recognizer;
  final AayuIntakeSpeaker? speaker;

  @override
  State<CivicGrievanceScreen> createState() => _CivicGrievanceScreenState();
}

class _CivicGrievanceScreenState extends State<CivicGrievanceScreen> {
  late final AayuIntakeRecognizer _recognizer =
      widget.recognizer ?? DeviceAayuIntakeRecognizer();
  late final AayuIntakeSpeaker _speaker =
      widget.speaker ?? DeviceAayuIntakeSpeaker();
  final _issue = TextEditingController();
  final _location = TextEditingController();
  final _issueFocus = FocusNode();
  final _locationFocus = FocusNode();
  final _languages = const {'en-IN': 'English', 'kn-IN': 'ಕನ್ನಡ · Kannada'};
  final _categories = const {
    'Roads and potholes': 'ರಸ್ತೆ ಮತ್ತು ಗುಂಡಿಗಳು',
    'Water supply': 'ನೀರು ಸರಬರಾಜು',
    'Waste and sanitation': 'ತ್ಯಾಜ್ಯ ಮತ್ತು ಸ್ವಚ್ಛತೆ',
    'Streetlights': 'ಬೀದಿ ದೀಪಗಳು',
    'Other civic issue': 'ಇತರೆ ನಾಗರಿಕ ಸಮಸ್ಯೆ',
  };
  String _language = 'en-IN';
  String _category = 'Roads and potholes';
  String? _message;
  String? _receipt;
  bool _consented = false;
  bool _ready = false;
  bool _listening = false;
  bool get _kn => _language == 'kn-IN';

  @override
  void initState() {
    super.initState();
    _issue.addListener(_refreshReview);
    _location.addListener(_refreshReview);
  }

  void _refreshReview() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    unawaited(() async {
      try {
        await _recognizer.stop();
      } catch (_) {}
    }());
    unawaited(() async {
      try {
        await _speaker.stop();
      } catch (_) {}
    }());
    _issue.removeListener(_refreshReview);
    _location.removeListener(_refreshReview);
    _issue.dispose();
    _location.dispose();
    _issueFocus.dispose();
    _locationFocus.dispose();
    super.dispose();
  }

  Future<void> _dictate() async {
    if (!_consented) {
      setState(() => _message =
          'Accept the voice privacy notice before turning on the microphone.');
      return;
    }
    if (_listening) {
      try {
        await _recognizer.stop();
        if (mounted) setState(() => _listening = false);
      } catch (_) {
        if (mounted) {
          setState(() {
            _listening = false;
            _message = 'Could not stop voice input. You can keep typing.';
          });
        }
      }
      return;
    }
    try {
      final available = _ready ||
          await _recognizer.initialize(
            onStatus: (status) {
              if (mounted) setState(() => _listening = status == 'listening');
            },
            onError: () {
              if (mounted) {
                setState(() {
                  _listening = false;
                  _message =
                      'Voice input stopped. Check microphone access or type your complaint.';
                });
              }
            },
          );
      if (!mounted) return;
      _ready = available;
      if (!available) {
        setState(() => _message =
            'Voice input is unavailable on this device. You can type or use Wispr Flow.');
        return;
      }
      final locales = await _recognizer.locales();
      if (!mounted) return;
      if (!aayuRecognitionLocaleAvailable(locales, _language)) {
        setState(() => _message =
            '${_languages[_language]} speech is not listed by this device. Use Wispr Flow or choose another language.');
        return;
      }
      final before = _issue.text.trimRight();
      _issueFocus.requestFocus();
      setState(() {
        _message = null;
        _listening = true;
      });
      await _recognizer.listen(
        localeId: _language,
        onResult: (words, isFinal) {
          if (!mounted) return;
          final availableChars =
              (1200 - before.length - (before.isEmpty ? 0 : 1))
                  .clamp(0, 1200)
                  .toInt();
          final captured = words.length > availableChars
              ? words.substring(0, availableChars)
              : words;
          final phrase = captured.trimLeft();
          _issue.value = TextEditingValue(
            text: phrase.isEmpty
                ? before
                : before.isEmpty
                    ? phrase
                    : '$before $phrase',
            selection: TextSelection.collapsed(
                offset: (phrase.isEmpty
                        ? before
                        : before.isEmpty
                            ? phrase
                            : '$before $phrase')
                    .length),
          );
          setState(() {
            _listening = !isFinal;
            _message =
                isFinal ? 'Review and edit your words before filing.' : null;
          });
        },
      );
    } catch (_) {
      if (mounted) {
        setState(() {
          _listening = false;
          _message =
              'Could not start voice input. Check microphone access or type instead.';
        });
      }
    }
  }

  Future<void> _readBack() async {
    final content =
        '$_category. ${_issue.text.trim()}. Location: ${_location.text.trim()}.';
    try {
      await _speaker.speak(content, _language);
    } catch (_) {
      if (mounted) {
        setState(() =>
            _message = 'Read aloud is unavailable. Review the text on screen.');
      }
    }
  }

  void _fileDemo() {
    if (_issue.text.trim().length < 8 || _location.text.trim().length < 2) {
      setState(() =>
          _message = 'Add a short description and locality/ward to continue.');
      return;
    }
    setState(() {
      _receipt =
          'DEMO-${DateTime.now().millisecondsSinceEpoch.toString().substring(6)}';
      _message = null;
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
            title: Text(_kn ? 'ಆವಾಜ್ · ನಾಗರಿಕ ಸಹಾಯ' : 'Awaaz · Civic Help')),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Text(
                    _kn
                        ? 'ಒಮ್ಮೆ ಹೇಳಿ. ದೂರು ಸಿದ್ಧಪಡಿಸಲು ಸಹಾಯ ಮಾಡುತ್ತೇವೆ.'
                        : 'Say it once. We’ll help you file it.',
                    style: Theme.of(context).textTheme.headlineSmall),
                const SizedBox(height: 8),
                Text(_kn
                    ? 'ಕನ್ನಡ ಅಥವಾ ಇಂಗ್ಲಿಷ್‌ನಲ್ಲಿ ನಾಗರಿಕ ಸಮಸ್ಯೆಯನ್ನು ಧ್ವನಿಯಿಂದ ತಿಳಿಸಿ.'
                    : 'A short voice-first way to prepare a civic complaint in Kannada or English.'),
                const SizedBox(height: 16),
                Card(
                  color: Theme.of(context).colorScheme.errorContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Text(_kn
                        ? 'ಪ್ರೋಟೋಟೈಪ್ ಡೆಮೋ: ದೂರು ಯಾವುದೇ ಸರ್ಕಾರಿ ಅಥವಾ ನಗರಪಾಲಿಕೆ ಕಚೇರಿಗೆ ಕಳುಹಿಸಲಾಗುವುದಿಲ್ಲ. ಕೆಳಗಿನ ರಸೀದಿ ಮಾದರಿ ಮಾತ್ರ.'
                        : 'Prototype demo: complaints are not sent to a government or municipal authority. The receipt below is simulated.'),
                  ),
                ),
                DropdownButtonFormField<String>(
                  value: _language,
                  isExpanded: true,
                  decoration: InputDecoration(
                      labelText: _kn ? 'ಮಾತನಾಡುವ ಭಾಷೆ' : 'Speak in',
                      border: const OutlineInputBorder()),
                  items: _languages.entries
                      .map((e) =>
                          DropdownMenuItem(value: e.key, child: Text(e.value)))
                      .toList(),
                  onChanged: _listening
                      ? null
                      : (v) {
                          if (v != null) setState(() => _language = v);
                        },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: _category,
                  isExpanded: true,
                  decoration: InputDecoration(
                      labelText: _kn ? 'ಸಮಸ್ಯೆಯ ವಿಧ' : 'Issue type',
                      border: const OutlineInputBorder()),
                  items: _categories.keys
                      .map((v) => DropdownMenuItem(
                          value: v, child: Text(_kn ? _categories[v]! : v)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _category = v);
                  },
                ),
                const SizedBox(height: 12),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _consented,
                  onChanged: (v) => setState(() => _consented = v ?? false),
                  title: Text(_kn
                      ? 'ಸಾಧನ/ಬ್ರೌಸರ್‌ನ ಭಾಷಣ ಸೇವೆ ಆಡಿಯೊ ಸಂಸ್ಕರಿಸಬಹುದು ಎಂದು ಅರ್ಥಮಾಡಿಕೊಂಡಿದ್ದೇನೆ.'
                      : 'I understand the device/browser speech provider may process audio.'),
                  subtitle: Text(_kn
                      ? 'ಈ ಪ್ರೋಟೋಟೈಪ್ ಆಡಿಯೊ ಕಳುಹಿಸುವುದಿಲ್ಲ. ಟೈಪ್ ಮಾಡಬಹುದು ಅಥವಾ Wispr Flow ಬಳಸಬಹುದು.'
                      : 'No audio is sent by this prototype. Typing and Wispr Flow remain available.'),
                ),
                TextField(
                  controller: _issue,
                  focusNode: _issueFocus,
                  minLines: 3,
                  maxLines: 5,
                  maxLength: 1200,
                  decoration: InputDecoration(
                    labelText: _kn ? 'ಏನಾಯಿತು?' : 'What happened?',
                    hintText: _kn
                        ? 'ನಿಮ್ಮದೇ ಪದಗಳಲ್ಲಿ ಸಮಸ್ಯೆಯನ್ನು ವಿವರಿಸಿ'
                        : 'Describe the issue in your own words',
                    border: const OutlineInputBorder(),
                    suffixIcon: IconButton(
                      tooltip:
                          _listening ? 'Stop listening' : 'Speak complaint',
                      onPressed: _dictate,
                      icon:
                          Icon(_listening ? Icons.stop_circle : Icons.mic_none),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _location,
                  focusNode: _locationFocus,
                  maxLength: 120,
                  decoration: InputDecoration(
                    labelText: _kn ? 'ಪ್ರದೇಶ ಅಥವಾ ವಾರ್ಡ್' : 'Locality or ward',
                    hintText: _kn
                        ? 'ಸಮಸ್ಯೆಯ ಸ್ಥಳವನ್ನು ಗುರುತಿಸಲು ಅಗತ್ಯ'
                        : 'Needed so the right local office can identify the area',
                    border: const OutlineInputBorder(),
                  ),
                ),
                if (_message != null)
                  Semantics(
                      liveRegion: true,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Text(_message!),
                      )),
                const SizedBox(height: 8),
                Text(
                    _kn
                        ? 'ದೂರು ಸಿದ್ಧಪಡಿಸುವ ಮೊದಲು ಪರಿಶೀಲಿಸಿ'
                        : 'Review before filing',
                    style: Theme.of(context).textTheme.titleLarge),
                Card(
                    child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                      '${_kn ? _categories[_category] : _category}\n${_issue.text.trim().isEmpty ? (_kn ? 'ನಿಮ್ಮ ದೂರು ಇಲ್ಲಿ ಕಾಣಿಸುತ್ತದೆ.' : 'Your complaint will appear here.') : _issue.text.trim()}\n${_kn ? 'ಪ್ರದೇಶ' : 'Area'}: ${_location.text.trim().isEmpty ? (_kn ? 'ಪ್ರದೇಶ/ವಾರ್ಡ್ ಸೇರಿಸಿ' : 'Add locality/ward') : _location.text.trim()}'),
                )),
                Wrap(spacing: 10, runSpacing: 8, children: [
                  OutlinedButton.icon(
                      onPressed: _issue.text.trim().isEmpty ? null : _readBack,
                      icon: const Icon(Icons.volume_up),
                      label: Text(_kn ? 'ಮತ್ತೆ ಕೇಳಿ' : 'Read it back')),
                  FilledButton.icon(
                      onPressed: _listening ? null : _fileDemo,
                      icon: const Icon(Icons.assignment_turned_in_outlined),
                      label: Text(_kn
                          ? 'ಡೆಮೋ ದೂರು ಸಿದ್ಧಪಡಿಸಿ'
                          : 'Prepare demo filing')),
                ]),
                if (_receipt != null) ...[
                  const SizedBox(height: 12),
                  Card(
                      color: const Color(0xffe4f4e7),
                      child: ListTile(
                        leading: const Icon(Icons.check_circle_outline),
                        title: Text(_kn
                            ? 'ಡೆಮೋ ದೂರು ಸಿದ್ಧವಾಗಿದೆ'
                            : 'Demo complaint prepared'),
                        subtitle: Text(
                            '${_kn ? 'ಉಲ್ಲೇಖ' : 'Reference'}: $_receipt · ${_kn ? 'ಯಾವುದೇ ಕಚೇರಿಗೆ ಕಳುಹಿಸಿಲ್ಲ' : 'Not sent to an authority'}'),
                      )),
                ],
                const SizedBox(height: 10),
                const Text(
                    'Wispr Flow works in the focused fields for hands-free dictation. Review the transcript and location before creating the simulated receipt.',
                    style: TextStyle(fontSize: 12)),
              ],
            ),
          ),
        ),
      );
}

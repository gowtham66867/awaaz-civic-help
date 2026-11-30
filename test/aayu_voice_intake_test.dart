import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wellness_app/screens/aayu_voice_intake_screen.dart';

class FakeRecognizer implements AayuIntakeRecognizer {
  bool available = true;
  bool failInitialize = false;
  bool failListen = false;
  bool failStop = false;
  List<String> supportedLocales = ['en-IN', 'hi-IN', 'kn-IN'];
  int initializeCalls = 0;
  int listenCalls = 0;
  int stopCalls = 0;
  String? listenedLocale;
  void Function(String)? _onStatus;
  void Function()? _onError;
  void Function(String, bool)? _onResult;

  @override
  Future<bool> initialize({
    required void Function(String status) onStatus,
    required void Function() onError,
  }) async {
    initializeCalls++;
    if (failInitialize) throw StateError('permission_error');
    _onStatus = onStatus;
    _onError = onError;
    return available;
  }

  @override
  Future<List<String>> locales() async => supportedLocales;

  @override
  Future<void> listen({
    required String localeId,
    required void Function(String words, bool isFinal) onResult,
  }) async {
    listenCalls++;
    listenedLocale = localeId;
    if (failListen) throw StateError('listen_failed');
    _onResult = onResult;
    _onStatus?.call('listening');
  }

  @override
  Future<void> stop() async {
    stopCalls++;
    if (failStop) throw StateError('stop_failed');
    _onStatus?.call('notListening');
  }

  void emit(String words, {bool isFinal = false}) =>
      _onResult?.call(words, isFinal);

  void failRecognition() => _onError?.call();
}

class FakeSpeaker implements AayuIntakeSpeaker {
  bool languageAvailable = true;
  bool failSpeak = false;
  bool holdSpeak = false;
  int stopCalls = 0;
  String? spokenText;
  String? spokenLocale;
  Completer<void>? _completion;

  @override
  Future<void> speak(String text, String localeId) async {
    spokenText = text;
    spokenLocale = localeId;
    if (!languageAvailable) throw StateError('language_unavailable');
    if (failSpeak) throw StateError('tts_failed');
    if (holdSpeak) {
      _completion = Completer<void>();
      await _completion!.future;
    }
  }

  @override
  Future<void> stop() async {
    stopCalls++;
    if (_completion != null && !_completion!.isCompleted) {
      _completion!.complete();
    }
  }
}

class FakeDraftStore implements AayuIntakeDraftStore {
  String? value;
  bool failRead = false;
  bool returnFalseOnWrite = false;
  bool failWrite = false;
  int reads = 0;
  int writes = 0;

  @override
  Future<String?> read() async {
    reads++;
    if (failRead) throw StateError('read_failed');
    return value;
  }

  @override
  Future<bool> write(String serializedDrafts) async {
    writes++;
    if (failWrite) throw StateError('write_failed');
    if (returnFalseOnWrite) return false;
    value = serializedDrafts;
    return true;
  }
}

Widget intakeApp({
  FakeRecognizer? recognizer,
  FakeSpeaker? speaker,
  AayuIntakeDraftStore? store,
}) =>
    MaterialApp(
      home: AayuVoiceIntakeScreen(
        recognizer: recognizer ?? FakeRecognizer(),
        speaker: speaker ?? FakeSpeaker(),
        draftStore: store,
      ),
    );

void setViewport(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> consentToVoice(WidgetTester tester) async {
  await tester.ensureVisible(find.byType(Checkbox));
  await tester.tap(find.byType(Checkbox));
  await tester.pumpAndSettle();
}

Future<void> speakInto(WidgetTester tester, String tooltip) async {
  await tester.ensureVisible(find.byTooltip(tooltip));
  await tester.tap(find.byTooltip(tooltip));
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Aayu voice intake: summary and locale guards', () {
    test('summary preserves user text and omits empty sections', () {
      expect(
        formatAayuIntakeSummary({
          'Concern': '  My words, exactly.  ',
          'When did it start?': '',
          'How does it affect your day?': 'I missed a walk.',
        }),
        'Concern: My words, exactly.\nHow does it affect your day?: I missed a walk.',
      );
      expect(formatAayuIntakeSummary({'Concern': '  '}), isNull);
    });

    test('locale matching normalizes separators and fails closed on mismatch',
        () {
      expect(aayuRecognitionLocaleAvailable(['kn_in'], 'kn-IN'), isTrue);
      expect(aayuRecognitionLocaleAvailable(['hi-IN'], 'en-IN'), isFalse);
      expect(aayuRecognitionLocaleAvailable([], 'en-IN'), isTrue);
    });

    test('draft parser accepts valid records and rejects unsafe shapes', () {
      const valid =
          '[{"id":"draft-1","created_at":"2026-11-30T00:00:00Z","language":"en-IN","fields":{"Concern":"synthetic"}}]';
      expect(parseAayuDrafts(valid), hasLength(1));
      expect(parseAayuDrafts(valid).single['fields'], {'Concern': 'synthetic'});
      for (final invalid in [
        '{"id":"draft-1"}',
        '[null]',
        '[{"id":"draft-1","created_at":"today","language":"en-IN","fields":{"Concern":7}}]',
      ]) {
        expect(() => parseAayuDrafts(invalid), throwsFormatException);
      }
    });
  });

  group('Aayu voice intake: layout and consent', () {
    for (final width in [390.0, 1200.0]) {
      testWidgets('fits width $width and keeps text entry usable',
          (tester) async {
        setViewport(tester, Size(width, 1200));
        SharedPreferences.setMockInitialValues({});
        await tester.pumpWidget(intakeApp());
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.byType(TextField).first);
        await tester.enterText(find.byType(TextField).first, 'A short concern');
        await tester.pumpAndSettle();
        expect(find.text('Concern: A short concern'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('does not initialize speech before explicit consent',
        (tester) async {
      setViewport(tester, const Size(500, 1800));
      SharedPreferences.setMockInitialValues({});
      final recognizer = FakeRecognizer();
      await tester.pumpWidget(intakeApp(recognizer: recognizer));
      await tester.pumpAndSettle();
      expect(recognizer.initializeCalls, 0);
      final speakButton = find.ancestor(
          of: find.byTooltip('Speak concern'),
          matching: find.byType(IconButton));
      expect(tester.widget<IconButton>(speakButton).onPressed, isNull);
      expect(find.textContaining('Aayu does not upload it'), findsOneWidget);
    });

    testWidgets('consent enables speech and requests the selected locale',
        (tester) async {
      setViewport(tester, const Size(500, 1800));
      SharedPreferences.setMockInitialValues({});
      final recognizer = FakeRecognizer();
      await tester.pumpWidget(intakeApp(recognizer: recognizer));
      await tester.pumpAndSettle();
      await consentToVoice(tester);
      await speakInto(tester, 'Speak concern');
      expect(recognizer.initializeCalls, 1);
      expect(recognizer.listenCalls, 1);
      expect(recognizer.listenedLocale, 'en-IN');
    });

    testWidgets('unsupported locale does not start recognizer', (tester) async {
      setViewport(tester, const Size(500, 1800));
      SharedPreferences.setMockInitialValues({});
      final recognizer = FakeRecognizer()..supportedLocales = ['en-IN'];
      await tester.pumpWidget(intakeApp(recognizer: recognizer));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hindi').last);
      await tester.pumpAndSettle();
      await consentToVoice(tester);
      await speakInto(tester, 'Speak concern');

      expect(recognizer.listenCalls, 0);
      expect(find.textContaining('Hindi speech recognition is not listed'),
          findsOneWidget);
    });
  });

  group('Aayu voice intake: recognition and fallback', () {
    testWidgets('partial and final dictation append without losing edits',
        (tester) async {
      setViewport(tester, const Size(500, 1800));
      SharedPreferences.setMockInitialValues({});
      final recognizer = FakeRecognizer();
      await tester.pumpWidget(intakeApp(recognizer: recognizer));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byType(TextField).first);
      await tester.enterText(find.byType(TextField).first, 'Original words');
      await tester.pumpAndSettle();
      await consentToVoice(tester);
      await speakInto(tester, 'Speak concern');

      recognizer.emit('continued', isFinal: false);
      await tester.pumpAndSettle();
      expect(find.text('Concern: Original words continued'), findsOneWidget);
      recognizer.emit('continued clearly', isFinal: true);
      await tester.pumpAndSettle();
      expect(find.text('Concern: Original words continued clearly'),
          findsOneWidget);
      expect(find.text('Transcript ready. Review and edit it before saving.'),
          findsOneWidget);
    });

    testWidgets('recognition output is capped at the field limit',
        (tester) async {
      setViewport(tester, const Size(500, 1800));
      SharedPreferences.setMockInitialValues({});
      final recognizer = FakeRecognizer();
      await tester.pumpWidget(intakeApp(recognizer: recognizer));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byType(TextField).first);
      await tester.enterText(find.byType(TextField).first, 'x' * 590);
      await tester.pumpAndSettle();
      await consentToVoice(tester);
      await speakInto(tester, 'Speak concern');
      recognizer.emit('y' * 100, isFinal: true);
      await tester.pumpAndSettle();
      expect(
          tester
              .widget<TextField>(find.byType(TextField).first)
              .controller!
              .text
              .length,
          lessThanOrEqualTo(600));
    });

    testWidgets('unavailable recognition keeps typed fallback usable',
        (tester) async {
      setViewport(tester, const Size(500, 1800));
      SharedPreferences.setMockInitialValues({});
      final recognizer = FakeRecognizer()..available = false;
      await tester.pumpWidget(intakeApp(recognizer: recognizer));
      await tester.pumpAndSettle();
      await consentToVoice(tester);
      await speakInto(tester, 'Speak concern');
      expect(recognizer.listenCalls, 0);
      expect(find.textContaining('Voice input is unavailable'), findsOneWidget);

      await tester.ensureVisible(find.byType(TextField).first);
      await tester.enterText(find.byType(TextField).first, 'Typed fallback');
      await tester.pumpAndSettle();
      expect(find.text('Concern: Typed fallback'), findsOneWidget);
    });

    testWidgets('recognizer errors and stop failures are shown safely',
        (tester) async {
      setViewport(tester, const Size(500, 1800));
      SharedPreferences.setMockInitialValues({});
      final recognizer = FakeRecognizer();
      await tester.pumpWidget(intakeApp(recognizer: recognizer));
      await tester.pumpAndSettle();
      await consentToVoice(tester);
      await speakInto(tester, 'Speak concern');
      recognizer.failRecognition();
      await tester.pumpAndSettle();
      expect(find.textContaining('Voice recognition stopped'), findsOneWidget);

      recognizer.failStop = true;
      await speakInto(tester, 'Speak concern');
      await speakInto(tester, 'Stop listening');
      expect(find.textContaining('Could not stop voice recognition'),
          findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('changing fields stops the prior capture before starting next',
        (tester) async {
      setViewport(tester, const Size(500, 1800));
      SharedPreferences.setMockInitialValues({});
      final recognizer = FakeRecognizer();
      await tester.pumpWidget(intakeApp(recognizer: recognizer));
      await tester.pumpAndSettle();
      await consentToVoice(tester);
      await speakInto(tester, 'Speak concern');
      await speakInto(tester, 'Speak when did it start?');
      expect(recognizer.stopCalls, 1);
      expect(recognizer.listenCalls, 2);
      expect(recognizer.listenedLocale, 'en-IN');
    });
  });

  group('Aayu voice intake: spoken read-back', () {
    testWidgets('reads the reviewed summary and can be stopped',
        (tester) async {
      setViewport(tester, const Size(500, 1800));
      SharedPreferences.setMockInitialValues({});
      final speaker = FakeSpeaker()..holdSpeak = true;
      await tester.pumpWidget(intakeApp(speaker: speaker));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byType(TextField).first);
      await tester.enterText(find.byType(TextField).first, 'Reviewed words');
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Read it aloud'));
      await tester.tap(find.text('Read it aloud'));
      await tester.pump();
      expect(speaker.spokenText, 'Concern: Reviewed words');
      expect(speaker.spokenLocale, 'en-IN');
      expect(find.text('Stop read-back'), findsOneWidget);
      await tester.tap(find.text('Stop read-back'));
      await tester.pumpAndSettle();
      expect(speaker.stopCalls, 1);
      expect(find.text('Read it aloud'), findsOneWidget);
    });

    testWidgets('unsupported TTS falls back to visible summary',
        (tester) async {
      setViewport(tester, const Size(500, 1800));
      SharedPreferences.setMockInitialValues({});
      final speaker = FakeSpeaker()..languageAvailable = false;
      await tester.pumpWidget(intakeApp(speaker: speaker));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byType(TextField).first);
      await tester.enterText(find.byType(TextField).first, 'Visible words');
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Read it aloud'));
      await tester.tap(find.text('Read it aloud'));
      await tester.pumpAndSettle();
      expect(find.text('Concern: Visible words'), findsOneWidget);
      expect(find.textContaining('Spoken read-back is unavailable'),
          findsOneWidget);
    });
  });

  group('Aayu voice intake: storage guardrails', () {
    testWidgets('does not save until explicitly tapped and deletes saved data',
        (tester) async {
      setViewport(tester, const Size(500, 2000));
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(intakeApp());
      await tester.pumpAndSettle();
      final prefs = await SharedPreferences.getInstance();
      expect(
          prefs.getString(SharedPreferencesAayuIntakeDraftStore.key), isNull);

      await tester.ensureVisible(find.byType(TextField).first);
      await tester.enterText(
          find.byType(TextField).first, 'My own description');
      await tester.pumpAndSettle();
      expect(
          prefs.getString(SharedPreferencesAayuIntakeDraftStore.key), isNull);
      await tester.tap(find.text('Save on this device'));
      await tester.pumpAndSettle();

      final stored = jsonDecode(
              prefs.getString(SharedPreferencesAayuIntakeDraftStore.key)!)
          as List<dynamic>;
      expect(stored.single['fields']['Concern'], 'My own description');
      expect(stored.single.keys.toSet(),
          {'id', 'created_at', 'language', 'fields'});

      await tester.drag(find.byType(ListView), const Offset(0, -1400));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Delete saved draft'));
      await tester.pumpAndSettle();
      expect(
          jsonDecode(
              prefs.getString(SharedPreferencesAayuIntakeDraftStore.key)!),
          isEmpty);
      expect(find.text('Draft deleted from this device.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('write failure is visible and does not create a success state',
        (tester) async {
      setViewport(tester, const Size(500, 1800));
      final store = FakeDraftStore()..returnFalseOnWrite = true;
      await tester.pumpWidget(intakeApp(store: store));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byType(TextField).first);
      await tester.enterText(find.byType(TextField).first, 'No false save');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save on this device'));
      await tester.pumpAndSettle();
      expect(store.writes, 1);
      expect(store.value, isNull);
      expect(find.textContaining('Could not save the draft'), findsOneWidget);
      expect(find.text('Draft saved on this device.'), findsNothing);
    });

    testWidgets('delete failure leaves saved record visible', (tester) async {
      setViewport(tester, const Size(500, 2000));
      SharedPreferences.setMockInitialValues({});
      final store = FakeDraftStore();
      await tester.pumpWidget(intakeApp(store: store));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byType(TextField).first);
      await tester.enterText(find.byType(TextField).first, 'Keep me');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save on this device'));
      await tester.pumpAndSettle();
      final savedValue = store.value;
      store.returnFalseOnWrite = true;
      await tester.drag(find.byType(ListView), const Offset(0, -1400));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Delete saved draft'));
      await tester.pumpAndSettle();
      expect(store.value, savedValue);
      expect(
          find.textContaining('Could not delete this draft'), findsOneWidget);
    });

    testWidgets('corrupted draft data is preserved and blocks overwrite',
        (tester) async {
      setViewport(tester, const Size(500, 1800));
      const corrupted = '{not valid JSON';
      final store = FakeDraftStore()..value = corrupted;
      await tester.pumpWidget(intakeApp(store: store));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byType(TextField).first);
      await tester.enterText(find.byType(TextField).first, 'Keep this safe');
      await tester.tap(find.text('Save on this device'));
      await tester.pumpAndSettle();
      expect(store.value, corrupted);
      expect(store.writes, 0);
      expect(tester.takeException(), isNull);
    });

    testWidgets('storage read failure blocks saving instead of replacing data',
        (tester) async {
      setViewport(tester, const Size(500, 1800));
      final store = FakeDraftStore()..failRead = true;
      await tester.pumpWidget(intakeApp(store: store));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byType(TextField).first);
      await tester.enterText(find.byType(TextField).first, 'Do not overwrite');
      await tester.tap(find.text('Save on this device'));
      await tester.pumpAndSettle();
      expect(store.writes, 0);
      expect(find.textContaining('Saving is disabled'), findsOneWidget);
    });
  });
}

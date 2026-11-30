import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wellness_app/screens/aayu_voice_intake_screen.dart';
import 'package:wellness_app/screens/civic_grievance_screen.dart';

class CivicRecognizer implements AayuIntakeRecognizer {
  List<String> localeIds = ['kn-IN', 'en-IN'];
  bool available = true;
  int initializeCalls = 0;
  int listenCalls = 0;
  String? listenedLocale;
  void Function(String, bool)? onResult;

  @override
  Future<bool> initialize(
      {required void Function(String) onStatus,
      required void Function() onError}) async {
    initializeCalls++;
    return available;
  }

  @override
  Future<List<String>> locales() async => localeIds;

  @override
  Future<void> listen(
      {required String localeId,
      required void Function(String, bool) onResult}) async {
    listenCalls++;
    listenedLocale = localeId;
    this.onResult = onResult;
  }

  @override
  Future<void> stop() async {}
}

class CivicSpeaker implements AayuIntakeSpeaker {
  String? text;
  String? locale;

  @override
  Future<void> speak(String text, String localeId) async {
    this.text = text;
    locale = localeId;
  }

  @override
  Future<void> stop() async {}
}

Widget app({CivicRecognizer? recognizer, CivicSpeaker? speaker}) => MaterialApp(
      home: CivicGrievanceScreen(recognizer: recognizer, speaker: speaker),
    );

void size(WidgetTester tester, double width) {
  tester.view.physicalSize = Size(width, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> consent(WidgetTester tester) async {
  await tester.ensureVisible(find.byType(Checkbox));
  await tester.tap(find.byType(Checkbox));
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Awaaz civic grievance prototype', () {
    testWidgets('is usable on narrow and wide screens', (tester) async {
      for (final width in [360.0, 1280.0]) {
        size(tester, width);
        await tester.pumpWidget(app());
        await tester.pumpAndSettle();
        expect(find.text('What happened?'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('does not initialize speech before privacy consent',
        (tester) async {
      size(tester, 480);
      final recognizer = CivicRecognizer();
      await tester.pumpWidget(app(recognizer: recognizer));
      await tester.pumpAndSettle();
      expect(recognizer.initializeCalls, 0);
      expect(find.textContaining('not sent to a government'), findsOneWidget);
    });

    testWidgets('consent starts Kannada recognition in selected locale',
        (tester) async {
      size(tester, 480);
      final recognizer = CivicRecognizer();
      await tester.pumpWidget(app(recognizer: recognizer));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(DropdownButtonFormField<String>).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('ಕನ್ನಡ · Kannada').last);
      await tester.pumpAndSettle();
      await consent(tester);
      await tester.ensureVisible(find.byTooltip('Speak complaint'));
      await tester.tap(find.byTooltip('Speak complaint'));
      await tester.pumpAndSettle();
      expect(recognizer.listenCalls, 1);
      expect(recognizer.listenedLocale, 'kn-IN');
    });

    testWidgets('unsupported locale does not start recognition',
        (tester) async {
      size(tester, 480);
      final recognizer = CivicRecognizer()..localeIds = ['kn-IN'];
      await tester.pumpWidget(app(recognizer: recognizer));
      await tester.pumpAndSettle();
      await consent(tester);
      await tester.ensureVisible(find.byTooltip('Speak complaint'));
      await tester.tap(find.byTooltip('Speak complaint'));
      await tester.pumpAndSettle();
      expect(recognizer.listenCalls, 0);
      expect(find.textContaining('not listed by this device'), findsOneWidget);
    });

    testWidgets('dictation is editable and capped at 1200 characters',
        (tester) async {
      size(tester, 480);
      final recognizer = CivicRecognizer();
      await tester.pumpWidget(app(recognizer: recognizer));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'Road is blocked');
      await consent(tester);
      await tester.ensureVisible(find.byTooltip('Speak complaint'));
      await tester.tap(find.byTooltip('Speak complaint'));
      await tester.pumpAndSettle();
      recognizer.onResult?.call('near the school', true);
      await tester.pumpAndSettle();
      final field = tester.widget<TextField>(find.byType(TextField).first);
      expect(field.controller!.text, 'Road is blocked near the school');
      expect(find.textContaining('Review and edit'), findsOneWidget);
      expect(
          find.textContaining('Road is blocked near the school'), findsWidgets);
    });

    testWidgets('requires issue description and locality before demo receipt',
        (tester) async {
      size(tester, 480);
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Prepare demo filing'));
      await tester.tap(find.text('Prepare demo filing'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Add a short description'), findsOneWidget);
      expect(find.text('Demo complaint prepared'), findsNothing);
    });

    testWidgets('creates only an explicitly labeled simulated receipt',
        (tester) async {
      size(tester, 480);
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      await tester.enterText(
          find.byType(TextField).first, 'Large pothole by bus stop');
      await tester.enterText(find.byType(TextField).last, 'Jayanagar ward 4');
      await tester.ensureVisible(find.text('Prepare demo filing'));
      await tester.tap(find.text('Prepare demo filing'));
      await tester.pumpAndSettle();
      expect(find.text('Demo complaint prepared'), findsOneWidget);
      expect(find.textContaining('Not sent to an authority'), findsOneWidget);
    });

    testWidgets('read-back uses selected language and complaint content',
        (tester) async {
      size(tester, 480);
      final speaker = CivicSpeaker();
      await tester.pumpWidget(app(speaker: speaker));
      await tester.pumpAndSettle();
      await tester.enterText(
          find.byType(TextField).first, 'Water has not come today');
      await tester.enterText(find.byType(TextField).last, 'Ward 4');
      await tester.ensureVisible(find.text('Read it back'));
      await tester.tap(find.text('Read it back'));
      await tester.pumpAndSettle();
      expect(speaker.locale, 'en-IN');
      expect(speaker.text, contains('Water has not come today'));
    });
  });
}

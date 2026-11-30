import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wellness_app/main_hackathon.dart';
import 'package:wellness_app/screens/civic_grievance_screen.dart';

void main() {
  testWidgets('civic grievance is the dedicated hackathon entry screen',
      (tester) async {
    tester.view.physicalSize = const Size(390, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const HackathonApp());
    await tester.pumpAndSettle();

    expect(find.byType(CivicGrievanceScreen), findsOneWidget);
    expect(find.text('Awaaz · Civic Help'), findsOneWidget);
    expect(find.text('Say it once. We’ll help you file it.'), findsOneWidget);
    expect(find.textContaining('not sent to a government'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final width in [390.0, 1200.0]) {
    testWidgets('demo consent, confirmation and reload at width $width',
        (tester) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      SharedPreferences.setMockInitialValues({});
      var calls = 0;
      Future<http.Response> handle(http.Request request) async {
        if (request.url.path == '/api/status') {
          return http.Response(
              jsonEncode({'configured': true, 'model': 'test-model'}), 200);
        }
        if (request.url.path == '/api/profiles') {
          return http.Response(
              jsonEncode({
                'recovery': {
                  'name': 'Alex',
                  'description': 'Synthetic check-in',
                  'logs': [
                    {
                      'id': 'sleep-01',
                      'label': 'Sleep',
                      'value': '5 hours last night'
                    }
                  ]
                }
              }),
              200);
        }
        calls++;
        expect(jsonDecode(request.body)['consent'], true);
        expect(jsonDecode(request.body).containsKey('message'), false);
        return http.Response(
            jsonEncode({
              'summary': 'A gentle day.',
              'actions': [
                {
                  'action': 'Take a short quiet break',
                  'reason': 'You logged a short night.',
                  'source_ids': ['sleep-01']
                }
              ],
              'follow_up': '',
              'request_id': 'test-request',
              'live': true
            }),
            200);
      }

      final client = MockClient(handle);
      await tester.pumpWidget(MaterialApp(home: JudgeDemo(client: client)));
      await tester.pumpAndSettle();
      expect(find.text('Alex'), findsOneWidget,
          reason: tester
              .widgetList<Text>(find.byType(Text))
              .map((t) => t.data)
              .join(' | '));
      await tester.ensureVisible(find.text("Create today's plan"));
      await tester.pumpAndSettle();
      expect(
          tester
              .widget<FilledButton>(
                  find.byKey(const ValueKey('create_today_plan')))
              .onPressed,
          isNull);
      await tester.ensureVisible(find.byType(Checkbox));
      await tester.tap(find.byType(Checkbox));
      await tester.pumpAndSettle();
      await tester.tap(find.text("Create today's plan"));
      await tester.pumpAndSettle();
      expect(calls, 1);
      expect(find.text('A gentle day.'), findsOneWidget);
      await tester.ensureVisible(find.text('Add to today'));
      await tester.tap(find.text('Add to today'));
      await tester.pumpAndSettle();
      expect(find.text('Add to today?'), findsOneWidget);
      final before = await SharedPreferences.getInstance();
      expect(
          before.getKeys().where((k) => k.startsWith('hackathon_demo_actions')),
          isEmpty);
      await tester.tap(find.text('Add action'));
      await tester.pumpAndSettle();
      expect(find.text('Added to today'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester
          .pumpWidget(MaterialApp(home: JudgeDemo(client: MockClient(handle))));
      await tester.pumpAndSettle();
      expect(find.text('Take a short quiet break'), findsOneWidget);
      expect(find.text('No actions chosen yet.'), findsNothing);
      expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, false);
      expect(tester.takeException(), isNull);
    });
  }
}

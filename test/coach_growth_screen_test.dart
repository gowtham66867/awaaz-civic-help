import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:wellness_app/screens/coach_growth_screen.dart';

void main() {
  testWidgets('coach can generate a live Gemini offer draft', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final tiers = [
      {
        'id': 'plus', 'name': 'Solo Coach', 'price': 999,
        'tools': [
          {'id': 'offer_architect', 'title': 'Offer Architect', 'description': 'Create an offer.'},
        ]
      },
      {
        'id': 'pro', 'name': 'Growth Coach', 'price': 3999,
        'tools': [
          {'id': 'cohort_blueprint', 'title': 'Cohort Blueprint', 'description': 'Create a cohort.'},
        ]
      },
      {
        'id': 'max', 'name': 'Wellness Studio', 'price': 9999,
        'tools': [
          {'id': 'service_ladder', 'title': 'Service Ladder', 'description': 'Build a ladder.'},
        ]
      },
    ];
    var generationCalls = 0;
    final client = MockClient((request) async {
      if (request.url.path.endsWith('/catalog')) {
        return http.Response(jsonEncode({
          'tiers': tiers,
          'practices': [
            {'id': 'fitness', 'label': 'Fitness and everyday movement'},
          ],
          'mode': 'live_gemini_demo',
        }), 200);
      }
      generationCalls++;
      expect(jsonDecode(request.body)['consent'], isTrue);
      expect(jsonDecode(request.body).keys.toSet(),
          {'tier', 'tool_id', 'practice', 'consent'});
      return http.Response(jsonEncode({
        'title': 'Movement Coaching',
        'positioning': 'A flexible coaching rhythm for everyday movement.',
        'deliverables': ['A goal session', 'A reflection'],
        'workflow': ['Choose a goal', 'Review progress'],
        'next_offer': 'Invite clients to a small group.',
        'guardrail': 'Keep goals client-led.',
        'notice': 'AI-generated business draft. Review it.',
      }), 200);
    });

    await tester.pumpWidget(MaterialApp(home: CoachGrowthScreen(client: client)));
    await tester.pumpAndSettle();
    expect(find.text('Coach Growth Studio'), findsOneWidget);
    expect(find.text('Illustrative gross / month'), findsOneWidget);
    expect(find.text('₹71970'), findsOneWidget);
    await tester.drag(find.byType(ListView), const Offset(0, -850));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -100));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -250));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create coach-ready draft'));
    await tester.pumpAndSettle();
    expect(generationCalls, 1);
    expect(find.text('Movement Coaching'), findsOneWidget);
    expect(find.text('What clients receive'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

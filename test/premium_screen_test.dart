import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:wellness_app/screens/premium_screen.dart';
import 'package:wellness_app/services/premium_api.dart';
import 'package:wellness_app/widgets/plan_comparison.dart';

void main() {
  for (final width in [320.0, 390.0, 1200.0]) {
    testWidgets('premium setup stays honest and fits width $width',
        (tester) async {
      tester.view.physicalSize = Size(width, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var calls = 0;
      final api = PremiumApi(client: MockClient((request) async {
        calls++;
        expect(request.url.path, '/api/v1/config');
        return http.Response(
            jsonEncode({
              'account_blockers': [
                'Account sign-in',
                'Durable account storage'
              ],
              'ai': 'configured',
              'voice': 'not_configured',
              'checkout': false,
            }),
            200);
      }));
      await tester.pumpWidget(MaterialApp(home: PremiumScreen(api: api)));
      await tester.pumpAndSettle();
      expect(find.text('Free Tracking'), findsOneWidget);
      expect(find.textContaining('Premium setup pending'), findsOneWidget);
      ButtonStyleButton button(String text) =>
          tester.widget<ButtonStyleButton>(find.ancestor(
              of: find.text(text),
              matching: find.byWidgetPredicate((w) => w is ButtonStyleButton)));
      final signIn = button('Sign In');
      expect(signIn.onPressed, isNull);
      final scroller = find
          .descendant(
              of: find.byType(ListView), matching: find.byType(Scrollable))
          .first;
      await tester.scrollUntilVisible(find.text('Ask Aayu'), 300,
          scrollable: scroller);
      final ask = button('Ask Aayu');
      expect(ask.onPressed, isNull);
      await tester.scrollUntilVisible(
          find.text('Open Paytm Test Checkout'), 300,
          scrollable: scroller);
      await tester.pumpAndSettle();
      expect(find.textContaining('Selected plan: PLUS'), findsOneWidget);
      final checkout = button('Open Paytm Test Checkout');
      expect(checkout.onPressed, isNull);
      expect(calls, 1);
      expect(tester.takeException(), isNull);
    });
  }

  test('API never sends credentials to an insecure remote origin', () {
    final api = PremiumApi();
    expect(api.url('/api/v1/config').host, '127.0.0.1');
    api.dispose();
  });

  testWidgets(
      'plan comparison distinguishes proposed AI from planned human support',
      (tester) async {
    final plans = [
      {
        'id': 'plus',
        'name': 'Aayu Plus',
        'amount_inr': '999.00',
        'ai_limit': 100,
        'voice_limit': 30,
        'available': true,
        'comparison': {
          'status': 'Not yet available — payments not enabled',
          'what_you_get': 'Source-linked AI habit suggestions and voice.',
          'human': 'None',
          'review_frequency': 'None',
          'privacy': 'Only consented fields are sent to the AI provider.',
        },
      },
      {
        'id': 'max',
        'name': 'Aayu Max',
        'amount_inr': '9999.00',
        'ai_limit': 1500,
        'voice_limit': 500,
        'available': false,
        'comparison': {
          'status': 'Planned — not available.',
          'what_you_get': 'Planned: Pro plus scheduled one-to-one reviews.',
          'human': 'Planned: named coach and one-to-one reviews',
          'review_frequency':
              'Planned: written response commitments before launch',
          'privacy': 'Coaches would see only fields you choose to share.',
        },
      },
    ];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: PlanComparison(
            plans: plans,
            selected: 'plus',
            onSelected: null,
            limitsApproved: false,
          ),
        ),
      ),
    ));
    expect(find.textContaining('no human coach is currently staffed'),
        findsOneWidget);
    expect(find.textContaining('Not yet available — payments not enabled'),
        findsOneWidget);
    expect(find.textContaining('Planned: named coach and one-to-one reviews'),
        findsOneWidget);
    expect(find.textContaining('Review cadence: Planned:'), findsOneWidget);
    expect(find.textContaining('Usage limits are proposed, not approved'),
        findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

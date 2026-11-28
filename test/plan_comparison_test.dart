import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wellness_app/widgets/plan_comparison.dart';

void main() {
  final plans = <Map<String, dynamic>>[
    {
      'id': 'free',
      'name': 'Free',
      'amount_inr': '0.00',
      'features': ['Daily tracking', 'Saved records', 'Rule-based Aayu']
    },
    {
      'id': 'plus',
      'name': 'Aayu Plus',
      'amount_inr': '999.00',
      'ai_limit': 100,
      'voice_limit': 30
    },
    {
      'id': 'pro',
      'name': 'Aayu Pro',
      'amount_inr': '3999.00',
      'ai_limit': 500,
      'voice_limit': 150
    },
    {
      'id': 'max',
      'name': 'Aayu Max',
      'amount_inr': '9999.00',
      'ai_limit': 1500,
      'voice_limit': 500
    },
  ];
  for (final width in [320.0, 390.0, 1200.0]) {
    testWidgets('plan comparison and selection fit width $width',
        (tester) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var selected = 'plus';
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(
              body: SingleChildScrollView(
                  child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: StatefulBuilder(
                          builder: (context, setState) => PlanComparison(
                              plans: plans,
                              selected: selected,
                              limitsApproved: false,
                              onSelected: (value) => setState(() {
                                    selected = value;
                                  }))))))));
      expect(find.text('Free Forever'), findsOneWidget);
      expect(find.text('Daily tracking'), findsOneWidget);
      expect(find.text('INR 999 / month'), findsOneWidget);
      expect(find.text('INR 3999 / month'), findsOneWidget);
      expect(find.text('INR 9999 / month'), findsOneWidget);
      await tester.ensureVisible(find.text('Aayu Max'));
      await tester.tap(find.text('Aayu Max'));
      await tester.pumpAndSettle();
      expect(selected, 'max');
      expect(find.textContaining('Usage limits are proposed'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}

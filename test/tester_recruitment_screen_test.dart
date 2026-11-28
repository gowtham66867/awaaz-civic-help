import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wellness_app/screens/tester_recruitment_screen.dart';

void main() {
  testWidgets('tester page explains the complete beta flow', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: TesterRecruitmentScreen()),
    );

    expect(find.text('Wellness Beta'), findsOneWidget);
    expect(find.text('Join the beta'), findsOneWidget);
    expect(find.text('Open Google Play'), findsOneWidget);
    expect(find.text('Join'), findsOneWidget);
    expect(find.text('Install'), findsOneWidget);
    expect(find.text('Explore'), findsOneWidget);
    expect(find.text('Stay enrolled'), findsOneWidget);
    expect(find.textContaining('14 continuous days'), findsOneWidget);
  });

  testWidgets('tester page remains usable at a narrow width', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(home: TesterRecruitmentScreen()),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Join the beta'), findsOneWidget);
  });
}

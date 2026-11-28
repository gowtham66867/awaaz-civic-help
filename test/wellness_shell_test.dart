import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wellness_app/widgets/wellness_shell.dart';

void main() {
  for (final width in [320.0, 1200.0]) {
    testWidgets('all wellness destinations remain reachable at $width',
        (tester) async {
      tester.view.physicalSize = Size(width, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var selected = -1;
      await tester.pumpWidget(MaterialApp(
        home: WellnessShell(
          selectedIndex: 0,
          onSelected: (value) => selected = value,
          child: const Center(child: Text('Current page')),
        ),
      ));
      expect(tester.takeException(), isNull);
      if (width < 720) {
        expect(find.text('More'), findsOneWidget);
        await tester.tap(find.text('More'));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text('Health'));
      expect(selected, 8);
      expect(tester.takeException(), isNull);
    });
  }
}

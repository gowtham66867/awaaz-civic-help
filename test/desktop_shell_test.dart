import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wellness_app/services/notification_service.dart';
import 'package:wellness_app/services/wellness_store.dart';
import 'package:wellness_app/widgets/wellness_shell.dart';

void main() {
  testWidgets(
      'desktop sidebar exposes Aayu, Exercise and Health without overflow',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 820);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var selected = 0;
    await tester.pumpWidget(MaterialApp(
        home: StatefulBuilder(
      builder: (context, setState) => WellnessShell(
        selectedIndex: selected,
        onSelected: (index) => setState(() => selected = index),
        child: Text('Page $selected'),
      ),
    )));
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.text('Holistic Wellness'), findsOneWidget);
    await tester.tap(find.text('Aayu'));
    await tester.pumpAndSettle();
    expect(selected, 1);
    await tester.tap(find.text('Exercise'));
    await tester.pumpAndSettle();
    expect(selected, 4);
    await tester.tap(find.text('Health'));
    await tester.pumpAndSettle();
    expect(selected, 8);
    expect(tester.takeException(), isNull);
  });

  testWidgets('phone keeps bottom navigation and compact desktop keeps sidebar',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    for (final size in [const Size(390, 844), const Size(900, 660)]) {
      tester.view.physicalSize = size;
      await tester.pumpWidget(MaterialApp(
        home: WellnessShell(
            selectedIndex: 4, onSelected: (_) {}, child: const Text('Content')),
      ));
      await tester.pumpAndSettle();
      expect(find.byType(NavigationRail),
          size.width >= 720 ? findsOneWidget : findsNothing);
      expect(tester.takeException(), isNull);
    }
  });

  test('health profile reloads from persisted preferences', () async {
    SharedPreferences.setMockInitialValues({});
    final store = WellnessStore.shared;
    await store.updateHealthProfile(
        age: '35',
        heightCm: '175',
        weightKg: '72',
        gender: 'Female',
        conditions: ['Example condition']);
    await store.saveExtended();
    store.healthAge = '';
    store.healthHeightCm = '';
    store.healthWeightKg = '';
    store.healthGender = 'Male';
    store.healthConditions = [];
    await store.load();
    expect(store.healthAge, '35');
    expect(store.healthHeightCm, '175');
    expect(store.healthWeightKg, '72');
    expect(store.healthGender, 'Female');
    expect(store.healthConditions, ['Example condition']);
  });

  test('notification destinations match the desktop and mobile tab order', () {
    expect(wellnessDestinations[NotifTab.food].label, 'Food');
    expect(wellnessDestinations[NotifTab.focus].label, 'Focus');
    expect(wellnessDestinations[NotifTab.sleep].label, 'Sleep');
    expect(wellnessDestinations[NotifTab.health].label, 'Health');
  });
}

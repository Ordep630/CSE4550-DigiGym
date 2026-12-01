import 'dart:io';

import 'package:digigym/client.dart' as real;
import 'package:digigym/demo/demo_app.dart';
import 'package:digigym/demo/demo_clock.dart';
import 'package:digigym/demo/demo_environment.dart';
import 'package:digigym/demo/demo_credentials.dart';
import 'package:digigym/screens/dashboard_screen.dart';
import 'package:digigym/screens/grocery_screen.dart';
import 'package:digigym/services/workout_session_controller.dart';
import 'package:digigym/widgets/duo_layout.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../workouts_screen_test.dart' show verticalScrollables;
import 'memory_schedule_storage.dart';

Finder demoKey(String key) => find.byKey(ValueKey(key));

Future<void> demoPump(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 350));
  await tester.pump();
}

Future<void> demoTap(
  WidgetTester tester,
  Finder finder, {
  Finder? scrollable,
}) async {
  if (finder.evaluate().isEmpty) {
    final scroll = scrollable ?? verticalScrollables.first;
    tester.state<ScrollableState>(scroll).position.jumpTo(0);
    await demoPump(tester);
  }
  if (finder.hitTestable().evaluate().isEmpty) {
    final ancestors = finder.evaluate().isEmpty
        ? null
        : find.ancestor(of: finder, matching: verticalScrollables);
    final scroll =
        scrollable ??
        (ancestors != null && ancestors.evaluate().isNotEmpty
            ? ancestors.first
            : verticalScrollables.first);
    await tester.scrollUntilVisible(finder, 180, scrollable: scroll);
  }
  await Scrollable.ensureVisible(tester.element(finder), alignment: .3);
  await demoPump(tester);
  await tester.tap(finder);
  await demoPump(tester);
}

Future<void> demoTab(WidgetTester tester, int index) => demoTap(
  tester,
  find
      .ancestor(
        of: demoKey('navigation-icon-$index'),
        matching: find.byType(InkWell),
      )
      .first,
);

Future<void> demoSignIn(WidgetTester tester) async {
  await tester.enterText(demoKey('login-email'), DemoCredentials.email);
  await tester.enterText(demoKey('login-password'), DemoCredentials.password);
  await demoTap(tester, find.widgetWithText(ElevatedButton, 'Login'));
}

class DemoHarness {
  late final DemoEnvironment environment;
  final storage = MemoryScheduleStorage();
  Duration elapsed = Duration.zero;
  Duration calendarElapsed = Duration.zero;

  Future<void> mount(
    WidgetTester tester, {
    TargetPlatform platform = TargetPlatform.android,
    ThemeMode mode = ThemeMode.dark,
    Size size = const Size(412, 923),
    DeviceLayoutProfile device = DeviceLayoutProfile.standard,
    DuoNavigationRegions? regions,
    bool signIn = true,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.view.resetViewPadding);
    addTearDown(tester.view.resetViewInsets);
    debugDefaultTargetPlatformOverride = platform;
    environment = await DemoEnvironment.create(
      clock: DemoClock.forDate('2026-11-17', elapsed: () => calendarElapsed),
      appearanceStorage: storage,
    );
    await environment.appearance.select(mode);
    await tester.pumpWidget(
      DemoApp(
        environment: environment,
        deviceProfile: device,
        navigationRegions: regions,
        workoutMonotonicNow: () => elapsed,
      ),
    );
    await demoPump(tester);
    if (signIn) await demoSignIn(tester);
  }

  WorkoutSessionController session(WidgetTester tester) =>
      tester.widget<DashboardPage>(find.byType(DashboardPage)).session!;
  GroceryScreen groceries(WidgetTester tester) =>
      tester.widget<GroceryScreen>(find.byType(GroceryScreen));
}

void offlineWidgetTest(String name, Future<void> Function(WidgetTester) body) {
  testWidgets(name, (tester) async {
    var attempts = 0;
    expect(() => real.client, throwsA(isA<Error>()));
    try {
      await HttpOverrides.runZoned(
        () => body(tester),
        createHttpClient: (_) {
          attempts++;
          throw StateError(
            'Offline demo interactions must not create HTTP clients.',
          );
        },
      );
      expect(tester.takeException(), isNull);
      expect(() => real.client, throwsA(isA<Error>()));
      expect(attempts, 0);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      debugDefaultTargetPlatformOverride = null;
    }
  });
}

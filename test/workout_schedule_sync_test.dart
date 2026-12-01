import 'dart:async';

import 'package:digigym/screens/dashboard_screen.dart';
import 'package:digigym/screens/custom_workouts_workspace.dart';
import 'package:digigym/services/workout_schedule_controller.dart';
import 'package:digigym/widgets/duo_layout.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_3_integration_test.dart' as integration;
import 'duo_home_layout_test.dart' as native;
import 'support/mock_secure_storage.dart';
import 'workout_schedule_test.dart' as fixture;
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

void main() {
  setUpAll(loadWorkoutVisualFonts);
  setUp(mockSecureStorage);

  test(
    'two initialized devices refresh both directions without writing on reads',
    () async {
      final api = fixture.authenticatedApi(fixture.accountA)
        ..workoutSchedules[fixture.accountA] = [1, 3, 5];
      final a = WorkoutScheduleController(
        accountId: fixture.accountA,
        api: api,
      );
      final b = WorkoutScheduleController(
        accountId: fixture.accountA,
        api: api,
      );
      addTearDown(a.dispose);
      addTearDown(b.dispose);
      await a.initialize();
      await b.initialize();
      expect(await a.save({0, 2}), isTrue);
      expect(b.workoutDays, {1, 3, 5});
      await b.reload();
      expect(b.workoutDays, {0, 2});
      expect(await b.save({6}), isTrue);
      await a.reload();
      expect(a.workoutDays, {6});
      expect(api.workoutSchedules, {
        fixture.accountA: [6],
      });
    },
  );

  test(
    'failed refresh retains confirmed days and never substitutes defaults',
    () async {
      final api = fixture.authenticatedApi(fixture.accountA)
        ..workoutSchedules[fixture.accountA] = [1, 3];
      final c = WorkoutScheduleController(
        accountId: fixture.accountA,
        api: api,
      );
      addTearDown(c.dispose);
      await c.initialize();
      api.scheduleReadError = StateError('Offline');
      await c.reload();
      expect(c.workoutDays, {1, 3});
      expect(c.canEdit, isFalse);
      expect(await c.save({6}), isFalse);
      expect(api.workoutSchedules[fixture.accountA], [1, 3]);
      api.scheduleReadError = null;
      api.workoutSchedules[fixture.accountA] = [];
      await c.reload();
      expect(c.configured, isTrue);
      expect(c.workoutDays, isEmpty);
      expect(c.canEdit, isTrue);
    },
  );

  test('stale reviewed form cannot overwrite a newer device schedule even after refresh', () async {
    final api = fixture.authenticatedApi(fixture.accountA)
      ..workoutSchedules[fixture.accountA] = [1, 3];
    final c = WorkoutScheduleController(accountId: fixture.accountA, api: api);
    addTearDown(c.dispose);
    await c.initialize();
    final original = c.workoutDays;
    api.workoutSchedules[fixture.accountA] = [2, 4];
    await c.reload();
    expect(await c.save({6}, expected: (days: original)), isFalse);
    expect(c.error, contains('changed on another device'));
    expect(api.workoutSchedules[fixture.accountA], [2, 4]);
    await c.reload();
    expect(await c.save({6}), isTrue);
  });

  test('offline save retains confirmed schedule and retries without duplicate schedules', () async {
    final api = fixture.authenticatedApi(fixture.accountA)
      ..workoutSchedules[fixture.accountA] = [1];
    final c = WorkoutScheduleController(accountId: fixture.accountA, api: api);
    addTearDown(c.dispose);
    await c.initialize();
    api.scheduleWriteError = StateError('Offline');
    expect(await c.save({2, 5}), isFalse);
    expect(c.workoutDays, {1});
    expect(api.workoutSchedules[fixture.accountA], [1]);
    api.scheduleWriteError = null;
    expect(await c.save({2, 5}), isTrue);
    expect(c.workoutDays, {2, 5});
    expect(api.workoutSchedules, {
      fixture.accountA: [2, 5],
    });
  });

  test('account change during read blocks saving or adopting another account schedule', () async {
    final api = fixture.authenticatedApi(fixture.accountA)
      ..workoutSchedules[fixture.accountA] = [1]
      ..workoutSchedules[fixture.accountB] = [6];
    final c = WorkoutScheduleController(accountId: fixture.accountA, api: api);
    addTearDown(c.dispose);
    await c.initialize();
    final delayed = Completer<void>();
    api.scheduleReadWait = delayed.future;
    final save = c.save({2});
    await Future<void>.delayed(Duration.zero);
    api.restoredProfile = fixture.scheduleUser(accountId: fixture.accountB);
    delayed.complete();
    expect(await save, isFalse);
    expect(c.workoutDays, {1});
    expect(api.workoutSchedules[fixture.accountA], [1]);
    expect(api.workoutSchedules[fixture.accountB], [6]);
  });

  for (final regions in <DuoNavigationRegions?>[
    null,
    native.outerPortraitRegions,
    native.innerPortraitRegions,
    native.rightRegions,
  ]) {
    testWidgets(
      'Home and Workout refresh the shared schedule on navigation and resume ${regions?.pose?.name ?? 'Android'}',
      (t) async {
        final f = integration.IntegrationFixture();
        await integration.mount(
          t,
          f,
          regions?.size ?? const Size(430, 900),
          platform: regions == null
              ? TargetPlatform.android
              : TargetPlatform.iOS,
          deviceProfile: regions == null
              ? DeviceLayoutProfile.standard
              : DeviceLayoutProfile.iPhoneDuo,
          regions: regions,
          insets: regions?.safeArea ?? const EdgeInsets.only(bottom: 24),
        );
        final dashboard = t.widget<DashboardPage>(find.byType(DashboardPage));
        final c = dashboard.workoutSchedule!;
        final account = f.api.authenticatedAccountId!;
        expect(c.workoutDays, {1, 3, 5});
        f.api.workoutSchedules[account] = [0, 6];
        await integration.destination(t, 1);
        expect(c.workoutDays, {0, 6});
        f.api.workoutSchedules[account] = [2];
        await integration.destination(t, 0);
        expect(c.workoutDays, {2});
        t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        f.api.workoutSchedules[account] = [];
        t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await t.pumpAndSettle();
        expect(c.workoutDays, isEmpty);
        expect(c.configured, isTrue);
        final home = t.widget<DashboardPage>(find.byType(DashboardPage));
        expect(identical(home.workoutSchedule, c), isTrue);
        expect(
          c
              .week(user: f.api.restoredProfile!, date: integration.today)
              .every((day) => !day.isWorkout),
          isTrue,
        );
        // A folded detail route must keep observing the same controller,
        // rather than freezing the weekdays passed when the route opened.
        await integration.destination(t, 1);
        await t.tap(find.text('My Plans'));
        await t.pumpAndSettle();
        final builtIn = find.byKey(const ValueKey('recommended-workout-plan'));
        await t.ensureVisible(builtIn);
        await t.pumpAndSettle();
        await t.tap(builtIn);
        await t.pumpAndSettle();
        final detail = find.byWidgetPredicate(
          (widget) =>
              widget is CustomWorkoutsWorkspace &&
              (regions == native.rightRegions || widget.recommendedDetails),
        );
        final rest = find.descendant(
          of: detail,
          matching: find.text('Rest Day'),
        );
        expect(rest, findsOneWidget);
        f.api.workoutSchedules[account] = [0, 1, 2, 3, 4, 5, 6];
        await c.reload();
        await t.pumpAndSettle();
        expect(rest, findsNothing);
        f.api.workoutSchedules[account] = [];
        await c.reload();
        await t.pumpAndSettle();
        expect(rest, findsOneWidget);
        expect(c.customPlans?.activePlanId, isNull);
        expect(f.api.completionCalls, 0);
        expect(f.api.recordedDays, isEmpty);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );
  }
}

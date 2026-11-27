import 'package:digigym/demo/demo_app.dart';
import 'package:digigym/demo/demo_environment.dart';
import 'package:digigym/demo/demo_seed.dart';
import 'package:digigym/models/workout_record_details.dart';
import 'package:digigym/screens/dashboard_screen.dart';
import 'package:digigym/screens/home_screen.dart';
import 'package:digigym/screens/meal_page.dart';
import 'package:digigym/screens/meal_details_screen.dart';
import 'package:digigym/screens/profile_screen.dart';
import 'package:digigym/screens/workouts_screen.dart';
import 'package:digigym/screens/workout_history_screen.dart';
import 'package:digigym/services/workout_session_controller.dart';
import 'package:digigym/services/workout_start_preference.dart';
import 'package:digigym/widgets/dashboard_progress_card.dart';
import 'package:digigym/widgets/floating_bottom_navigation_bar.dart';
import 'package:digigym/widgets/monthly_activity_calendar.dart';
import 'package:digigym/widgets/duo_layout.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_home_layout_test.dart' as duo;
import 'fit_115_flows_test.dart' show FitApi, app;
import 'support/demo_harness.dart';
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;
import 'workouts_screen_test.dart' show swipeWorkout;

void expectBaseline(WidgetTester tester, DemoHarness harness) {
  final dashboard = tester.widget<DashboardPage>(find.byType(DashboardPage));
  expect(dashboard.user.name, 'Demo User');
  expect(dashboard.user.estimatedCalories, 2075);
  expect(dashboard.streakDays, 3);
  expect(dashboard.session!.history.value, hasLength(12));
  expect(
    tester
        .widget<DashboardProgressCard>(find.byType(DashboardProgressCard))
        .progress,
    0,
  );
  expect(dashboard.workoutSchedule!.workoutDays, {0, 2, 4});
  expect(dashboard.session!.phase, isNull);
  expect(harness.environment.appearance.mode, ThemeMode.dark);
  expect(
    Navigator.of(tester.element(find.byType(HomeScreen))).canPop(),
    isFalse,
  );
}

void main() {
  setUpAll(loadWorkoutVisualFonts);
  for (final (platform, mode) in [
    (TargetPlatform.android, ThemeMode.light),
    (TargetPlatform.iOS, ThemeMode.dark),
  ]) {
    offlineWidgetTest(
      '${platform.name} complete local presentation and full reset',
      (tester) async {
        final harness = DemoHarness();
        await harness.mount(tester, platform: platform, mode: mode);
        final environment = harness.environment;
        final session = harness.session(tester);
        expect(session.history.value, hasLength(12));
        expect(
          tester.widget<DashboardPage>(find.byType(DashboardPage)).streakDays,
          3,
        );
        await demoTab(tester, 1);
        await swipeWorkout(tester, forward: true);
        expect(demoKey('workout-featured'), findsNothing);
        await swipeWorkout(tester, forward: true);
        expect(find.text('More workouts for you'), findsOneWidget);
        await swipeWorkout(tester, forward: false);
        await swipeWorkout(tester, forward: false);

        await demoTap(tester, demoKey('workout-edit-schedule'));
        expect(find.text('Saved for this demo session only.'), findsOneWidget);
        await demoTap(tester, demoKey('schedule-edit-day-1'));
        await demoTap(tester, demoKey('schedule-save'));
        expect(await environment.repository.getMyWorkoutSchedule(), [
          0,
          1,
          2,
          4,
        ]);

        await demoTap(tester, demoKey('start-live-workout'));
        await demoTap(tester, find.text('Cancel'));
        expect(session.phase, isNull);
        await demoTap(tester, demoKey('start-live-workout'));
        await demoTap(tester, demoKey('skip-workout-start-confirmation'));
        await demoTap(tester, demoKey('confirm-workout-start'));
        harness.elapsed = const Duration(seconds: 42);
        await demoPump(tester);
        await demoTap(tester, demoKey('pause-resume-workout'));
        harness.elapsed += const Duration(minutes: 2);
        expect(session.elapsed, const Duration(seconds: 42));
        await demoTap(tester, demoKey('pause-resume-workout'));
        harness.elapsed += const Duration(seconds: 18);
        await tester.tap(demoKey('finish-workout'));
        await tester.tap(demoKey('finish-workout'));
        await demoPump(tester);
        expect(session.phase, WorkoutSessionPhase.saved);
        expect(session.history.value, hasLength(13));
        expect(
          WorkoutRecordDetails.decode(session.history.value.first.details)
              .activeTime,
          const Duration(minutes: 1),
        );
        await demoTap(tester, demoKey('open-workout-history'));
        expect(
          tester
              .widget<WorkoutHistoryScreen>(find.byType(WorkoutHistoryScreen))
              .session,
          same(session),
        );
        await demoTap(tester, find.byType(ListTile).first);
        expect(find.text('Active time: 01:00'), findsOneWidget);
        Navigator.of(tester.element(find.byType(BottomSheet))).pop();
        await demoPump(tester);
        expect(find.byType(BottomSheet), findsNothing);
        await tester.pageBack();
        await demoPump(tester);
        await demoTab(tester, 0);
        final dashboard = tester.widget<DashboardPage>(
          find.byType(DashboardPage),
        );
        expect(dashboard.session, same(session));
        expect(dashboard.streakDays, 4);
        expect(
          tester
              .widget<DashboardProgressCard>(find.byType(DashboardProgressCard))
              .progress,
          greaterThan(0),
        );
        final dates = tester
            .widget<MonthlyActivityCalendar>(
              find.byType(MonthlyActivityCalendar),
            )
            .days
            .map((day) => day.date);
        expect(dates, contains(environment.clock.referenceDay));
        expect(dates, hasLength(13));

        await demoTab(tester, 1);
        await demoTap(tester, demoKey('start-live-workout'));
        expect(demoKey('confirm-workout-start'), findsNothing);
        harness.elapsed += session.planned + const Duration(seconds: 10);
        expect(session.phase, WorkoutSessionPhase.running);
        expect(session.elapsed - session.planned, const Duration(seconds: 10));
        await tester.ensureVisible(demoKey('workout-countdown'));
        await tester.pump(const Duration(seconds: 1));
        await demoPump(tester);
        expect(
          find.descendant(
            of: demoKey('workout-countdown'),
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is Semantics &&
                  widget.properties.label == '+00:10.00 overtime',
            ),
          ),
          findsOneWidget,
        );
        await demoTap(tester, demoKey('finish-workout'));
        expect(session.history.value, hasLength(14));
        expect(
          await environment.repository.getWorkoutStreak(
            environment.clock.now(),
          ),
          4,
        );
        await demoTap(tester, demoKey('start-live-workout'));
        await demoTap(tester, demoKey('discard-workout'));
        await demoTap(tester, find.text('Keep Workout'));
        expect(session.phase, WorkoutSessionPhase.running);
        await demoTap(tester, demoKey('discard-workout'));
        await demoTap(tester, demoKey('confirm-workout-discard'));
        expect(session.phase, isNull);
        expect(session.history.value, hasLength(14));

        await demoTab(tester, 2);
        final meals = tester.widget<MealPage>(find.byType(MealPage)).getMeals();
        expect(meals.length, greaterThan(1));
        await demoTap(tester, demoKey('meal-${meals.first.id}'));
        expect(
          tester
              .widget<MealDetailsScreen>(find.byType(MealDetailsScreen))
              .meal
              .id,
          meals.first.id,
        );
        expect(find.text('Ingredients'), findsOneWidget);
        await tester.pageBack();
        await demoPump(tester);
        await demoTab(tester, 3);
        final groceries = harness.groceries(tester).controller!;
        final initialIds = groceries.items.map((item) => item.id).toSet();
        final first = groceries.items.first;
        await demoTap(tester, demoKey('grocery-check-${first.id}'));
        expect(groceries.purchasedCount, 1);
        await demoTap(tester, demoKey('grocery-check-${first.id}'));
        expect(groceries.purchasedCount, 0);
        await demoTap(tester, find.byTooltip('Remove ${first.name}'));
        expect(
          groceries.items.map((item) => item.id),
          isNot(contains(first.id)),
        );
        await demoTap(tester, find.text('Undo'));
        await demoTap(tester, demoKey('grocery-check-${first.id}'));
        await demoTap(tester, demoKey('grocery-add'));
        await tester.enterText(demoKey('grocery-custom-name'), 'Demo oats');
        await tester.enterText(demoKey('grocery-custom-quantity'), '2');
        await demoTap(
          tester,
          find.descendant(
            of: find.byType(Dialog),
            matching: find.text('Add item'),
          ),
        );
        expect(groceries.items.any((item) => item.name == 'Demo oats'), isTrue);
        await demoTab(tester, 4);
        expect(demoKey('profile-logout'), findsOneWidget);
        expect(demoKey('profile-change-password'), findsNothing);
        await demoTap(tester, demoKey('profile-menu-edit'));
        await tester.enterText(find.byType(TextField).first, 'Demo Presenter');
        FocusManager.instance.primaryFocus?.unfocus();
        await demoPump(tester);
        await demoTap(tester, find.text('SAVE CHANGES'));
        expect(environment.profile.name, 'Demo Presenter');
        await demoTap(tester, demoKey('profile-menu-nutrition-goals'));
        expect(
          find.text('Sign in to save nutrition goals on this device.'),
          findsOneWidget,
        );
        await tester.pageBack();
        await demoPump(tester);
        await demoTap(tester, demoKey('profile-menu-support'));
        expect(
          find.bySemanticsLabel('Help & Support. Coming soon.'),
          findsOneWidget,
        );
        await tester.pageBack();
        await demoPump(tester);
        await demoTap(tester, demoKey('profile-menu-appearance'));
        await demoTap(tester, find.text('Follow System'));
        expect(environment.appearance.mode, ThemeMode.system);
        await demoTap(tester, find.text('Light Mode'));
        expect(environment.appearance.mode, ThemeMode.light);
        await tester.pageBack();
        await demoPump(tester);
        final staleHome = tester.widget<HomeScreen>(find.byType(HomeScreen));
        final oldRepository = environment.repository;
        await demoTap(tester, demoKey('reset-demo'));
        await demoTap(tester, find.text('Cancel'));
        expect(environment.profile.name, 'Demo Presenter');
        expect(session.history.value, hasLength(14));
        await demoTap(tester, demoKey('reset-demo'));
        await demoTap(tester, demoKey('confirm-reset-demo'));
        expectBaseline(tester, harness);
        expect(oldRepository.ownerId, isNull);
        staleHome.onUpdateProfile(DemoSeed.profile()..name = 'Late old editor');
        expect(environment.profile.name, 'Demo User');
        await staleHome.onResetDemo!();
        expect(environment.generation, 1);
        expect(
          await WorkoutStartPreference(
            accountId: DemoSeed.ownerId,
            storage: environment.preferenceStorage,
          ).confirmationEnabled(),
          isTrue,
        );
        await demoTab(tester, 3);
        final resetGroceries = harness.groceries(tester).controller!;
        expect(resetGroceries.items.map((item) => item.id).toSet(), initialIds);
        expect(resetGroceries.purchasedCount, 0);
        expect(resetGroceries.items.any((item) => item.custom), isFalse);
        groceries.setPurchased(first.id, true);
        expect(resetGroceries.purchasedCount, 0);
      },
    );
  }

  for (final paused in [false, true]) {
    offlineWidgetTest(
      'reset warns and discards a ${paused ? 'paused' : 'running'} workout',
      (tester) async {
        final harness = DemoHarness();
        await harness.mount(tester);
        final session = harness.session(tester);
        await demoTab(tester, 1);
        await demoTap(tester, demoKey('start-live-workout'));
        await demoTap(tester, demoKey('confirm-workout-start'));
        if (paused) await demoTap(tester, demoKey('pause-resume-workout'));
        await demoTab(tester, 4);
        await demoTap(tester, demoKey('reset-demo'));
        expect(
          find.textContaining('Your current workout will be discarded.'),
          findsOneWidget,
        );
        await demoTap(tester, find.text('Cancel'));
        expect(
          session.phase,
          paused ? WorkoutSessionPhase.paused : WorkoutSessionPhase.running,
        );
        await demoTap(tester, demoKey('reset-demo'));
        await demoTap(tester, demoKey('confirm-reset-demo'));
        expectBaseline(tester, harness);
        await session.finish();
        expect(
          await harness.environment.repository.getWorkoutHistory(),
          hasLength(12),
        );
      },
    );
  }

  offlineWidgetTest(
    'Duo local data and paused session survive every verified pose',
    (tester) async {
      final harness = DemoHarness();
      await harness.mount(
        tester,
        platform: TargetPlatform.iOS,
        size: duo.innerLandscape.size,
        device: DeviceLayoutProfile.iPhoneDuo,
        regions: duo.rightRegions,
      );
      duo.setViewport(tester, duo.innerLandscape);
      await demoPump(tester);
      final session = harness.session(tester);
      final repository = harness.environment.repository;
      await demoTab(tester, 1);
      await demoTap(tester, demoKey('start-live-workout'));
      await demoTap(tester, demoKey('confirm-workout-start'));
      harness.elapsed = const Duration(seconds: 17);
      await demoTap(tester, demoKey('pause-resume-workout'));
      await demoTab(tester, 3);
      expect(demoKey('duo-grocery-list'), findsOneWidget);
      final groceries = harness.groceries(tester).controller!;
      final first = groceries.items.first;
      await demoTap(tester, demoKey('grocery-check-${first.id}'));
      await demoTap(tester, demoKey('duo-grocery-filter-purchased'));
      expect(demoKey('grocery-row-${first.id}'), findsOneWidget);
      await demoTap(tester, demoKey('duo-grocery-filter-toBuy'));
      expect(demoKey('grocery-row-${first.id}'), findsNothing);
      for (final (viewport, regions) in [
        (duo.innerPortrait, duo.innerPortraitRegions),
        (duo.closed, duo.outerPortraitRegions),
        (duo.closedLandscape, duo.leftRegions),
        (duo.closedLandscapeRight, duo.outerLandscapeRightRegions),
        (duo.innerLandscape, duo.rightRegions),
      ]) {
        duo.setViewport(tester, viewport);
        await tester.pumpWidget(
          DemoApp(
            environment: harness.environment,
            deviceProfile: DeviceLayoutProfile.iPhoneDuo,
            navigationRegions: regions,
            workoutMonotonicNow: () => harness.elapsed,
          ),
        );
        await demoPump(tester);
        expect(harness.environment.repository, same(repository));
        expect(harness.groceries(tester).controller, same(groceries));
        expect(groceries.purchasedCount, 1);
        await demoTab(tester, 1);
        expect(
          tester.widget<WorkoutsScreen>(find.byType(WorkoutsScreen)).session,
          same(session),
        );
        expect(session.phase, WorkoutSessionPhase.paused);
        expect(session.elapsed, const Duration(seconds: 17));
        await demoTab(tester, 3);
      }
      await demoTab(tester, 2);
      final meals = tester.widget<MealPage>(find.byType(MealPage)).getMeals();
      await demoTap(tester, demoKey('meal-${meals.last.id}'));
      expect(
        tester
            .widget<MealDetailsContent>(find.byType(MealDetailsContent))
            .meal
            .id,
        meals.last.id,
      );
      expect(find.byType(MealDetailsScreen), findsNothing);
      await demoTab(tester, 4);
      expect(demoKey('duo-profile-detail'), findsOneWidget);
      await demoTap(tester, demoKey('profile-menu-appearance'));
      await demoTap(tester, find.text('Light Mode'));
      await demoTap(tester, demoKey('reset-demo'));
      await demoTap(tester, demoKey('confirm-reset-demo'));
      expectBaseline(tester, harness);
      expect(
        tester
            .widget<FloatingBottomNavigationBar>(
              find.byType(FloatingBottomNavigationBar),
            )
            .vertical,
        isTrue,
      );
    },
  );

  offlineWidgetTest(
    'background/resume preserves data and cold reopen restores baseline',
    (tester) async {
      final harness = DemoHarness();
      await harness.mount(tester);
      final session = harness.session(tester);
      await demoTab(tester, 1);
      await demoTap(tester, demoKey('start-live-workout'));
      await demoTap(tester, demoKey('confirm-workout-start'));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      harness.elapsed = const Duration(seconds: 25);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await demoPump(tester);
      expect(session.elapsed, const Duration(seconds: 25));
      await demoTap(tester, demoKey('finish-workout'));
      harness.environment.updateProfile(
        harness.environment.profile..name = 'Temporary Demo',
      );
      await harness.environment.appearance.select(ThemeMode.light);
      await tester.pumpWidget(const SizedBox.shrink());
      await demoPump(tester);
      final reopened = await DemoEnvironment.create(
        appearanceStorage: harness.storage,
      );
      await tester.pumpWidget(DemoApp(environment: reopened));
      await demoPump(tester);
      await demoSignIn(tester);
      expect(reopened.profile.name, 'Demo User');
      expect(await reopened.repository.getWorkoutHistory(), hasLength(12));
      expect(reopened.appearance.mode, ThemeMode.light);
      expect(
        tester.widget<DashboardPage>(find.byType(DashboardPage)).streakDays,
        3,
      );
    },
  );

  offlineWidgetTest(
    'reset clears saved Workout subtab and stacked profile routes',
    (tester) async {
      final harness = DemoHarness();
      await harness.mount(tester);
      await demoTab(tester, 1);
      await swipeWorkout(tester, forward: true);
      await swipeWorkout(tester, forward: true);
      expect(find.text('More workouts for you'), findsOneWidget);
      await demoTab(tester, 4);
      await demoTab(tester, 1);
      expect(find.text('More workouts for you'), findsOneWidget);
      await demoTab(tester, 4);
      final home = tester.widget<HomeScreen>(find.byType(HomeScreen));
      await demoTap(tester, demoKey('profile-menu-edit'));
      await tester.enterText(find.byType(TextField).first, 'Unsaved old draft');
      await home.onResetDemo!();
      await demoPump(tester);
      expectBaseline(tester, harness);
      expect(find.byType(TextField), findsNothing);
      await demoTab(tester, 1);
      expect(find.text('More workouts for you'), findsNothing);
      expect(demoKey('workout-featured'), findsOneWidget);
    },
  );

  testWidgets(
    'normal Profile retains real Log Out and excludes demo controls',
    (tester) async {
      final api = FitApi();
      await tester.pumpWidget(
        app(
          ProfilePage(
            user: api.restoredProfile!,
            api: api,
            onLogout: () async {},
            onUpdateProfile: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(demoKey('profile-logout'), findsOneWidget);
      expect(demoKey('reset-demo'), findsNothing);
      expect(find.text('DEMO CONTROLS'), findsNothing);
    },
  );
}

import 'package:digigym/demo/demo_app.dart';
import 'package:digigym/demo/demo_environment.dart';
import 'package:digigym/demo/demo_seed.dart';
import 'package:digigym/models/session.dart';
import 'package:digigym/screens/dashboard_screen.dart';
import 'package:digigym/screens/home_screen.dart';
import 'package:digigym/screens/login_screen.dart';
import 'package:digigym/services/workout_session_controller.dart';
import 'package:digigym/widgets/dashboard_progress_card.dart';
import 'package:digigym/widgets/duo_layout.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_home_layout_test.dart' as duo;
import 'support/demo_harness.dart';
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

final signIn = find.widgetWithText(ElevatedButton, 'Login');

void expectEmptyLogin(WidgetTester tester) {
  expect(find.byType(LoginScreen), findsOneWidget);
  expect(find.byType(HomeScreen), findsNothing);
  for (final key in ['login-email', 'login-password']) {
    final field = tester.widget<TextField>(demoKey(key));
    expect(field.controller!.text, isEmpty);
    expect(field.autofillHints, isNull);
  }
  expect(
    tester.widget<TextField>(demoKey('login-password')).obscureText,
    isTrue,
  );
  expect(find.textContaining('Demo'), findsNothing);
  expect(find.text('demo@digigym.test'), findsNothing);
  expect(find.text('DigiGymDemo!'), findsNothing);
}

Future<void> logOut(WidgetTester tester) async {
  await demoTab(tester, 4);
  await demoTap(tester, demoKey('profile-logout'));
  await demoTap(tester, demoKey('confirm-logout'));
}

void main() {
  setUpAll(loadWorkoutVisualFonts);
  offlineWidgetTest(
    'manual local credentials gate every authenticated screen',
    (tester) async {
      final existing = DemoSeed.profile()..name = 'Unrelated session';
      DigiGymSession.currentUser = existing;
      addTearDown(() => DigiGymSession.currentUser = null);
      final harness = DemoHarness();
      await harness.mount(tester, signIn: false);
      expectEmptyLogin(tester);
      await demoTap(tester, signIn);
      expect(find.text('Enter your email and password.'), findsOneWidget);
      for (final (email, password) in [
        ('demo@digigym.test', 'wrong password'),
        ('demo@gym.com', '123456'),
        ('someone@digigym.test', 'DigiGymDemo!'),
      ]) {
        await tester.enterText(demoKey('login-email'), email);
        await tester.enterText(demoKey('login-password'), password);
        await demoTap(tester, signIn);
        expect(find.text('Incorrect email or password.'), findsWidgets);
        expect(find.byType(HomeScreen), findsNothing);
        expect(DigiGymSession.currentUser, same(existing));
      }
      await demoTap(tester, find.byTooltip('Show password'));
      expect(
        tester.widget<TextField>(demoKey('login-password')).obscureText,
        isFalse,
      );
      await demoTap(tester, find.text('Forgot Password?'));
      expect(
        find.text('Password recovery is unavailable offline.'),
        findsOneWidget,
      );
      ScaffoldMessenger.of(tester.element(find.byType(LoginScreen)))
          .removeCurrentSnackBar();
      await demoPump(tester);
      await demoTap(tester, find.text('Sign Up'));
      expect(find.text('Registration is unavailable offline.'), findsOneWidget);
      expect(find.byType(LoginScreen), findsOneWidget);
      await demoSignIn(tester);
      expect(find.byType(LoginScreen), findsNothing);
      expect(harness.session(tester).history.value, hasLength(12));
      expect(DigiGymSession.currentUser, same(existing));
      // Back cannot navigate from the protected shell to an old filled login.
      await tester.binding.handlePopRoute();
      await demoPump(tester);
      expect(find.byType(LoginScreen), findsNothing);
    },
  );

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    offlineWidgetTest(
      '${platform.name} logout retains the complete local run',
      (tester) async {
        final harness = DemoHarness();
        await harness.mount(tester, platform: platform);
        final environment = harness.environment;
        final repository = environment.repository;
        final session = harness.session(tester);
        await demoTab(tester, 1);
        await demoTap(tester, demoKey('start-live-workout'));
        await demoTap(tester, demoKey('confirm-workout-start'));
        harness.elapsed = const Duration(seconds: 24);
        await demoTap(tester, demoKey('finish-workout'));
        expect(session.history.value, hasLength(13));
        await demoTab(tester, 3);
        final groceries = harness.groceries(tester).controller!;
        final first = groceries.items.first;
        groceries.setPurchased(first.id, true);
        groceries.addCustom('Keep these oats');
        await environment.repository.updateMyWorkoutSchedule([1, 3, 5]);
        environment.updateProfile(
          environment.profile..name = 'Presentation User',
        );
        await environment.appearance.select(ThemeMode.light);
        await demoPump(tester);
        await logOut(tester);
        expectEmptyLogin(tester);
        expect(environment.repository, same(repository));
        expect(environment.generation, 0);
        expect(environment.appearance.mode, ThemeMode.light);
        await tester.binding.handlePopRoute();
        await demoPump(tester);
        expectEmptyLogin(tester);
        await demoSignIn(tester);
        final dashboard = tester.widget<DashboardPage>(
          find.byType(DashboardPage),
        );
        expect(dashboard.user.name, 'Presentation User');
        expect(dashboard.streakDays, 4);
        expect(harness.session(tester), same(session));
        expect(session.history.value, hasLength(13));
        expect(
          tester.widget<DashboardProgressCard>(duo.progress).progress,
          greaterThan(0),
        );
        expect(await repository.getMyWorkoutSchedule(), [1, 3, 5]);
        await demoTab(tester, 3);
        expect(harness.groceries(tester).controller, same(groceries));
        expect(groceries.purchasedCount, 1);
        expect(
          groceries.items.any((item) => item.name == 'Keep these oats'),
          isTrue,
        );
        await demoTab(tester, 4);
        expect(demoKey('reset-demo'), findsOneWidget);
        expect(demoKey('profile-logout'), findsOneWidget);
        await demoTap(tester, demoKey('reset-demo'));
        await demoTap(tester, demoKey('confirm-reset-demo'));
        expect(find.byType(LoginScreen), findsNothing);
        expect(harness.session(tester).history.value, hasLength(12));
        expect(
          tester.widget<DashboardPage>(find.byType(DashboardPage)).streakDays,
          3,
        );
        expect(environment.profile.name, 'Demo User');
        expect(environment.appearance.mode, ThemeMode.dark);
      },
    );
  }

  offlineWidgetTest(
    'logout cancels safely or pauses and preserves an active workout',
    (tester) async {
      final harness = DemoHarness();
      await harness.mount(tester);
      final session = harness.session(tester);
      await demoTab(tester, 1);
      await demoTap(tester, demoKey('start-live-workout'));
      await demoTap(tester, demoKey('confirm-workout-start'));
      harness.elapsed = const Duration(seconds: 17);
      await demoTab(tester, 4);
      await demoTap(tester, demoKey('profile-logout'));
      await demoTap(tester, find.text('Cancel'));
      expect(session.phase, WorkoutSessionPhase.running);
      await demoTap(tester, demoKey('profile-logout'));
      await demoTap(tester, demoKey('confirm-logout'));
      expectEmptyLogin(tester);
      expect(session.phase, WorkoutSessionPhase.paused);
      expect(session.elapsed, const Duration(seconds: 17));
      harness.elapsed = const Duration(minutes: 5);
      await demoSignIn(tester);
      expect(harness.session(tester), same(session));
      expect(session.phase, WorkoutSessionPhase.paused);
      expect(session.elapsed, const Duration(seconds: 17));
      await demoTab(tester, 1);
      await demoTap(tester, demoKey('pause-resume-workout'));
      expect(session.phase, WorkoutSessionPhase.running);
    },
  );

  offlineWidgetTest(
    'cold environment requires login and reseeds while preserving appearance policy',
    (tester) async {
      final harness = DemoHarness();
      await harness.mount(tester);
      harness.environment.updateProfile(
        harness.environment.profile..name = 'Old run',
      );
      await harness.environment.repository.updateMyWorkoutSchedule([1]);
      await harness.environment.appearance.select(ThemeMode.light);
      await tester.pumpWidget(const SizedBox.shrink());
      await demoPump(tester);
      final cold = await DemoEnvironment.create(
        appearanceStorage: harness.storage,
      );
      await tester.pumpWidget(DemoApp(environment: cold));
      await demoPump(tester);
      expectEmptyLogin(tester);
      expect(cold.profile.name, 'Demo User');
      expect(await cold.repository.getWorkoutHistory(), hasLength(12));
      expect(await cold.repository.getWorkoutStreak(cold.clock.now()), 3);
      expect(cold.appearance.mode, ThemeMode.light);
      await demoSignIn(tester);
      expect(tester.widget<DashboardProgressCard>(duo.progress).progress, 0);
    },
  );

  for (final (name, viewport, regions) in [
    ('closed portrait', duo.closed, duo.outerPortraitRegions),
    ('closed landscape left', duo.closedLandscape, duo.leftRegions),
    (
      'closed landscape right',
      duo.closedLandscapeRight,
      duo.outerLandscapeRightRegions,
    ),
    ('unfolded portrait', duo.innerPortrait, duo.innerPortraitRegions),
    ('unfolded landscape', duo.innerLandscape, duo.rightRegions),
  ]) {
    offlineWidgetTest('login $name handles keyboard and accessible text', (
      tester,
    ) async {
      final harness = DemoHarness();
      await harness.mount(
        tester,
        platform: TargetPlatform.iOS,
        device: DeviceLayoutProfile.iPhoneDuo,
        size: viewport.size,
        regions: regions,
        signIn: false,
      );
      duo.setViewport(tester, viewport);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      for (final scale in [1.0, 2.0, 3.0]) {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        tester.view.viewInsets = const FakeViewPadding(bottom: 230);
        await demoPump(tester);
        await tester.ensureVisible(signIn);
        await demoPump(tester);
        expect(signIn.hitTestable(), findsOneWidget);
        expect(find.byType(HomeScreen), findsNothing);
        expect(tester.takeException(), isNull, reason: '$name at $scale');
      }
      FocusManager.instance.primaryFocus?.unfocus();
      tester.platformDispatcher.textScaleFactorTestValue = 1;
      tester.view.viewInsets = const FakeViewPadding();
      await demoPump(tester);
      final scroll = tester
          .state<ScrollableState>(
            find
                .descendant(
                  of: demoKey('login-scroll'),
                  matching: find.byType(Scrollable),
                )
                .first,
          )
          .position;
      expect(scroll.maxScrollExtent, closeTo(0, .01));
      expect(scroll.pixels, closeTo(0, .01));
      expect(find.text('Sign Up').hitTestable(), findsOneWidget);
    });
  }
}

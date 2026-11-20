import 'dart:io';

import 'package:digigym/client.dart' as real;
import 'package:digigym/demo/demo_app.dart';
import 'package:digigym/main_demo.dart' as entry;
import 'package:digigym/screens/dashboard_screen.dart';
import 'package:digigym/screens/grocery_screen.dart';
import 'package:digigym/screens/home_screen.dart';
import 'package:digigym/screens/login_screen.dart';
import 'package:digigym/screens/meal_page.dart';
import 'package:digigym/screens/meal_details_screen.dart';
import 'package:digigym/screens/workouts_screen.dart';
import 'package:digigym/services/workout_session_controller.dart';
import 'package:digigym/widgets/dashboard_progress_card.dart';
import 'package:digigym/widgets/duo_layout.dart';
import 'package:digigym/widgets/floating_bottom_navigation_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import '../test/support/demo_harness.dart'
    show demoKey, demoTap, demoTab, demoPump, demoSignIn;

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const deviceLabel = String.fromEnvironment(
    'DEMO_VERIFY_DEVICE',
    defaultValue: 'device',
  );

  testWidgets('real dedicated demo presentation and reset with HTTP forbidden', (
    tester,
  ) async {
    var networkAttempts = 0;
    await HttpOverrides.runZoned(
      () async {
        await entry.main();
        for (
          var i = 0;
          i < 12 && find.byType(LoginScreen).evaluate().isEmpty;
          i++
        ) {
          await tester.pump(const Duration(milliseconds: 500));
        }
        await tester.pump(const Duration(seconds: 1));
        final root = tester.widget<DemoApp>(find.byType(DemoApp));
        final environment = root.environment;
        await environment.appearance.select(ThemeMode.dark);
        await demoPump(tester);
        expect(() => real.client, throwsA(isA<Error>()));
        final sizes = <String>[];
        var androidSurfaceConverted = false;

        Future<void> capture(String name) async {
          await tester.pump(const Duration(milliseconds: 600));
          if (Platform.isAndroid && !androidSurfaceConverted) {
            await binding.convertFlutterSurfaceToImage();
            androidSurfaceConverted = true;
            await tester.pump();
          }
          await binding.takeScreenshot('${deviceLabel}_$name');
        }

        expect(find.byType(LoginScreen), findsOneWidget);
        expect(find.byType(HomeScreen), findsNothing);
        expect(find.textContaining('Demo'), findsNothing);
        for (final key in ['login-email', 'login-password']) {
          expect(
            tester.widget<TextField>(demoKey(key)).controller!.text,
            isEmpty,
          );
        }
        await capture('00_login');
        await tester.enterText(demoKey('login-email'), 'demo@digigym.test');
        await tester.enterText(demoKey('login-password'), 'incorrect');
        await demoTap(tester, find.widgetWithText(ElevatedButton, 'Login'));
        expect(find.text('Incorrect email or password.'), findsOneWidget);
        expect(find.byType(HomeScreen), findsNothing);
        await capture('00_rejected_login');
        await demoSignIn(tester);
        final dashboard = tester.widget<DashboardPage>(
          find.byType(DashboardPage),
        );
        final session = dashboard.session!;
        expect(dashboard.user.name, 'Demo User');
        expect(dashboard.streakDays, 3);
        expect(session.history.value, hasLength(12));
        await capture('01_initial_home');
        await demoTab(tester, 1);
        await demoTap(tester, demoKey('start-live-workout'));
        await demoTap(tester, demoKey('confirm-workout-start'));
        expect(session.phase, WorkoutSessionPhase.running);
        await capture('02_running_workout');
        await demoTap(tester, demoKey('pause-resume-workout'));
        expect(session.phase, WorkoutSessionPhase.paused);
        final pausedElapsed = session.elapsed;

        if (root.deviceProfile == DeviceLayoutProfile.iPhoneDuo) {
          for (final orientation in [
            DeviceOrientation.portraitUp,
            DeviceOrientation.landscapeLeft,
          ]) {
            await SystemChrome.setPreferredOrientations([orientation]);
            await tester.pump(const Duration(seconds: 2));
            final view = MediaQuery.of(tester.element(find.byType(HomeScreen)));
            sizes.add('${orientation.name}: ${view.size}');
            expect(
              tester
                  .widget<WorkoutsScreen>(find.byType(WorkoutsScreen))
                  .session,
              same(session),
            );
            expect(session.elapsed, pausedElapsed);
            await capture('pose_${orientation.name}');
          }
        }

        await demoTap(tester, demoKey('pause-resume-workout'));
        await tester.pump(const Duration(seconds: 12));
        await demoTap(tester, demoKey('finish-workout'));
        expect(session.phase, WorkoutSessionPhase.saved);
        expect(session.history.value, hasLength(13));
        expect(
          await environment.repository.getWorkoutStreak(
            environment.clock.now(),
          ),
          4,
        );
        await demoTap(tester, demoKey('open-workout-history'));
        expect(
          find.text(session.history.value.first.workoutName),
          findsWidgets,
        );
        await demoTap(tester, find.byType(ListTile).first);
        expect(find.text('Exercises'), findsOneWidget);
        await capture('03_new_history_details');
        Navigator.of(tester.element(find.byType(BottomSheet))).pop();
        await demoPump(tester);
        await tester.pageBack();
        await demoPump(tester);
        await demoTab(tester, 0);
        expect(
          tester.widget<DashboardPage>(find.byType(DashboardPage)).streakDays,
          4,
        );
        expect(
          tester
              .widget<DashboardProgressCard>(find.byType(DashboardProgressCard))
              .progress,
          greaterThan(0),
        );
        await capture('04_saved_home');

        await demoTab(tester, 2);
        final meals = tester.widget<MealPage>(find.byType(MealPage)).getMeals();
        await capture('05_meal_cards_dark');
        await environment.appearance.select(ThemeMode.light);
        await demoPump(tester);
        await capture('05_meal_cards_light');
        await environment.appearance.select(ThemeMode.dark);
        await demoPump(tester);
        await demoTap(tester, demoKey('meal-${meals.first.id}'));
        expect(find.byType(MealDetailsContent), findsOneWidget);
        await capture('05_meal_details');
        if (find.byType(MealDetailsScreen).evaluate().isNotEmpty) {
          await tester.pageBack();
          await demoPump(tester);
        }
        await demoTab(tester, 3);
        final groceries = tester
            .widget<GroceryScreen>(find.byType(GroceryScreen))
            .controller!;
        final initialIds = groceries.items.map((item) => item.id).toSet();
        final first = groceries.items.first;
        await demoTap(tester, demoKey('grocery-check-${first.id}'));
        expect(groceries.purchasedCount, 1);
        await demoTap(tester, demoKey('grocery-add'));
        await tester.enterText(
          demoKey('grocery-custom-name'),
          'Presentation oats',
        );
        await tester.enterText(demoKey('grocery-custom-quantity'), '2');
        await demoTap(
          tester,
          find.descendant(
            of: find.byType(Dialog),
            matching: find.text('Add item'),
          ),
        );
        expect(
          groceries.items.any((item) => item.name == 'Presentation oats'),
          isTrue,
        );
        await capture('06_changed_groceries');

        await demoTab(tester, 4);
        expect(demoKey('profile-logout'), findsOneWidget);
        expect(demoKey('profile-change-password'), findsNothing);
        await demoTap(tester, demoKey('profile-logout'));
        await demoTap(tester, demoKey('confirm-logout'));
        expect(find.byType(LoginScreen), findsOneWidget);
        expect(find.byType(HomeScreen), findsNothing);
        for (final key in ['login-email', 'login-password']) {
          expect(
            tester.widget<TextField>(demoKey(key)).controller!.text,
            isEmpty,
          );
        }
        await capture('07_logged_out');
        await demoSignIn(tester);
        final resumed = tester.widget<DashboardPage>(
          find.byType(DashboardPage),
        );
        expect(resumed.session, same(session));
        expect(resumed.streakDays, 4);
        expect(session.history.value, hasLength(13));
        await demoTab(tester, 3);
        expect(
          tester.widget<GroceryScreen>(find.byType(GroceryScreen)).controller,
          same(groceries),
        );
        expect(groceries.purchasedCount, 1);
        expect(
          groceries.items.any((item) => item.name == 'Presentation oats'),
          isTrue,
        );
        await demoTab(tester, 4);
        await demoTap(tester, demoKey('profile-menu-appearance'));
        await demoTap(tester, find.text('Light Mode'));
        expect(environment.appearance.mode, ThemeMode.light);
        await capture('07_light_profile');
        if (demoKey('duo-profile-detail').evaluate().isEmpty) {
          await tester.pageBack();
          await demoPump(tester);
        }
        await demoTap(tester, demoKey('reset-demo'));
        await capture('08_reset_confirmation');
        await demoTap(tester, demoKey('confirm-reset-demo'));
        await tester.pump(const Duration(seconds: 1));
        final resetDashboard = tester.widget<DashboardPage>(
          find.byType(DashboardPage),
        );
        expect(resetDashboard.user.name, 'Demo User');
        expect(resetDashboard.streakDays, 3);
        expect(resetDashboard.session!.history.value, hasLength(12));
        expect(resetDashboard.session!.phase, isNull);
        expect(
          tester
              .widget<DashboardProgressCard>(find.byType(DashboardProgressCard))
              .progress,
          0,
        );
        expect(environment.appearance.mode, ThemeMode.dark);
        if (root.deviceProfile == DeviceLayoutProfile.iPhoneDuo) {
          final home = tester.widget<HomeScreen>(find.byType(HomeScreen));
          final viewport = MediaQuery.of(
            tester.element(find.byType(HomeScreen)),
          );
          expect(home.navigationRegions, isNotNull);
          expect(home.navigationRegions!.matches(viewport), isTrue);
          expect(
            tester
                .widget<FloatingBottomNavigationBar>(
                  find.byType(FloatingBottomNavigationBar),
                )
                .vertical,
            home.navigationRegions!.pillFrame(viewport) != null,
          );
        }
        await capture('09_reset_home');
        await demoTab(tester, 3);
        final resetGroceries = tester
            .widget<GroceryScreen>(find.byType(GroceryScreen))
            .controller!;
        expect(resetGroceries.items.map((item) => item.id).toSet(), initialIds);
        expect(resetGroceries.purchasedCount, 0);
        expect(resetGroceries.items.any((item) => item.custom), isFalse);
        await demoTab(tester, 0);
        final verifiedPoses = <String>[];
        if (const bool.fromEnvironment('DEMO_VERIFY_DUO_POSES')) {
          // Release the earlier programmatic-orientation probe before Device
          // Hub drives real folding and rotation on the simulator.
          await SystemChrome.setPreferredOrientations([]);
          await demoPump(tester);
          expect(root.deviceProfile, DeviceLayoutProfile.iPhoneDuo);
          final seen = <DuoPose>{};
          final deadline = DateTime.now().add(const Duration(minutes: 5));
          debugPrint('Waiting for Device Hub native Duo poses');
          while (seen.length < DuoPose.values.length &&
              DateTime.now().isBefore(deadline)) {
            await tester.pump(const Duration(milliseconds: 500));
            final pose = DuoLayout.poseOf(
              tester.element(find.byType(DashboardPage)),
            );
            if (pose == null || seen.contains(pose)) continue;
            await demoPump(tester);
            final home = tester.widget<HomeScreen>(find.byType(HomeScreen));
            final viewport = MediaQuery.of(
              tester.element(find.byType(HomeScreen)),
            );
            expect(home.navigationRegions!.matches(viewport), isTrue);
            expect(
              tester
                  .widget<FloatingBottomNavigationBar>(
                    find.byType(FloatingBottomNavigationBar),
                  )
                  .vertical,
              home.navigationRegions!.pillFrame(viewport) != null,
            );
            await capture('native_${pose.name}_home');
            await demoTab(tester, 2);
            final meal = tester
                .widget<MealPage>(find.byType(MealPage))
                .getMeals()
                .first;
            await demoTap(tester, demoKey('meal-${meal.id}'));
            expect(find.byType(MealDetailsContent), findsOneWidget);
            expect(
              tester
                  .widget<MealDetailsContent>(find.byType(MealDetailsContent))
                  .embedded,
              pose == DuoPose.expandedLandscape,
            );
            await capture('native_${pose.name}_meal_details');
            if (find.byType(MealDetailsScreen).evaluate().isNotEmpty) {
              await tester.pageBack();
              await demoPump(tester);
            }
            for (final index in [1, 3, 4, 0]) {
              await demoTab(tester, index);
              expect(tester.takeException(), isNull);
            }
            seen.add(pose);
            verifiedPoses.add('${pose.name}: ${viewport.size}');
            debugPrint(
              'Verified native Duo pose: ${pose.name} (${seen.length}/${DuoPose.values.length})',
            );
          }
          expect(
            seen,
            containsAll(DuoPose.values),
            reason: 'Change the simulator poses using Device Hub while this opt-in check runs.',
          );
        }
        expect(() => real.client, throwsA(isA<Error>()));
        expect(networkAttempts, 0);
        binding.reportData!['verification'] = {
          'device': deviceLabel,
          'manualLoginRequired': true,
          'incorrectCredentialsRejected': true,
          'logoutClearedLoginFields': true,
          'reloginPreservedSessionAndGroceries': true,
          'networkClientAttempts': networkAttempts,
          'historyAfterSave': 13,
          'streakAfterSave': 4,
          'historyAfterReset': 12,
          'streakAfterReset': 3,
          'nativeOrientations': sizes,
          'verifiedNativeDuoPoses': verifiedPoses,
        };
        await SystemChrome.setPreferredOrientations([]);
      },
      createHttpClient: (_) {
        networkAttempts++;
        throw StateError(
          'The native offline demo must not construct an HTTP client.',
        );
      },
    );
  }, timeout: const Timeout(Duration(minutes: 8)));
}

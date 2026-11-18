import 'dart:io';

import 'package:digigym/client.dart' as real;
import 'package:digigym/demo/demo_app.dart';
import 'package:digigym/demo/demo_clock.dart';
import 'package:digigym/demo/demo_environment.dart';
import 'package:digigym/demo/demo_seed.dart';
import 'package:digigym/demo/demo_storage.dart';
import 'package:digigym/main_demo.dart' as entry;
import 'package:digigym/main.dart' as production;
import 'package:digigym/models/session.dart';
import 'package:digigym/models/workout_record_details.dart';
import 'package:digigym/screens/dashboard_screen.dart';
import 'package:digigym/screens/home_screen.dart';
import 'package:digigym/screens/login_screen.dart';
import 'package:digigym/screens/workout_history_screen.dart';
import 'package:digigym/widgets/dashboard_progress_card.dart';
import 'package:digigym/widgets/duo_layout.dart';
import 'package:digigym/widgets/floating_bottom_navigation_bar.dart';
import 'package:digigym/widgets/monthly_activity_calendar.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_home_layout_test.dart' as duo;
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;
import 'support/demo_harness.dart' show demoSignIn;

Future<void> destination(WidgetTester tester, int index) async {
  await tester.tap(
    find
        .ancestor(
          of: find.byKey(ValueKey('navigation-icon-$index')),
          matching: find.byType(InkWell),
        )
        .first,
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadWorkoutVisualFonts);

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets(
      '$platform boots the existing five-tab shell without real auth or HTTP',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(390, 844);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        debugDefaultTargetPlatformOverride = platform;
        try {
          final originalSession = DemoSeed.profile()
            ..name = 'Unrelated existing test session';
          DigiGymSession.currentUser = originalSession;
          addTearDown(() => DigiGymSession.currentUser = null);
          final environment = await DemoEnvironment.create(
            clock: DemoClock.forDate(
              '2026-11-17',
              elapsed: () => Duration.zero,
            ),
            appearanceStorage: DemoMemoryStorage(),
          );
          var attempts = 0;
          expect(() => real.client, throwsA(isA<Error>()));
          await HttpOverrides.runZoned(
            () async {
              await tester.pumpWidget(DemoApp(environment: environment));
              await tester.pumpAndSettle();
              expect(find.byType(LoginScreen), findsOneWidget);
              expect(find.byType(HomeScreen), findsNothing);
              await demoSignIn(tester);
              final home = tester.widget<HomeScreen>(find.byType(HomeScreen));
              expect(home.user.name, 'Demo User');
              expect(home.user.email, 'demo@digigym.test');
              expect(find.byType(LoginScreen), findsNothing);
              expect(
                tester
                    .widget<DashboardPage>(find.byType(DashboardPage))
                    .streakDays,
                3,
              );
              expect(
                tester
                    .widget<DashboardProgressCard>(
                      find.byType(DashboardProgressCard),
                    )
                    .progress,
                0,
              );
              final activity = tester.widget<MonthlyActivityCalendar>(
                find.byType(MonthlyActivityCalendar),
              );
              final rows = await environment.repository.getWorkoutHistory();
              expect(
                activity.days.map((day) => day.date).toSet(),
                rows.map((row) => workoutLocalDate(row.completedAt)).toSet(),
              );
              await destination(tester, 1);
              await tester.tap(
                find.byKey(const ValueKey('open-workout-history')),
              );
              await tester.pumpAndSettle();
              final history = tester.widget<WorkoutHistoryScreen>(
                find.byType(WorkoutHistoryScreen),
              );
              expect(history.dataSource, same(environment.repository));
              expect(history.session!.history.value, hasLength(12));
              await tester.pageBack();
              await tester.pumpAndSettle();
              for (final index in [2, 3, 4]) {
                await destination(tester, index);
                expect(tester.takeException(), isNull);
              }
              expect(find.text('Demo User'), findsOneWidget);
              expect(find.text('demo@digigym.test'), findsOneWidget);
              expect(find.text('DU'), findsOneWidget);
              expect(DigiGymSession.currentUser, same(originalSession));
              expect(() => real.client, throwsA(isA<Error>()));
              await tester.pumpWidget(const SizedBox.shrink());
              await tester.pumpAndSettle();
              expect(environment.repository.ownerId, isNull);
            },
            createHttpClient: (_) {
              attempts++;
              throw StateError('Demo startup must not create an HTTP client.');
            },
          );
          expect(attempts, 0);
        } finally {
          debugDefaultTargetPlatformOverride = null;
        }
      },
    );
  }

  testWidgets('local Home keeps the approved Duo navigation geometry', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.view.resetViewPadding);
    duo.setViewport(tester, duo.innerLandscape);
    final environment = await DemoEnvironment.create(
      appearanceStorage: DemoMemoryStorage(),
    );
    await tester.pumpWidget(
      DemoApp(
        environment: environment,
        deviceProfile: DeviceLayoutProfile.iPhoneDuo,
        navigationRegions: duo.rightRegions,
      ),
    );
    await tester.pumpAndSettle();
    await demoSignIn(tester);
    expect(
      tester
          .widget<FloatingBottomNavigationBar>(
            find.byType(FloatingBottomNavigationBar),
          )
          .vertical,
      isTrue,
    );
    expect(
      tester.widget<DashboardPage>(find.byType(DashboardPage)).streakDays,
      3,
    );
    await destination(tester, 4);
    expect(find.byKey(const ValueKey('duo-profile-detail')), findsOneWidget);
    expect(find.text('DU'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  testWidgets('demo reset keeps one native geometry subscription alive', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.view.resetViewPadding);
    duo.setViewport(tester, duo.innerLandscape);
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    const channel = 'digigym/duo_navigation_regions';
    final messenger = tester.binding.defaultBinaryMessenger;
    var listens = 0;
    var cancels = 0;
    messenger.setMockMethodCallHandler(const MethodChannel(channel), (
      call,
    ) async {
      if (call.method == 'listen') listens++;
      if (call.method == 'cancel') cancels++;
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(
        const MethodChannel(channel),
        null,
      ),
    );
    final environment = await DemoEnvironment.create(
      appearanceStorage: DemoMemoryStorage(),
    );
    await tester.pumpWidget(
      DemoApp(
        environment: environment,
        deviceProfile: DeviceLayoutProfile.iPhoneDuo,
      ),
    );
    await tester.pumpAndSettle();
    await demoSignIn(tester);
    Future<void> emit() async {
      await messenger.handlePlatformMessage(
        channel,
        const StandardMethodCodec().encodeSuccessEnvelope(<num>[
          951,
          669,
          0,
          0,
          84,
          34,
          2,
          2,
          0,
        ]),
        (_) {},
      );
      await tester.pumpAndSettle();
    }

    await emit();
    bool vertical() => tester
        .widget<FloatingBottomNavigationBar>(
          find.byType(FloatingBottomNavigationBar),
        )
        .vertical;
    expect(vertical(), isTrue);
    final reset = tester
        .widget<HomeScreen>(find.byType(HomeScreen))
        .onResetDemo!;
    await reset();
    await tester.pumpAndSettle();
    expect(environment.generation, 1);
    expect(listens, 1);
    expect(cancels, 0);
    expect(vertical(), isTrue);
    await emit();
    expect(vertical(), isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    expect(cancels, 1);
    expect(tester.takeException(), isNull);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets(
    'dedicated entry requires compile-time opt-in before any auth access',
    (tester) async {
      expect(() => real.client, throwsA(isA<Error>()));
      if (entry.demoBuildEnabled || appFlavor == 'demo') {
        await expectLater(production.main(), throwsStateError);
        expect(() => real.client, throwsA(isA<Error>()));
      }
      if (!entry.demoBuildEnabled || appFlavor != 'demo') {
        await expectLater(entry.main(), throwsStateError);
        expect(find.byType(DemoApp), findsNothing);
      } else {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(390, 844);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        final keys = <String>[];
        const channel = MethodChannel(
          'plugins.it_nomads.com/flutter_secure_storage',
        );
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          (call) async {
            keys.add((call.arguments as Map)['key'] as String);
            return null;
          },
        );
        addTearDown(
          () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            channel,
            null,
          ),
        );
        var attempts = 0;
        await HttpOverrides.runZoned(
          () => entry.main(),
          createHttpClient: (_) {
            attempts++;
            throw StateError('The demo entry must not create an HTTP client.');
          },
        );
        await tester.pumpAndSettle();
        expect(find.byType(DemoApp), findsOneWidget);
        expect(find.byType(LoginScreen), findsOneWidget);
        expect(find.byType(HomeScreen), findsNothing);
        await demoSignIn(tester);
        expect(keys, isNotEmpty);
        expect(
          keys.every((key) => key.contains(DemoAppearanceStorage.prefix)),
          isTrue,
        );
        expect(attempts, 0);
        expect(
          tester.widget<HomeScreen>(find.byType(HomeScreen)).user.name,
          'Demo User',
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      }
      expect(() => real.client, throwsA(isA<Error>()));
    },
  );
}

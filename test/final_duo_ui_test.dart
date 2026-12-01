import 'package:digigym/main.dart';
import 'package:digigym/models/session.dart';
import 'package:digigym/screens/home_screen.dart';
import 'package:digigym/screens/login_screen.dart';
import 'package:digigym/services/dashboard_personalization.dart';
import 'package:digigym/services/workout_session_controller.dart';
import 'package:digigym/theme/appearance_controller.dart';
import 'package:digigym/theme/digigym_dashboard_theme.dart';
import 'package:digigym/widgets/digigym_atmospheric_background.dart';
import 'package:digigym/widgets/duo_layout.dart';
import 'package:digigym/widgets/floating_bottom_navigation_bar.dart';
import 'package:digigym/widgets/profile_components.dart';
import 'package:digigym/widgets/workout_session_controls.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_home_layout_test.dart' as duo;
import 'support/demo_harness.dart';
import 'support/fake_digigym_api.dart';
import 'support/memory_schedule_storage.dart';
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

final login = find.widgetWithText(ElevatedButton, 'Login');
final fields = [demoKey('login-email'), demoKey('login-password')];
final poses = [
  ('closed_portrait', duo.closed, duo.outerPortraitRegions),
  ('closed_landscape_left', duo.closedLandscape, duo.leftRegions),
  (
    'closed_landscape_right',
    duo.closedLandscapeRight,
    duo.outerLandscapeRightRegions,
  ),
  ('unfolded_portrait', duo.innerPortrait, duo.innerPortraitRegions),
  ('unfolded_landscape', duo.innerLandscape, duo.rightRegions),
];

Rect inputBounds(WidgetTester tester, Finder field) {
  final editable = find.descendant(
    of: field,
    matching: find.byType(EditableText),
  );
  final box = InputDecorator.containerOf(tester.element(editable))!;
  return box.localToGlobal(Offset.zero) & box.size;
}

Future<DemoHarness> mountDuo(
  WidgetTester tester,
  int index, {
  ThemeMode mode = ThemeMode.dark,
  bool signIn = true,
}) async {
  final (_, viewport, regions) = poses[index];
  final harness = DemoHarness();
  await harness.mount(
    tester,
    platform: TargetPlatform.iOS,
    mode: mode,
    size: viewport.size,
    device: DeviceLayoutProfile.iPhoneDuo,
    regions: regions,
    signIn: false,
  );
  duo.setViewport(tester, viewport);
  await demoPump(tester);
  if (signIn) await demoSignIn(tester);
  return harness;
}

void main() {
  setUpAll(loadWorkoutVisualFonts);
  testWidgets('production login/logout retains one native geometry owner', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    duo.setViewport(tester, duo.closed);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.view.resetViewPadding);
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    addTearDown(() => DigiGymSession.currentUser = null);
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
    final api = FakeDigiGymApi();
    final appearance = AppearanceController(storage: MemoryScheduleStorage());
    addTearDown(appearance.dispose);
    await tester.pumpWidget(
      DigiGymApp(
        api: api,
        appearance: appearance,
        personalization: DashboardPersonalization(
          storage: MemoryScheduleStorage(),
        ),
        deviceProfile: DeviceLayoutProfile.iPhoneDuo,
      ),
    );
    await tester.pumpAndSettle();
    await messenger.handlePlatformMessage(
      channel,
      const StandardMethodCodec().encodeSuccessEnvelope(<num>[
        466,
        678,
        0,
        0,
        84,
        34,
        2,
        1,
        0,
      ]),
      (_) {},
    );
    await tester.pumpAndSettle();
    expect(
      DuoLayout.poseOf(tester.element(fields.first)),
      DuoPose.closedPortrait,
    );
    await tester.enterText(fields.first, 'real-path@example.test');
    await tester.enterText(fields.last, 'production-api-password');
    await demoTap(tester, login);
    expect(api.loginEmail, 'real-path@example.test');
    expect(api.loginPassword, 'production-api-password');
    final home = tester.widget<HomeScreen>(find.byType(HomeScreen));
    expect(home.observeNativeRegions, isFalse);
    // UIKit can publish the next rotation before Flutter's viewport catches up.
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
    expect(find.byType(FloatingBottomNavigationBar), findsNothing);
    duo.setViewport(tester, duo.innerLandscape);
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<FloatingBottomNavigationBar>(
            find.byType(FloatingBottomNavigationBar),
          )
          .vertical,
      isTrue,
    );
    await home.onLogout();
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(
      DuoLayout.poseOf(tester.element(fields.first)),
      DuoPose.expandedLandscape,
    );
    expect(api.signOutCalls, 1);
    expect(listens, 1);
    expect(cancels, 0);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    expect(cancels, 1);
    debugDefaultTargetPlatformOverride = null;
  });
  for (var index = 0; index < poses.length; index++) {
    final (name, viewport, regions) = poses[index];
    for (final mode in [ThemeMode.dark, ThemeMode.light]) {
      offlineWidgetTest('$name ${mode.name} login fits above home indicator', (
        tester,
      ) async {
        await mountDuo(tester, index, mode: mode, signIn: false);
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
        expect(scroll.pixels, 0);
        for (final action in [
          ...fields,
          find.text('Forgot Password?'),
          login,
          find.text('Sign Up'),
        ]) {
          final rect = tester.getRect(action);
          expect(rect.top, greaterThanOrEqualTo(regions.safeArea.top));
          expect(
            rect.bottom,
            lessThanOrEqualTo(viewport.size.height - regions.safeArea.bottom),
          );
          expect(action.hitTestable(), findsOneWidget);
        }
        expect(
          tester.getRect(demoKey('login-scroll')).bottom,
          viewport.size.height,
        );
        // Tapping outside a field cannot create a needless bounce or scroll.
        await tester.tapAt(Offset(regions.safeArea.left + 4, 4));
        await demoPump(tester);
        expect(scroll.pixels, 0);
        expect(find.text('Sign In'), findsNothing);
      });
    }

    offlineWidgetTest('$name titles use Duo policy and shared dark backdrop', (
      tester,
    ) async {
      final harness = await mountDuo(tester, index);
      BoxDecoration? workoutBackground;
      for (final (tab, title) in [
        (1, 'Workout'),
        (2, 'Meals'),
        (3, 'Groceries'),
        (4, 'Profile'),
      ]) {
        await demoTab(tester, tab);
        final appBar = tester.widget<AppBar>(find.byType(AppBar));
        expect(appBar.centerTitle, isFalse);
        expect(
          tester.getRect(find.text(title).first).left,
          closeTo(regions.safeArea.left + 20, .01),
        );
        final backdrop = find.byType(DigiGymAtmosphericBackground);
        expect(backdrop, findsOneWidget);
        final surface = DigiGymSurfaces.of(tester.element(backdrop));
        if (tab == 1) workoutBackground = surface.background;
        if (tab == 4) {
          expect(surface.background, workoutBackground);
          expect(
            tester
                .widget<ProfileUpperLighting>(find.byType(ProfileUpperLighting))
                .enabled,
            isFalse,
          );
          expect(find.byType(ProfileGlassLighting), findsWidgets);
        }
      }
      await harness.environment.appearance.select(ThemeMode.light);
      await demoPump(tester);
      expect(
        tester
            .widget<ProfileUpperLighting>(find.byType(ProfileUpperLighting))
            .enabled,
        isTrue,
      );
    });
  }

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    offlineWidgetTest('${platform.name} dark fields match light geometry', (
      tester,
    ) async {
      final harness = DemoHarness();
      await harness.mount(tester, platform: platform, signIn: false);
      final darkSlots = fields.map(tester.getRect).toList();
      final darkInputs = fields.map((f) => inputBounds(tester, f)).toList();
      for (final mode in [ThemeMode.light, ThemeMode.dark]) {
        await harness.environment.appearance.select(mode);
        await demoPump(tester);
        expect(fields.map(tester.getRect).toList(), darkSlots);
        expect(fields.map((f) => inputBounds(tester, f)).toList(), darkInputs);
        for (final field in fields) {
          final decoration = tester.widget<TextField>(field).decoration!;
          final normal = decoration.enabledBorder! as OutlineInputBorder;
          final focused = decoration.focusedBorder! as OutlineInputBorder;
          expect(normal.borderRadius, focused.borderRadius);
          expect(normal.borderSide.width, focused.borderSide.width);
          await tester.enterText(field, 'filled value');
          await demoPump(tester);
          expect(fields.map((f) => inputBounds(tester, f)), darkInputs);
          await tester.enterText(field, '');
        }
        FocusManager.instance.primaryFocus?.unfocus();
        await demoTap(tester, login);
        expect(find.text('Enter your email and password.'), findsOneWidget);
        expect(fields.map(tester.getRect), darkSlots);
      }
      // A standard phone retains its existing title and Profile lighting.
      await demoSignIn(tester);
      await demoTab(tester, 4);
      expect(tester.widget<AppBar>(find.byType(AppBar)).centerTitle, isNull);
      expect(
        tester
            .widget<ProfileUpperLighting>(find.byType(ProfileUpperLighting))
            .enabled,
        isTrue,
      );
    });
  }

  for (var index = 0; index < poses.length; index++) {
    final (name, _, _) = poses[index];
    offlineWidgetTest('$name running and paused controls preserve actions', (
      tester,
    ) async {
      final harness = await mountDuo(tester, index);
      final session = harness.session(tester);
      await demoTab(tester, 1);
      await demoTap(tester, demoKey('start-live-workout'));
      await demoTap(tester, demoKey('confirm-workout-start'));
      for (final phase in [
        WorkoutSessionPhase.running,
        WorkoutSessionPhase.paused,
      ]) {
        expect(session.phase, phase);
        await tester.ensureVisible(demoKey('workout-session-controls'));
        await demoPump(tester);
        if (index < 3) {
          final pause = tester.getRect(demoKey('pause-resume-workout'));
          final finish = tester.getRect(demoKey('finish-workout'));
          final discard = tester.getRect(
            find.descendant(
              of: find.byType(WorkoutSessionControls),
              matching: find.widgetWithText(TextButton, 'Discard'),
            ),
          );
          expect(pause.center.dy, finish.center.dy);
          expect(pause.height, finish.height);
          expect(pause.height, greaterThanOrEqualTo(48));
          expect(discard.top, greaterThanOrEqualTo(pause.bottom + 8));
          expect(discard.left, pause.left);
          expect(finish.left - pause.right, closeTo(8, .01));
          expect(
            tester.getRect(find.text('Finish and Save')).width,
            lessThan(finish.width),
          );
        } else {
          expect(
            find.descendant(
              of: find.byType(WorkoutSessionControls),
              matching: find.byType(Wrap),
            ),
            findsOneWidget,
          );
        }
        if (phase == WorkoutSessionPhase.running) {
          await demoTap(tester, demoKey('pause-resume-workout'));
        }
      }
    });
  }
}

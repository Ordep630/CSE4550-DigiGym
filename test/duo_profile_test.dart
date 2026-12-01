import 'dart:async';

import 'package:digigym/models/user_profile.dart';
import 'package:digigym/screens/change_password_screen.dart';
import 'package:digigym/screens/getting_started_screen.dart';
import 'package:digigym/screens/profile_details_screen.dart';
import 'package:digigym/widgets/profile_fitness_dashboard.dart';
import 'package:digigym/screens/edit_profile_screen.dart';
import 'package:digigym/screens/home_screen.dart';
import 'package:digigym/screens/nutrition_goals_screen.dart';
import 'package:digigym/services/digigym_api.dart';
import 'package:digigym/theme/appearance_controller.dart';
import 'package:digigym/widgets/duo_layout.dart';
import 'package:digigym/widgets/profile_components.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_home_layout_test.dart' as home;
import 'duo_landscape_test.dart'
    show configureView, destinationButton, named, sidePill;
import 'fit_115_flows_test.dart' show FitApi, accountId, app, visibleTap;
import 'support/memory_schedule_storage.dart';
import 'support/mock_secure_storage.dart';
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;
import 'workouts_screen_test.dart' show verticalScrollables;

final detail = named('duo-profile-detail');
final detailHeading = named('duo-profile-detail-heading');
final identity = named('profile-user-card');
final menu = named('profile-settings-menu');
final leftScroll = find
    .descendant(
      of: find.byKey(
        const PageStorageKey(('duo-profile-navigation', accountId)),
      ),
      matching: verticalScrollables,
    )
    .first;
final rightScroll = find.descendant(of: detail, matching: verticalScrollables);
Finder setting(String name) => named('profile-menu-$name');
Finder passwordField(String field) => find.descendant(
  of: named('change-password-$field'),
  matching: find.byType(TextFormField),
);

Future<void> profile(
  WidgetTester tester,
  FitApi api, {
  AppearanceController? appearance,
  MemoryScheduleStorage? preferences,
  Future<void> Function()? onLogout,
}) async {
  var user = api.restoredProfile!;
  final controller =
      appearance ?? AppearanceController(storage: MemoryScheduleStorage());
  final preferenceStorage = preferences ?? MemoryScheduleStorage();
  if (appearance == null) addTearDown(controller.dispose);
  await controller.initialize();
  await tester.pumpWidget(
    AppearanceScope(
      controller: controller,
      child: ListenableBuilder(
        listenable: controller,
        builder: (_, _) => app(
          StatefulBuilder(
            builder: (_, setState) => HomeScreen(
              user: user,
              api: api,
              onUpdateProfile: (updated) => setState(() => user = updated),
              onLogout: onLogout ?? () async {},
              deviceProfile: DeviceLayoutProfile.iPhoneDuo,
              navigationRegions: home.rightRegions,
              workoutSessionStorage: MemoryScheduleStorage(),
              workoutPreferenceStorage: preferenceStorage,
              clock: () => home.today,
            ),
          ),
          platform: TargetPlatform.iOS,
          mode: controller.mode,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await visibleTap(tester, destinationButton(4));
}

FitApi profileApi() => home.homeApi()
  ..restoredProfile = UserProfile(
    accountId: accountId,
    name: 'Alex Morgan',
    email: 'alex@example.test',
    age: 31,
    height: 180,
    weight: 80,
    fitnessLevel: 'Intermediate',
    fitnessGoal: 'Build Muscle',
    workoutTime: 45,
  );

void expectDetail(WidgetTester tester, String title) {
  if (title == 'Profile Details') {
    expect(find.byType(ProfileDetailsScreen), findsOneWidget);
  } else {
    expect(tester.widget<Text>(detailHeading).data, title);
  }
  expect(Navigator.of(tester.element(detail)).canPop(), isFalse);
  expect(sidePill, findsOneWidget);
}

void main() {
  setUpAll(loadWorkoutVisualFonts);
  setUp(mockSecureStorage);

  testWidgets(
    'Duo reuses the Profile editor, settings, and account details inline',
    (tester) async {
      configureView(tester);
      home.setViewport(tester, home.innerLandscape);
      final api = profileApi();
      final preferences = MemoryScheduleStorage();
      final storage = MemoryScheduleStorage()
        ..values[AppearanceController.storageKey] = ThemeMode.light.name;
      final appearance = AppearanceController(storage: storage);
      addTearDown(appearance.dispose);
      await profile(
        tester,
        api,
        appearance: appearance,
        preferences: preferences,
      );

      expectDetail(tester, 'Profile Details');
      await visibleTap(tester, setting('edit'));
      expectDetail(tester, 'Edit Profile');
      expect(find.text('ACCOUNT'), findsOneWidget);
      expect(find.text('APP & SECURITY'), findsOneWidget);
      expect(
        find.descendant(of: menu, matching: find.byType(ProfileMenuRow)),
        findsNWidgets(6),
      );
      expect(tester.widget<ProfileMenuRow>(setting('edit')).selected, isTrue);
      final name = find.byType(TextField).first;
      await tester.enterText(name, 'Alex Rivera');
      await visibleTap(tester, setting('preferences'));
      expectDetail(tester, 'Preferences');
      final confirmation = named('confirm-before-starting-workouts');
      expect(tester.widget<SwitchListTile>(confirmation).value, isTrue);
      await visibleTap(tester, confirmation);
      expect(tester.widget<SwitchListTile>(confirmation).value, isFalse);
      expect(preferences.values.values, contains('skip'));

      await visibleTap(tester, setting('nutrition-goals'));
      expectDetail(tester, 'Nutrition Goals');
      expect(find.byType(NutritionGoalsScreen), findsOneWidget);
      await visibleTap(tester, setting('support'));
      expectDetail(tester, 'Help & Support');
      expect(find.byType(GettingStartedScreen), findsOneWidget);
      expect(
        find.byKey(const ValueKey('help-welcome-heading')),
        findsOneWidget,
      );

      await visibleTap(tester, setting('appearance'));
      expectDetail(tester, 'App Appearance');
      await visibleTap(tester, find.text('Dark Mode'));
      expect(appearance.mode, ThemeMode.dark);
      expect(Theme.of(tester.element(detail)).brightness, Brightness.dark);
      await visibleTap(tester, find.text('Follow System'));
      expect(appearance.mode, ThemeMode.system);
      await appearance.flush();
      final restored = AppearanceController(storage: storage);
      addTearDown(restored.dispose);
      await restored.initialize();
      expect(restored.mode, ThemeMode.system);
      expectDetail(tester, 'App Appearance');

      await visibleTap(tester, setting('edit'));
      expectDetail(tester, 'Edit Profile');
      expect(tester.widget<TextField>(name).controller!.text, 'Alex Rivera');
      await tester.enterText(name, '');
      final save = find.widgetWithText(ElevatedButton, 'SAVE CHANGES');
      Future<void> submitEditor() async {
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
        final position = tester.state<ScrollableState>(rightScroll).position;
        position.jumpTo(position.maxScrollExtent);
        await tester.pumpAndSettle();
        await tester.tap(save);
        await tester.pumpAndSettle();
      }

      await submitEditor();
      expect(find.text('Enter valid profile values.'), findsOneWidget);
      expect(api.updateRequest, isNull);
      await tester.enterText(name, 'Alex Rivera');
      await submitEditor();
      expect(api.updateRequest?.name, 'Alex Rivera');
      expect(api.updateRequest?.height, 180);
      expect(api.updateRequest?.weight, 80);
      expect(
        find.descendant(of: identity, matching: find.text('Alex Rivera')),
        findsOneWidget,
      );
      expectDetail(tester, 'Edit Profile');

      await visibleTap(tester, identity);
      expectDetail(tester, 'Profile Details');
      expect(find.byType(ProfileFitnessDashboard), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Duo password validation, failure, and success stay protected', (
    tester,
  ) async {
    configureView(tester);
    home.setViewport(tester, home.innerLandscape);
    final api = profileApi();
    await profile(tester, api);
    final password = named('profile-change-password');
    await visibleTap(tester, password);
    expectDetail(tester, 'Change Password');
    final current = passwordField('current');
    final next = passwordField('new');
    final confirm = passwordField('confirm');
    final submit = find.text('Update Password');
    for (final field in [current, next, confirm]) {
      expect(
        tester
            .widget<EditableText>(
              find.descendant(of: field, matching: find.byType(EditableText)),
            )
            .obscureText,
        isTrue,
      );
    }
    await tester.enterText(current, 'test-current');
    await tester.enterText(next, 'test-password');
    await tester.enterText(confirm, 'test-mismatch');
    await visibleTap(tester, submit);
    expect(find.text('Passwords do not match.'), findsOneWidget);
    expect(api.passwordCalls, 0);
    await tester.enterText(confirm, 'test-password');
    api.passwordError = const PasswordChangeException(
      PasswordChangeFailure.incorrectCurrentPassword,
    );
    await visibleTap(tester, submit);
    expect(find.text('The current password is incorrect.'), findsOneWidget);
    api.passwordError = null;
    final pending = Completer<void>();
    api.pendingPassword = pending.future;
    await tester.ensureVisible(submit);
    await tester.pump();
    await tester.tap(submit);
    await tester.pump();
    expect(tester.widget<ProfileMenuRow>(setting('edit')).onTap, isNull);
    pending.complete();
    await tester.pumpAndSettle();
    expect(api.passwordCalls, 2);
    expectDetail(tester, 'Change Password');
    for (final field in [current, next, confirm]) {
      expect(
        tester
            .widget<EditableText>(
              find.descendant(of: field, matching: find.byType(EditableText)),
            )
            .controller
            .text,
        isEmpty,
      );
    }
    await visibleTap(tester, setting('edit'));
    expect(find.byType(ChangePasswordScreen), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Duo Log Out still requires confirmation', (tester) async {
    configureView(tester);
    home.setViewport(tester, home.innerLandscape);
    var loggedOut = 0;
    await profile(tester, profileApi(), onLogout: () async => loggedOut++);
    final logout = named('profile-logout');
    await visibleTap(tester, logout);
    expect(find.text('Are you sure you want to log out?'), findsOneWidget);
    await visibleTap(tester, find.text('Cancel'));
    expect(loggedOut, 0);
    await visibleTap(tester, logout);
    await visibleTap(tester, named('confirm-logout'));
    expect(loggedOut, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Duo Profile columns scroll independently with 3x text and a keyboard',
    (tester) async {
      configureView(tester);
      home.setViewport(tester, home.innerLandscape);
      tester.platformDispatcher.textScaleFactorTestValue = 3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      addTearDown(tester.view.resetViewInsets);
      await profile(tester, profileApi());
      await visibleTap(tester, setting('edit'));
      final title = find.descendant(
        of: find.byType(AppBar),
        matching: find.text('Profile'),
      );
      final header = tester.getRect(title);
      ScrollPosition position(Finder scroll) =>
          tester.state<ScrollableState>(scroll).position;
      final bottom = home.innerLandscape.size.height;
      final safeBottom = bottom - home.innerLandscape.padding.bottom;
      expect(tester.getRect(leftScroll).bottom, bottom);
      expect(tester.getRect(rightScroll).bottom, bottom);
      await tester.drag(leftScroll, const Offset(0, -180));
      await tester.pumpAndSettle();
      final leftOffset = position(leftScroll).pixels;
      expect(leftOffset, greaterThan(0));
      expect(position(rightScroll).pixels, 0);
      await tester.drag(rightScroll, const Offset(0, -200));
      await tester.pumpAndSettle();
      expect(position(rightScroll).pixels, greaterThan(0));
      expect(position(leftScroll).pixels, leftOffset);
      expect(tester.getRect(title), header);

      final lastActions = [named('profile-logout'), find.text('SAVE CHANGES')];
      position(leftScroll).jumpTo(position(leftScroll).maxScrollExtent);
      position(rightScroll).jumpTo(position(rightScroll).maxScrollExtent);
      await tester.pumpAndSettle();
      for (final action in lastActions) {
        expect(action.hitTestable(), findsOneWidget);
        expect(
          tester.getRect(action).bottom,
          lessThanOrEqualTo(safeBottom - 20),
        );
      }

      position(rightScroll).jumpTo(0);
      await tester.pumpAndSettle();
      final name = find.byType(TextField).first;
      await tester.enterText(name, 'Draft with keyboard');
      tester.view.viewInsets = const FakeViewPadding(bottom: 420);
      await tester.pumpAndSettle();
      expect(sidePill, findsNothing);
      expect(detail, findsOneWidget);
      expect(
        tester.widget<TextField>(name).controller!.text,
        'Draft with keyboard',
      );
      final save = find.text('SAVE CHANGES');
      await tester.drag(rightScroll, const Offset(0, -80));
      await tester.pumpAndSettle();
      await Scrollable.ensureVisible(tester.element(save), alignment: .5);
      await tester.pumpAndSettle();
      expect(save.hitTestable(), findsOneWidget);
      expect(tester.getRect(detail).contains(tester.getCenter(save)), isTrue);
      expect(tester.getRect(title), header);

      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      expect(sidePill, findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  for (final (label, viewport, regions, device, platform) in [
    (
      'Duo open portrait',
      home.innerPortrait,
      home.rightRegions,
      DeviceLayoutProfile.iPhoneDuo,
      TargetPlatform.iOS,
    ),
    (
      'Duo closed portrait',
      home.closed,
      home.rightRegions,
      DeviceLayoutProfile.iPhoneDuo,
      TargetPlatform.iOS,
    ),
    (
      'Duo closed landscape',
      home.closedLandscape,
      home.leftRegions,
      DeviceLayoutProfile.iPhoneDuo,
      TargetPlatform.iOS,
    ),
    (
      'standard iOS',
      home.innerLandscape,
      null,
      DeviceLayoutProfile.standard,
      TargetPlatform.iOS,
    ),
    (
      'Android phone',
      (size: const Size(426, 952), padding: const FakeViewPadding(bottom: 24)),
      null,
      DeviceLayoutProfile.standard,
      TargetPlatform.android,
    ),
  ]) {
    testWidgets('$label keeps full-screen Profile navigation', (tester) async {
      configureView(tester);
      home.setViewport(tester, viewport);
      await home.pumpHome(
        tester,
        profileApi(),
        deviceProfile: device,
        platform: platform,
        navigationRegions: regions,
      );
      await visibleTap(tester, destinationButton(4));
      expect(find.byType(EditProfileScreen), findsNothing);
      await visibleTap(tester, setting('edit'));
      final editor = find.byType(EditProfileScreen);
      expect(editor, findsOneWidget);
      expect(Navigator.of(tester.element(editor)).canPop(), isTrue);
      expect(
        tester.widget<EditProfileScreen>(editor).onSaved,
        regions != null || platform == TargetPlatform.android
            ? isNotNull
            : isNull,
      );
      expect(
        tester.widget<EditProfileScreen>(editor).embedded,
        regions != null || platform == TargetPlatform.android
            ? isFalse
            : isNull,
      );
      expect(tester.takeException(), isNull);
    });
  }
}

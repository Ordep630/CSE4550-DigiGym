import 'dart:async';

import 'package:digigym/models/user_profile.dart';
import 'package:digigym/screens/nutrition_goals_screen.dart';
import 'package:digigym/screens/profile_screen.dart';
import 'package:digigym/services/local_profile_personalization.dart';
import 'package:digigym/services/nutrition_goal_preferences.dart';
import 'package:digigym/services/workout_start_preference.dart';
import 'package:digigym/theme/digigym_dashboard_theme.dart';
import 'package:digigym/widgets/duo_layout.dart';
import 'package:digigym/widgets/profile_components.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_home_layout_test.dart' as native;
import 'fit_115_flows_test.dart' show FitApi, account, secondAccountId;
import 'support/memory_schedule_storage.dart';
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

Finder key(String id) => find.byKey(ValueKey(id));
Finder field(String id) => key('nutrition-goal-$id');
String value(WidgetTester t, String id) =>
    t.widget<TextFormField>(field(id)).controller!.text;
Future<void> tap(WidgetTester t, Finder finder) async {
  await t.ensureVisible(finder);
  await t.pumpAndSettle();
  await t.tap(finder);
  await t.pumpAndSettle();
}

class RouteCounter extends NavigatorObserver {
  int pushes = 0;
  int pops = 0;
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) => pushes++;
  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) => pops++;
}

class Fixture {
  final storage = MemoryScheduleStorage();
  final api = FitApi()..restoredProfile = account();
  final navigator = GlobalKey<NavigatorState>();
  final routes = RouteCounter();
  late UserProfile user = api.restoredProfile!;
  late NutritionGoalPreferences goals = NutritionGoalPreferences(
    accountId: user.accountId!,
    storage: storage,
  );
  late final local = LocalProfilePersonalization(
    accountId: user.accountId!,
    storage: MemoryScheduleStorage(),
  );
  void dispose() {
    goals.dispose();
    local.dispose();
  }
}

Future<void> mount(
  WidgetTester t,
  Fixture f, {
  bool wide = false,
  bool dark = false,
}) async {
  final regions = wide ? native.rightRegions : native.outerPortraitRegions;
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = regions.size;
  final base = ThemeData(platform: TargetPlatform.iOS);
  await t.pumpWidget(
    MaterialApp(
      navigatorKey: f.navigator,
      navigatorObservers: [f.routes],
      theme: dark
          ? DigiGymDashboardTheme.dark(base)
          : DigiGymDashboardTheme.light(base),
      builder: (context, child) => DuoPoseScope(
        deviceProfile: DeviceLayoutProfile.iPhoneDuo,
        navigationRegions: regions,
        observeNativeRegions: false,
        child: DuoLayout(
          sideNavigation: wide,
          expandedLandscape: wide,
          pose: wide ? DuoPose.expandedLandscape : DuoPose.closedPortrait,
          navigationRegions: regions,
          child: child!,
        ),
      ),
      home: ProfilePage(
        user: f.user,
        api: f.api,
        onLogout: () async {},
        onUpdateProfile: (_) {},
        personalization: f.local,
        workoutStartPreference: WorkoutStartPreference(
          accountId: f.user.accountId!,
          storage: MemoryScheduleStorage(),
        ),
        nutritionGoalPreferences: f.goals,
      ),
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  setUpAll(loadWorkoutVisualFonts);
  late Fixture f;
  setUp(() => f = Fixture());
  tearDown(() => f.dispose());

  for (final dark in [false, true]) {
    testWidgets(
      'Nutrition Goals replaces Notifications and preserves drafts across Duo postures dark=$dark',
      (t) async {
        addTearDown(t.view.resetPhysicalSize);
        addTearDown(t.view.resetDevicePixelRatio);
        await mount(t, f, dark: dark);
        final menu = key('profile-settings-menu');
        expect(
          t
              .widgetList<ProfileMenuRow>(
                find.descendant(
                  of: menu,
                  matching: find.byType(ProfileMenuRow),
                ),
              )
              .map((w) => w.label),
          [
            'Edit Profile',
            'Preferences',
            'Nutrition Goals',
            'App Appearance',
            'Change Password',
            'Help & Support',
          ],
        );
        expect(key('profile-menu-notifications'), findsNothing);
        expect(find.text('Notifications'), findsNothing);
        await tap(t, key('profile-menu-nutrition-goals'));
        final screen = find.byType(NutritionGoalsScreen);
        final element = screen.evaluate().single;
        expect(f.navigator.currentState!.canPop(), isTrue);
        expect(value(t, 'calories'), isEmpty);
        expect(
          find.textContaining('Suggested: ${f.user.estimatedCalories} Cal'),
          findsOneWidget,
        );
        expect(find.text('Not set'), findsNWidgets(3));
        for (final item in [
          ('calories', '2345'),
          ('protein', '123.5'),
          ('carbohydrates', '245'),
          ('fat', '67'),
        ]) {
          await t.enterText(field(item.$1), item.$2);
        }
        FocusManager.instance.primaryFocus?.unfocus();
        for (var round = 0; round < 2; round++) {
          await mount(t, f, wide: true, dark: dark);
          expect(menu, findsOneWidget);
          expect(screen.evaluate().single, same(element));
          expect(f.navigator.currentState!.canPop(), isFalse);
          final leftTop = t.getTopLeft(menu);
          await t.ensureVisible(key('restore-nutrition-goals'));
          await t.pumpAndSettle();
          expect(t.getTopLeft(menu), leftTop);
          await mount(t, f, dark: dark);
          expect(screen.evaluate().single, same(element));
          expect(f.navigator.currentState!.canPop(), isTrue);
          expect(value(t, 'calories'), '2345');
          expect(value(t, 'protein'), '123.5');
          expect(value(t, 'carbohydrates'), '245');
          expect(value(t, 'fat'), '67');
        }
        expect(f.routes.pushes, 1);
        expect(f.routes.pops, 0);
        await tap(t, key('save-nutrition-goals'));
        expect(f.goals.values.calories, 2345);
        await tap(t, find.byType(BackButton).first);
        expect(menu, findsOneWidget);
        expect(f.navigator.currentState!.canPop(), isFalse);
        await tap(t, key('profile-menu-nutrition-goals'));
        expect(value(t, 'calories'), '2345');
        await tap(t, key('restore-nutrition-goals'));
        expect(f.goals.values.calories, isNull);
        expect(f.goals.values.proteinGrams, isNull);
        expect(f.goals.values.carbohydrateGrams, isNull);
        expect(f.goals.values.fatGrams, isNull);
        expect(value(t, 'calories'), isEmpty);
        expect(value(t, 'protein'), isEmpty);
        expect(f.storage.writes, 2);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );
  }

  testWidgets(
    'Settings validates inputs, saves optional macros and retains saved values on failure',
    (t) async {
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await mount(t, f, wide: true);
      await tap(t, key('profile-menu-nutrition-goals'));
      await t.enterText(field('calories'), '1.5');
      await t.enterText(field('protein'), 'NaN');
      await tap(t, key('save-nutrition-goals'));
      expect(f.storage.writes, 0);
      expect(find.textContaining('positive whole number'), findsOneWidget);
      expect(
        find.text('Enter positive grams, or leave blank for Not set.'),
        findsOneWidget,
      );
      await t.enterText(field('calories'), '');
      await t.enterText(field('protein'), '100.25');
      await tap(t, key('save-nutrition-goals'));
      expect(f.goals.values.calories, isNull);
      expect(f.goals.values.proteinGrams, 100.25);
      expect(f.goals.values.carbohydrateGrams, isNull);
      expect(f.goals.values.fatGrams, isNull);
      final before = Map.of(f.storage.values);
      f.storage.writeError = StateError('write');
      await t.enterText(field('calories'), '2200');
      await tap(t, key('save-nutrition-goals'));
      expect(f.storage.values, before);
      expect(f.goals.values.calories, isNull);
      expect(value(t, 'calories'), '2200');
      expect(find.textContaining('saved goals are unchanged'), findsOneWidget);
      f.storage.writeError = null;
      // Restore also clears invalid unsaved text without requiring validation.
      await t.enterText(field('fat'), '-10');
      await tap(t, key('restore-nutrition-goals'));
      expect(value(t, 'calories'), isEmpty);
      expect(value(t, 'fat'), isEmpty);
      expect(f.goals.values.proteinGrams, isNull);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'an account switch ignores completion of the previous account save',
    (t) async {
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await mount(t, f);
      await tap(t, key('profile-menu-nutrition-goals'));
      await t.enterText(field('calories'), '2400');
      final old = f.goals;
      final hold = Completer<void>();
      f.storage.writeWait = hold.future;
      await t.ensureVisible(key('save-nutrition-goals'));
      await t.tap(key('save-nutrition-goals'));
      await t.pump();
      f.user = account(secondAccountId);
      f.api.restoredProfile = f.user;
      f.goals = NutritionGoalPreferences(
        accountId: secondAccountId,
        storage: f.storage,
      );
      await mount(t, f);
      hold.complete();
      await t.pumpAndSettle();
      expect(find.text('Nutrition goals saved.'), findsNothing);
      await tap(t, key('profile-menu-nutrition-goals'));
      expect(value(t, 'calories'), isEmpty);
      expect(f.goals.values.calories, isNull);
      expect(f.storage.values.containsKey(f.goals.storageKey), isFalse);
      expect(f.storage.values.containsKey(old.storageKey), isTrue);
      old.dispose();
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );
}

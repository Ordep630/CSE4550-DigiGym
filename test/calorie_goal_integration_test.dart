import 'dart:async';
import 'dart:convert';

import 'package:digigym/screens/home_screen.dart';
import 'package:digigym/screens/nutrition_workspace.dart';
import 'package:digigym/screens/profile_screen.dart';
import 'package:digigym/services/meal_recommendation_service.dart';
import 'package:digigym/services/nutrition_goal_preferences.dart';
import 'package:digigym/theme/digigym_dashboard_theme.dart';
import 'package:digigym/utils/calorie_format.dart';
import 'package:digigym/widgets/daily_calorie_progress_card.dart';
import 'package:digigym/widgets/daily_overview_card.dart';
import 'package:digigym/widgets/duo_layout.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_3_integration_test.dart' as integration;
import 'duo_home_layout_test.dart' as native;
import 'fit_115_flows_test.dart' show account, secondAccountId;
import 'support/memory_schedule_storage.dart';
import 'support/mock_secure_storage.dart';
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

Finder key(String id) => find.byKey(ValueKey(id));
Future<void> tap(WidgetTester t, Finder finder) async {
  await t.ensureVisible(finder);
  await t.pumpAndSettle();
  await t.tap(finder);
  await t.pumpAndSettle();
}

Future<void> mount(
  WidgetTester t,
  integration.IntegrationFixture f,
  MemoryScheduleStorage goals, {
  bool wide = false,
  bool dark = false,
  double textScale = 1,
}) async {
  final regions = wide ? native.rightRegions : native.outerPortraitRegions;
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = regions.size;
  final base = ThemeData(platform: TargetPlatform.iOS);
  await t.pumpWidget(
    MaterialApp(
      theme: dark
          ? DigiGymDashboardTheme.dark(base)
          : DigiGymDashboardTheme.light(base),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          padding: regions.safeArea,
          viewPadding: regions.safeArea,
          systemGestureInsets: const EdgeInsets.only(bottom: 24),
          textScaler: TextScaler.linear(textScale),
        ),
        child: DuoPoseScope(
          deviceProfile: DeviceLayoutProfile.iPhoneDuo,
          navigationRegions: regions,
          observeNativeRegions: false,
          child: child!,
        ),
      ),
      home: HomeScreen(
        user: f.api.restoredProfile!,
        api: f.api,
        nutritionDataSource: f.nutrition,
        nutritionGoalStorage: goals,
        onLogout: () async {},
        onUpdateProfile: (_) {},
        clock: () => integration.today,
        deviceProfile: DeviceLayoutProfile.iPhoneDuo,
        navigationRegions: regions,
        observeNativeRegions: false,
        workoutSessionStorage: f.sessionStore,
        workoutPreferenceStorage: f.preferenceStore,
        workoutChecklistStorage: f.checklistStore,
        customWorkoutStorage: f.customWorkoutStore,
        mealPlanPreferenceStorage: f.mealPlanPreferenceStore,
        groceryStorage: f.groceryStore,
      ),
    ),
  );
  await t.pumpAndSettle();
}

void expectHome(WidgetTester t, {required int target, required int consumed}) {
  final card = t.widget<DailyOverviewCard>(find.byType(DailyOverviewCard));
  expect(card.data.target, target);
  expect(card.data.calories, consumed);
  expect(card.data.calorieProgress, closeTo(consumed / target, .000001));
  expect(
    find.text('$consumed / ${CalorieFormat.format(target, grouped: true)}'),
    findsOneWidget,
  );
}

Future<void> expectDiary(
  WidgetTester t, {
  required int target,
  required int consumed,
  String? remaining,
}) async {
  final finder = find.byType(DailyCalorieProgressCard);
  await t.ensureVisible(finder);
  await t.pumpAndSettle();
  final card = t.widget<DailyCalorieProgressCard>(finder);
  expect(card.calorieTarget, target);
  expect(card.consumed, consumed);
  expect(
    find.text('/ ${CalorieFormat.format(target, grouped: true)}'),
    findsOneWidget,
  );
  final fill = t.widget<FractionallySizedBox>(
    find.descendant(
      of: key('calorie-progress-track'),
      matching: find.byType(FractionallySizedBox),
    ),
  );
  expect(fill.widthFactor, closeTo((consumed / target).clamp(0, 1), .000001));
  if (remaining != null) expect(find.text(remaining), findsOneWidget);
}

Future<void> openGoals(WidgetTester t) async {
  await integration.destination(t, 4);
  await tap(t, key('profile-menu-nutrition-goals'));
}

Future<void> leaveGoals(WidgetTester t, {required bool wide}) async {
  // Let the existing save confirmation finish before using the side pill.
  await t.pump(const Duration(seconds: 5));
  await t.pumpAndSettle();
  if (!wide) await tap(t, find.byType(BackButton).first);
}

void seedGoal(MemoryScheduleStorage store, String id, int target) {
  final preference = NutritionGoalPreferences(accountId: id, storage: store);
  store.values[preference.storageKey] = jsonEncode(
    NutritionGoalValues(calories: target).toJson(),
  );
  preference.dispose();
}

void main() {
  setUpAll(loadWorkoutVisualFonts);
  setUp(mockSecureStorage);

  for (final wide in [false, true]) {
    testWidgets(
      'saved and restored calorie goals synchronize Meals and Home without changing intake wide=$wide',
      (t) async {
        addTearDown(t.view.resetPhysicalSize);
        addTearDown(t.view.resetDevicePixelRatio);
        final f = integration.IntegrationFixture();
        final store = MemoryScheduleStorage();
        await f.seed();
        final yesterday = integration.today.subtract(const Duration(days: 1));
        await f.nutrition.addFoodEntry('Earlier intake', 2300, yesterday);
        final originalRows = f.nutrition.rows
            .map((row) => row.toJson())
            .toList();
        final writes = f.nutrition.writes;
        final user = f.api.restoredProfile!;
        final suggested = user.estimatedCalories;
        final recommendations = const MealRecommendationService()
            .recommend(user)
            .map((meal) => meal.id)
            .toList();
        await mount(t, f, store, wide: wide);
        expectHome(t, target: suggested, consumed: 640);
        await integration.destination(t, 2);
        await expectDiary(t, target: suggested, consumed: 640);
        await openGoals(t);
        final shared = t
            .widget<ProfilePage>(find.byType(ProfilePage))
            .nutritionGoalPreferences;
        expect(shared, isNotNull);
        await t.enterText(key('nutrition-goal-calories'), '2000');
        await tap(t, key('save-nutrition-goals'));
        await leaveGoals(t, wide: wide);
        await integration.destination(t, 2);
        await expectDiary(
          t,
          target: 2000,
          consumed: 640,
          remaining: '1,360 remaining',
        );
        final data = t
            .widget<NutritionWorkspace>(find.byType(NutritionWorkspace))
            .controller;
        expect(data.totals!.protein.known, 27.6);
        expect(data.totals!.carbs.known, 99.9);
        expect(data.totals!.fat.known, 18.9);
        await tap(t, find.byTooltip('Previous day'));
        expect(
          data.date,
          DateTime(yesterday.year, yesterday.month, yesterday.day),
        );
        await expectDiary(
          t,
          target: 2000,
          consumed: 2300,
          remaining: '300 over goal',
        );
        await integration.destination(t, 0);
        expectHome(t, target: 2000, consumed: 640);
        await openGoals(t);
        expect(
          t
              .widget<ProfilePage>(find.byType(ProfilePage))
              .nutritionGoalPreferences,
          same(shared),
        );
        await tap(t, key('restore-nutrition-goals'));
        await leaveGoals(t, wide: wide);
        await integration.destination(t, 2);
        await expectDiary(t, target: suggested, consumed: 2300);
        await integration.destination(t, 0);
        expectHome(t, target: suggested, consumed: 640);
        expect(user.estimatedCalories, suggested);
        expect(
          const MealRecommendationService()
              .recommend(user)
              .map((meal) => meal.id)
              .toList(),
          recommendations,
        );
        expect(
          f.nutrition.rows.map((row) => row.toJson()).toList(),
          originalRows,
        );
        expect(f.nutrition.writes, writes);
        expect(f.api.updateRequest, isNull);
        expect(store.writes, 2);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );
  }

  testWidgets(
    'late preference loading cannot leak targets across accounts and persisted goals reload',
    (t) async {
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final f = integration.IntegrationFixture();
      await f.seed();
      final firstUser = f.api.restoredProfile!;
      final store = MemoryScheduleStorage();
      seedGoal(store, firstUser.accountId!, 2400);
      seedGoal(store, secondAccountId, 1800);
      final firstRead = Completer<void>();
      final secondRead = Completer<void>();
      store.readWait = firstRead.future;
      await mount(t, f, store);
      expectHome(t, target: firstUser.estimatedCalories, consumed: 640);
      final other = account(secondAccountId);
      f.api.restoredProfile = other;
      f.nutrition.ownerId = secondAccountId;
      store.readWait = secondRead.future;
      await mount(t, f, store);
      expectHome(t, target: other.estimatedCalories, consumed: 0);
      firstRead.complete();
      await t.pumpAndSettle();
      expectHome(t, target: other.estimatedCalories, consumed: 0);
      secondRead.complete();
      await t.pumpAndSettle();
      expectHome(t, target: 1800, consumed: 0);
      await integration.destination(t, 2);
      await expectDiary(
        t,
        target: 1800,
        consumed: 0,
        remaining: '1,800 remaining',
      );
      await t.pumpWidget(const SizedBox());
      f.api.restoredProfile = firstUser;
      f.nutrition.ownerId = firstUser.accountId;
      await mount(t, f, store);
      expectHome(t, target: 2400, consumed: 640);
      await integration.destination(t, 2);
      await expectDiary(
        t,
        target: 2400,
        consumed: 640,
        remaining: '1,760 remaining',
      );
      expect(store.writes, 0);
      expect(f.nutrition.writes, 1);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );
}

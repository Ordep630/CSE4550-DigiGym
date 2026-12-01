import 'package:digigym/screens/workout_exercises_screen.dart';
import 'package:digigym/screens/meal_details_screen.dart';
import 'package:digigym/widgets/meal_recommendation_card.dart';
import 'package:digigym/screens/home_screen.dart';
import 'package:digigym/screens/workouts_screen.dart';
import 'package:digigym/screens/custom_workouts_workspace.dart';
import 'package:digigym/screens/nutrition_workspace.dart';
import 'package:digigym/screens/profile_screen.dart';
import 'package:digigym/screens/workout_preferences_screen.dart';
import 'package:digigym/services/recommendation_preferences.dart';
import 'package:digigym/theme/digigym_dashboard_theme.dart';
import 'package:digigym/widgets/duo_layout.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_3_integration_test.dart' as integration;
import 'duo_home_layout_test.dart' as native;
import 'local_workout_plans_test.dart' show sample;
import 'recommended_workout_routines_widgets_test.dart'
    show revealAndTap, verticalIn;
import 'support/memory_schedule_storage.dart';
import 'support/mock_secure_storage.dart';
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

Finder key(String id) => find.byKey(ValueKey(id));

Future<void> host(
  WidgetTester t,
  integration.IntegrationFixture f,
  MemoryScheduleStorage storage,
  DuoNavigationRegions regions, {
  TargetPlatform platform = TargetPlatform.iOS,
}) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = regions.size;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  final base = ThemeData(platform: platform);
  await t.pumpWidget(
    MaterialApp(
      theme: DigiGymDashboardTheme.light(base),
      darkTheme: DigiGymDashboardTheme.dark(base),
      themeMode: regions.display == DuoDisplay.inner
          ? ThemeMode.dark
          : ThemeMode.light,
      builder: (_, child) => MediaQuery(
        data: MediaQueryData(
          size: regions.size,
          padding: regions.safeArea,
          viewPadding: regions.safeArea,
          systemGestureInsets: const EdgeInsets.only(bottom: 24),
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
        recommendationPreferenceStorage: storage,
      ),
    ),
  );
  await t.pumpAndSettle();
}

Future<void> tab(WidgetTester t, String title) async {
  await t.tap(find.widgetWithText(Tab, title));
  await t.pumpAndSettle();
}

void main() {
  setUpAll(loadWorkoutVisualFonts);
  setUp(mockSecureStorage);
  for (final wide in [false, true]) {
    testWidgets(
      'Duo recommendation controls preserve plans and safe tab selection wide=$wide',
      (t) async {
        final f = integration.IntegrationFixture();
        final storage = MemoryScheduleStorage();
        final regions = wide
            ? native.rightRegions
            : native.outerPortraitRegions;
        await host(t, f, storage, regions);
        await integration.destination(t, 1);
        var workout = t.widget<WorkoutsScreen>(find.byType(WorkoutsScreen));
        final preferences = RecommendationPreferencesScope.maybeOf(
          t.element(find.byType(WorkoutsScreen)),
        )!;
        final plans = workout.schedule!.customPlans!;
        final plan = sample(name: 'Preserved Plan');
        await plans.save(plan);
        await plans.usePlan(plan.id);
        await t.pumpAndSettle();
        final days = Set.of(workout.schedule!.workoutDays!);
        await integration.destination(t, 2);
        var nutrition = t
            .widget<NutritionWorkspace>(find.byType(NutritionWorkspace))
            .controller;
        final meals = nutrition.scheduledMeals.map((m) => m.toJson()).toList();
        final activeMealPlan = nutrition.activeMealPlanId;
        final writes = f.nutrition.writes;
        final stores = [
          f.customWorkoutStore,
          f.checklistStore,
          f.sessionStore,
          f.preferenceStore,
          f.mealPlanPreferenceStore,
          f.groceryStore,
        ];
        final before = [for (final store in stores) Map.of(store.values)];
        await integration.destination(t, 4);
        await revealAndTap(
          t,
          key('profile-menu-preferences'),
          verticalIn(find.byType(ProfilePage)),
        );
        final settings = find.byType(WorkoutPreferencesScreen);
        Finder scroll() => wide
            ? find
                  .ancestor(of: settings, matching: find.byType(Scrollable))
                  .first
            : verticalIn(settings);
        for (final id in [
          'show-workout-recommendations',
          'show-meal-recommendations',
        ]) {
          expect(t.widget<SwitchListTile>(key(id)).value, isTrue);
          await revealAndTap(t, key(id), scroll());
          expect(t.widget<SwitchListTile>(key(id)).value, isFalse);
          if (id == 'show-workout-recommendations') {
            expect(preferences.showMeals, isTrue);
          }
        }
        expect(
          t.widget<SwitchListTile>(key('show-email-on-profile')).value,
          isTrue,
        );
        expect(
          t
              .widget<SwitchListTile>(key('confirm-before-starting-workouts'))
              .value,
          isTrue,
        );
        await host(
          t,
          f,
          storage,
          wide ? native.outerPortraitRegions : native.rightRegions,
        );
        expect(find.byType(WorkoutPreferencesScreen), findsOneWidget);
        expect(
          t.widget<SwitchListTile>(key('show-workout-recommendations')).value,
          isFalse,
        );
        expect(
          t.widget<SwitchListTile>(key('show-meal-recommendations')).value,
          isFalse,
        );
        await host(t, f, storage, regions);
        if (!wide) {
          await t.tap(find.byType(BackButton).first);
          await t.pumpAndSettle();
        }
        expect(find.text('App Appearance'), findsOneWidget);
        expect(find.text('Nutrition Goals'), findsOneWidget);
        await integration.destination(t, 1);
        expect(find.widgetWithText(Tab, 'Recommended'), findsNothing);
        expect(find.widgetWithText(Tab, 'My Plans'), findsOneWidget);
        workout = t.widget<WorkoutsScreen>(find.byType(WorkoutsScreen));
        expect(workout.schedule!.usingCustomPlan, isTrue);
        expect(workout.schedule!.workoutDays, days);
        await tab(t, 'My Plans');
        expect(key('recommended-workout-plan'), findsOneWidget);
        expect(find.byType(CustomWorkoutsWorkspace), findsOneWidget);
        await preferences.setShowWorkouts(true);
        await t.pumpAndSettle();
        expect(t.widget<TabBar>(find.byType(TabBar)).controller!.index, 2);
        await preferences.setShowWorkouts(false);
        await t.pumpAndSettle();
        expect(t.widget<TabBar>(find.byType(TabBar)).controller!.index, 1);
        expect(find.byType(CustomWorkoutsWorkspace), findsOneWidget);
        await preferences.setShowWorkouts(true);
        await t.pumpAndSettle();
        await tab(t, 'Recommended');
        if (!wide) {
          await revealAndTap(
            t,
            key('workout-library-exercises-0'),
            verticalIn(find.byType(WorkoutsScreen)),
          );
          expect(find.byType(WorkoutExercisesScreen), findsOneWidget);
        }
        await preferences.setShowWorkouts(false);
        await t.pumpAndSettle();
        expect(t.widget<TabBar>(find.byType(TabBar)).controller!.index, 0);
        expect(key('workout-featured'), findsOneWidget);
        expect(find.byType(WorkoutExercisesScreen), findsNothing);
        await integration.destination(t, 2);
        expect(find.widgetWithText(Tab, 'Recommended'), findsNothing);
        await tab(t, 'My Plans');
        nutrition = t
            .widget<NutritionWorkspace>(find.byType(NutritionWorkspace))
            .controller;
        expect(nutrition.section, 2);
        await preferences.setShowMeals(true);
        await t.pumpAndSettle();
        expect(nutrition.section, 2);
        expect(t.widget<TabBar>(find.byType(TabBar)).controller!.index, 2);
        await preferences.setShowMeals(false);
        await t.pumpAndSettle();
        expect(nutrition.section, 2);
        expect(t.widget<TabBar>(find.byType(TabBar)).controller!.index, 1);
        await preferences.setShowMeals(true);
        await t.pumpAndSettle();
        await tab(t, 'Recommended');
        if (!wide) {
          await revealAndTap(
            t,
            find.byType(MealRecommendationCard).first,
            verticalIn(find.byType(NutritionWorkspace)),
          );
          expect(find.byType(MealDetailsScreen), findsOneWidget);
        }
        await preferences.setShowMeals(false);
        await t.pumpAndSettle();
        expect(nutrition.section, 0);
        expect(find.byType(MealDetailsScreen), findsNothing);
        expect(key('calorie-progress-track'), findsOneWidget);
        expect(nutrition.activeMealPlanId, activeMealPlan);
        expect(nutrition.scheduledMeals.map((m) => m.toJson()).toList(), meals);
        expect(f.nutrition.writes, writes);
        expect(plans.activePlanId, plan.id);
        for (var i = 0; i < stores.length; i++) {
          expect(stores[i].values, before[i]);
        }
        expect(f.api.completionCalls, 0);
        expect(f.api.recordedDays, isEmpty);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
        final reopened = RecommendationPreferences(
          accountId: f.api.restoredProfile!.accountId!,
          storage: storage,
        );
        addTearDown(reopened.dispose);
        await reopened.initialize();
        expect(reopened.showMeals, isFalse);
        expect(reopened.showWorkouts, isFalse);
        await host(t, f, storage, regions);
        await integration.destination(t, 1);
        expect(find.widgetWithText(Tab, 'Recommended'), findsNothing);
        await integration.destination(t, 2);
        expect(find.widgetWithText(Tab, 'Recommended'), findsNothing);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );
  }

  testWidgets(
    'Android honors account recommendation visibility without hiding My Plans',
    (t) async {
      final f = integration.IntegrationFixture();
      final storage = MemoryScheduleStorage();
      final preference = RecommendationPreferences(
        accountId: f.api.restoredProfile!.accountId!,
        storage: storage,
      );
      await preference.setShowWorkouts(false);
      await preference.setShowMeals(false);
      preference.dispose();
      final reads = storage.reads;
      await host(
        t,
        f,
        storage,
        native.outerPortraitRegions,
        platform: TargetPlatform.android,
      );
      await integration.destination(t, 1);
      expect(find.widgetWithText(Tab, 'Recommended'), findsNothing);
      expect(find.widgetWithText(Tab, 'My Plans'), findsOneWidget);
      await integration.destination(t, 2);
      expect(find.widgetWithText(Tab, 'Recommended'), findsNothing);
      expect(find.widgetWithText(Tab, 'My Plans'), findsOneWidget);
      await integration.destination(t, 4);
      await revealAndTap(
        t,
        key('profile-menu-preferences'),
        verticalIn(find.byType(ProfilePage)),
      );
      expect(key('show-workout-recommendations'), findsOneWidget);
      expect(key('show-meal-recommendations'), findsOneWidget);
      expect(key('confirm-before-starting-workouts'), findsOneWidget);
      expect(storage.reads, greaterThan(reads));
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );
}

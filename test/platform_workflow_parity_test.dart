import 'dart:convert';

import 'package:digigym/config/platform_features.dart';
import 'package:digigym/data/custom_workout_catalog.dart';
import 'package:digigym/screens/meal_details_screen.dart';
import 'package:digigym/screens/nutrition_workspace.dart';
import 'package:digigym/screens/workout_exercises_screen.dart';
import 'package:digigym/screens/workouts_screen.dart';
import 'package:digigym/screens/dashboard_screen.dart';
import 'package:digigym/widgets/daily_overview_card.dart';
import 'package:digigym/widgets/monthly_activity_calendar.dart';
import 'package:digigym/services/recommendation_preferences.dart';
import 'package:digigym/theme/meals_theme.dart';
import 'package:digigym/widgets/duo_layout.dart';
import 'package:digigym/widgets/floating_bottom_navigation_bar.dart';
import 'package:digigym/widgets/recommended_workout_plan_dialog.dart';
import 'package:digigym/widgets/recommended_workout_today_dialog.dart';
import 'package:digigym_backend_client/digigym_backend_client.dart' as backend;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'backend_meal_recommendations_widgets_test.dart' show RecipeFixture;
import 'duo_3_integration_test.dart' as integration;
import 'duo_custom_exercise_picker_test.dart' as picker;
import 'duo_home_layout_test.dart' as native;
import 'local_workout_plans_test.dart' show sample;
import 'recommended_workout_routines_widgets_test.dart'
    show revealAndTap, verticalIn;
import 'support/genesis_meal_options.dart';
import 'support/mock_secure_storage.dart';
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

Finder key(String value) => find.byKey(ValueKey(value));
const androidRegions = DuoNavigationRegions(
  size: Size(432, 890),
  safeArea: EdgeInsets.only(bottom: 24),
  edge: null,
  display: DuoDisplay.outer,
  occlusions: [],
);

Future<void> host(
  WidgetTester t,
  integration.IntegrationFixture f, {
  required bool android,
}) => integration.mount(
  t,
  f,
  android ? androidRegions.size : native.innerPortraitRegions.size,
  platform: android ? TargetPlatform.android : TargetPlatform.iOS,
  deviceProfile: android
      ? DeviceLayoutProfile.standard
      : DeviceLayoutProfile.iPhoneDuo,
  regions: android ? null : native.innerPortraitRegions,
  insets: android
      ? androidRegions.safeArea
      : native.innerPortraitRegions.safeArea,
);

void main() {
  setUpAll(loadWorkoutVisualFonts);
  setUp(mockSecureStorage);

  for (final android in [true, false]) {
    final device = android ? 'Android portrait' : 'Duo expanded portrait';
    testWidgets(
      '$device retains the current Home cards and bottom calendar access',
      (t) async {
        final f = integration.IntegrationFixture();
        await host(t, f, android: android);
        expect(find.byType(DailyOverviewCard), findsOneWidget);
        final overview = t.getRect(key('daily-overview-card'));
        final size = android
            ? androidRegions.size
            : native.innerPortraitRegions.size;
        // Keep the existing full-width portrait measure, without new gutters.
        expect(overview.left, 20);
        expect(overview.right, size.width - 20);
        final nav = t.widget<FloatingBottomNavigationBar>(integration.nav);
        expect(nav.vertical, isFalse);
        final dashboard = find.byType(DashboardPage);
        final scroll = t.state<ScrollableState>(verticalIn(dashboard));
        scroll.position.jumpTo(scroll.position.maxScrollExtent);
        await t.pumpAndSettle();
        final calendar = find.byType(MonthlyActivityCalendar);
        expect(calendar, findsOneWidget);
        expect(
          t.getRect(calendar).bottom,
          lessThan(t.getRect(integration.nav).top),
        );
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );

    testWidgets(
      '$device exposes 11 routines and both actions without assigning them',
      (t) async {
        final f = integration.IntegrationFixture();
        await host(t, f, android: android);
        final nav = t.widget<FloatingBottomNavigationBar>(integration.nav);
        expect(nav.vertical, isFalse);
        await integration.destination(t, 1);
        final screen = t.widget<WorkoutsScreen>(find.byType(WorkoutsScreen));
        expect(screen.schedule!.todayWorkout, isNotNull);
        final store = screen.schedule!.customPlans!;
        final existing = sample();
        await store.save(existing);
        await store.usePlan(existing.id);
        await t.pumpAndSettle();
        final before = jsonEncode(store.plans.map((p) => p.toJson()).toList());
        final weekdays = Set.of(screen.schedule!.workoutDays!);
        await t.tap(
          find.widgetWithText(Tab, android ? 'Discover' : 'Recommended'),
        );
        await t.pumpAndSettle();
        for (var i = 0; i < 11; i++) {
          expect(key('workout-library-plan-$i'), findsOneWidget);
        }
        expect(key('workout-library-plan-11'), findsNothing);
        expect(key('duo-workout-my-plan'), findsNothing);
        await revealAndTap(
          t,
          key('workout-library-exercises-4'),
          verticalIn(find.byType(WorkoutsScreen)),
        );
        final detail = find.byType(WorkoutExercisesScreen);
        final details = t.widget<WorkoutExercisesScreen>(detail);
        expect(details.onAddToPlan, isNotNull);
        expect(details.onDoToday, isNotNull);
        expect(details.canRecord!(), isFalse);
        await revealAndTap(
          t,
          key('recommended-workout-add-to-plan'),
          verticalIn(detail),
        );
        expect(find.byType(RecommendedWorkoutPlanDialog), findsOneWidget);
        await t.tap(find.widgetWithText(TextButton, 'Cancel'));
        await t.pumpAndSettle();
        await revealAndTap(
          t,
          key('recommended-workout-do-today'),
          verticalIn(detail),
        );
        expect(find.byType(RecommendedWorkoutTodayDialog), findsOneWidget);
        await t.tap(find.widgetWithText(TextButton, 'Cancel'));
        await t.pumpAndSettle();
        expect(store.activePlanId, existing.id);
        expect(jsonEncode(store.plans.map((p) => p.toJson()).toList()), before);
        expect(screen.schedule!.workoutDays, weekdays);
        expect(f.api.history, isEmpty);
        expect(f.api.completionCalls, 0);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );

    testWidgets(
      '$device exposes all nine meals and excludes food history from reusable planning',
      (t) async {
        final f = RecipeFixture();
        await f.nutrition.createPlan('Disposable destination');
        await f.nutrition.saveFood(
          name: 'History only; never a reusable recipe',
          portion: backend.FoodPortion(
            quantity: 1,
            unit: 'serving',
            referenceQuantity: 1,
            referenceUnit: 'serving',
            referenceCalories: 80,
          ),
          consumedAt: integration.today,
          category: 'Lunch',
          requestId: 'history-only',
        );
        await host(t, f, android: android);
        await integration.destination(t, 2);
        final workspace = find.byType(NutritionWorkspace);
        final data = t.widget<NutritionWorkspace>(workspace).controller;
        await data.loadItems(0);
        final automatic = jsonEncode(
          data.itemsFor(0).map((i) => i.toJson()).toList(),
        );
        await data.mealRecipes.save(
          'Explicitly saved recipe',
          backend.FoodPortion(
            quantity: 1,
            unit: 'serving',
            referenceQuantity: 1,
            referenceUnit: 'serving',
            referenceCalories: 120,
          ),
          const [],
        );
        await t.tap(
          find.widgetWithText(Tab, android ? 'Discover' : 'Recommended'),
        );
        await t.pumpAndSettle();
        final list = verticalIn(workspace);
        final ids = [
          'bean-burrito',
          'chicken-rice',
          'tofu-rice',
          ...genesisMealOptions.skip(3).map((m) => m.id),
        ];
        expect(ids.toSet(), hasLength(9));
        for (final id in ids) {
          if (key('meal-$id').evaluate().isEmpty) {
            await t.scrollUntilVisible(key('meal-$id'), 200, scrollable: list);
          }
          expect(key('meal-$id'), findsOneWidget);
        }
        final chosen = genesisMealOptions[4];
        t.state<ScrollableState>(list).position.jumpTo(0);
        await t.pumpAndSettle();
        if (key('meal-${chosen.id}').evaluate().isEmpty) {
          await t.scrollUntilVisible(
            key('meal-${chosen.id}'),
            180,
            scrollable: list,
          );
        }
        await revealAndTap(t, key('meal-${chosen.id}'), list);
        final detail = find.byType(MealDetailsContent);
        expect(
          t.widget<MealDetailsContent>(detail).meal.sourceIngredients,
          hasLength(6),
        );
        await revealAndTap(t, key('plan-recommended-meal'), verticalIn(detail));
        final dropdown = find.descendant(
          of: key('schedule-meal'),
          matching: find.byType(DropdownButton<int>),
        );
        final options = t.widget<DropdownButton<int>>(dropdown).items!;
        expect(options, hasLength(10));
        final labels = options.map((o) => (o.child as Text).data).toList();
        expect(labels, contains('Explicitly saved recipe'));
        expect(
          labels,
          isNot(contains('History only; never a reusable recipe')),
        );
        await t.tap(find.widgetWithText(TextButton, 'Cancel'));
        await t.pumpAndSettle();
        await revealAndTap(t, key('log-recommended-meal'), verticalIn(detail));
        await t.tap(key('confirm-log-meal'));
        await t.pumpAndSettle();
        expect(f.nutrition.rows, hasLength(2));
        final logged = f.nutrition.rows.last;
        expect(
          [
            logged.calories,
            logged.proteinGrams,
            logged.carbohydrateGrams,
            logged.fatGrams,
          ],
          [380, 15, 48, 16],
        );
        expect(
          jsonEncode(data.itemsFor(0).map((i) => i.toJson()).toList()),
          automatic,
        );
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );

    testWidgets(
      '$device reuses the 64-exercise in-popup browser and preserves form values',
      (t) async {
        final fixture = await picker.host(
          t,
          platform: android ? TargetPlatform.android : TargetPlatform.iOS,
          regionsOverride: android
              ? androidRegions
              : native.innerPortraitRegions,
          editSaved: true,
        );
        expect(customWorkoutCatalog, hasLength(64));
        await picker.tap(t, key('add-custom-exercise'));
        await t.enterText(key('custom-exercise-sets'), '4');
        await t.enterText(key('custom-exercise-amount'), '12');
        await picker.choose(t, 'Goblet Squat');
        expect(picker.input(t, 'sets'), '4');
        expect(picker.input(t, 'amount'), '12');
        expect(find.byType(Dialog), findsOneWidget);
        expect(fixture.store.plans.single.days, hasLength(7));
        expect(t.takeException(), isNull);
      },
    );

    testWidgets(
      '$device recommendation preferences change visibility, not schedules',
      (t) async {
        final f = integration.IntegrationFixture();
        await host(t, f, android: android);
        await integration.destination(t, 1);
        final screen = t.widget<WorkoutsScreen>(find.byType(WorkoutsScreen));
        final prefs = RecommendationPreferencesScope.maybeOf(
          t.element(find.byType(WorkoutsScreen)),
        )!;
        final weekdays = Set.of(screen.schedule!.workoutDays!);
        await prefs.setShowWorkouts(false);
        await t.pumpAndSettle();
        expect(
          find.widgetWithText(Tab, android ? 'Discover' : 'Recommended'),
          findsNothing,
        );
        expect(find.widgetWithText(Tab, 'My Plans'), findsOneWidget);
        expect(screen.schedule!.workoutDays, weekdays);
        await integration.destination(t, 2);
        final data = t
            .widget<NutritionWorkspace>(find.byType(NutritionWorkspace))
            .controller;
        final active = data.activeMealPlanId;
        await prefs.setShowMeals(false);
        await t.pumpAndSettle();
        expect(
          find.widgetWithText(Tab, android ? 'Discover' : 'Recommended'),
          findsNothing,
        );
        expect(find.widgetWithText(Tab, 'My Plans'), findsOneWidget);
        expect(data.activeMealPlanId, active);
        expect(
          DigiGymFeatures.currentWorkflows(
            t.element(find.byType(NutritionWorkspace)),
          ),
          isTrue,
        );
        expect(
          MealsTheme.usesWorkoutCardTypography(
            t.element(find.byType(NutritionWorkspace)),
          ),
          !android,
        );
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );
  }
}

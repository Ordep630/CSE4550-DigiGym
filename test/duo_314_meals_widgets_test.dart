import 'package:digigym/models/nutrition.dart';
import 'package:digigym/models/grocery_amount.dart';
import 'package:digigym/models/meal.dart';
import 'package:digigym/models/meal_recipe.dart';
import 'package:digigym/models/user_profile.dart';
import 'package:digigym/screens/food_entry_editor.dart';
import 'package:digigym/screens/meal_details_screen.dart';
import 'package:digigym/screens/nutrition_workspace.dart';
import 'package:digigym/services/grocery_list_controller.dart';
import 'package:digigym/services/meal_recommendation_service.dart';
import 'package:digigym/services/nutrition_controller.dart';
import 'package:digigym/theme/digigym_dashboard_theme.dart';
import 'package:digigym/widgets/duo_layout.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_313_groceries_test.dart' show GroceryMemoryStore;
import 'support/memory_nutrition_source.dart';
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

Finder k(String name) => find.byKey(ValueKey(name));
Future<void> tap(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.tap(f);
  await t.pumpAndSettle();
}

void main() {
  setUpAll(loadWorkoutVisualFonts);
  final user = UserProfile(
    name: 'Test',
    email: 'meals@example.test',
    fitnessGoal: 'Build Muscle',
    dietaryPreference: 'No Preference',
  );
  final meals = const MealRecommendationService().recommend(user);
  final now = DateTime(2026, 11, 25, 12);
  late MemoryNutritionSource source;
  late NutritionController data;
  late GroceryListController groceries;
  setUp(() {
    source = MemoryNutritionSource();
    data = NutritionController(
      source: source,
      accountId: source.ownerId!,
      clock: () => now,
      mealPlanPreferenceStorage: GroceryMemoryStore(),
    );
    groceries = GroceryListController(accountKey: source.ownerId!);
  });
  tearDown(() {
    data.dispose();
    groceries.dispose();
  });
  Future<ValueNotifier<DuoPose>> host(
    WidgetTester t, {
    bool wide = true,
    bool dark = false,
    double scale = 1,
    double keyboard = 0,
  }) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = wide ? const Size(956, 672) : const Size(466, 778);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    data.configureMeals(meals);
    await data.initialize();
    final pose = ValueNotifier(
      wide ? DuoPose.expandedLandscape : DuoPose.closedPortrait,
    );
    addTearDown(pose.dispose);
    final base = ThemeData(platform: TargetPlatform.iOS, useMaterial3: true);
    await t.pumpWidget(
      MaterialApp(
        theme: DigiGymDashboardTheme.content(
          dark
              ? DigiGymDashboardTheme.dark(base)
              : DigiGymDashboardTheme.light(base),
        ),
        builder: (context, child) => ValueListenableBuilder<DuoPose>(
          valueListenable: pose,
          builder: (context, value, _) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              padding: const EdgeInsets.only(right: 84, bottom: 20),
              viewPadding: const EdgeInsets.only(right: 84, bottom: 20),
              viewInsets: EdgeInsets.only(bottom: keyboard),
              textScaler: TextScaler.linear(scale),
            ),
            child: DuoLayout(
              pose: value,
              sideNavigation: value == DuoPose.expandedLandscape,
              expandedLandscape: value == DuoPose.expandedLandscape,
              child: SafeArea(top: false, bottom: false, child: child!),
            ),
          ),
        ),
        home: NutritionWorkspace(
          user: user,
          controller: data,
          recommendations: meals,
          groceries: groceries,
        ),
      ),
    );
    await t.pumpAndSettle();
    return pose;
  }

  Future<void> reveal(WidgetTester t, Finder f) async {
    for (var i = 0; i < 8 && f.evaluate().isEmpty; i++) {
      await t.drag(find.byType(ListView).first, const Offset(0, -300));
      await t.pumpAndSettle();
    }
    await t.ensureVisible(f);
    await t.pumpAndSettle();
  }

  for (final wide in [false, true]) {
    for (final dark in [false, true]) {
      testWidgets(
        'diary schedule, compact confirm, recommendation selection and plan cards wide=$wide dark=$dark',
        (t) async {
          await host(t, wide: wide, dark: dark);
          expect(data.totals!.calories, 0);
          final item = data.scheduledMeals.first;
          if (!wide) {
            await reveal(t, k('view-daily-meal-plan'));
            expect(find.text('Breakfast'), findsNothing);
            expect(k('log-scheduled-${item.id}'), findsNothing);
            expect(
              t.getBottomLeft(k('view-daily-meal-plan')).dy,
              lessThan(t.getTopLeft(k('add-food')).dy),
            );
            await tap(t, k('view-daily-meal-plan'));
            expect(find.text('Daily Meal Plan'), findsOneWidget);
          } else {
            expect(k('view-daily-meal-plan'), findsNothing);
          }
          await reveal(t, k('log-scheduled-${item.id}'));
          await tap(t, k('log-scheduled-${item.id}'));
          expect(find.byType(FoodEntryEditor), findsNothing);
          await t.enterText(k('quick-meal-servings'), '2');
          await t.pumpAndSettle();
          await tap(t, find.text('Cancel'));
          expect(source.rows, isEmpty);
          await tap(t, k('log-scheduled-${item.id}'));
          await tap(t, k('confirm-log-meal'));
          expect(source.rows, hasLength(1));
          expect(data.totals!.calories, portionTotals(item.portion).calories);
          expect(find.text('Logged'), findsOneWidget);
          expect(k('log-scheduled-${item.id}'), findsNothing);
          if (!wide) {
            await tap(t, find.byType(BackButton));
            expect(find.text('Daily Meal Plan'), findsNothing);
            expect(k('view-daily-meal-plan'), findsOneWidget);
            expect(k('add-food'), findsOneWidget);
            expect(find.text('Breakfast'), findsNothing);
            expect(find.text('Logged'), findsNothing);
          }
          await tap(t, find.text('Recommended'));
          expect(find.text('Recent & custom foods'), findsNothing);
          expect(find.text('Enter Food Manually'), findsNothing);
          if (wide) {
            expect(
              t
                  .widget<MealDetailsContent>(find.byType(MealDetailsContent))
                  .meal
                  .id,
              meals.first.id,
            );
          }
          await t.enterText(k('discover-food-search'), 'nomatchingrecipe');
          await t.pumpAndSettle();
          expect(find.text('No meals match your search.'), findsOneWidget);
          expect(find.byType(MealDetailsContent), findsNothing);
          await t.enterText(k('discover-food-search'), meals.last.name);
          await t.pumpAndSettle();
          if (wide) {
            expect(
              t
                  .widget<MealDetailsContent>(find.byType(MealDetailsContent))
                  .meal
                  .id,
              meals.last.id,
            );
          }
          await tap(t, find.text('My Plans'));
          expect(k('recommended-meal-plan'), findsOneWidget);
          if (!wide) await tap(t, k('recommended-meal-plan'));
          expect(k('plan-day-1'), findsOneWidget);
          await tap(t, k('plan-day-3'));
          expect(data.viewedPlanDay(0), 3);
          await reveal(t, k('meal-expand-all'));
          await tap(t, k('meal-expand-all'));
          expect(find.text('Collapse All'), findsOneWidget);
          expect(source.savedPlans, isEmpty);
          expect(groceries.items, isEmpty);
          expect(t.takeException(), isNull);
        },
      );
    }
  }
  testWidgets(
    'folded daily meal plan preserves the selected day and separately logged foods',
    (t) async {
      final selectedDay = DateTime(2026, 11, 24, 12);
      final logged = await source.addFoodEntry(
        'Selected day snack',
        125,
        selectedDay,
      );
      await source.addFoodEntry('Today snack', 200, now);
      await host(t, wide: false);
      await tap(t, find.byTooltip('Previous day'));
      final selectedDateLabel = MaterialLocalizations.of(
        t.element(k('diary-date')),
      ).formatMediumDate(selectedDay);
      expect(data.date, nutritionLocalDate(selectedDay));
      expect(data.totals!.calories, 125);
      final planned = data.scheduledMeals.first;
      await reveal(t, k('view-daily-meal-plan'));
      expect(k('scheduled-meal-${planned.id}'), findsNothing);
      expect(k('diary-entry-${logged.id}'), findsNothing);
      await tap(t, k('view-daily-meal-plan'));
      expect(find.text('Daily Meal Plan'), findsOneWidget);
      expect(find.text(selectedDateLabel), findsOneWidget);
      await reveal(t, k('scheduled-meal-${planned.id}'));
      expect(k('log-scheduled-${planned.id}'), findsOneWidget);
      await reveal(t, k('diary-entry-${logged.id}'));
      expect(find.text('Selected day snack'), findsOneWidget);
      expect(find.text('Today snack'), findsNothing);
      await tap(t, find.byType(BackButton));
      expect(data.date, nutritionLocalDate(selectedDay));
      expect(data.totals!.calories, 125);
      expect(k('diary-entry-${logged.id}'), findsNothing);
      await reveal(t, k('add-food'));
      await tap(t, k('add-food'));
      expect(k('food-picker-search'), findsOneWidget);
      expect(source.rows, hasLength(2));
      expect(source.writes, 0);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'Add Food chooser and dedicated manual editor remain separate from quick logging',
    (t) async {
      await host(t);
      await tap(t, k('add-food'));
      expect(k('food-picker-search'), findsOneWidget);
      await tap(t, k('manual-food-entry'));
      expect(find.byType(FoodEntryEditor), findsOneWidget);
      expect(find.text('Log Food'), findsOneWidget);
      await t.enterText(k('food-name'), 'Manual snack');
      await t.enterText(k('food-reference-calories'), '125');
      await reveal(t, k('save-food'));
      await tap(t, k('save-food'));
      expect(source.rows.single.name, 'Manual snack');
      expect(data.totals!.calories, 125);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'recipe scheduling uses one compact modal with day category and servings',
    (t) async {
      final plan = await source.createPlan('Existing week');
      await host(t);
      await tap(t, find.text('Recommended'));
      await tap(t, k('plan-recommended-meal'));
      expect(find.byType(FoodEntryEditor), findsNothing);
      expect(k('schedule-plan'), findsOneWidget);
      expect(k('schedule-day'), findsOneWidget);
      expect(k('schedule-category'), findsOneWidget);
      await t.enterText(k('schedule-servings'), '2');
      await tap(t, k('save-scheduled-meal'));
      final rows = await source.planItems(plan.id!);
      expect(rows, hasLength(1));
      expect(rows.single.portion.quantity, 2);
      expect(source.rows, isEmpty);
      expect(groceries.items, isEmpty);
      await tap(t, find.text('My Plans'));
      await tap(t, k('meal-plan-select-${plan.id}'));
      expect(data.itemsFor(plan.id!), hasLength(1));
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'custom planning saves editable ingredients and honest unknown nutrition',
    (t) async {
      final plan = await source.createPlan('Custom meals');
      await host(t);
      await tap(t, find.text('Recommended'));
      await tap(t, k('plan-recommended-meal'));
      await reveal(t, k('schedule-custom-meal'));
      await tap(t, k('schedule-custom-meal'));
      expect(find.text('Plan Meal'), findsOneWidget);
      expect(find.text('Quantity consumed'), findsNothing);
      await t.enterText(k('food-name'), 'Custom soup');
      await reveal(t, k('add-recipe-ingredient'));
      await tap(t, k('add-recipe-ingredient'));
      await t.enterText(k('recipe-ingredient-name'), 'Custom stock');
      await t.enterText(k('recipe-ingredient-quantity'), '100');
      await tap(t, k('save-recipe-ingredient'));
      expect(find.text('Custom stock'), findsOneWidget);
      await reveal(t, k('save-food'));
      await tap(t, k('save-food'));
      final rows = await source.planItems(plan.id!);
      expect(rows, hasLength(1));
      expect(
        data.recipeIngredients(rows.single.portion).single.name,
        'Custom stock',
      );
      expect(DailyNutrition.planned(rows).unknownCalories, 1);
      expect(source.rows, isEmpty);
      expect(groceries.items, isEmpty);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'selected day and week ingredient previews are explicit and cancellation is inert',
    (t) async {
      await host(t);
      await tap(t, find.text('My Plans'));
      await reveal(t, k('plan-add-groceries'));
      await tap(t, k('plan-add-groceries'));
      await tap(t, k('ingredients-selected-day'));
      expect(groceries.items, isEmpty);
      await tap(t, find.text('Cancel'));
      expect(groceries.items, isEmpty);
      await tap(t, k('plan-add-groceries'));
      await tap(t, k('ingredients-full-week'));
      await tap(t, k('grocery-confirm-update'));
      expect(groceries.items, isNotEmpty);
      expect(groceries.personalLibrary, isNotEmpty);
      expect(groceries.savedLists, isEmpty);
      expect(source.rows, isEmpty);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'search and plan day survive posture changes; large keyboard dialogs remain scrollable',
    (t) async {
      final pose = await host(t, dark: true, scale: 1.5, keyboard: 220);
      await tap(t, find.text('Recommended'));
      await t.enterText(k('discover-food-search'), meals.last.name);
      await t.pumpAndSettle();
      t.view.physicalSize = const Size(466, 778);
      pose.value = DuoPose.closedPortrait;
      await t.pumpAndSettle();
      expect(
        t.widget<TextField>(k('discover-food-search')).controller!.text,
        meals.last.name,
      );
      await t.enterText(k('discover-food-search'), '');
      await t.pumpAndSettle();
      await tap(t, find.text('My Plans'));
      await tap(t, k('recommended-meal-plan'));
      await tap(t, k('plan-day-5'));
      expect(data.viewedPlanDay(0), 5);
      await reveal(t, k('meal-expand-all'));
      await tap(t, k('meal-expand-all'));
      expect(find.text('Collapse All'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'invalid and oversized quick-log servings cannot create food entries',
    (t) async {
      await host(t);
      await tap(t, k('log-scheduled-${data.scheduledMeals.first.id}'));
      for (final input in ['0', '-1', 'NaN', '100001', '100000']) {
        await t.enterText(k('quick-meal-servings'), input);
        await t.pumpAndSettle();
        expect(t.widget<FilledButton>(k('confirm-log-meal')).onPressed, isNull);
        expect(source.rows, isEmpty);
        expect(t.takeException(), isNull);
      }
      await tap(t, find.text('Cancel'));
    },
  );
  testWidgets(
    'saved custom ingredients reopen and edit one occurrence without rewriting another',
    (t) async {
      final plan = await source.createPlan('Saved recipe week');
      await data.mealRecipes.initialize();
      final recipe = await data.mealRecipes.save(
        'Saved soup',
        FoodTemplate.meal(meals.first).portion,
        [
          RecipeIngredient(
            name: 'Stock',
            category: GroceryCategory.pantry,
            amount: GroceryAmount(2, GroceryUnit.cup),
          ),
        ],
      );
      final first = await source.savePlanItem(
        planId: plan.id!,
        day: 3,
        category: 'Lunch',
        name: recipe.name,
        portion: recipe.portion,
      );
      final second = await source.savePlanItem(
        planId: plan.id!,
        day: 4,
        category: 'Lunch',
        name: recipe.name,
        portion: recipe.portion,
      );
      await host(t);
      await tap(t, find.text('My Plans'));
      await tap(t, k('meal-plan-select-${plan.id}'));
      await tap(t, k('plan-day-3'));
      await reveal(t, find.byTooltip('Expand meal'));
      await tap(t, find.byTooltip('Expand meal'));
      await reveal(t, k('edit-meal-ingredients-${first.id}'));
      await tap(t, k('edit-meal-ingredients-${first.id}'));
      expect(find.text('Stock'), findsOneWidget);
      await tap(t, find.text('Stock'));
      await t.enterText(k('recipe-ingredient-quantity'), '3');
      await tap(t, k('save-recipe-ingredient'));
      await reveal(t, k('save-food'));
      await tap(t, k('save-food'));
      final rows = await source.planItems(plan.id!);
      expect(rows, hasLength(2));
      expect(
        data
            .recipeIngredients(rows.firstWhere((i) => i.id == first.id).portion)
            .single
            .amount
            .value,
        3,
      );
      expect(
        data
            .recipeIngredients(
              rows.firstWhere((i) => i.id == second.id).portion,
            )
            .single
            .amount
            .value,
        2,
      );
      expect(
        data.mealRecipes.find(recipe.id)!.ingredients.single.amount.value,
        2,
      );
      expect(source.rows, isEmpty);
      expect(groceries.items, isEmpty);
      expect(t.takeException(), isNull);
    },
  );
}

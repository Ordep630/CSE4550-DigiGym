import 'dart:async';
import 'dart:convert';

import 'package:digigym/models/nutrition.dart';
import 'package:digigym/screens/meal_plan_editor.dart';
import 'package:digigym/screens/meal_schedule_dialog.dart';
import 'package:digigym/screens/nutrition_workspace.dart';
import 'package:digigym/services/backend_meal_recommendations.dart';
import 'package:digigym/services/meal_recommendation_service.dart';
import 'package:digigym_backend_client/digigym_backend_client.dart' as backend;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'backend_meal_recommendations_widgets_test.dart'
    show RecipeFixture, RecipeSource;
import 'duo_3_integration_test.dart' as integration;
import 'duo_32_refinements_test.dart' show mount;
import 'duo_home_layout_test.dart' as native;
import 'duo_diary_logged_card_layout_test.dart' as diary;
import 'duo_nutrition_summary_cards_test.dart' as summaries;
import 'recommended_workout_routines_widgets_test.dart'
    show revealAndTap, verticalIn;
import 'support/genesis_meal_options.dart';
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

Finder key(String value) => find.byKey(ValueKey(value));
DropdownButton<int> mealDropdown(WidgetTester t) =>
    t.widget<DropdownButton<int>>(
      find.descendant(
        of: key('schedule-meal'),
        matching: find.byType(DropdownButton<int>),
      ),
    );
List<String> optionNames(WidgetTester t) => [
  for (final item in mealDropdown(t).items!) (item.child as Text).data!,
];
Future<void> tap(WidgetTester t, Finder target) async {
  await t.ensureVisible(target);
  await t.pumpAndSettle();
  await t.tap(target);
  await t.pumpAndSettle();
}

Future<void> openPlan(WidgetTester t, int id) async {
  await tap(t, find.widgetWithText(Tab, 'My Plans'));
  await revealAndTap(
    t,
    key('meal-plan-select-$id'),
    verticalIn(find.byType(NutritionWorkspace)),
  );
}

Future<void> openPicker(WidgetTester t) async {
  await summaries.show(t, key('add-planned-meal'));
  await tap(t, key('add-planned-meal'));
}

class PendingRecipeSource extends RecipeSource {
  final pending = Completer<List<backend.MealOption>>();
  @override
  Future<List<backend.MealOption>> getMyMealOptions() {
    requests++;
    return pending.future;
  }
}

class PendingRecipeFixture extends integration.IntegrationFixture {
  final source = PendingRecipeSource();
  @override
  PendingRecipeSource get nutrition => source;
}

void main() {
  setUpAll(loadWorkoutVisualFonts);
  for (final wide in [false, true]) {
    testWidgets(
      'Duo picker has nine recommendations plus unique saved custom recipes, excluding history wide=$wide',
      (t) async {
        final f = RecipeFixture();
        final plan = await f.nutrition.createPlan('Reusable meals');
        for (final name in ['Pizza', 'Snack', 'Duo 3.14 Review Soup']) {
          await f.nutrition.addFoodEntry(name, 200, integration.today);
        }
        await mount(
          t,
          f,
          wide ? native.rightRegions : native.outerPortraitRegions,
        );
        await integration.destination(t, 2);
        final data = t
            .widget<NutritionWorkspace>(find.byType(NutritionWorkspace))
            .controller;
        final extra = additionalBackendMeals(
          genesisMealOptions,
          f.api.restoredProfile!,
        );
        final customPortion = backend.FoodPortion(
          quantity: 2.5,
          unit: 'serving',
          referenceQuantity: 1,
          referenceUnit: 'serving',
          referenceCalories: 300,
          referenceProtein: 12,
          sourceType: 'custom',
        );
        await data.mealRecipes.save('Pizza', customPortion, []);
        await data.mealRecipes.save('Pizza', customPortion, []);
        await data.mealRecipes.save(
          extra.first.name,
          FoodTemplate.meal(extra.first).portion,
          extra.first.sourceIngredients!,
        );
        final recipesBefore = [
          for (final r in data.mealRecipes.recipes) r.toJson(),
        ];
        final historyBefore = jsonEncode(
          f.nutrition.rows.map((r) => r.toJson()).toList(),
        );
        await openPlan(t, plan.id!);
        await openPicker(t);
        final expected = [
          ...const MealRecommendationService()
              .recommend(f.api.restoredProfile!)
              .map((m) => m.name),
          ...extra.map((m) => m.name),
          'Pizza',
        ];
        expect(optionNames(t), expected);
        expect(optionNames(t).where((n) => n == 'Pizza'), hasLength(1));
        expect(optionNames(t), isNot(contains('Snack')));
        expect(optionNames(t), isNot(contains('Duo 3.14 Review Soup')));
        expect(f.nutrition.requests, 1);
        expect(
          data.mealRecipes.recipes.map((r) => r.toJson()).toList(),
          recipesBefore,
        );
        // Select the real backend salad, including its milliliter lemon juice.
        final selected = extra[1];
        mealDropdown(t).onChanged!(expected.indexOf(selected.name));
        await t.pumpAndSettle();
        await tap(t, key('save-scheduled-meal'));
        final planned = (await f.nutrition.planItems(plan.id!)).single;
        expect(planned.name, selected.name);
        expect(
          planned.portion.referenceCalories,
          selected.providedNutrition!.calories,
        );
        expect(planned.portion.quantity, 1);
        final snapshot = data.mealRecipes.find(planned.portion.sourceId)!;
        expect(
          snapshot.ingredients.map((i) => i.toJson()).toList(),
          selected.sourceIngredients!.map((i) => i.toJson()).toList(),
        );
        expect(
          snapshot.ingredients.any((i) => i.amount.unit.name == 'milliliter'),
          isTrue,
        );
        for (final original in recipesBefore) {
          expect(
            data.mealRecipes.find(original['id'] as String)!.toJson(),
            original,
          );
        }
        expect(
          jsonEncode(f.nutrition.rows.map((r) => r.toJson()).toList()),
          historyBefore,
        );
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );
  }

  testWidgets(
    'unavailable backend retains local and saved recipes without importing recent foods',
    (t) async {
      final f = RecipeFixture();
      f.nutrition.unavailable = true;
      final plan = await f.nutrition.createPlan('Offline');
      await f.nutrition.addFoodEntry('Snack', 150, integration.today);
      await mount(t, f, native.rightRegions);
      await integration.destination(t, 2);
      final data = t
          .widget<NutritionWorkspace>(find.byType(NutritionWorkspace))
          .controller;
      await data.mealRecipes.save(
        'Saved meal',
        backend.FoodPortion(
          quantity: 2.5,
          unit: 'serving',
          referenceQuantity: 1,
          referenceUnit: 'serving',
          referenceCalories: 180,
        ),
        [],
      );
      await openPlan(t, plan.id!);
      await openPicker(t);
      expect(optionNames(t), [
        ...const MealRecommendationService()
            .recommend(f.api.restoredProfile!)
            .map((m) => m.name),
        'Saved meal',
      ]);
      expect(f.nutrition.requests, 1);
      await tap(t, find.widgetWithText(TextButton, 'Cancel'));
      expect(await f.nutrition.planItems(plan.id!), isEmpty);
      expect(f.nutrition.rows.single.name, 'Snack');
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'folded plan reads the current recommendation cache when late Genesis results arrive',
    (t) async {
      final f = PendingRecipeFixture();
      final plan = await f.nutrition.createPlan('Pending recommendations');
      await mount(t, f, native.outerPortraitRegions);
      await integration.destination(t, 2);
      await openPlan(t, plan.id!);
      final route = ModalRoute.of(t.element(find.byType(MealPlanEditor)));
      f.source.pending.complete(genesisMealOptions);
      await t.pumpAndSettle();
      expect(
        ModalRoute.of(t.element(find.byType(MealPlanEditor))),
        same(route),
      );
      await openPicker(t);
      expect(optionNames(t), hasLength(9));
      expect(f.source.requests, 1);
      await tap(t, find.widgetWithText(TextButton, 'Cancel'));
      expect(await f.source.planItems(plan.id!), isEmpty);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'Android uses reusable recommendations and excludes recent Food History',
    (t) async {
      final f = RecipeFixture();
      final plan = await f.nutrition.createPlan('Android');
      await f.nutrition.addFoodEntry('Snack', 150, integration.today);
      await integration.mount(
        t,
        f,
        const Size(466, 800),
        platform: TargetPlatform.android,
      );
      await integration.destination(t, 2);
      await openPlan(t, plan.id!);
      await openPicker(t);
      expect(optionNames(t), isNot(contains('Snack')));
      expect(optionNames(t), hasLength(9));
      expect(f.nutrition.requests, 1);
      await tap(t, find.widgetWithText(TextButton, 'Cancel'));
      expect(await f.nutrition.planItems(plan.id!), isEmpty);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'editing unavailable sources preserves their exact snapshot and rejects changed accounts',
    (t) async {
      final f = diary.DiaryFixture();
      await f.initialize();
      addTearDown(f.data.dispose);
      final portion = backend.FoodPortion(
        quantity: 2.75,
        unit: 'serving',
        referenceQuantity: 1,
        referenceUnit: 'serving',
        referenceCalories: 347.125,
        referenceProtein: null,
        referenceCarbs: 31.25,
        sourceType: 'custom-recipe',
        sourceId: 'no-longer-available',
        description: 'Original',
      );
      final item = await f.source.savePlanItem(
        planId: f.plan.id!,
        day: 3,
        category: 'Dinner',
        name: 'Old planned meal',
        portion: portion,
      );
      await diary.host(t, f, wide: true);
      final context = t.element(find.byType(NutritionWorkspace));
      final pending = scheduleMeal(
        context,
        f.data,
        [],
        planId: f.plan.id!,
        item: item,
      );
      await t.pumpAndSettle();
      expect(optionNames(t), ['Old planned meal']);
      expect(
        t.widget<TextField>(key('schedule-servings')).controller!.text,
        '2.75',
      );
      await tap(t, key('save-scheduled-meal'));
      await pending;
      final stored = (await f.source.planItems(f.plan.id!))
          .singleWhere((r) => r.id == item.id);
      expect(stored.toJson(), item.toJson());
      f.source.ownerId = '00000000-0000-4000-8000-000000000999';
      await scheduleMeal(context, f.data, [], planId: f.plan.id!, item: item);
      await t.pumpAndSettle();
      expect(key('schedule-meal'), findsNothing);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );
}

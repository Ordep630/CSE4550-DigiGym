import 'dart:convert';

import 'package:digigym/models/nutrition.dart';
import 'package:digigym/screens/meal_details_screen.dart';
import 'package:digigym/screens/nutrition_workspace.dart';
import 'package:digigym/services/meal_recommendation_service.dart';
import 'package:digigym/widgets/meal_recommendation_card.dart';
import 'package:digigym_backend_client/digigym_backend_client.dart' as backend;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_3_integration_test.dart' as integration;
import 'duo_32_refinements_test.dart' show mount, key;
import 'duo_home_layout_test.dart' as native;
import 'support/genesis_meal_options.dart';
import 'support/memory_nutrition_source.dart';
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

class RecipeSource extends MemoryNutritionSource {
  int requests = 0;
  bool unavailable = false;
  @override
  Future<List<backend.MealOption>> getMyMealOptions() async {
    requests++;
    if (unavailable) throw StateError('Isolated unavailable backend');
    return genesisMealOptions;
  }
}

class RecipeFixture extends integration.IntegrationFixture {
  final _source = RecipeSource();
  @override
  RecipeSource get nutrition => _source;
}

Finder vertical(Finder parent) => find
    .descendant(
      of: parent,
      matching: find.byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
      ),
    )
    .first;
Future<void> tapIn(WidgetTester t, Finder target, Finder scroll) async {
  if (target.evaluate().isEmpty) {
    await t.scrollUntilVisible(target, 150, scrollable: scroll);
  }
  await t
      .state<ScrollableState>(scroll)
      .position
      .ensureVisible(t.renderObject(target));
  await t.pumpAndSettle();
  expect(target.hitTestable(), findsOneWidget);
  await t.tap(target);
  await t.pumpAndSettle();
}

void main() {
  setUpAll(loadWorkoutVisualFonts);
  for (final wide in [false, true]) {
    testWidgets(
      'Duo shows nine, preserves automatic schedule, and reuses logging, planning and shopping wide=$wide',
      (t) async {
        final f = RecipeFixture();
        final plan = await f.nutrition.createPlan('Keep plan');
        await mount(
          t,
          f,
          wide ? native.rightRegions : native.outerPortraitRegions,
          mode: wide ? ThemeMode.dark : ThemeMode.light,
        );
        await integration.destination(t, 2);
        final screen = t.widget<NutritionWorkspace>(
          find.byType(NutritionWorkspace),
        );
        final data = screen.controller;
        final local = const MealRecommendationService().recommend(screen.user);
        expect(local.map((m) => m.id), [
          'bean-burrito',
          'chicken-rice',
          'tofu-rice',
        ]);
        await data.loadItems(0);
        final automatic = jsonEncode(
          data.itemsFor(0).map((i) => i.toJson()).toList(),
        );
        final active = data.activeMealPlanId;
        await t.tap(find.widgetWithText(Tab, 'Recommended'));
        await t.pumpAndSettle();
        final listing = vertical(
          find.byKey(PageStorageKey('nutrition-discover-${data.accountId}')),
        );
        final expected = [
          ...local.map((m) => m.id),
          ...genesisMealOptions.skip(3).map((m) => m.id),
        ];
        for (final id in expected) {
          final card = key('meal-$id');
          if (card.evaluate().isEmpty) {
            await t.scrollUntilVisible(card, 160, scrollable: listing);
          }
          await t
              .state<ScrollableState>(listing)
              .position
              .ensureVisible(t.renderObject(card));
          await t.pumpAndSettle();
          expect(t.widget<MealRecommendationCard>(card).meal.id, id);
        }
        expect(f.nutrition.requests, 1);
        expect(
          jsonEncode(data.itemsFor(0).map((i) => i.toJson()).toList()),
          automatic,
        );
        expect(data.activeMealPlanId, active);
        final chosen = genesisMealOptions[4];
        // Scroll back within the list only; preserve the horizontal TabBarView.
        t.state<ScrollableState>(listing).position.jumpTo(0);
        await t.pumpAndSettle();
        await tapIn(t, key('meal-${chosen.id}'), listing);
        final detail = find.byType(MealDetailsContent);
        final details = vertical(detail);
        expect(
          t.widget<MealDetailsContent>(detail).meal.sourceIngredients,
          hasLength(6),
        );
        expect(find.text('Lemon juice'), findsOneWidget);
        expect(find.text('10 ml'), findsOneWidget);
        expect(
          t.getCenter(find.text('Lemon juice')).dy,
          closeTo(t.getCenter(find.text('10 ml')).dy, .1),
        );
        expect(
          t.getRect(find.text('10 ml')).left,
          greaterThan(t.getRect(find.text('Lemon juice')).right),
        );
        await tapIn(t, key('log-recommended-meal'), details);
        await t.tap(key('confirm-log-meal'));
        await t.pumpAndSettle();
        expect(f.nutrition.rows, hasLength(1));
        final logged = f.nutrition.rows.single;
        expect(
          [
            logged.calories,
            logged.proteinGrams,
            logged.carbohydrateGrams,
            logged.fatGrams,
          ],
          [380, 15, 48, 16],
        );
        expect(logged.name, chosen.name);
        await tapIn(t, key('plan-recommended-meal'), details);
        await t.tap(key('save-scheduled-meal'));
        await t.pumpAndSettle();
        final saved = (await f.nutrition.planItems(plan.id!)).single;
        expect(saved.portion.sourceType, 'custom-recipe');
        final frozen = data.mealRecipes.find(saved.portion.sourceId)!;
        expect(
          frozen.ingredients.map((i) => i.ingredientId),
          chosen.ingredients.map((i) => i.id),
        );
        expect(frozen.ingredients.last.amount.value, 10);
        expect(portionTotals(saved.portion).calories, 380);
        await tapIn(t, key('recipe-add-groceries'), details);
        await t.tap(key('grocery-confirm-update'));
        await t.pumpAndSettle();
        expect(screen.groceries!.items, hasLength(6));
        final juice = screen.groceries!.items.singleWhere(
          (i) => i.ingredientId == 'med-salad-lemon',
        );
        expect(juice.quantityLabel, '10 ml');
        expect(juice.amount!.value, 10);
        expect(f.nutrition.rows, hasLength(1));
        expect(
          jsonEncode(data.itemsFor(0).map((i) => i.toJson()).toList()),
          automatic,
        );
        expect(data.activeMealPlanId, active);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );
  }
  testWidgets(
    'Android loads backend additions; unavailable backend retains local recommendations',
    (t) async {
      final android = RecipeFixture();
      await integration.mount(
        t,
        android,
        const Size(430, 900),
        platform: TargetPlatform.android,
      );
      await integration.destination(t, 2);
      await t.tap(find.widgetWithText(Tab, 'Recommended'));
      await t.pumpAndSettle();
      expect(android.nutrition.requests, 1);
      final listing = vertical(find.byType(NutritionWorkspace));
      await t.scrollUntilVisible(
        key('meal-tofu-edamame-rice'),
        180,
        scrollable: listing,
      );
      expect(key('meal-tofu-edamame-rice'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
      final duo = RecipeFixture()..nutrition.unavailable = true;
      await mount(t, duo, native.rightRegions);
      await integration.destination(t, 2);
      await t.tap(find.widgetWithText(Tab, 'Recommended'));
      await t.pumpAndSettle();
      expect(duo.nutrition.requests, 1);
      expect(key('meal-bean-burrito'), findsOneWidget);
      expect(key('meal-tofu-edamame-rice'), findsNothing);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );
}

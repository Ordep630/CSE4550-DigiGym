import 'dart:async';
import 'dart:convert';

import 'package:digigym/models/grocery_amount.dart';
import 'package:digigym/models/meal.dart';
import 'package:digigym/models/meal_recipe.dart';
import 'package:digigym/models/nutrition.dart';
import 'package:digigym/models/user_profile.dart';
import 'package:digigym/services/grocery_list_controller.dart';
import 'package:digigym/services/local_meal_recipes.dart';
import 'package:digigym/services/meal_plan_grocery_adapter.dart';
import 'package:digigym/services/meal_recommendation_service.dart';
import 'package:digigym/services/nutrition_controller.dart';
import 'package:digigym_backend_client/digigym_backend_client.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_313_groceries_test.dart' show GroceryMemoryStore;
import 'support/memory_nutrition_source.dart';

void main() {
  final now = DateTime(2026, 11, 25, 15);
  final meals = const MealRecommendationService().recommend(
    UserProfile(
      name: 'Test',
      email: 'meal@example.test',
      fitnessGoal: 'Build Muscle',
      dietaryPreference: 'No Preference',
    ),
  );
  late MemoryNutritionSource source;
  late GroceryMemoryStore store;
  late NutritionController data;
  setUp(() {
    source = MemoryNutritionSource();
    store = GroceryMemoryStore();
    data = NutritionController(
      source: source,
      accountId: source.ownerId!,
      clock: () => now,
      mealPlanPreferenceStorage: store,
    );
  });
  tearDown(() => data.dispose());
  Future<void> initialize() async {
    data.configureMeals(meals);
    await data.initialize();
  }

  test('built-in schedule has seven valid days before consumption and no automatic grocery writes', () async {
    await initialize();
    expect(data.activeMealPlanId, 0);
    expect(data.itemsFor(0), hasLength(21));
    for (var day = 1; day <= 7; day++) {
      await data.loadDay(DateTime(2026, 11, 23 + day - 1));
      expect(data.scheduledMeals, hasLength(3));
      expect(
        data.scheduledMeals.every(
          (i) =>
              i.dayOfWeek == day &&
              meals.any((m) => m.id == i.portion.sourceId),
        ),
        isTrue,
      );
      expect(data.totals!.calories, 0);
      expect(data.totals!.protein.known, 0);
    }
    expect(source.rows, isEmpty);
    expect(source.writes, 0);
    expect(
      store.values.keys.any((k) => k.startsWith('digigym.groceries')),
      isFalse,
    );
  });
  test('existing active custom choice survives initialization and built-in is always available', () async {
    final custom = await source.createPlan('Existing plan');
    await data.mealPlanPreference.initialize();
    await data.mealPlanPreference.select(custom.id);
    await initialize();
    expect(data.activeMealPlanId, custom.id);
    expect(data.availablePlans.map((p) => p.id), [0, custom.id]);
    await data.useMealPlan(0);
    final reloaded = NutritionController(
      source: source,
      accountId: source.ownerId!,
      clock: () => now,
      mealPlanPreferenceStorage: store,
    );
    addTearDown(reloaded.dispose);
    reloaded.configureMeals(meals);
    await reloaded.initialize();
    expect(reloaded.activeMealPlanId, 0);
    expect(reloaded.plans.single.name, 'Existing plan');
  });
  test('configuration before plan loading never overwrites a stored custom selection', () async {
    final plan = await source.createPlan('My week');
    await data.mealPlanPreference.initialize();
    await data.mealPlanPreference.select(plan.id);
    data.configureMeals(meals);
    await Future<void>.delayed(Duration.zero);
    expect(data.mealPlanPreference.planId, plan.id);
    await data.initialize();
    expect(data.activeMealPlanId, plan.id);
  });
  test('scheduled confirmation logs the viewed date and exact serving; repeated presses are idempotent', () async {
    await initialize();
    await data.loadDay(DateTime(2026, 11, 23));
    final item = data.scheduledMeals.first;
    final expected = portionTotals(item.portion.copyWith(quantity: 2));
    await data.logScheduledMeal(item, data.date, 2);
    expect(source.rows, hasLength(1));
    expect(
      nutritionLocalDate(source.rows.single.consumedAt),
      DateTime(2026, 11, 23),
    );
    expect(source.rows.single.mealCategory, item.mealCategory);
    expect(source.rows.single.portion!.sourceId, data.scheduledSource(item));
    expect(data.totals!.calories, expected.calories);
    expect(data.totals!.protein.known, expected.protein);
    await data.logScheduledMeal(item, data.date, 2);
    expect(source.rows, hasLength(1));
    expect(source.writes, 1);
    expect(data.loggedMeal(item), isNotNull);
    expect(data.todayTotals!.calories, 0);
    await data.logScheduledMeal(
      item,
      data.date,
      1,
      another: true,
      additionalRequestId: 'explicit-another',
    );
    expect(source.rows, hasLength(2));
  });
  test('date changes and wrong weekdays reject a stale confirmation without consumption', () async {
    await initialize();
    final item = data.scheduledMeals.first;
    final selected = data.date;
    await data.loadDay(DateTime(2026, 11, 26));
    await expectLater(
      data.logScheduledMeal(item, selected, 1),
      throwsStateError,
    );
    await expectLater(
      data.logScheduledMeal(item, data.date, 1),
      throwsStateError,
    );
    expect(source.rows, isEmpty);
  });
  test('simultaneous confirmation writes once and a failed write leaves totals unchanged', () async {
    await initialize();
    final item = data.scheduledMeals.first;
    source.writeGate = Completer<void>();
    final first = data.logScheduledMeal(item, data.date, 1);
    expect(await data.logScheduledMeal(item, data.date, 1), isNull);
    source.writeGate!.complete();
    await first;
    expect(source.rows, hasLength(1));
    expect(source.writes, 1);
    final next = data.scheduledMeals.last;
    final calories = data.totals!.calories;
    source.failWrites = true;
    await expectLater(
      data.logScheduledMeal(next, data.date, 1),
      throwsStateError,
    );
    expect(data.totals!.calories, calories);
    expect(data.loggedMeal(next), isNull);
  });
  test('legacy association uses recipe identity and category; food name alone never matches', () async {
    await initialize();
    final item = data.scheduledMeals.first;
    await source.addFoodEntry(
      item.name,
      portionTotals(item.portion).calories,
      now,
    );
    await data.loadDay(now);
    expect(data.loggedMeal(item), isNull);
    await source.saveFood(
      name: 'Renamed original food',
      portion: item.portion,
      consumedAt: now,
      category: item.mealCategory,
      requestId: 'legacy-recipe',
    );
    await data.loadDay(now);
    expect(data.loggedMeal(item)!.name, 'Renamed original food');
  });
  test(
    'ambiguous same-recipe slots do not claim one legacy log twice',
    () async {
      final plan = await source.createPlan('Two lunches');
      for (var n = 0; n < 2; n++) {
        await source.savePlanItem(
          planId: plan.id!,
          day: now.weekday,
          category: 'Lunch',
          name: meals.first.name,
          portion: FoodTemplate.meal(meals.first).portion,
        );
      }
      await initialize();
      await data.useMealPlan(plan.id!);
      await source.saveFood(
        name: meals.first.name,
        portion: FoodTemplate.meal(meals.first).portion,
        consumedAt: now,
        category: 'Lunch',
        requestId: 'ambiguous',
      );
      await data.loadDay(now);
      expect(
        data.scheduledMeals.every((i) => data.loggedMeal(i) == null),
        isTrue,
      );
    },
  );
  test('switching plans and editing schedules keep historical food and grocery snapshots', () async {
    await initialize();
    final item = data.scheduledMeals.first;
    await data.logScheduledMeal(item, data.date, 1);
    final before = jsonEncode(source.rows.map((e) => e.toJson()).toList());
    final groceries = GroceryListController(accountKey: source.ownerId!);
    addTearDown(groceries.dispose);
    groceries.addItem(
      'Original',
      GroceryAmount(4, GroceryUnit.whole),
      GroceryCategory.produce,
    );
    final shopping = jsonEncode(
      groceries.items.map((i) => i.toJson()).toList(),
    );
    final custom = await source.createPlan('Custom');
    await data.loadLibrary();
    await data.useMealPlan(custom.id!);
    await source.savePlanItem(
      planId: custom.id!,
      day: now.weekday,
      category: 'Dinner',
      name: meals.last.name,
      portion: FoodTemplate.meal(meals.last).portion,
    );
    await data.loadItems(custom.id!);
    expect(jsonEncode(source.rows.map((e) => e.toJson()).toList()), before);
    expect(
      jsonEncode(groceries.items.map((e) => e.toJson()).toList()),
      shopping,
    );
    expect(data.scheduledMeals.single.mealCategory, 'Dinner');
  });
  test('unknown planned nutrition is distinct from zero and cannot be quick logged as zero', () async {
    final plan = await source.createPlan('Unknown');
    final portion = FoodPortion(
      quantity: 1,
      unit: 'serving',
      referenceQuantity: 1,
      referenceUnit: 'serving',
      referenceCalories: 0,
      description: unknownMealNutrition,
    );
    await source.savePlanItem(
      planId: plan.id!,
      day: now.weekday,
      category: 'Dinner',
      name: 'Custom meal',
      portion: portion,
    );
    await initialize();
    await data.useMealPlan(plan.id!);
    final totals = DailyNutrition.planned(data.scheduledMeals);
    expect(totals.unknownCalories, 1);
    expect(totals.plannedCalorieLabel, 'Planned calories unknown');
    expect(totals.protein.label, 'Unknown');
    await expectLater(
      data.logScheduledMeal(data.scheduledMeals.single, data.date, 1),
      throwsStateError,
    );
    expect(source.rows, isEmpty);
  });
  test('custom ingredient snapshots persist per account and repeated schedule entries scale independently', () async {
    await initialize();
    final recipe = await data.mealRecipes.save(
      'Soup',
      FoodTemplate.meal(meals.first).portion.copyWith(quantity: 1),
      [
        RecipeIngredient(
          name: 'Custom stock',
          category: GroceryCategory.pantry,
          amount: GroceryAmount(1.5, GroceryUnit.cup),
        ),
        RecipeIngredient(
          name: 'Garlic',
          category: GroceryCategory.produce,
          amount: GroceryAmount(2, GroceryUnit.count),
        ),
      ],
    );
    final reloaded = LocalMealRecipes(
      accountId: source.ownerId!,
      storage: store,
    );
    addTearDown(reloaded.dispose);
    await reloaded.initialize();
    expect(
      reloaded.find(recipe.id)!.ingredients.first.amount.label,
      '1.5 cups',
    );
    final other = LocalMealRecipes(accountId: 'other-account', storage: store);
    addTearDown(other.dispose);
    await other.initialize();
    expect(other.recipes, isEmpty);
    final plan = await source.createPlan('Soup week');
    final a = await source.savePlanItem(
      planId: plan.id!,
      day: 1,
      category: 'Lunch',
      name: 'Soup',
      portion: recipe.portion.copyWith(quantity: 2),
    );
    final b = await source.savePlanItem(
      planId: plan.id!,
      day: 2,
      category: 'Lunch',
      name: 'Soup',
      portion: recipe.portion.copyWith(quantity: 3),
    );
    final snapshot = GroceryPlanSnapshot.custom(plan.id!, plan.name, [
      a,
      b,
    ], customRecipes: reloaded.recipes);
    final combined = aggregateGroceryIngredients(snapshot.ingredients);
    expect(
      combined.firstWhere((i) => i.name == 'Custom stock').amount!.value,
      7.5,
    );
    expect(combined.firstWhere((i) => i.name == 'Garlic').amount!.value, 10);
  });
  test(
    'day then week and repeated additions count each scheduled occurrence once',
    () async {
      await initialize();
      final all = data.itemsFor(0);
      final groceries = GroceryListController(accountKey: source.ownerId!);
      addTearDown(groceries.dispose);
      final day = GroceryPlanSnapshot.custom(
        0,
        'Monday',
        all.where((i) => i.dayOfWeek == 1).toList(),
      );
      groceries.apply(
        groceries.preview(day, individual: true),
        individual: true,
      );
      final week = GroceryPlanSnapshot.custom(0, 'Week', all);
      groceries.apply(
        groceries.preview(week, individual: true),
        individual: true,
      );
      final before = jsonEncode(
        groceries.items.map((i) => i.toJson()).toList(),
      );
      groceries.apply(
        groceries.preview(week, individual: true),
        individual: true,
      );
      expect(
        jsonEncode(groceries.items.map((i) => i.toJson()).toList()),
        before,
      );
      final exact = aggregateGroceryIngredients(week.ingredients);
      for (final i in exact) {
        expect(
          groceries.items.firstWhere((x) => x.id == i.id).quantities.length,
          i.quantities.length,
        );
      }
    },
  );
  test('meal ingredients retain manual quantities checks library preferences and saved lists', () async {
    await initialize();
    final groceries = GroceryListController(accountKey: source.ownerId!);
    addTearDown(groceries.dispose);
    groceries.apply(groceries.preview(GroceryPlanSnapshot.recommended(meals)));
    final first = groceries.items.first;
    groceries.edit(
      first.id,
      name: first.name,
      amount: GroceryAmount(4, GroceryUnit.whole),
      category: first.category,
    );
    groceries.setPurchased(first.id, true);
    final preference = jsonEncode(
      groceries.personalLibrary.map((i) => i.toJson()).toList(),
    );
    final saved = groceries.saveCurrentList('Existing trip');
    final savedJson = jsonEncode(saved.toJson());
    final snapshot = GroceryPlanSnapshot.custom(0, 'Week', data.itemsFor(0));
    groceries.apply(
      groceries.preview(
        snapshot,
        individual: true,
        protectExistingPurchases: true,
      ),
      individual: true,
    );
    expect(
      groceries.items.firstWhere((i) => i.id == first.id).amount!.label,
      '4 whole',
    );
    expect(
      groceries.items.firstWhere((i) => i.id == first.id).purchased,
      isTrue,
    );
    expect(
      jsonEncode(groceries.personalLibrary.map((i) => i.toJson()).toList()),
      preference,
    );
    expect(jsonEncode(groceries.savedLists.single.toJson()), savedJson);
  });
  test('manual catalog purchases are reported and kept instead of silently converted or duplicated', () async {
    await initialize();
    final groceries = GroceryListController(accountKey: source.ownerId!);
    addTearDown(groceries.dispose);
    final manual = groceries.addItem(
      'My avocados',
      GroceryAmount(4, GroceryUnit.whole),
      GroceryCategory.produce,
      catalogId: 'avocados',
    );
    groceries.setPurchased(manual.id, true);
    final update = groceries.preview(
      GroceryPlanSnapshot.recommended(meals),
      individual: true,
      protectExistingPurchases: true,
    );
    expect(update.protectedPurchases.any((m) => m.contains('4 whole')), isTrue);
    groceries.apply(update, individual: true);
    expect(
      groceries.items.where((i) => i.catalogId == 'avocados'),
      hasLength(1),
    );
    expect(
      groceries.items.firstWhere((i) => i.id == manual.id).purchased,
      isTrue,
    );
  });
  test('corrupt or wrong-owner recipe storage cannot be overwritten', () async {
    final recipes = LocalMealRecipes(
      accountId: source.ownerId!,
      storage: store,
    );
    addTearDown(recipes.dispose);
    final original = jsonEncode({
      'version': 1,
      'owner': 'another-account',
      'recipes': [],
    });
    store.values[recipes.storageKey] = original;
    await recipes.initialize();
    expect(recipes.ready, isFalse);
    await expectLater(
      recipes.save('Soup', FoodTemplate.meal(meals.first).portion, []),
      throwsStateError,
    );
    expect(store.values[recipes.storageKey], original);
  });
  test('changing a scheduled category retains the original logged meal without claiming it', () async {
    await initialize();
    final item = data.scheduledMeals.first;
    await data.logScheduledMeal(item, data.date, 1);
    final original = jsonEncode(source.rows.single.toJson());
    final changed = item.copyWith(mealCategory: 'Snacks');
    expect(data.scheduledSource(changed), isNot(data.scheduledSource(item)));
    expect(data.loggedMeal(changed), isNull);
    expect(jsonEncode(source.rows.single.toJson()), original);
  });
  test('adding updated recipe ingredients never removes an existing shopping purchase', () async {
    await initialize();
    final groceries = GroceryListController(accountKey: source.ownerId!);
    addTearDown(groceries.dispose);
    final item = data.itemsFor(0).first;
    final first = GroceryPlanSnapshot.custom(0, 'Day', [item]);
    groceries.apply(
      groceries.preview(
        first,
        individual: true,
        protectExistingPurchases: true,
      ),
      individual: true,
    );
    final oldIds = groceries.items.map((i) => i.id).toSet();
    final empty = GroceryPlanSnapshot.custom(0, 'Day', [
      item.copyWith(
        portion: item.portion.copyWith(
          sourceType: 'unsupported',
          sourceId: 'missing',
        ),
      ),
    ]);
    groceries.apply(
      groceries.preview(
        empty,
        individual: true,
        protectExistingPurchases: true,
      ),
      individual: true,
    );
    expect(
      groceries.items.map((i) => i.id).toSet().containsAll(oldIds),
      isTrue,
    );
  });
}

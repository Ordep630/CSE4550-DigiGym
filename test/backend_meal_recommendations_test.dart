import 'dart:convert';

import 'package:digigym/data/backend_meal_ingredients.dart';
import 'package:digigym/data/meal_data.dart';
import 'package:digigym/models/grocery_amount.dart';
import 'package:digigym/models/grocery_item.dart';
import 'package:digigym/models/nutrition.dart';
import 'package:digigym/models/user_profile.dart';
import 'package:digigym/services/backend_meal_recommendations.dart';
import 'package:digigym/services/grocery_list_controller.dart';
import 'package:digigym/services/meal_plan_grocery_adapter.dart';
import 'package:digigym/services/meal_recommendation_service.dart';
import 'package:digigym/services/local_meal_recipes.dart';
import 'package:digigym/services/nutrition_controller.dart';
import 'package:digigym_backend_client/digigym_backend_client.dart' as backend;
import 'package:flutter_test/flutter_test.dart';

import 'grocery_catalog_initialization_test.dart' show RecordingGroceryStore;
import 'support/genesis_meal_options.dart';
import 'support/memory_nutrition_source.dart';
import 'support/memory_schedule_storage.dart';

UserProfile profile({
  String diet = 'No Preference',
  String goal = 'Build Muscle',
}) => UserProfile(
  name: 'Test',
  email: 'meal@example.test',
  fitnessGoal: goal,
  dietaryPreference: diet,
);

void main() {
  test('three personalized locals remain ordered; six additions deduplicate and honor profile eligibility', () {
    expect(mealCatalog, hasLength(16));
    final local = const MealRecommendationService().recommend(profile());
    expect(local.map((m) => m.id), [
      'bean-burrito',
      'chicken-rice',
      'tofu-rice',
    ]);
    final extra = additionalBackendMeals([
      ...genesisMealOptions,
      ...genesisMealOptions,
    ], profile());
    expect(extra, hasLength(6));
    expect([...local, ...extra].map((m) => m.id).toSet(), hasLength(9));
    expect(extra.map((m) => m.id), genesisMealOptions.skip(3).map((m) => m.id));
    for (final goal in [
      'Lose Weight',
      'Maintain Weight',
      'Build Muscle',
      'Gain Weight',
    ]) {
      for (final (diet, count) in [
        ('No Preference', 6),
        ('No Restrictions', 6),
        ('Vegan', 3),
        ('Vegetarian', 4),
        ('High Protein', 1),
        ('Unsupported', 0),
      ]) {
        expect(
          additionalBackendMeals(
            genesisMealOptions,
            profile(diet: diet, goal: goal),
          ),
          hasLength(count),
        );
      }
    }
    expect(
      const MealRecommendationService().recommend(profile()).map((m) => m.id),
      local.map((m) => m.id),
    );
    final bad = genesisMealOptions[3].copyWith(ingredients: []);
    expect(additionalBackendMeals([bad], profile()), isEmpty);
    final duplicateName = genesisMealOptions[3].copyWith(
      name: local.first.name,
    );
    expect(additionalBackendMeals([duplicateName], profile()), isEmpty);
  });

  test('all 30 references and authoritative nutrition survive without density assumptions', () {
    final meals = additionalBackendMeals(genesisMealOptions, profile());
    expect(meals.expand((m) => m.sourceIngredients!), hasLength(30));
    expect(
      backendMealIngredients.values.where((i) => i.libraryId != null),
      hasLength(14),
    );
    expect(
      backendMealIngredients.values.where((i) => i.libraryId == null),
      hasLength(16),
    );
    for (final meal in meals) {
      final raw = genesisMealOptions.singleWhere((m) => m.id == meal.id);
      expect(meal.ingredients, isEmpty);
      final portion = FoodTemplate.meal(meal).portion;
      expect(
        [
          portion.referenceCalories,
          portion.referenceProtein,
          portion.referenceCarbs,
          portion.referenceFat,
        ],
        [
          raw.calories.toDouble(),
          raw.proteinGrams.toDouble(),
          raw.carbohydrateGrams.toDouble(),
          raw.fatGrams.toDouble(),
        ],
      );
      expect(meal.serving, raw.serving);
      expect(meal.compatibleDiets, raw.compatibleDiets.toSet());
      expect(meal.vegan, raw.compatibleDiets.contains('Vegan'));
      for (var i = 0; i < raw.ingredients.length; i++) {
        final expected = raw.ingredients[i],
            actual = meal.sourceIngredients![i];
        expect(
          [actual.ingredientId, actual.name, actual.amount.value],
          [expected.id, expected.name, expected.amount],
        );
        expect(
          actual.amount.unit,
          expected.unit == backend.IngredientUnit.gram
              ? GroceryUnit.gram
              : GroceryUnit.milliliter,
        );
      }
    }
    expect(
      meals
          .expand((m) => m.sourceIngredients!)
          .where((i) => i.amount.unit == GroceryUnit.milliliter),
      hasLength(5),
    );
  });

  test('verified library matches initialize once; shopping keeps g/ml, source references, and repeated adds', () async {
    final storage = RecordingGroceryStore();
    final groceries = GroceryListController(
      accountKey: 'backend-recipes',
      storage: storage,
    );
    addTearDown(groceries.dispose);
    await groceries.initialize();
    final before = groceries.personalLibrary.map((i) => i.toJson()).toList();
    expect(before, hasLength(113));
    final meals = additionalBackendMeals(genesisMealOptions, profile());
    for (final meal in meals) {
      final snapshot = GroceryPlanSnapshot.recipes(
        'recipe:${meal.id}',
        meal.name,
        [meal],
      );
      expect(snapshot.skippedMeals, 0);
      for (var i = 0; i < snapshot.ingredients.length; i++) {
        final item = snapshot.ingredients[i],
            original = meal.sourceIngredients![i];
        final alias = verifiedBackendLibraryId(
          original.ingredientId,
          original.name,
        );
        expect(item.ingredientId, alias ?? original.ingredientId);
        expect(item.sourceRefs.single, contains(original.ingredientId!));
        expect(item.amount!.toJson(), original.amount.toJson());
        expect(item.preciseRecipeAmount, isTrue);
        if (alias != null) expect(groceries.libraryFor(item), isNotNull);
      }
      final update = groceries.preview(
        snapshot,
        individual: true,
        protectExistingPurchases: true,
      );
      groceries.apply(update, individual: true);
      await groceries.flush();
      final repeated = groceries.preview(
        snapshot,
        individual: true,
        protectExistingPurchases: true,
      );
      expect(repeated.changesList, isFalse);
    }
    for (final saved in before) {
      expect(
        groceries.personalLibrary
            .singleWhere((i) => i.id == saved['id'])
            .toJson(),
        saved,
      );
    }
    expect(groceries.items, hasLength(28)); // Two verified aliases aggregate.
    expect(groceries.items.expand((i) => i.sourceRefs).toSet(), hasLength(30));
    expect(
      groceries.items.every((i) => !i.shoppingDefault && i.preciseRecipeAmount),
      isTrue,
    );
    expect(
      groceries.items.where((i) => i.amount!.unit == GroceryUnit.milliliter),
      hasLength(5),
    );
    final json = groceries.items.map((i) => i.toJson()).toList();
    final reopen = GroceryListController(
      accountKey: 'backend-recipes',
      storage: storage,
    );
    addTearDown(reopen.dispose);
    await reopen.initialize();
    expect(reopen.items.map((i) => i.toJson()), json);
    // Genesis ingredients are already reusable defaults; shopping must not
    // duplicate them or alter their saved library identities.
    expect(reopen.personalLibrary, hasLength(before.length));
    expect(
      reopen.personalLibrary.map((i) => i.id).toSet(),
      before.map((i) => i['id']).toSet(),
    );
    await reopen.initialize();
    expect(reopen.personalLibrary, hasLength(before.length));
    final old = GroceryItem.fromJson(
      {...groceries.items.first.toJson()}..remove('preciseRecipeAmount'),
    );
    expect(old.preciseRecipeAmount, isFalse);
  });

  test('new plan snapshots reopen with exact ingredients; automatic plan remains local-only', () async {
    final source = MemoryNutritionSource();
    final store = MemoryScheduleStorage();
    final controller = NutritionController(
      source: source,
      accountId: source.ownerId!,
      mealPlanPreferenceStorage: store,
    );
    addTearDown(controller.dispose);
    await controller.initialize();
    controller.configureMeals(
      const MealRecommendationService().recommend(profile()),
    );
    await controller.loadItems(0);
    final automatic = jsonEncode(
      controller.itemsFor(0).map((i) => i.toJson()).toList(),
    );
    final meals = additionalBackendMeals(genesisMealOptions, profile());
    controller.registerSourceRecipes(meals);
    expect(
      jsonEncode(controller.itemsFor(0).map((i) => i.toJson()).toList()),
      automatic,
    );
    final plan = await source.createPlan('Explicit plan');
    for (final meal in meals) {
      final template = FoodTemplate.meal(meal);
      expect(
        controller.recipeIngredients(template.portion).map((i) => i.toJson()),
        meal.sourceIngredients!.map((i) => i.toJson()),
      );
      final frozen = await controller.mealRecipes.save(
        meal.name,
        template.portion,
        controller.recipeIngredients(template.portion),
      );
      await source.savePlanItem(
        planId: plan.id!,
        day: 1,
        category: 'Lunch',
        name: meal.name,
        portion: frozen.portion.copyWith(quantity: 2),
      );
    }
    final reopenedRecipes = LocalMealRecipes(
      accountId: source.ownerId!,
      storage: store,
    );
    addTearDown(reopenedRecipes.dispose);
    await reopenedRecipes.initialize();
    expect(
      reopenedRecipes.recipes.map((r) => r.toJson()),
      controller.mealRecipes.recipes.map((r) => r.toJson()),
    );
    final rows = await source.planItems(plan.id!);
    final snapshot = GroceryPlanSnapshot.custom(
      plan.id!,
      plan.name,
      rows,
      customRecipes: reopenedRecipes.recipes,
    );
    expect(snapshot.skippedMeals, 0);
    expect(snapshot.ingredients, hasLength(30));
    for (var m = 0, offset = 0; m < meals.length; m++) {
      for (final ingredient in meals[m].sourceIngredients!) {
        expect(
          snapshot.ingredients[offset].amount!.value,
          ingredient.amount.value * 2,
        );
        expect(
          snapshot.ingredients[offset++].amount!.unit,
          ingredient.amount.unit,
        );
      }
    }
    expect(source.rows, isEmpty);
    expect(
      jsonEncode(controller.itemsFor(0).map((i) => i.toJson()).toList()),
      automatic,
    );
  });
}

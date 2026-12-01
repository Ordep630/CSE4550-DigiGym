import 'dart:convert';

import 'package:digigym/models/grocery_amount.dart';
import 'package:digigym/models/meal.dart';
import 'package:digigym/models/meal_recipe.dart';
import 'package:digigym/models/nutrition.dart';
import 'package:digigym/models/user_profile.dart';
import 'package:digigym/services/backend_meal_recommendations.dart';
import 'package:digigym/services/meal_recommendation_service.dart';
import 'package:digigym/services/planned_meal_options.dart';
import 'package:digigym_backend_client/digigym_backend_client.dart' as backend;
import 'package:flutter_test/flutter_test.dart';

import 'support/genesis_meal_options.dart';

UserProfile profile({String diet = 'No Preference'}) => UserProfile(
  name: 'Test',
  email: 'picker@example.test',
  fitnessGoal: 'Build Muscle',
  dietaryPreference: diet,
);

CustomMealRecipe saved(
  String id, {
  double? protein = 12,
  GroceryUnit unit = GroceryUnit.milliliter,
}) => CustomMealRecipe(
  id: id,
  name: 'Pizza',
  portion: backend.FoodPortion(
    quantity: 2.5,
    unit: 'serving',
    referenceQuantity: 1,
    referenceUnit: 'serving',
    referenceCalories: 300,
    referenceProtein: protein,
    sourceType: 'custom-recipe',
    sourceId: id,
  ),
  ingredients: [
    RecipeIngredient(
      name: 'Sauce',
      ingredientId: 'sauce',
      category: GroceryCategory.pantry,
      amount: GroceryAmount(20, unit),
    ),
  ],
);

void main() {
  test('nine eligible recommendations keep order and collapse identical Genesis snapshots without mutating inputs', () {
    final user = profile();
    final local = const MealRecommendationService().recommend(user);
    final extra = additionalBackendMeals(genesisMealOptions, user);
    final meals = [...local, ...extra, extra.first];
    final original = extra.first;
    final portion = FoodTemplate.meal(original).portion;
    final copies = [
      for (final id in ['frozen-a', 'frozen-b'])
        CustomMealRecipe(
          id: id,
          name: original.name,
          portion: portion.copyWith(sourceType: 'custom-recipe', sourceId: id),
          ingredients: original.sourceIngredients!,
        ),
    ];
    final before = jsonEncode(copies.map((r) => r.toJson()).toList());
    final options = reusablePlannedMealOptions(
      recommendations: meals,
      customRecipes: copies,
    );
    expect(options, hasLength(9));
    expect(
      options.map((o) => o.portion.sourceId),
      [...local, ...extra].map((m) => m.id),
    );
    for (final (index, meal) in [...local, ...extra].indexed) {
      expect(
        options[index].portion.toJson(),
        FoodTemplate.meal(meal).portion.toJson(),
      );
    }
    expect(jsonEncode(copies.map((r) => r.toJson()).toList()), before);
    expect(() => options.clear(), throwsUnsupportedError);
    final vegan = profile(diet: 'Vegan');
    final eligible = [
      ...const MealRecommendationService().recommend(vegan),
      ...additionalBackendMeals(genesisMealOptions, vegan),
    ];
    expect(eligible.every((m) => m.compatibleDiets.contains('Vegan')), isTrue);
    expect(
      reusablePlannedMealOptions(
        recommendations: eligible,
        customRecipes: [],
      ).map((o) => o.portion.sourceId),
      eligible.map((m) => m.id),
    );
  });

  test('same-name recipes retain different nutrients, unknowns and g/mL ingredients; only exact snapshots collapse', () {
    final recipes = [
      saved('a'),
      saved('identical-copy'),
      saved('other-macros', protein: 13),
      saved('unknown-protein', protein: null),
      saved('zero-protein', protein: 0),
      saved('different-unit', unit: GroceryUnit.gram),
    ];
    final before = jsonEncode(recipes.map((r) => r.toJson()).toList());
    final options = reusablePlannedMealOptions(
      recommendations: [],
      customRecipes: recipes,
    );
    expect(options, hasLength(5));
    expect(options.map((o) => o.name).toSet(), {'Pizza'});
    expect(options.map((o) => o.portion.sourceId), [
      'a',
      'other-macros',
      'unknown-protein',
      'zero-protein',
      'different-unit',
    ]);
    expect(options.every((o) => o.portion.quantity == 2.5), isTrue);
    expect(jsonEncode(recipes.map((r) => r.toJson()).toList()), before);
    // Selection has no static/shared account cache.
    expect(
      reusablePlannedMealOptions(recommendations: [], customRecipes: []),
      isEmpty,
    );
  });

  test('editing keeps the exact current portion first even when its source disappears or a recipe changes', () {
    final current = FoodTemplate(
      'Unavailable saved meal',
      backend.FoodPortion(
        quantity: 2.75,
        unit: 'serving',
        referenceQuantity: 1,
        referenceUnit: 'serving',
        referenceCalories: 347.125,
        referenceProtein: null,
        referenceCarbs: 31.25,
        sourceType: 'custom-recipe',
        sourceId: 'gone',
        description: 'Original snapshot',
      ),
    );
    final before = jsonEncode(current.portion.toJson());
    final options = reusablePlannedMealOptions(
      recommendations: [],
      customRecipes: [],
      initial: current,
    );
    expect(options.single, same(current));
    expect(jsonEncode(options.single.portion.toJson()), before);
    final meals = const MealRecommendationService().recommend(profile());
    final original = FoodTemplate.meal(meals.first);
    final edited = FoodTemplate(
      original.name,
      original.portion.copyWith(quantity: 3.25, referenceCalories: 123),
    );
    final choices = reusablePlannedMealOptions(
      recommendations: meals,
      customRecipes: [],
      initial: edited,
    );
    expect(choices.first, same(edited));
    expect(choices, hasLength(3));
    expect(
      choices.map((o) => o.portion.sourceId).toSet(),
      meals.map((m) => m.id).toSet(),
    );
    final recipe = saved('kept');
    final matchingOptions = reusablePlannedMealOptions(
      recommendations: [],
      customRecipes: [recipe],
      initial: FoodTemplate(recipe.name, recipe.portion),
    );
    expect(matchingOptions, hasLength(1));
  });
}

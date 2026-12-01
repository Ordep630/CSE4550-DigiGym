import 'dart:convert';

import '../models/grocery_amount.dart';
import '../models/meal.dart';
import '../models/meal_recipe.dart';
import '../models/nutrition.dart';

/// Presentation only: reuse eligible recommendations and account-owned saved
/// recipes without importing consumption history or rewriting stored snapshots.
List<FoodTemplate> reusablePlannedMealOptions({
  required List<Meal> recommendations,
  required List<CustomMealRecipe> customRecipes,
  FoodTemplate? initial,
}) {
  List<RecipeIngredient> ingredients(Meal meal) =>
      meal.sourceIngredients ??
      [
        for (final item in meal.ingredients)
          RecipeIngredient(
            name: item.ingredient.name,
            category: item.ingredient.category,
            amount: GroceryAmount.ingredient(item.quantity),
            ingredientId: item.ingredient.id,
          ),
      ];

  final result = <FoodTemplate>[];
  final identities = <String>{};
  final snapshots = <String>{};
  void add(FoodTemplate food, List<RecipeIngredient>? recipeIngredients) {
    final portion = food.portion;
    if (portion.sourceType != null && portion.sourceId != null) {
      if (!identities.add(jsonEncode([portion.sourceType, portion.sourceId]))) {
        return;
      }
    }
    if (recipeIngredients != null) {
      // Keep every serving/nutrient field (including unknowns), ingredient ID,
      // quantity and unit. Only the enclosing recipe's identity may differ.
      final content = {...portion.toJson()}
        ..remove('sourceType')
        ..remove('sourceId');
      final snapshot = jsonEncode([
        food.name,
        content,
        recipeIngredients.map((item) => item.toJson()).toList(),
      ]);
      if (!snapshots.add(snapshot)) return;
    }
    result.add(food);
  }

  if (initial != null) {
    final portion = initial.portion;
    final saved = portion.sourceType == 'custom-recipe'
        ? customRecipes.where((item) => item.id == portion.sourceId).firstOrNull
        : null;
    final recommended = portion.sourceType == 'recipe'
        ? recommendations
              .where((meal) => meal.id == portion.sourceId)
              .firstOrNull
        : null;
    // Missing sources remain selectable with the exact original portion.
    add(
      initial,
      saved?.ingredients ??
          (recommended == null ? null : ingredients(recommended)),
    );
  }
  for (final meal in recommendations) {
    add(FoodTemplate.meal(meal), ingredients(meal));
  }
  for (final recipe in customRecipes) {
    add(FoodTemplate(recipe.name, recipe.portion), recipe.ingredients);
  }
  return List.unmodifiable(result);
}

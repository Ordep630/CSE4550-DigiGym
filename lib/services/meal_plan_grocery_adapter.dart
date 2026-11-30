import 'dart:convert';

import 'package:digigym_backend_client/digigym_backend_client.dart';

import '../data/meal_data.dart';
import '../data/backend_meal_ingredients.dart';
import '../models/meal.dart';
import '../models/grocery_amount.dart';
import '../models/grocery_item.dart';
import '../models/meal_recipe.dart';

/// Retained adapter contract for future server recipe snapshots.
abstract interface class MealPlanGroceryAdapter {
  Future<List<MealIngredient>?> ingredientsFor(MealPlanItem item);
}

class GroceryPlanSnapshot {
  final String sourceId;
  final String name;
  final List<GroceryItem> ingredients;
  final int skippedMeals;
  final Map<String, List<GroceryItem>>? sourceContributions;
  const GroceryPlanSnapshot(
    this.sourceId,
    this.name,
    this.ingredients, {
    this.skippedMeals = 0,
    this.sourceContributions,
  });

  /// Recommendations are meal options, not an invented seven-day plan.
  factory GroceryPlanSnapshot.recommended(List<Meal> meals) =>
      GroceryPlanSnapshot.recipes(
        'recommended',
        'Recommended meal options',
        meals,
      );
  factory GroceryPlanSnapshot.recipes(
    String id,
    String name,
    List<Meal> meals,
  ) => GroceryPlanSnapshot(
    id,
    name,
    [
      for (final (index, meal) in meals.indexed)
        ..._ingredients(meal, 1, '$id:$index:${meal.id}'),
    ],
    skippedMeals: meals
        .where(
          (m) =>
              m.ingredients.isEmpty && (m.sourceIngredients?.isEmpty ?? true),
        )
        .length,
  );

  factory GroceryPlanSnapshot.custom(
    int id,
    String name,
    List<MealPlanItem> items, {
    List<Meal>? catalog,
    List<CustomMealRecipe> customRecipes = const [],
  }) {
    final ingredients = <GroceryItem>[];
    final parts = <String, List<GroceryItem>>{};
    var skipped = 0;
    for (final item in items) {
      final portion = item.portion;
      final saved = customRecipes
          .where((r) => r.id == portion.sourceId)
          .firstOrNull;
      CustomMealRecipe? snapshot;
      if (item.recipeSnapshot != null) {
        try {
          final doc = jsonDecode(item.recipeSnapshot!) as Map;
          if (doc['version'] == 1) {
            snapshot = CustomMealRecipe(
              id: portion.sourceId ?? 'plan-item:${item.id}',
              name: item.name,
              portion: portion,
              ingredients: [
                for (final row in doc['ingredients'] as List)
                  RecipeIngredient.fromJson(
                    Map<String, dynamic>.from(row as Map),
                  ),
              ],
            );
          }
        } catch (_) {
          /* Unsupported snapshots are never guessed. */
        }
      }
      final custom = snapshot ?? saved;
      if ((snapshot != null || portion.sourceType == 'custom-recipe') &&
          custom != null &&
          custom.ingredients.isNotEmpty &&
          portion.unit == portion.referenceUnit &&
          portion.referenceQuantity > 0 &&
          portion.quantity > 0) {
        final scale = portion.quantity / portion.referenceQuantity;
        final part = [
          for (final i in custom.ingredients)
            if (backendMealIngredients.containsKey(i.ingredientId))
              _sourceIngredient(
                i,
                scale,
                'plan:$id:day:${item.dayOfWeek}:item:${item.id}',
              )
            else
              GroceryItem(
                id:
                    i.ingredientId ??
                    i.catalogId ??
                    normalizeGroceryName(i.name),
                ingredientId:
                    i.ingredientId ??
                    (i.catalogId == null ? null : 'catalog:${i.catalogId}'),
                catalogId: i.catalogId,
                name: i.name,
                category: i.category,
                amount: GroceryAmount(i.amount.value * scale, i.amount.unit),
                sourceRefs: ['plan:$id:day:${item.dayOfWeek}:item:${item.id}'],
              ),
        ];
        ingredients.addAll(part);
        parts['scheduled-plan:$id:item:${item.id}'] = part;
        continue;
      }
      final recipe = (catalog ?? mealCatalog)
          .where((m) => m.id == portion.sourceId)
          .firstOrNull;
      // A known recipe id and serving basis are required. Names/nutrition alone
      // cannot establish ingredient composition or raw/cooked conversions.
      if (portion.sourceType != 'recipe' ||
          recipe == null ||
          recipe.ingredients.isEmpty ||
          portion.unit != 'serving' ||
          portion.referenceUnit != 'serving' ||
          portion.referenceQuantity != 1 ||
          !portion.quantity.isFinite ||
          portion.quantity <= 0) {
        skipped++;
        continue;
      }
      final part = _ingredients(
        recipe,
        portion.quantity,
        'plan:$id:day:${item.dayOfWeek}:item:${item.id}',
      );
      ingredients.addAll(part);
      parts['scheduled-plan:$id:item:${item.id}'] = part;
    }
    return GroceryPlanSnapshot(
      'plan:$id',
      name,
      ingredients,
      skippedMeals: skipped,
      sourceContributions: parts,
    );
  }
  static GroceryItem _sourceIngredient(
    RecipeIngredient item,
    double scale,
    String ref,
  ) {
    final identity =
        verifiedBackendLibraryId(item.ingredientId, item.name) ??
        item.ingredientId;
    return GroceryItem(
      id: identity!,
      ingredientId: identity,
      catalogId: item.catalogId,
      name: item.name,
      category: item.category,
      amount: GroceryAmount(item.amount.value * scale, item.amount.unit),
      preciseRecipeAmount: true,
      sourceRefs: ['$ref:ingredient:${item.ingredientId}'],
    );
  }

  static List<GroceryItem> _ingredients(Meal meal, double scale, String ref) =>
      [
        if (meal.sourceIngredients case final source?)
          for (final item in source) _sourceIngredient(item, scale, ref)
        else
          for (final i in meal.ingredients)
            GroceryItem(
              id: i.ingredient.id,
              ingredientId: i.ingredient.id,
              name: i.ingredient.name,
              category: i.ingredient.category,
              quantities: [
                IngredientQuantity(i.quantity.amount * scale, i.quantity.unit),
              ],
              amount: GroceryAmount.ingredient(
                IngredientQuantity(i.quantity.amount * scale, i.quantity.unit),
              ),
              sourceRefs: [ref],
            ),
      ];
}

/// Stable recipe identity first; exact normalized name only when no id exists.
/// Dimension is part of the key, so incompatible quantities stay separate.
List<GroceryItem> aggregateGroceryIngredients(Iterable<GroceryItem> input) {
  final result = <String, GroceryItem>{};
  for (final item in input) {
    final amount = item.amount;
    if (amount == null) continue;
    final identity =
        item.ingredientId ??
        (item.catalogId != null
            ? 'catalog:${item.catalogId}'
            : 'name:${normalizeGroceryName(item.name)}');
    final key = 'ingredient:$identity:${amount.unit.dimension}';
    final previous = result[key];
    result[key] = GroceryItem(
      id: key,
      ingredientId: item.ingredientId,
      catalogId: item.catalogId,
      name: item.name,
      category: item.category,
      quantities: [...?previous?.quantities, ...item.quantities],
      amount: previous == null
          ? amount
          : item.preciseRecipeAmount
          ? amount.plus(previous.amount!)!
          : previous.amount!.plus(amount)!,
      preciseRecipeAmount:
          item.preciseRecipeAmount || previous?.preciseRecipeAmount == true,
      sourceRefs: {...?previous?.sourceRefs, ...item.sourceRefs}.toList(),
    );
  }
  return result.values.toList();
}

String normalizeGroceryName(String name) =>
    name.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

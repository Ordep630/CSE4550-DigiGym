import 'package:digigym_backend_client/digigym_backend_client.dart';

import 'grocery_amount.dart';
import 'meal.dart';

const unknownMealNutrition = 'digigym:planned-nutrition-unknown:v1';
bool hasKnownMealCalories(FoodPortion portion) =>
    portion.description != unknownMealNutrition;

/// A cooking requirement, independent of a user's grocery purchase preference.
class RecipeIngredient {
  final String name;
  final GroceryCategory category;
  final GroceryAmount amount;
  final String? catalogId;
  final String? ingredientId;
  const RecipeIngredient({
    required this.name,
    required this.category,
    required this.amount,
    this.catalogId,
    this.ingredientId,
  });
  Map<String, dynamic> toJson() => {
    'name': name,
    'category': category.name,
    'amount': amount.toJson(),
    'catalogId': catalogId,
    'ingredientId': ingredientId,
  };
  factory RecipeIngredient.fromJson(Map<String, dynamic> j) => RecipeIngredient(
    name: j['name'] as String,
    category: GroceryCategory.values.byName(j['category'] as String),
    amount: GroceryAmount.fromJson(
      Map<String, dynamic>.from(j['amount'] as Map),
    ),
    catalogId: j['catalogId'] as String?,
    ingredientId: j['ingredientId'] as String?,
  );
}

/// Immutable local recipe snapshot referenced by the existing backend portion.
/// Later edits create a new snapshot so other scheduled occurrences are intact.
class CustomMealRecipe {
  final String id;
  final String name;
  final FoodPortion portion;
  final List<RecipeIngredient> ingredients;
  CustomMealRecipe({
    required this.id,
    required this.name,
    required this.portion,
    required Iterable<RecipeIngredient> ingredients,
  }) : ingredients = List.unmodifiable(ingredients);
  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'portion': portion.toJson(),
    'ingredients': ingredients.map((i) => i.toJson()).toList(),
  };
  factory CustomMealRecipe.fromJson(Map<String, dynamic> j) => CustomMealRecipe(
    id: j['id'] as String,
    name: j['name'] as String,
    portion: FoodPortion.fromJson(
      Map<String, dynamic>.from(j['portion'] as Map),
    ),
    ingredients: [
      for (final i in j['ingredients'] as List)
        RecipeIngredient.fromJson(Map<String, dynamic>.from(i as Map)),
    ],
  );
}

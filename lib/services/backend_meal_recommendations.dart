import 'package:digigym_backend_client/digigym_backend_client.dart' as backend;

import '../data/backend_meal_ingredients.dart';
import '../data/grocery_catalog.dart';
import '../data/meal_data.dart';
import '../models/grocery_amount.dart';
import '../models/meal.dart';
import '../models/meal_recipe.dart';
import '../models/user_profile.dart';

/// Discovery only. Never replaces the local top three or scheduling catalogue.
List<Meal> additionalBackendMeals(
  Iterable<backend.MealOption> options,
  UserProfile user,
) {
  final ids = mealCatalog.map((meal) => meal.id).toSet();
  String normalize(String value) =>
      value.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
  final names = mealCatalog.map((meal) => normalize(meal.name)).toSet();
  final diet = user.dietaryPreference == 'No Restrictions'
      ? 'No Preference'
      : user.dietaryPreference;
  final result = <Meal>[];
  for (final option in options) {
    if (ids.contains(option.id) || names.contains(normalize(option.name))) {
      continue;
    }
    try {
      final meal = backendRecipeMeal(option);
      if (!meal.supportedGoals.contains(user.fitnessGoal) ||
          !meal.compatibleDiets.contains(diet)) {
        continue;
      }
      ids.add(meal.id);
      names.add(normalize(meal.name));
      result.add(meal);
    } on FormatException {
      // Invalid or incomplete additions cannot take down working local meals.
    }
  }
  return List.unmodifiable(result);
}

Meal backendRecipeMeal(backend.MealOption option) {
  final expected = backendRecipeIngredientIds[option.id];
  final actual = option.ingredients.map((item) => item.id).toSet();
  if (expected == null ||
      actual.length != option.ingredients.length ||
      actual.length != expected.length ||
      !actual.containsAll(expected) ||
      option.name.trim().isEmpty ||
      option.serving.trim().isEmpty ||
      option.calories <= 0 ||
      [
        option.proteinGrams,
        option.carbohydrateGrams,
        option.fatGrams,
      ].any((v) => v < 0)) {
    throw const FormatException('Unsupported backend recipe snapshot');
  }
  return Meal(
    id: option.id,
    name: option.name,
    description: option.description,
    serving: option.serving,
    ingredients: const [],
    sourceIngredients: [
      for (final item in option.ingredients) _ingredient(item),
    ],
    supportedGoals: option.supportedGoals
        .map(
          (goal) => switch (goal) {
            backend.FitnessGoal.loseWeight => 'Lose Weight',
            backend.FitnessGoal.maintainWeight => 'Maintain Weight',
            backend.FitnessGoal.buildMuscle => 'Build Muscle',
            backend.FitnessGoal.gainWeight => 'Gain Weight',
          },
        )
        .toSet(),
    providedCompatibleDiets: option.compatibleDiets.toSet(),
    providedNutrition: MealNutrition(
      option.calories.toDouble(),
      option.proteinGrams.toDouble(),
      option.carbohydrateGrams.toDouble(),
      option.fatGrams.toDouble(),
    ),
  );
}

RecipeIngredient _ingredient(backend.MealIngredientOption item) {
  final metadata = backendMealIngredients[item.id];
  if (metadata == null ||
      metadata.name != item.name ||
      !item.amount.isFinite ||
      item.amount <= 0 ||
      item.amount > 1000000 ||
      (item.unit != backend.IngredientUnit.gram &&
          item.unit != backend.IngredientUnit.milliliter)) {
    throw const FormatException('Unsupported backend ingredient snapshot');
  }
  return RecipeIngredient(
    ingredientId: item.id,
    name: item.name,
    category: metadata.category,
    catalogId: groceryLibraryForIngredient(metadata.libraryId)?.id,
    amount: GroceryAmount(
      item.amount,
      item.unit == backend.IngredientUnit.gram
          ? GroceryUnit.gram
          : GroceryUnit.milliliter,
    ),
  );
}

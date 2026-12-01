import 'package:digigym_backend_client/digigym_backend_client.dart' as backend;

import 'meal.dart';

/// The server currently omits ingredient category and nutrient density.
/// Require an explicit, trusted catalogue instead of inventing Pantry/zero data.
/// This adapter is not used to replace the working local recommendations.
Meal mealFromOption(
  backend.MealOption option, {
  required Map<String, FoodIngredient> ingredientCatalog,
}) {
  return Meal(
    id: option.id,
    name: option.name,
    description: option.description,
    serving: option.serving,
    ingredients: option.ingredients.map((item) {
      final ingredient = ingredientCatalog[item.id];
      if (ingredient == null) {
        throw FormatException('Missing ingredient metadata: ${item.id}');
      }
      if (!item.amount.isFinite || item.amount <= 0) {
        throw FormatException('Unsupported ingredient quantity: ${item.id}');
      }
      final quantity = IngredientQuantity(
        item.amount,
        _ingredientUnitFromBackend(item.unit),
      );
      if (quantity.baseUnit != IngredientUnit.gram) {
        throw FormatException('Unsupported ingredient quantity: ${item.id}');
      }
      return MealIngredient(ingredient, quantity);
    }).toList(),
    supportedGoals: option.supportedGoals.map(_fitnessGoalLabel).toSet(),
    providedNutrition: MealNutrition(
      option.calories.toDouble(),
      option.proteinGrams.toDouble(),
      option.carbohydrateGrams.toDouble(),
      option.fatGrams.toDouble(),
    ),
    providedCompatibleDiets: option.compatibleDiets.toSet(),
  );
}

IngredientUnit _ingredientUnitFromBackend(backend.IngredientUnit unit) {
  return switch (unit) {
    backend.IngredientUnit.gram => IngredientUnit.gram,
    backend.IngredientUnit.kilogram => IngredientUnit.kilogram,
    backend.IngredientUnit.milliliter => IngredientUnit.milliliter,
    backend.IngredientUnit.liter => IngredientUnit.liter,
    backend.IngredientUnit.item => IngredientUnit.item,
    backend.IngredientUnit.ounce => IngredientUnit.ounce,
    backend.IngredientUnit.fluidOunce => IngredientUnit.fluidOunce,
  };
}

String _fitnessGoalLabel(backend.FitnessGoal goal) {
  return switch (goal) {
    backend.FitnessGoal.loseWeight => 'Lose Weight',
    backend.FitnessGoal.maintainWeight => 'Maintain Weight',
    backend.FitnessGoal.buildMuscle => 'Build Muscle',
    backend.FitnessGoal.gainWeight => 'Gain Weight',
  };
}

import 'package:digigym/data/meal_data.dart';
import 'package:digigym/models/meal.dart';
import 'package:digigym/models/meal_option_mapping.dart';
import 'package:digigym_backend_client/digigym_backend_client.dart' as backend;
import 'package:flutter_test/flutter_test.dart';

void main() {
  final known = {
    for (final meal in mealCatalog)
      for (final item in meal.ingredients) item.ingredient.id: item.ingredient,
  };
  backend.MealOption option({
    String ingredient = 'chicken-cooked',
    double amount = 150,
    backend.IngredientUnit unit = backend.IngredientUnit.gram,
  }) => backend.MealOption(
    id: 'server-meal',
    name: 'Server meal',
    description: 'Recipe',
    serving: '1 bowl',
    supportedGoals: [backend.FitnessGoal.buildMuscle],
    compatibleDiets: ['High Protein'],
    ingredients: [
      backend.MealIngredientOption(
        id: ingredient,
        name: ingredient,
        amount: amount,
        unit: unit,
      ),
    ],
    calories: 590,
    proteinGrams: 56,
    carbohydrateGrams: 63,
    fatGrams: 15,
  );
  test(
    'server totals retain known ingredient nutrition and grocery category',
    () {
      final meal = mealFromOption(option(), ingredientCatalog: known);
      expect(meal.calories, 590);
      expect(meal.proteinGrams, 56);
      expect(
        meal.ingredients.single.ingredient.category,
        GroceryCategory.protein,
      );
      expect(meal.ingredients.single.nutrition.calories, greaterThan(0));
      expect(meal.vegan, isFalse);
    },
  );
  test(
    'missing ingredient metadata is explicit rather than Pantry/zero nutrition',
    () {
      expect(
        () => mealFromOption(
          option(ingredient: 'unknown'),
          ingredientCatalog: known,
        ),
        throwsFormatException,
      );
    },
  );
  test(
    'volume requires density metadata instead of treating milliliters as grams',
    () {
      expect(
        () => mealFromOption(
          option(unit: backend.IngredientUnit.milliliter),
          ingredientCatalog: known,
        ),
        throwsFormatException,
      );
    },
  );
  test('invalid server quantities are rejected in release builds too', () {
    for (final amount in [0.0, -1.0, double.infinity]) {
      expect(
        () => mealFromOption(option(amount: amount), ingredientCatalog: known),
        throwsFormatException,
      );
    }
  });
}

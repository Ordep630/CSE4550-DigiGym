import '../models/grocery_amount.dart';
import '../models/grocery_item.dart';
import '../models/meal.dart';
import 'grocery_catalog.dart';
import 'meal_data.dart';

/// Version-2 library additions only. Reuse known catalog identities and retain
/// preparation-specific ingredients separately from raw/dry products. The first
/// recipe occurrence supplies a useful one-serving preference, not a purchase
/// conversion or the combined requirements of every recommendation.
/// Bump the controller's catalog version when adding future default ingredients.
final recommendedGroceryDefaults = _recommendedDefaults();

List<GroceryItem> _recommendedDefaults() {
  final ingredients = <String, MealIngredient>{};
  for (final meal in mealCatalog) {
    for (final item in meal.ingredients) {
      if (groceryLibraryForIngredient(item.ingredient.id) == null) {
        ingredients.putIfAbsent(item.ingredient.id, () => item);
      }
    }
  }
  return List.unmodifiable(
    ingredients.values.map(
      (item) => GroceryItem(
        id: 'recommended:${item.ingredient.id}',
        ingredientId: item.ingredient.id,
        name: item.ingredient.name,
        category: item.ingredient.category,
        quantities: [item.quantity],
        amount: GroceryAmount(
          item.quantity.amount,
          switch (item.quantity.unit) {
            IngredientUnit.gram => GroceryUnit.gram,
            IngredientUnit.kilogram => GroceryUnit.kilogram,
            IngredientUnit.milliliter => GroceryUnit.milliliter,
            IngredientUnit.liter => GroceryUnit.liter,
            IngredientUnit.item => GroceryUnit.count,
            IngredientUnit.ounce => GroceryUnit.ounce,
            IngredientUnit.fluidOunce => GroceryUnit.fluidOunce,
          },
        ),
      ),
    ),
  );
}

import '../models/grocery_amount.dart';
import '../models/grocery_item.dart';
import 'backend_meal_ingredients.dart';

/// Version-3 library additions. Quantities retain the first backend serving's
/// original g/mL basis as a purchase preference, without nutrient conversions.
final genesisGroceryDefaults = List<GroceryItem>.unmodifiable([
  for (final (id, value, unit) in const [
    ('tofu-bowl-edamame', 75.0, GroceryUnit.gram),
    ('tofu-bowl-rice', 150.0, GroceryUnit.gram),
    ('tofu-bowl-vegetables', 100.0, GroceryUnit.gram),
    ('med-salad-onion', 20.0, GroceryUnit.gram),
    ('med-salad-lemon', 10.0, GroceryUnit.milliliter),
    ('teriyaki-snap-peas', 50.0, GroceryUnit.gram),
    ('teriyaki-sauce', 20.0, GroceryUnit.milliliter),
    ('strawberry-salad-feta', 40.0, GroceryUnit.gram),
    ('strawberry-salad-walnuts', 15.0, GroceryUnit.gram),
    ('strawberry-salad-dressing', 15.0, GroceryUnit.milliliter),
    ('salmon-plate-asparagus', 100.0, GroceryUnit.gram),
    ('lemon-chicken-sweet-potato', 150.0, GroceryUnit.gram),
  ])
    GroceryItem(
      id: 'genesis-default:$id',
      ingredientId: id,
      name: backendMealIngredients[id]!.name,
      category: backendMealIngredients[id]!.category,
      amount: GroceryAmount(value, unit),
    ),
]);

/// Verified same-food references, used only for personal-library matching.
/// Recipe snapshots and Shopping List contributions retain their original IDs.
String? genesisLibraryIngredientId(String? id) => switch (id) {
  'teriyaki-brown-rice' || 'salmon-plate-rice' => 'tofu-bowl-rice',
  'salmon-plate-lemon' || 'lemon-chicken-lemon' => 'med-salad-lemon',
  _ => id,
};

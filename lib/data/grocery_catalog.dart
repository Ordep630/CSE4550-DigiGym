import '../models/meal.dart';
import '../models/grocery_amount.dart';

/// Purchase defaults only; never ingredient densities or dietary approval.
class GroceryCatalogEntry {
  final String id;
  final String name;
  final GroceryCategory category;
  final double quantity;
  final GroceryUnit unit;
  const GroceryCatalogEntry(
    this.id,
    this.name,
    this.category,
    this.quantity,
    this.unit,
  );
  GroceryAmount get amount => GroceryAmount(quantity, unit);
}

const groceryCatalog = <GroceryCatalogEntry>[
  GroceryCatalogEntry(
    'bananas',
    'Bananas',
    GroceryCategory.produce,
    3,
    GroceryUnit.whole,
  ),
  GroceryCatalogEntry(
    'apples',
    'Apples',
    GroceryCategory.produce,
    4,
    GroceryUnit.whole,
  ),
  GroceryCatalogEntry(
    'oranges',
    'Oranges',
    GroceryCategory.produce,
    4,
    GroceryUnit.whole,
  ),
  GroceryCatalogEntry(
    'strawberries',
    'Strawberries',
    GroceryCategory.produce,
    1,
    GroceryUnit.pound,
  ),
  GroceryCatalogEntry(
    'blueberries',
    'Blueberries',
    GroceryCategory.produce,
    8,
    GroceryUnit.ounce,
  ),
  GroceryCatalogEntry(
    'avocados',
    'Avocados',
    GroceryCategory.produce,
    2,
    GroceryUnit.whole,
  ),
  GroceryCatalogEntry(
    'broccoli',
    'Broccoli',
    GroceryCategory.produce,
    1,
    GroceryUnit.pound,
  ),
  GroceryCatalogEntry(
    'spinach',
    'Spinach',
    GroceryCategory.produce,
    8,
    GroceryUnit.ounce,
  ),
  GroceryCatalogEntry(
    'lettuce',
    'Lettuce',
    GroceryCategory.produce,
    1,
    GroceryUnit.whole,
  ),
  GroceryCatalogEntry(
    'tomatoes',
    'Tomatoes',
    GroceryCategory.produce,
    4,
    GroceryUnit.whole,
  ),
  GroceryCatalogEntry(
    'onions',
    'Onions',
    GroceryCategory.produce,
    2,
    GroceryUnit.whole,
  ),
  GroceryCatalogEntry(
    'garlic',
    'Garlic',
    GroceryCategory.produce,
    1,
    GroceryUnit.whole,
  ),
  GroceryCatalogEntry(
    'potatoes',
    'Potatoes',
    GroceryCategory.produce,
    3,
    GroceryUnit.pound,
  ),
  GroceryCatalogEntry(
    'sweet-potatoes',
    'Sweet potatoes',
    GroceryCategory.produce,
    3,
    GroceryUnit.whole,
  ),
  GroceryCatalogEntry(
    'carrots',
    'Carrots',
    GroceryCategory.produce,
    1,
    GroceryUnit.pound,
  ),
  GroceryCatalogEntry(
    'bell-peppers',
    'Bell peppers',
    GroceryCategory.produce,
    3,
    GroceryUnit.whole,
  ),
  GroceryCatalogEntry(
    'cucumbers',
    'Cucumbers',
    GroceryCategory.produce,
    2,
    GroceryUnit.whole,
  ),
  GroceryCatalogEntry(
    'mushrooms',
    'Mushrooms',
    GroceryCategory.produce,
    8,
    GroceryUnit.ounce,
  ),
  GroceryCatalogEntry(
    'lemons',
    'Lemons',
    GroceryCategory.produce,
    2,
    GroceryUnit.whole,
  ),
  GroceryCatalogEntry(
    'limes',
    'Limes',
    GroceryCategory.produce,
    2,
    GroceryUnit.whole,
  ),
  GroceryCatalogEntry(
    'mixed-berries',
    'Mixed berries',
    GroceryCategory.produce,
    1,
    GroceryUnit.pound,
  ),
  GroceryCatalogEntry(
    'cabbage',
    'Cabbage',
    GroceryCategory.produce,
    1,
    GroceryUnit.whole,
  ),
  GroceryCatalogEntry(
    'chicken-breast',
    'Chicken breast (raw)',
    GroceryCategory.protein,
    1,
    GroceryUnit.pound,
  ),
  GroceryCatalogEntry(
    'chicken-thighs',
    'Chicken thighs (raw)',
    GroceryCategory.protein,
    1,
    GroceryUnit.pound,
  ),
  GroceryCatalogEntry(
    'ground-beef',
    'Ground beef (raw)',
    GroceryCategory.protein,
    1,
    GroceryUnit.pound,
  ),
  GroceryCatalogEntry(
    'ground-turkey',
    'Ground turkey (raw)',
    GroceryCategory.protein,
    1,
    GroceryUnit.pound,
  ),
  GroceryCatalogEntry(
    'turkey-breast',
    'Turkey breast (raw)',
    GroceryCategory.protein,
    1,
    GroceryUnit.pound,
  ),
  GroceryCatalogEntry(
    'salmon',
    'Salmon (raw)',
    GroceryCategory.protein,
    1,
    GroceryUnit.pound,
  ),
  GroceryCatalogEntry(
    'tuna',
    'Tuna',
    GroceryCategory.protein,
    8,
    GroceryUnit.ounce,
  ),
  GroceryCatalogEntry(
    'shrimp',
    'Shrimp (raw)',
    GroceryCategory.protein,
    1,
    GroceryUnit.pound,
  ),
  GroceryCatalogEntry(
    'tofu',
    'Tofu',
    GroceryCategory.protein,
    14,
    GroceryUnit.ounce,
  ),
  GroceryCatalogEntry(
    'tempeh',
    'Tempeh',
    GroceryCategory.protein,
    8,
    GroceryUnit.ounce,
  ),
  GroceryCatalogEntry(
    'black-beans',
    'Black beans (dry)',
    GroceryCategory.protein,
    1,
    GroceryUnit.pound,
  ),
  GroceryCatalogEntry(
    'chickpeas',
    'Chickpeas (dry)',
    GroceryCategory.protein,
    1,
    GroceryUnit.pound,
  ),
  GroceryCatalogEntry(
    'lentils',
    'Lentils (dry)',
    GroceryCategory.protein,
    1,
    GroceryUnit.pound,
  ),
  GroceryCatalogEntry(
    'chicken-cooked',
    'Chicken breast (cooked)',
    GroceryCategory.protein,
    1,
    GroceryUnit.pound,
  ),
  GroceryCatalogEntry(
    'eggs',
    'Eggs',
    GroceryCategory.dairyAndEggs,
    12,
    GroceryUnit.count,
  ),
  GroceryCatalogEntry(
    'whole-milk',
    'Whole milk',
    GroceryCategory.dairyAndEggs,
    1,
    GroceryUnit.gallon,
  ),
  GroceryCatalogEntry(
    'low-fat-milk',
    'Low-fat milk',
    GroceryCategory.dairyAndEggs,
    1,
    GroceryUnit.gallon,
  ),
  GroceryCatalogEntry(
    'almond-milk',
    'Almond milk',
    GroceryCategory.dairyAndEggs,
    1,
    GroceryUnit.quart,
  ),
  GroceryCatalogEntry(
    'greek-yogurt',
    'Greek yogurt',
    GroceryCategory.dairyAndEggs,
    16,
    GroceryUnit.ounce,
  ),
  GroceryCatalogEntry(
    'yogurt',
    'Regular yogurt',
    GroceryCategory.dairyAndEggs,
    16,
    GroceryUnit.ounce,
  ),
  GroceryCatalogEntry(
    'cheddar',
    'Cheddar cheese',
    GroceryCategory.dairyAndEggs,
    8,
    GroceryUnit.ounce,
  ),
  GroceryCatalogEntry(
    'mozzarella',
    'Mozzarella',
    GroceryCategory.dairyAndEggs,
    8,
    GroceryUnit.ounce,
  ),
  GroceryCatalogEntry(
    'parmesan',
    'Parmesan',
    GroceryCategory.dairyAndEggs,
    4,
    GroceryUnit.ounce,
  ),
  GroceryCatalogEntry(
    'cottage-cheese',
    'Cottage cheese',
    GroceryCategory.dairyAndEggs,
    16,
    GroceryUnit.ounce,
  ),
  GroceryCatalogEntry(
    'butter',
    'Butter',
    GroceryCategory.dairyAndEggs,
    8,
    GroceryUnit.ounce,
  ),
  GroceryCatalogEntry(
    'white-rice',
    'White rice (dry)',
    GroceryCategory.grains,
    1,
    GroceryUnit.pound,
  ),
  GroceryCatalogEntry(
    'brown-rice',
    'Brown rice (dry)',
    GroceryCategory.grains,
    1,
    GroceryUnit.pound,
  ),
  GroceryCatalogEntry(
    'oats',
    'Oats (dry)',
    GroceryCategory.grains,
    1,
    GroceryUnit.pound,
  ),
  GroceryCatalogEntry(
    'quinoa',
    'Quinoa (dry)',
    GroceryCategory.grains,
    1,
    GroceryUnit.pound,
  ),
  GroceryCatalogEntry(
    'pasta',
    'Pasta (dry)',
    GroceryCategory.grains,
    1,
    GroceryUnit.pound,
  ),
  GroceryCatalogEntry(
    'whole-wheat-bread',
    'Whole-wheat bread',
    GroceryCategory.grains,
    16,
    GroceryUnit.ounce,
  ),
  GroceryCatalogEntry(
    'white-bread',
    'White bread',
    GroceryCategory.grains,
    16,
    GroceryUnit.ounce,
  ),
  GroceryCatalogEntry(
    'tortillas',
    'Tortillas',
    GroceryCategory.grains,
    8,
    GroceryUnit.count,
  ),
  GroceryCatalogEntry(
    'bagels',
    'Bagels',
    GroceryCategory.grains,
    6,
    GroceryUnit.count,
  ),
  GroceryCatalogEntry(
    'cereal',
    'Cereal',
    GroceryCategory.grains,
    12,
    GroceryUnit.ounce,
  ),
  GroceryCatalogEntry(
    'rice-cooked',
    'Rice (cooked)',
    GroceryCategory.grains,
    1,
    GroceryUnit.pound,
  ),
  GroceryCatalogEntry(
    'olive-oil',
    'Olive oil',
    GroceryCategory.pantry,
    16,
    GroceryUnit.fluidOunce,
  ),
  GroceryCatalogEntry(
    'vegetable-oil',
    'Vegetable oil',
    GroceryCategory.pantry,
    16,
    GroceryUnit.fluidOunce,
  ),
  GroceryCatalogEntry(
    'peanut-butter',
    'Peanut butter',
    GroceryCategory.pantry,
    16,
    GroceryUnit.ounce,
  ),
  GroceryCatalogEntry(
    'almond-butter',
    'Almond butter',
    GroceryCategory.pantry,
    12,
    GroceryUnit.ounce,
  ),
  GroceryCatalogEntry(
    'flour',
    'Flour',
    GroceryCategory.pantry,
    2,
    GroceryUnit.pound,
  ),
  GroceryCatalogEntry(
    'sugar',
    'Sugar',
    GroceryCategory.pantry,
    2,
    GroceryUnit.pound,
  ),
  GroceryCatalogEntry(
    'honey',
    'Honey',
    GroceryCategory.pantry,
    12,
    GroceryUnit.ounce,
  ),
  GroceryCatalogEntry(
    'salt',
    'Salt',
    GroceryCategory.pantry,
    8,
    GroceryUnit.ounce,
  ),
  GroceryCatalogEntry(
    'black-pepper',
    'Black pepper',
    GroceryCategory.pantry,
    2,
    GroceryUnit.ounce,
  ),
  GroceryCatalogEntry(
    'canned-tomatoes',
    'Canned tomatoes',
    GroceryCategory.pantry,
    1,
    GroceryUnit.can,
  ),
  GroceryCatalogEntry(
    'tomato-sauce',
    'Tomato sauce',
    GroceryCategory.pantry,
    15,
    GroceryUnit.ounce,
  ),
  GroceryCatalogEntry(
    'chicken-broth',
    'Chicken broth',
    GroceryCategory.pantry,
    1,
    GroceryUnit.quart,
  ),
  GroceryCatalogEntry(
    'mixed-nuts',
    'Mixed nuts',
    GroceryCategory.pantry,
    8,
    GroceryUnit.ounce,
  ),
  GroceryCatalogEntry(
    'soy-sauce',
    'Soy sauce',
    GroceryCategory.pantry,
    8,
    GroceryUnit.fluidOunce,
  ),
  GroceryCatalogEntry(
    'vinegar',
    'Vinegar',
    GroceryCategory.pantry,
    16,
    GroceryUnit.fluidOunce,
  ),
  GroceryCatalogEntry(
    'baking-powder',
    'Baking powder',
    GroceryCategory.pantry,
    4,
    GroceryUnit.ounce,
  ),
  GroceryCatalogEntry(
    'cinnamon',
    'Cinnamon',
    GroceryCategory.pantry,
    2,
    GroceryUnit.ounce,
  ),
  GroceryCatalogEntry(
    'raisins',
    'Raisins',
    GroceryCategory.pantry,
    8,
    GroceryUnit.ounce,
  ),
  GroceryCatalogEntry(
    'frozen-broccoli',
    'Frozen broccoli',
    GroceryCategory.frozen,
    1,
    GroceryUnit.pound,
  ),
  GroceryCatalogEntry(
    'frozen-vegetables',
    'Frozen mixed vegetables',
    GroceryCategory.frozen,
    1,
    GroceryUnit.pound,
  ),
  GroceryCatalogEntry(
    'frozen-berries',
    'Frozen berries',
    GroceryCategory.frozen,
    1,
    GroceryUnit.pound,
  ),
  GroceryCatalogEntry(
    'frozen-spinach',
    'Frozen spinach',
    GroceryCategory.frozen,
    10,
    GroceryUnit.ounce,
  ),
  GroceryCatalogEntry(
    'frozen-chicken',
    'Frozen chicken (raw)',
    GroceryCategory.frozen,
    2,
    GroceryUnit.pound,
  ),
  GroceryCatalogEntry(
    'frozen-fruit',
    'Frozen fruit',
    GroceryCategory.frozen,
    1,
    GroceryUnit.pound,
  ),
  GroceryCatalogEntry(
    'water',
    'Bottled water',
    GroceryCategory.beverages,
    1,
    GroceryUnit.liter,
  ),
  GroceryCatalogEntry(
    'coffee',
    'Coffee',
    GroceryCategory.beverages,
    12,
    GroceryUnit.ounce,
  ),
  GroceryCatalogEntry(
    'tea',
    'Tea bags',
    GroceryCategory.beverages,
    20,
    GroceryUnit.count,
  ),
  GroceryCatalogEntry(
    'orange-juice',
    'Orange juice',
    GroceryCategory.beverages,
    1,
    GroceryUnit.quart,
  ),
  GroceryCatalogEntry(
    'apple-juice',
    'Apple juice',
    GroceryCategory.beverages,
    1,
    GroceryUnit.quart,
  ),
  GroceryCatalogEntry(
    'sparkling-water',
    'Sparkling water',
    GroceryCategory.beverages,
    1,
    GroceryUnit.liter,
  ),
  GroceryCatalogEntry(
    'oat-milk',
    'Oat milk',
    GroceryCategory.beverages,
    1,
    GroceryUnit.quart,
  ),
  GroceryCatalogEntry(
    'coconut-water',
    'Coconut water',
    GroceryCategory.beverages,
    1,
    GroceryUnit.liter,
  ),
];

/// Explicit product identities only. Preparation-specific foods deliberately
/// stay separate (e.g. cooked chicken/rice never match their raw/dry versions).
const groceryIngredientCatalogIds = <String, String>{
  'avocado': 'avocados',
  'banana': 'bananas',
  'berries': 'mixed-berries',
  'broccoli': 'broccoli',
  'chicken-cooked': 'chicken-cooked',
  'cucumber': 'cucumbers',
  'oats-dry': 'oats',
  'olive-oil': 'olive-oil',
  'rice-cooked': 'rice-cooked',
  'spinach': 'spinach',
  'tomato': 'tomatoes',
};

GroceryCatalogEntry? groceryForIngredient(String? ingredientId) {
  final id = groceryIngredientCatalogIds[ingredientId];
  return id == null
      ? null
      : groceryCatalog.where((entry) => entry.id == id).firstOrNull;
}

/// Library identity can also reuse an explicitly identical catalog ID. This
/// does not imply a weight/count conversion or change shopping-size defaults.
GroceryCatalogEntry? groceryLibraryForIngredient(String? ingredientId) =>
    groceryForIngredient(ingredientId) ??
    groceryCatalog.where((entry) => entry.id == ingredientId).firstOrNull;

/// A shopping-size suggestion, not an ingredient yield or density. Only an
/// exact product identity and equal measurement dimensions permit this default.
/// Round the aggregated requirement UP to a multiple of its catalog purchase
/// size; never round each recipe separately or infer cooked/raw or count yields.
GroceryAmount? suggestedGroceryPurchase(
  String? ingredientId,
  GroceryAmount requirement,
) {
  final entry = groceryForIngredient(ingredientId);
  if (entry == null || entry.unit.dimension != requirement.unit.dimension) {
    return null;
  }
  final multiples = (requirement.baseValue / entry.amount.baseValue).ceil();
  final value = entry.quantity * multiples;
  if (value > 1000000) return null;
  return GroceryAmount(value, entry.unit);
}

List<GroceryCatalogEntry> searchGroceries(
  String query, {
  GroceryCategory? category,
}) {
  final words = query.trim().toLowerCase().split(RegExp(r'\s+'));
  return groceryCatalog
      .where(
        (e) =>
            (category == null || e.category == category) &&
            words.every((word) => e.name.toLowerCase().contains(word)),
      )
      .toList();
}

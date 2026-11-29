import '../models/meal.dart';

/// Reviewed shopping metadata only, never densities, ingredient nutrients or
/// preparation conversions. Unmatched references retain their backend identity.
const backendMealIngredients =
    <String, ({String name, GroceryCategory category, String? libraryId})>{
      "tofu-bowl-tofu": (
        name: "Firm tofu",
        category: GroceryCategory.protein,
        libraryId: "firm-tofu",
      ),
      "tofu-bowl-edamame": (
        name: "Shelled edamame",
        category: GroceryCategory.protein,
        libraryId: null,
      ),
      "tofu-bowl-rice": (
        name: "Brown rice (cooked)",
        category: GroceryCategory.grains,
        libraryId: null,
      ),
      "tofu-bowl-vegetables": (
        name: "Mixed vegetables",
        category: GroceryCategory.produce,
        libraryId: null,
      ),
      "med-salad-chickpeas": (
        name: "Chickpeas (cooked)",
        category: GroceryCategory.protein,
        libraryId: "chickpeas-cooked",
      ),
      "med-salad-cucumber": (
        name: "Cucumber",
        category: GroceryCategory.produce,
        libraryId: "cucumber",
      ),
      "med-salad-tomato": (
        name: "Tomatoes",
        category: GroceryCategory.produce,
        libraryId: "tomato",
      ),
      "med-salad-onion": (
        name: "Red onion",
        category: GroceryCategory.produce,
        libraryId: null,
      ),
      "med-salad-avocado": (
        name: "Avocado",
        category: GroceryCategory.produce,
        libraryId: "avocado",
      ),
      "med-salad-lemon": (
        name: "Lemon juice",
        category: GroceryCategory.pantry,
        libraryId: null,
      ),
      "teriyaki-tofu": (
        name: "Firm tofu",
        category: GroceryCategory.protein,
        libraryId: "firm-tofu",
      ),
      "teriyaki-broccoli": (
        name: "Broccoli",
        category: GroceryCategory.produce,
        libraryId: "broccoli",
      ),
      "teriyaki-carrots": (
        name: "Carrots",
        category: GroceryCategory.produce,
        libraryId: "carrots",
      ),
      "teriyaki-snap-peas": (
        name: "Snap peas",
        category: GroceryCategory.produce,
        libraryId: null,
      ),
      "teriyaki-brown-rice": (
        name: "Brown rice (cooked)",
        category: GroceryCategory.grains,
        libraryId: null,
      ),
      "teriyaki-sauce": (
        name: "Low-sodium teriyaki sauce",
        category: GroceryCategory.pantry,
        libraryId: null,
      ),
      "strawberry-salad-spinach": (
        name: "Fresh spinach",
        category: GroceryCategory.produce,
        libraryId: "spinach",
      ),
      "strawberry-salad-strawberries": (
        name: "Strawberries",
        category: GroceryCategory.produce,
        libraryId: "strawberries",
      ),
      "strawberry-salad-feta": (
        name: "Feta cheese",
        category: GroceryCategory.dairyAndEggs,
        libraryId: null,
      ),
      "strawberry-salad-walnuts": (
        name: "Walnuts",
        category: GroceryCategory.pantry,
        libraryId: null,
      ),
      "strawberry-salad-dressing": (
        name: "Balsamic dressing",
        category: GroceryCategory.pantry,
        libraryId: null,
      ),
      "salmon-plate-salmon": (
        name: "Salmon (cooked)",
        category: GroceryCategory.protein,
        libraryId: "salmon-cooked",
      ),
      "salmon-plate-rice": (
        name: "Brown rice (cooked)",
        category: GroceryCategory.grains,
        libraryId: null,
      ),
      "salmon-plate-asparagus": (
        name: "Asparagus",
        category: GroceryCategory.produce,
        libraryId: null,
      ),
      "salmon-plate-lemon": (
        name: "Lemon juice",
        category: GroceryCategory.pantry,
        libraryId: null,
      ),
      "lemon-chicken-breast": (
        name: "Chicken breast (cooked)",
        category: GroceryCategory.protein,
        libraryId: "chicken-cooked",
      ),
      "lemon-chicken-sweet-potato": (
        name: "Sweet potato (roasted)",
        category: GroceryCategory.produce,
        libraryId: null,
      ),
      "lemon-chicken-broccoli": (
        name: "Broccoli",
        category: GroceryCategory.produce,
        libraryId: "broccoli",
      ),
      "lemon-chicken-lemon": (
        name: "Lemon juice",
        category: GroceryCategory.pantry,
        libraryId: null,
      ),
      "lemon-chicken-garlic": (
        name: "Garlic",
        category: GroceryCategory.produce,
        libraryId: "garlic",
      ),
    };

const backendRecipeIngredientIds = <String, Set<String>>{
  "tofu-edamame-rice": {
    "tofu-bowl-tofu",
    "tofu-bowl-edamame",
    "tofu-bowl-rice",
    "tofu-bowl-vegetables",
  },
  "mediterranean-chickpea-salad": {
    "med-salad-chickpeas",
    "med-salad-cucumber",
    "med-salad-tomato",
    "med-salad-onion",
    "med-salad-avocado",
    "med-salad-lemon",
  },
  "vegan-teriyaki-tofu-stir-fry": {
    "teriyaki-tofu",
    "teriyaki-broccoli",
    "teriyaki-carrots",
    "teriyaki-snap-peas",
    "teriyaki-brown-rice",
    "teriyaki-sauce",
  },
  "spinach-strawberry-feta-salad": {
    "strawberry-salad-spinach",
    "strawberry-salad-strawberries",
    "strawberry-salad-feta",
    "strawberry-salad-walnuts",
    "strawberry-salad-dressing",
  },
  "salmon-brown-rice": {
    "salmon-plate-salmon",
    "salmon-plate-rice",
    "salmon-plate-asparagus",
    "salmon-plate-lemon",
  },
  "lemon-herb-chicken-sweet-potato": {
    "lemon-chicken-breast",
    "lemon-chicken-sweet-potato",
    "lemon-chicken-broccoli",
    "lemon-chicken-lemon",
    "lemon-chicken-garlic",
  },
};

String? verifiedBackendLibraryId(String? id, String name) {
  final entry = backendMealIngredients[id];
  return entry != null && entry.name == name ? entry.libraryId : null;
}

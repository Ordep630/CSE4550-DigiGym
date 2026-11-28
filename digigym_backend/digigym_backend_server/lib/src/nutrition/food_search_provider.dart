import '../generated/protocol.dart';
import 'nutrition_rules.dart';
import 'usda_nutrition_provider.dart';

abstract interface class FoodSearchProvider {
  Future<List<FoodSearchFood>> search(String query);
}

FoodSearchProvider? foodSearchProvider(String? key, {String? ownerId}) {
  final apiKey = usableUsdaApiKey(key);
  return apiKey == null
      ? null
      : UsdaFoodSearch(apiKey: apiKey, ownerId: ownerId);
}

/// Portion-aware projection of the same reference values used by NutritionResult.
class UsdaFoodSearch implements FoodSearchProvider {
  final String apiKey;
  final String? ownerId;
  final UsdaNutritionProvider _provider;
  UsdaFoodSearch({
    required this.apiKey,
    this.ownerId,
    Uri? endpoint,
    Duration timeout = UsdaNutritionProvider.requestTimeout,
  }) : _provider =
           endpoint == null && timeout == UsdaNutritionProvider.requestTimeout
           ? UsdaNutritionProvider.shared
           : UsdaNutritionProvider(endpoint: endpoint, timeout: timeout);

  @override
  Future<List<FoodSearchFood>> search(String query) async => _foods(
    await _provider.search(query: query, apiKey: apiKey, ownerId: ownerId),
  );

  static List<FoodSearchFood> parse(Map<String, dynamic> body) =>
      _foods(UsdaNutritionProvider.parse(body));

  static List<FoodSearchFood> _foods(List<UsdaNutritionFood> foods) =>
      List.unmodifiable([
        for (final food in foods)
          if (food.calories != null) _food(food),
      ]);

  static FoodSearchFood _food(UsdaNutritionFood food) {
    // No household serving weight or missing calories are invented. This is a
    // 100 g reference, and consumed scaling remains in existing portion rules.
    final portion = FoodPortion(
      quantity: 100,
      unit: 'g',
      referenceQuantity: 100,
      referenceUnit: 'g',
      referenceCalories: food.calories!,
      referenceProtein: food.proteinGrams,
      referenceCarbs: food.carbohydrateGrams,
      referenceFat: food.fatGrams,
      sourceId: food.foodId.toString(),
      sourceType: 'USDA',
      description: 'USDA FoodData Central · nutrients per 100 g',
    );
    NutritionRules.totals(portion);
    return FoodSearchFood(name: food.name, portion: portion);
  }
}

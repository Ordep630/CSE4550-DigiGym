import 'package:http/http.dart' as http;

import '../generated/protocol.dart';
import 'usda_nutrition_provider.dart';

/// The team's NutritionResult facade over the shared USDA provider.
class NutritionService {
  final UsdaNutritionProvider _provider;

  NutritionService({http.Client? client})
    : _provider = client == null
          ? UsdaNutritionProvider.shared
          : UsdaNutritionProvider(client: client);

  Future<List<NutritionResult>> searchFoods({
    required String query,
    required String apiKey,
    String? ownerId,
  }) async {
    try {
      final foods = await _provider.search(
        query: query,
        apiKey: apiKey,
        ownerId: ownerId,
      );
      return List.unmodifiable(foods.map(_result));
    } on UsdaProviderUnavailable catch (error) {
      throw StateError(error.message);
    }
  }

  NutritionResult parseFood(Map<String, dynamic> food) =>
      _result(UsdaNutritionProvider.parseFood(food));

  static NutritionResult _result(UsdaNutritionFood food) => NutritionResult(
    foodId: food.foodId,
    name: food.name,
    calories: food.calories,
    proteinGrams: food.proteinGrams,
    carbohydrateGrams: food.carbohydrateGrams,
    fatGrams: food.fatGrams,
  );
}

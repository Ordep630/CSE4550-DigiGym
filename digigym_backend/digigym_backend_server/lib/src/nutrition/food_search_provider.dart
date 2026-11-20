import 'dart:convert';
import 'dart:io';

import '../generated/protocol.dart';
import 'nutrition_rules.dart';

abstract interface class FoodSearchProvider {
  Future<List<FoodSearchFood>> search(String query);
}

FoodSearchProvider? foodSearchProvider(String? key) =>
    key == null || key.trim().isEmpty || key.trim() == 'DEMO_KEY'
    ? null
    : UsdaFoodSearch(apiKey: key.trim());

/// USDA Foundation/SR Legacy nutrients are expressed per 100 g. Do not infer
/// a cup, piece or serving weight when the provider has not supplied one.
class UsdaFoodSearch implements FoodSearchProvider {
  final String apiKey;
  final Uri endpoint;
  final Duration timeout;
  UsdaFoodSearch({
    required this.apiKey,
    Uri? endpoint,
    this.timeout = const Duration(seconds: 6),
  }) : endpoint =
           endpoint ?? Uri.https('api.nal.usda.gov', '/fdc/v1/foods/search');

  @override
  Future<List<FoodSearchFood>> search(String query) async {
    final client = HttpClient()..connectionTimeout = timeout;
    try {
      final request = await client.postUrl(endpoint).timeout(timeout);
      request.headers.set(
        'X-Api-Key',
        apiKey,
      ); // Never embed the key in an app or URL.
      request.headers.contentType = ContentType.json;
      request.write(
        jsonEncode({
          'query': query,
          'pageSize': 15,
          'dataType': ['Foundation', 'SR Legacy'],
        }),
      );
      final response = await request.close().timeout(timeout);
      if (response.statusCode != 200) {
        throw const HttpException('Food provider unavailable.');
      }
      final bytes = <int>[];
      await for (final chunk in response.timeout(timeout)) {
        bytes.addAll(chunk);
        if (bytes.length > 2000000) {
          throw const FormatException('Food response is too large.');
        }
      }
      return parse(jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>);
    } finally {
      client.close(force: true);
    }
  }

  static List<FoodSearchFood> parse(Map<String, dynamic> body) {
    final rows = body['foods'];
    if (rows is! List) throw const FormatException('Invalid food response.');
    final results = <FoodSearchFood>[];
    for (final row in rows.whereType<Map<String, dynamic>>().take(15)) {
      final name = row['description'];
      final id = row['fdcId'];
      if (name is! String || name.trim().isEmpty || id is! num || id <= 0) {
        continue;
      }
      final nutrients = row['foodNutrients'];
      if (nutrients is! List) continue;
      double? nutrient(List<int> identifiers, String unit) {
        for (final id in identifiers) {
          for (final value in nutrients.whereType<Map<String, dynamic>>()) {
            if (value['nutrientId'] != id ||
                '${value['unitName']}'.toLowerCase() != unit) {
              continue;
            }
            final amount = value['value'];
            if (amount is! num || !amount.isFinite || amount < 0) {
              throw const FormatException('Invalid food nutrient.');
            }
            return amount.toDouble();
          }
        }
        return null;
      }

      final calories = nutrient([1008, 2047, 2048], 'kcal');
      if (calories == null) {
        continue; // Never invent calories or derive them from macros.
      }
      final portion = FoodPortion(
        quantity: 100,
        unit: 'g',
        referenceQuantity: 100,
        referenceUnit: 'g',
        referenceCalories: calories,
        referenceProtein: nutrient([1003], 'g'),
        referenceCarbs: nutrient([1005], 'g'),
        referenceFat: nutrient([1004], 'g'),
        sourceId: '$id',
        sourceType: 'USDA',
        description: 'USDA FoodData Central · nutrients per 100 g',
      );
      NutritionRules.totals(portion);
      results.add(
        FoodSearchFood(
          name: name.length > 200 ? name.substring(0, 200) : name,
          portion: portion,
        ),
      );
    }
    return results;
  }
}

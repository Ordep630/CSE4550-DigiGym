import 'dart:convert';

import 'package:http/http.dart' as http;

import '../generated/protocol.dart';

class NutritionService {
  final http.Client _client;

  NutritionService({http.Client? client}) : _client = client ?? http.Client();

  Future<List<NutritionResult>> searchFoods({
    required String query,
    required String apiKey,
  }) async {
    final cleanQuery = query.trim();

    if (cleanQuery.isEmpty) {
      throw ArgumentError.value(query, 'query', 'Food search cannot be empty.');
    }

    if (apiKey.trim().isEmpty) {
      throw StateError('Nutrition API key is unavailable.');
    }

    final uri = Uri.https(
      'api.nal.usda.gov',
      '/fdc/v1/foods/search',
      {
        'query': cleanQuery,
        'api_key': apiKey,
        'pageSize': '10',
      },
    );

    final response = await _client.get(uri);

    if (response.statusCode != 200) {
      throw StateError(
        'Nutrition provider request failed with status '
        '${response.statusCode}.',
      );
    }

    final decoded = jsonDecode(response.body);

    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid nutrition provider response.');
    }

    final foods = decoded['foods'];

    if (foods is! List) {
      throw const FormatException('Invalid nutrition provider response.');
    }

    return List.unmodifiable(
      foods
          .whereType<Map<String, dynamic>>()
          .map(parseFood),
    );
  }

  NutritionResult parseFood(Map<String, dynamic> food) {
    final foodId = food['fdcId'];
    final description = food['description'];

    if (foodId is! int ||
        description is! String ||
        description.trim().isEmpty) {
      throw const FormatException('Invalid USDA food data.');
    }

    final nutrients = food['foodNutrients'];

    return NutritionResult(
      foodId: foodId,
      name: description.trim(),
      calories: _nutrientValue(nutrients, 'Energy'),
      proteinGrams: _nutrientValue(nutrients, 'Protein'),
      carbohydrateGrams: _nutrientValue(
        nutrients,
        'Carbohydrate, by difference',
      ),
      fatGrams: _nutrientValue(nutrients, 'Total lipid (fat)'),
    );
  }

  double? _nutrientValue(Object? nutrients, String nutrientName) {
    if (nutrients is! List) return null;

    for (final nutrient in nutrients) {
      if (nutrient is! Map) continue;

      final name = nutrient['nutrientName'];
      final value = nutrient['value'];

      if (name == nutrientName && value is num) {
        return value.toDouble();
      }
    }

    return null;
  }
}

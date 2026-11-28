import 'dart:convert';

import 'package:http/testing.dart';
import 'package:http/http.dart' as http;
import 'package:digigym_backend_server/src/nutrition/nutrition_service.dart';
import 'package:test/test.dart';

void main() {
  test('maps USDA nutrition values without changing provider data', () {
    final service = NutritionService();

    final result = service.parseFood({
      'fdcId': 123456,
      'description': 'Test Food',
      'foodNutrients': [
        {'nutrientName': 'Energy', 'unitName': 'kcal', 'value': 250},
        {'nutrientName': 'Protein', 'unitName': 'g', 'value': 12.5},
        {
          'nutrientName': 'Carbohydrate, by difference',
          'unitName': 'g',
          'value': 31.2,
        },
        {'nutrientName': 'Total lipid (fat)', 'unitName': 'g', 'value': 8.7},
      ],
    });

    expect(result.foodId, 123456);
    expect(result.name, 'Test Food');
    expect(result.calories, 250);
    expect(result.proteinGrams, 12.5);
    expect(result.carbohydrateGrams, 31.2);
    expect(result.fatGrams, 8.7);
  });

  test('missing USDA nutrients remain unavailable', () {
    final service = NutritionService();

    final result = service.parseFood({
      'fdcId': 123456,
      'description': 'Incomplete Food',
      'foodNutrients': [
        {'nutrientName': 'Energy', 'unitName': 'kcal', 'value': 100},
      ],
    });

    expect(result.foodId, 123456);
    expect(result.calories, 100);
    expect(result.proteinGrams, isNull);
    expect(result.carbohydrateGrams, isNull);
    expect(result.fatGrams, isNull);
  });

  test('invalid USDA food data is rejected', () {
    final service = NutritionService();

    expect(
      () => service.parseFood({'description': 'Missing FDC ID'}),
      throwsFormatException,
    );
  });

  test('search maps nutrition provider response accurately', () async {
    final client = MockClient((request) async {
      expect(request.url.host, 'api.nal.usda.gov');
      expect(request.url.path, '/fdc/v1/foods/search');
      expect(request.method, 'POST');
      expect(request.url.queryParameters.containsKey('api_key'), isFalse);
      expect(
        request.headers.entries
            .singleWhere((e) => e.key.toLowerCase() == 'x-api-key')
            .value,
        'test-key',
      );
      final body = jsonDecode(request.body) as Map;
      expect(body['query'], 'banana');
      expect(body['pageSize'], 15);
      expect(body['dataType'], ['Foundation', 'SR Legacy']);

      return http.Response(
        jsonEncode({
          'foods': [
            {
              'fdcId': 123456,
              'description': 'Banana',
              'foodNutrients': [
                {'nutrientName': 'Energy', 'unitName': 'kcal', 'value': 89},
                {'nutrientName': 'Protein', 'unitName': 'g', 'value': 1.09},
                {
                  'nutrientName': 'Carbohydrate, by difference',
                  'unitName': 'g',
                  'value': 22.84,
                },
                {
                  'nutrientName': 'Total lipid (fat)',
                  'unitName': 'g',
                  'value': 0.33,
                },
              ],
            },
          ],
        }),
        200,
      );
    });

    final service = NutritionService(client: client);

    final results = await service.searchFoods(
      query: 'banana',
      apiKey: 'test-key',
    );

    expect(results, hasLength(1));
    expect(results.single.foodId, 123456);
    expect(results.single.name, 'Banana');
    expect(results.single.calories, 89);
    expect(results.single.proteinGrams, 1.09);
    expect(results.single.carbohydrateGrams, 22.84);
    expect(results.single.fatGrams, 0.33);
  });
  test('search handles unavailable nutrition provider', () async {
    final client = MockClient(
      (_) async => http.Response('Service unavailable', 503),
    );

    final service = NutritionService(client: client);

    expect(
      () => service.searchFoods(query: 'banana', apiKey: 'test-key'),
      throwsStateError,
    );
  });
}

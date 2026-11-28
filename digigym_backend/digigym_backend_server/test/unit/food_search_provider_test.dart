import 'dart:convert';
import 'dart:io';

import 'package:digigym_backend_server/src/nutrition/food_search_provider.dart';
import 'package:test/test.dart';

void main() {
  Map<String, dynamic> fixture() => {
    'foods': [
      {
        'fdcId': 123,
        'description': 'Chicken breast',
        'foodNutrients': [
          {'nutrientId': 1008, 'unitName': 'KCAL', 'value': 165},
          {'nutrientId': 1003, 'unitName': 'G', 'value': 31},
          {'nutrientId': 1004, 'unitName': 'G', 'value': 3.6},
        ],
      },
      {'fdcId': 124, 'description': 'No calorie data', 'foodNutrients': []},
    ],
  };
  test('missing configuration and public demo key disable external lookup', () {
    expect(foodSearchProvider(null), isNull);
    expect(foodSearchProvider(' '), isNull);
    expect(foodSearchProvider('DEMO_KEY'), isNull);
  });
  test(
    'provider preserves per-100g provenance and genuinely unknown nutrients',
    () {
      final food = UsdaFoodSearch.parse(fixture()).single;
      expect(food.portion.referenceCalories, 165);
      expect(food.portion.referenceQuantity, 100);
      expect(food.portion.unit, 'g');
      expect(food.portion.referenceProtein, 31);
      expect(food.portion.referenceCarbs, isNull);
      expect(food.portion.sourceType, 'USDA');
      expect(food.portion.sourceId, '123');
    },
  );
  test('invalid provider values are not changed to zero', () {
    final body = fixture();
    ((body['foods'] as List).first['foodNutrients'] as List).first['value'] =
        -1;
    expect(() => UsdaFoodSearch.parse(body), throwsFormatException);
  });
  test(
    'lookup uses a private header and handles provider throttling',
    () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      var throttled = false;
      server.listen((request) async {
        expect(request.headers.value('X-Api-Key'), 'synthetic-unit-test-key');
        expect(request.uri.queryParameters.containsKey('api_key'), isFalse);
        final body = jsonDecode(await utf8.decoder.bind(request).join());
        expect(body['query'], startsWith('chicken'));
        expect(body['pageSize'], 15);
        request.response.statusCode = throttled ? 429 : 200;
        request.response.write(jsonEncode(fixture()));
        await request.response.close();
      });
      final provider = UsdaFoodSearch(
        apiKey: 'synthetic-unit-test-key',
        endpoint: Uri.parse('http://127.0.0.1:${server.port}/search'),
      );
      expect(await provider.search('chicken'), hasLength(1));
      throttled = true;
      await expectLater(
        provider.search('chicken breast'),
        throwsA(isA<HttpException>()),
      );
    },
  );
}

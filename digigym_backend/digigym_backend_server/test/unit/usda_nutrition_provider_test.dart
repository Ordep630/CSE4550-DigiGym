import 'dart:async';
import 'dart:convert';

import 'package:digigym_backend_server/src/nutrition/usda_nutrition_provider.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

Map<String, dynamic> food({int id = 123}) => {
  'fdcId': id,
  'description': 'Test food',
  'foodNutrients': <Map<String, dynamic>>[
    {'nutrientId': 1008, 'unitName': 'KCAL', 'value': 165},
    {'nutrientId': 1003, 'unitName': 'G', 'value': 31},
    {'nutrientId': 1004, 'unitName': 'G', 'value': 3.6},
  ],
};

http.Response response() => http.Response(
  jsonEncode({
    'foods': [food()],
  }),
  200,
);

void main() {
  test(
    'secret aliases have one deterministic policy without a demo fallback',
    () {
      for (final key in [null, '', '  ', 'DEMO_KEY', ' demo_key ']) {
        expect(usableUsdaApiKey(key), isNull);
      }
      expect(resolveUsdaApiKey((_) => null), isNull);
      expect(
        resolveUsdaApiKey(
          (name) => name == 'nutritionApiKey' ? ' team ' : 'duo',
        ),
        'team',
      );
      expect(
        resolveUsdaApiKey(
          (name) => name == 'nutritionApiKey' ? 'DEMO_KEY' : ' duo ',
        ),
        'duo',
      );
      expect(
        resolveUsdaApiKey(
          (name) => name == 'usdaFoodDataCentralApiKey' ? 'legacy' : null,
        ),
        'legacy',
      );
    },
  );

  test(
    'query validation trims and normalizes but rejects missing or long input',
    () {
      expect(normalizeUsdaQuery('  black   beans  '), 'black beans');
      expect(normalizeUsdaQuery('a'), 'a');
      expect(() => normalizeUsdaQuery('  '), throwsArgumentError);
      expect(() => normalizeUsdaQuery('x' * 101), throwsArgumentError);
    },
  );

  test('per-100g identity and values retain unknown macros without serving guesses', () {
    final row = food()..['servingSize'] = 250;
    final value = UsdaNutritionProvider.parseFood(row);
    expect(value.foodId, 123);
    expect(value.name, 'Test food');
    expect(value.calories, 165);
    expect(value.proteinGrams, 31);
    expect(value.carbohydrateGrams, isNull);
    expect(value.fatGrams, 3.6);
  });

  test('team nutrient-name parsing requires reliable units', () {
    final value = UsdaNutritionProvider.parseFood({
      'fdcId': 456,
      'description': 'Named nutrients',
      'foodNutrients': [
        {'nutrientName': 'Energy', 'unitName': 'kcal', 'value': 100},
        {'nutrientName': 'Protein', 'unitName': 'g', 'value': 5},
        {'nutrientName': 'Carbohydrate, by difference', 'value': 20},
      ],
    });
    expect(value.calories, 100);
    expect(value.proteinGrams, 5);
    expect(value.carbohydrateGrams, isNull);
  });

  test('explicit kJ and milligram units normalize to kcal and grams', () {
    final value = UsdaNutritionProvider.parseFood(
      food()
        ..['foodNutrients'] = [
          {'nutrientId': 1062, 'unitName': 'kJ', 'value': 418.4},
          {'nutrientId': 1003, 'unitName': 'mg', 'value': 1500},
          {'nutrientId': 1004, 'unitName': 'µg', 'value': 1000000},
        ],
    );
    expect(value.calories, closeTo(100, .000001));
    expect(value.proteinGrams, 1.5);
    expect(value.fatGrams, 1);
  });

  test('reported kcal has priority over other energy measurements', () {
    final value = UsdaNutritionProvider.parseFood(
      food()
        ..['foodNutrients'] = [
          {'nutrientId': 1062, 'unitName': 'kJ', 'value': 418.4},
          {'nutrientId': 2047, 'unitName': 'kcal', 'value': 101},
          {'nutrientId': 1008, 'unitName': 'kcal', 'value': 99},
        ],
    );
    expect(value.calories, 99);
  });

  test(
    'macro-only and absent nutrient data remain nullable for the team API',
    () {
      final values = UsdaNutritionProvider.parse({
        'foods': [
          food()
            ..['foodNutrients'] = [
              {'nutrientId': 1003, 'unitName': 'g', 'value': 4},
            ],
          {'fdcId': 124, 'description': 'No reported nutrients'},
        ],
      });
      expect(values.first.calories, isNull);
      expect(values.first.proteinGrams, 4);
      expect(values.last.calories, isNull);
      expect(values.last.proteinGrams, isNull);
    },
  );

  test('IDs must be positive losslessly convertible integers', () {
    for (final id in [null, 0, -1, 1.5, double.nan, 9007199254740992, '123']) {
      expect(
        () => UsdaNutritionProvider.parseFood(food()..['fdcId'] = id),
        throwsFormatException,
      );
    }
    expect(
      UsdaNutritionProvider.parseFood(food(id: 9007199254740991)).foodId
          .toString(),
      '9007199254740991',
    );
    expect(
      UsdaNutritionProvider.parse({
        'foods': [food()..['fdcId'] = 0, food()],
      }),
      hasLength(1),
    );
  });

  test(
    'invalid numeric nutrients and contradictory duplicates are rejected',
    () {
      for (final value in [
        -1,
        double.nan,
        double.infinity,
        100001,
        '12',
        null,
      ]) {
        final row = food();
        ((row['foodNutrients'] as List).first as Map)['value'] = value;
        expect(
          () => UsdaNutritionProvider.parseFood(row),
          throwsFormatException,
        );
      }
      final row = food();
      (row['foodNutrients'] as List).add({
        'nutrientId': 1008,
        'unitName': 'kcal',
        'value': 1,
      });
      expect(() => UsdaNutritionProvider.parseFood(row), throwsFormatException);
    },
  );

  test('unknown units are unavailable and zero remains genuinely known', () {
    final value = UsdaNutritionProvider.parseFood(
      food()
        ..['foodNutrients'] = [
          {'nutrientId': 1008, 'unitName': 'kcal', 'value': 0},
          {'nutrientId': 1003, 'unitName': 'ml', 'value': 2},
        ],
    );
    expect(value.calories, 0);
    expect(value.proteinGrams, isNull);
  });

  test(
    'malformed structures are rejected and results are bounded and immutable',
    () {
      expect(() => UsdaNutritionProvider.parse({}), throwsFormatException);
      expect(
        () => UsdaNutritionProvider.parse({'foods': {}}),
        throwsFormatException,
      );
      expect(
        () => UsdaNutritionProvider.parseFood(food()..['foodNutrients'] = {}),
        throwsFormatException,
      );
      final values = UsdaNutritionProvider.parse({
        'foods': List.generate(30, (n) => food(id: n + 1)),
      });
      expect(values, hasLength(15));
      expect(() => values.clear(), throwsUnsupportedError);
    },
  );

  test(
    'the only HTTP path uses a private header and a bounded reference search',
    () async {
      final client = MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.followRedirects, isFalse);
        expect(
          request.url,
          Uri.https('api.nal.usda.gov', '/fdc/v1/foods/search'),
        );
        expect(request.url.queryParameters.containsKey('api_key'), isFalse);
        expect(
          request.headers.entries
              .singleWhere((e) => e.key.toLowerCase() == 'x-api-key')
              .value,
          'synthetic-test-key',
        );
        final body = jsonDecode(request.body) as Map;
        expect(body['query'], 'chicken');
        expect(body['pageSize'], 15);
        expect(body['dataType'], ['Foundation', 'SR Legacy']);
        return response();
      });
      addTearDown(client.close);
      final provider = UsdaNutritionProvider(client: client);
      final values = await provider.search(
        query: ' chicken ',
        apiKey: 'synthetic-test-key',
      );
      expect(values.single.foodId, 123);
    },
  );

  test(
    'same-query callers share in-flight work and cached reference results',
    () async {
      var requests = 0;
      final gate = Completer<http.Response>();
      final client = MockClient((_) {
        requests++;
        return gate.future;
      });
      addTearDown(client.close);
      final provider = UsdaNutritionProvider(client: client);
      final team = provider.search(
        query: 'Chicken',
        apiKey: 'synthetic',
        ownerId: 'a',
      );
      final duo = provider.search(
        query: ' chicken ',
        apiKey: 'synthetic',
        ownerId: 'b',
      );
      gate.complete(response());
      final both = await Future.wait([team, duo]);
      expect(requests, 1);
      expect(both[0], same(both[1]));
      expect(
        await provider.search(
          query: 'CHICKEN',
          apiKey: 'synthetic',
          ownerId: 'a',
        ),
        same(both.first),
      );
      expect(requests, 1);
    },
  );

  test(
    'cache expires at five minutes and partitions changed credentials',
    () async {
      var now = DateTime.utc(2026, 11, 28);
      var requests = 0;
      final client = MockClient((_) async {
        requests++;
        return response();
      });
      addTearDown(client.close);
      final provider = UsdaNutritionProvider(client: client, clock: () => now);
      await provider.search(query: 'food', apiKey: 'first');
      await provider.search(query: 'food', apiKey: 'second');
      expect(requests, 2);
      now = now.add(const Duration(minutes: 5));
      await provider.search(query: 'food', apiKey: 'first');
      expect(requests, 3);
    },
  );

  test('provider failures are sanitized, uncached and retryable', () async {
    var requests = 0;
    final client = MockClient((_) async {
      requests++;
      return requests == 1
          ? http.Response('private provider body', 503)
          : response();
    });
    addTearDown(client.close);
    final provider = UsdaNutritionProvider(client: client);
    await expectLater(
      provider.search(query: 'food', apiKey: 'private-key'),
      throwsA(
        isA<UsdaProviderUnavailable>().having(
          (e) => e.toString(),
          'safe message',
          allOf(
            isNot(contains('private-key')),
            isNot(contains('private provider body')),
          ),
        ),
      ),
    );
    expect(
      await provider.search(query: 'food', apiKey: 'private-key'),
      hasLength(1),
    );
    expect(requests, 2);
  });

  test(
    'HTTP authorization and throttle failures retain safe availability states',
    () async {
      for (final status in [401, 403, 429, 503]) {
        final client = MockClient((_) async => http.Response('', status));
        addTearDown(client.close);
        final provider = UsdaNutritionProvider(client: client);
        await expectLater(
          provider.search(query: 'food', apiKey: 'synthetic'),
          throwsA(
            isA<UsdaProviderUnavailable>().having(
              (e) => e.busy,
              'busy',
              status == 429,
            ),
          ),
        );
      }
    },
  );

  test('malformed JSON is not cached', () async {
    var requests = 0;
    final client = MockClient((_) async {
      requests++;
      return http.Response('{', 200);
    });
    addTearDown(client.close);
    final provider = UsdaNutritionProvider(client: client);
    for (var n = 0; n < 2; n++) {
      await expectLater(
        provider.search(query: 'food', apiKey: 'synthetic'),
        throwsFormatException,
      );
    }
    expect(requests, 2);
  });

  test('oversized responses are rejected before parsing', () async {
    final client = MockClient(
      (_) async => http.Response(
        ' ' * (UsdaNutritionProvider.maximumResponseBytes + 1),
        200,
      ),
    );
    addTearDown(client.close);
    await expectLater(
      UsdaNutritionProvider(client: client)
          .search(query: 'food', apiKey: 'synthetic'),
      throwsFormatException,
    );
  });

  test('chunked responses cannot bypass the response size limit', () async {
    final client = MockClient.streaming((_, requestBody) async {
      await requestBody.drain<void>();
      return http.StreamedResponse(
        Stream.fromIterable([
          List<int>.filled(1000000, 32),
          List<int>.filled(1000001, 32),
        ]),
        200,
      );
    });
    addTearDown(client.close);
    await expectLater(
      UsdaNutritionProvider(client: client)
          .search(query: 'food', apiKey: 'synthetic'),
      throwsFormatException,
    );
  });

  test('a stalled response body shares the same total deadline', () async {
    final body = StreamController<List<int>>();
    final client = MockClient.streaming((_, requestBody) async {
      await requestBody.drain<void>();
      return http.StreamedResponse(body.stream, 200);
    });
    addTearDown(client.close);
    final provider = UsdaNutritionProvider(
      client: client,
      timeout: const Duration(milliseconds: 20),
    );
    await expectLater(
      provider.search(query: 'food', apiKey: 'synthetic'),
      throwsA(isA<UsdaProviderUnavailable>()),
    );
    await body.close();
  });

  test('the whole request has a bounded deadline', () async {
    final gate = Completer<http.Response>();
    final client = MockClient((_) => gate.future);
    addTearDown(client.close);
    final provider = UsdaNutritionProvider(
      client: client,
      timeout: const Duration(milliseconds: 20),
    );
    await expectLater(
      provider.search(query: 'food', apiKey: 'synthetic'),
      throwsA(isA<UsdaProviderUnavailable>()),
    );
    gate.complete(response());
  });

  test(
    'per-owner throttling is shared while cached results avoid new requests',
    () async {
      var now = DateTime.utc(2026, 11, 28);
      var requests = 0;
      final client = MockClient((_) async {
        requests++;
        return response();
      });
      addTearDown(client.close);
      final provider = UsdaNutritionProvider(client: client, clock: () => now);
      await provider.search(query: 'one', apiKey: 'synthetic', ownerId: 'a');
      await provider.search(query: 'one', apiKey: 'synthetic', ownerId: 'a');
      expect(requests, 1);
      expect(
        () => provider.search(query: 'two', apiKey: 'synthetic', ownerId: 'a'),
        throwsA(
          isA<UsdaProviderUnavailable>().having((e) => e.busy, 'busy', isTrue),
        ),
      );
      await provider.search(query: 'two', apiKey: 'synthetic', ownerId: 'b');
      now = now.add(const Duration(milliseconds: 500));
      await provider.search(query: 'three', apiKey: 'synthetic', ownerId: 'a');
      expect(requests, 3);
    },
  );

  test(
    'hourly network budget is bounded and resets without live requests',
    () async {
      var now = DateTime.utc(2026, 11, 28);
      var requests = 0;
      final client = MockClient((_) async {
        requests++;
        return response();
      });
      addTearDown(client.close);
      final provider = UsdaNutritionProvider(client: client, clock: () => now);
      for (var n = 0; n < 900; n++) {
        await provider.search(query: 'food $n', apiKey: 'synthetic');
      }
      expect(
        () => provider.search(query: 'one too many', apiKey: 'synthetic'),
        throwsA(isA<UsdaProviderUnavailable>()),
      );
      expect(requests, 900);
      now = now.add(const Duration(hours: 1));
      await provider.search(query: 'budget reset', apiKey: 'synthetic');
      expect(requests, 901);
    },
  );
}

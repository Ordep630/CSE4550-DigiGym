import 'dart:convert';

import 'package:digigym/services/usda_search_ranking.dart';
import 'package:digigym_backend_client/digigym_backend_client.dart';
import 'package:flutter_test/flutter_test.dart';

FoodSearchFood sample(String name, int id) => FoodSearchFood(
  name: name,
  portion: FoodPortion(
    quantity: 100,
    unit: 'g',
    referenceQuantity: 100,
    referenceUnit: 'g',
    referenceCalories: 53.5,
    referenceProtein: 1.25,
    referenceCarbs: null,
    referenceFat: 0,
    sourceId: '$id',
    sourceType: 'USDA',
    description: 'USDA FoodData Central · nutrients per 100 g',
  ),
);
List<FoodSearchFood> candidates(List<String> names) => [
  for (var i = 0; i < names.length; i++) sample(names[i], i + 1),
];

void main() {
  test('Apple promotes raw primary fruit over pastries and distinct hyphenated fruits', () {
    final foods = candidates([
      'Croissants, apple',
      'Strudel, apple',
      'Babyfood, juice, apple',
      'Rose-apples, raw',
      'Apples, dried, sulfured, uncooked',
      'Apples, fuji, with skin, raw',
      'Apples, raw, without skin',
    ]);
    for (final query in ['Apple', 'apples', ' APPLE ']) {
      final ranked = rankUsdaSearchResults(query, foods);
      expect(ranked.take(2).map((f) => f.name).toSet(), {
        'Apples, raw, without skin',
        'Apples, fuji, with skin, raw',
      });
      expect(ranked.indexOf(foods[5]), lessThan(ranked.indexOf(foods[4])));
      expect(ranked.indexOf(foods[6]), lessThan(ranked.indexOf(foods[3])));
      expect(ranked.toSet(), foods.toSet());
    }
    expect(
      rankUsdaSearchResults('raw apples', foods).first.name,
      startsWith('Apples,'),
    );
    final exact = sample('Apple', 100);
    expect(
      rankUsdaSearchResults('apples', [...foods, exact]).first,
      same(exact),
    );
  });

  test(
    'Banana promotes raw bananas over dehydrated products, peppers and snacks',
    () {
      final foods = candidates([
        'Bananas, dehydrated, or banana powder',
        'Melon, banana (Navajo)',
        'Pepper, banana, raw',
        'Snacks, banana chips',
        'Bananas, overripe, raw',
        'Bananas, raw',
      ]);
      expect(
        rankUsdaSearchResults('banana', foods).take(2).map((f) => f.name),
        ['Bananas, raw', 'Bananas, overripe, raw'],
      );
      expect(
        rankUsdaSearchResults('bananas', foods).first.name,
        'Bananas, raw',
      );
    },
  );

  test('Chicken Breast recognizes comma-separated cuts and demotes lunchmeat, breading and other species', () {
    final foods = candidates([
      'Lunchmeat, chicken breast, sliced',
      'Chicken breast tenders, breaded, uncooked',
      'Chicken breast, roll, oven-roasted',
      'Turkey, whole, breast, meat only, raw',
      'Chicken, breast, boneless, skinless, raw',
      'Chicken, breast, meat and skin, raw',
      'Chicken, broilers or fryers, breast, meat only, cooked, roasted',
    ]);
    expect(
      rankUsdaSearchResults('Chicken Breast', foods).indexOf(foods.last),
      lessThan(
        rankUsdaSearchResults('Chicken Breast', foods).indexOf(foods[1]),
      ),
    );
    for (final query in ['Chicken Breast', 'chicken breasts']) {
      expect(rankUsdaSearchResults(query, foods).take(2).map((f) => f.name), [
        'Chicken, breast, boneless, skinless, raw',
        'Chicken, breast, meat and skin, raw',
      ]);
    }
  });

  test('explicit preparation or product requests remain relevant rather than always preferring raw', () {
    final foods = candidates([
      'Apples, raw, with skin',
      'Apples, dried',
      'Snacks, banana chips',
      'Bananas, raw',
      'Chicken, breast, raw',
      'Chicken, breast, breaded, fried',
    ]);
    expect(rankUsdaSearchResults('dried apples', foods).first, same(foods[1]));
    expect(rankUsdaSearchResults('banana chips', foods).first, same(foods[2]));
    expect(
      rankUsdaSearchResults('fried chicken breast', foods).first,
      same(foods[5]),
    );
  });

  test('all foods, original nutrition, nulls, serving bases and identities survive stable sorting', () {
    final foods = candidates([
      'Unrelated result',
      'Bananas, raw',
      'Bananas, raw',
      'Bananas, dried',
    ]);
    final before = jsonEncode(foods.map((f) => f.toJson()).toList());
    final ranked = rankUsdaSearchResults('banana', foods);
    expect(ranked, hasLength(foods.length));
    expect(ranked.toSet(), foods.toSet());
    expect(ranked.indexOf(foods[1]), lessThan(ranked.indexOf(foods[2])));
    expect(jsonEncode(foods.map((f) => f.toJson()).toList()), before);
    for (final original in foods) {
      expect(
        ranked.singleWhere(
          (f) => f.portion.sourceId == original.portion.sourceId,
        ),
        same(original),
      );
      expect(original.portion.referenceCarbs, isNull);
      expect(original.portion.quantity, 100);
      expect(original.portion.referenceUnit, 'g');
    }
    expect(rankUsdaSearchResults('', foods), orderedEquals(foods));
    expect(rankUsdaSearchResults('banana', []), isEmpty);
  });

  test('plural normalization also handles berries and punctuation without rewriting returned descriptions', () {
    final foods = candidates([
      'Juice, berries',
      'Berries, raw',
      'Chicken, breast, raw',
    ]);
    expect(rankUsdaSearchResults('berry', foods).first, same(foods[1]));
    expect(
      rankUsdaSearchResults('chicken-breasts', foods).first,
      same(foods[2]),
    );
  });
}

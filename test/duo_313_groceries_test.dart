import 'dart:convert';

import 'package:digigym/data/grocery_catalog.dart';
import 'package:digigym/data/meal_data.dart';
import 'package:digigym/models/grocery_amount.dart';
import 'package:digigym/models/grocery_item.dart';
import 'package:digigym/models/meal.dart';
import 'package:digigym/models/nutrition.dart';
import 'package:digigym/services/grocery_list_controller.dart';
import 'package:digigym/services/meal_plan_grocery_adapter.dart';
import 'package:digigym_backend_client/digigym_backend_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:serverpod_auth_idp_flutter/serverpod_auth_idp_flutter.dart'
    show KeyValueStorage;

class GroceryMemoryStore implements KeyValueStorage {
  final values = <String, String>{};
  bool failRead = false, failWrite = false;
  @override
  Future<String?> get(String key) async {
    if (failRead) throw StateError('read');
    return values[key];
  }

  @override
  Future<void> set(String key, String? value) async {
    if (failWrite) throw StateError('write');
    if (value == null) {
      values.remove(key);
    } else {
      values[key] = value;
    }
  }

  Future<void> remove(String key) async {
    values.remove(key);
  }
}

void main() {
  test(
    '90 stable unique offline entries cover every category with valid defaults',
    () {
      expect(groceryCatalog, hasLength(90));
      expect(groceryCatalog.map((e) => e.id).toSet(), hasLength(90));
      expect(
        groceryCatalog.map((e) => e.category).toSet(),
        GroceryCategory.values.toSet(),
      );
      for (final e in groceryCatalog) {
        expect(e.amount.value, greaterThan(0));
        expect(e.name, isNotEmpty);
      }
      expect(
        searchGroceries('CHICKEN breast').map((e) => e.id),
        contains('chicken-breast'),
      );
      expect(
        searchGroceries('milk', category: GroceryCategory.dairyAndEggs).length,
        3,
      );
      expect(searchGroceries('qzxzz'), isEmpty);
    },
  );
  test('quantity parser rejects unsupported notation and invalid ranges', () {
    for (final s in [
      '-1',
      '0',
      'NaN',
      'Infinity',
      '1e3',
      '1/2',
      '1,5',
      '.5',
      '1.2345',
      '1000001',
      '',
    ]) {
      expect(GroceryAmount.parse(s, GroceryUnit.pound), isNull, reason: s);
    }
    expect(GroceryAmount.parse('0.125', GroceryUnit.pound)!.label, '0.125 lb');
    expect(GroceryAmount.parse('12', GroceryUnit.count)!.label, '12 count');
    expect(
      GroceryAmount(
        .1,
        GroceryUnit.pound,
      ).plus(GroceryAmount(.2, GroceryUnit.pound))!.number,
      '0.3',
    );
  });
  test('central conversions support only equal dimensions and US volumes', () {
    expect(
      GroceryAmount(1, GroceryUnit.pound).converted(GroceryUnit.ounce)!.value,
      16,
    );
    expect(
      GroceryAmount(1, GroceryUnit.kilogram).converted(GroceryUnit.gram)!.value,
      1000,
    );
    expect(
      GroceryAmount(1, GroceryUnit.gallon).converted(GroceryUnit.quart)!.value,
      4,
    );
    expect(
      GroceryAmount(
        2,
        GroceryUnit.tablespoon,
      ).converted(GroceryUnit.fluidOunce)!.value,
      1,
    );
    expect(
      GroceryAmount(1, GroceryUnit.ounce).converted(GroceryUnit.fluidOunce),
      isNull,
    );
    expect(
      GroceryAmount(1, GroceryUnit.pound).converted(GroceryUnit.whole),
      isNull,
    );
    expect(
      GroceryAmount(1, GroceryUnit.count).converted(GroceryUnit.whole),
      isNull,
    );
  });
  GroceryItem ingredient(
    String name,
    GroceryUnit unit, {
    String? id,
    double n = 1,
  }) => GroceryItem(
    id: name,
    name: name,
    category: GroceryCategory.produce,
    ingredientId: id,
    amount: GroceryAmount(n, unit),
    sourceRefs: ['source:$name'],
  );
  test('aggregation is conservative about identity preparation and incompatible units', () {
    final items = aggregateGroceryIngredients([
      ingredient('Chicken (raw)', GroceryUnit.pound, id: 'raw'),
      ingredient('Chicken (raw)', GroceryUnit.ounce, id: 'raw', n: 16),
      ingredient('Chicken (cooked)', GroceryUnit.pound, id: 'cooked'),
      ingredient('Almond milk', GroceryUnit.liter),
      ingredient('Whole milk', GroceryUnit.liter),
      ingredient('Broccoli', GroceryUnit.whole, id: 'broccoli'),
      ingredient('Broccoli', GroceryUnit.ounce, id: 'broccoli'),
      ingredient(' Whole   milk ', GroceryUnit.milliliter, n: 500),
    ]);
    expect(items, hasLength(6));
    expect(items.singleWhere((i) => i.ingredientId == 'raw').amount!.value, 2);
    expect(
      items
          .singleWhere((i) => i.name.trim() == 'Whole   milk')
          .amount!
          .baseValue,
      1500,
    );
    expect(items.where((i) => i.ingredientId == 'broccoli'), hasLength(2));
  });
  test('manual catalog editing and progress use current entries independently of quantities', () {
    final c = GroceryListController(accountKey: 'a');
    addTearDown(c.dispose);
    expect(c.progress, 0);
    final bananas = c.addCatalog(groceryCatalog.first);
    final eggs = c.addCatalog(
      groceryCatalog.singleWhere((e) => e.id == 'eggs'),
    );
    final custom = c.addItem(
      'Party snacks',
      GroceryAmount(2, GroceryUnit.count),
      GroceryCategory.pantry,
    );
    c.setPurchased(bananas.id, true);
    expect(c.progress, 1 / 3);
    expect(c.remainingCount, 2);
    final edit = c.edit(
      bananas.id,
      name: 'Bananas',
      amount: GroceryAmount(6, GroceryUnit.whole),
      category: GroceryCategory.produce,
    );
    expect(edit.purchased, isTrue);
    expect(edit.amount!.value, 6);
    expect(c.items, hasLength(3));
    expect(
      c.duplicate(' bananas ', GroceryAmount(3, GroceryUnit.whole))!.id,
      bananas.id,
    );
    expect(
      c.duplicate('Almond milk', GroceryAmount(1, GroceryUnit.liter)),
      isNull,
    );
    c.remove(eggs.id);
    expect(c.progress, .5);
    c.setPurchased(custom.id, true);
    expect(c.progress, 1);
    c.setPurchased(custom.id, false);
    expect(c.progress, .5);
    c.remove(bananas.id);
    expect(c.progress, 0);
    c.remove(custom.id);
    expect(c.items, isEmpty);
    expect(c.progress, 0);
  });
  test('persistent recreation preserves all fields tombstones overrides source and recents without account leakage', () async {
    final store = GroceryMemoryStore();
    final c = GroceryListController(
      accountKey: 'new-account-id',
      storage: store,
    );
    await c.initialize();
    final snapshot = GroceryPlanSnapshot.recommended([mealCatalog.first]);
    c.apply(c.preview(snapshot));
    final generated = c.items.first;
    c.edit(
      generated.id,
      name: 'My adjusted ingredient',
      amount: GroceryAmount(2, GroceryUnit.pound),
      category: GroceryCategory.frozen,
    );
    c.setPurchased(generated.id, true);
    final removed = c.items.lastWhere((i) => i.id != generated.id);
    c.remove(removed.id);
    final manual = c.addCatalog(groceryCatalog.first);
    c.setPurchased(manual.id, true);
    await c.flush();
    c.dispose();
    final restored = GroceryListController(
      accountKey: 'new-account-id',
      storage: store,
    );
    addTearDown(restored.dispose);
    await restored.initialize();
    final edit = restored.items.singleWhere((i) => i.id == generated.id);
    expect(
      (
        edit.name,
        edit.amount!.label,
        edit.category,
        edit.purchased,
        edit.overridden,
      ),
      ('My adjusted ingredient', '2 lb', GroceryCategory.frozen, true, true),
    );
    expect(restored.recent, isNotEmpty);
    expect(restored.sourceName, 'Recommended meal options');
    restored.apply(restored.preview(snapshot));
    expect(restored.items.any((i) => i.id == removed.id), isFalse);
    expect(
      restored.items.singleWhere((i) => i.id == generated.id).amount!.label,
      '2 lb',
    );
    expect(
      restored.items.singleWhere((i) => i.id == manual.id).purchased,
      isTrue,
    );
    final other = GroceryListController(
      accountKey: 'old-account-id',
      storage: store,
    );
    addTearDown(other.dispose);
    await other.initialize();
    expect(other.items, isEmpty);
    expect(other.storageKey, isNot(restored.storageKey));
    expect(store.values.keys, contains(restored.storageKey));
  });
  test(
    'failed loads never overwrite data and failed saves remain retryable',
    () async {
      final store = GroceryMemoryStore()..failRead = true;
      final c = GroceryListController(accountKey: 'a', storage: store);
      addTearDown(c.dispose);
      await c.initialize();
      expect(c.ready, isFalse);
      expect(c.error, isNotNull);
      expect(() => c.addCatalog(groceryCatalog.first), throwsStateError);
      expect(store.values, isEmpty);
      store.failRead = false;
      await c.retryLoad();
      expect(c.ready, isTrue);
      store.failWrite = true;
      c.addCatalog(groceryCatalog.first);
      await c.flush();
      expect(c.error, isNotNull);
      store.failWrite = false;
      await c.retrySave();
      expect(c.error, isNull);
      expect(store.values, isNotEmpty);
      final original = store.values[c.storageKey]!;
      store.values[c.storageKey] = jsonEncode({
        'version': 1,
        'account': 'another-account',
      });
      final wrong = GroceryListController(accountKey: 'a', storage: store);
      addTearDown(wrong.dispose);
      await wrong.initialize();
      expect(wrong.ready, isFalse);
      expect(wrong.items, isEmpty);
      expect(store.values[c.storageKey], isNot(original));
    },
  );
  test('explicit plan changes preserve manual checked overrides and intentional removals idempotently', () {
    final c = GroceryListController(accountKey: 'a');
    addTearDown(c.dispose);
    final first = GroceryPlanSnapshot.recommended([mealCatalog.first]);
    final second = GroceryPlanSnapshot.recommended([
      mealCatalog.first,
      mealCatalog.first,
    ]);
    final manual = c.addCatalog(groceryCatalog.first);
    c.apply(c.preview(first));
    final ingredient = c.items.firstWhere((i) => !i.custom);
    c.setPurchased(ingredient.id, true);
    final removed = c.items.lastWhere((i) => !i.custom);
    c.remove(removed.id);
    c.apply(c.preview(second));
    expect(c.items.singleWhere((i) => i.id == ingredient.id).purchased, isTrue);
    expect(c.items.any((i) => i.id == removed.id), isFalse);
    expect(c.items.any((i) => i.id == manual.id), isTrue);
    final state = jsonEncode(c.items.map((i) => i.toJson()).toList());
    c.preview(GroceryPlanSnapshot.recommended([]));
    expect(jsonEncode(c.items.map((i) => i.toJson()).toList()), state);
    c.apply(c.preview(second));
    expect(jsonEncode(c.items.map((i) => i.toJson()).toList()), state);
    c.apply(c.preview(GroceryPlanSnapshot.recommended([])));
    expect(c.items, [manual]);
    c.apply(c.preview(first));
    expect(c.items.any((i) => i.id == removed.id), isFalse);
  });
  test('actual seven-day plan recipe ids scale servings and skip unsupported foods without inventing ingredients', () {
    final meal = mealCatalog.first;
    MealPlanItem item(int id, int day, FoodPortion p) => MealPlanItem(
      id: id,
      planId: 1,
      dayOfWeek: day,
      mealCategory: 'Lunch',
      name: meal.name,
      portion: p,
    );
    final p = FoodTemplate.meal(meal).portion;
    final inputs = [
      item(1, 0, p),
      item(2, 6, p.copyWith(quantity: 2)),
      item(3, 2, p.copyWith(sourceType: 'custom')),
      item(4, 4, p.copyWith(sourceId: 'unknown')),
      item(5, 1, p.copyWith(unit: 'g')),
    ];
    final before = jsonEncode(inputs.map((i) => i.toJson()).toList());
    final snapshot = GroceryPlanSnapshot.custom(1, 'My actual plan', inputs);
    final rows = aggregateGroceryIngredients(snapshot.ingredients);
    expect(snapshot.skippedMeals, 3);
    expect(rows, hasLength(meal.ingredients.length));
    expect(
      rows.first.amount!.baseValue,
      closeTo(meal.ingredients.first.quantity.baseAmount * 3, .001),
    );
    expect(rows.first.sourceRefs, hasLength(2));
    expect(jsonEncode(inputs.map((i) => i.toJson()).toList()), before);
    expect(GroceryPlanSnapshot.custom(1, 'Empty', []).ingredients, isEmpty);
  });
  test('individual recipe addition shares aggregation and repeated requests do not duplicate or change plan', () {
    final c = GroceryListController(accountKey: 'a');
    addTearDown(c.dispose);
    c.apply(c.preview(GroceryPlanSnapshot.recommended([mealCatalog.first])));
    final original = mergeIngredientQuantities(c.items.first.quantities)
        .single
        .baseAmount;
    final recipe = GroceryPlanSnapshot.recipes(
      'recipe:${mealCatalog.first.id}',
      'Recipe',
      [mealCatalog.first],
    );
    c.apply(c.preview(recipe, individual: true), individual: true);
    final length = c.items.length;
    expect(
      mergeIngredientQuantities(c.items.first.quantities).single.baseAmount,
      closeTo(original * 2, .00001),
    );
    expect(c.items.first.amount!.baseValue, greaterThanOrEqualTo(original * 2));
    c.apply(c.preview(recipe, individual: true), individual: true);
    expect(c.items.length, length);
    expect(
      mergeIngredientQuantities(c.items.first.quantities).single.baseAmount,
      closeTo(original * 2, .00001),
    );
    expect(c.items.first.amount!.baseValue, greaterThanOrEqualTo(original * 2));
    expect(c.sourceName, 'Recommended meal options');
  });
}

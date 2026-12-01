import 'dart:convert';

import 'package:digigym/data/grocery_catalog.dart';
import 'package:digigym/data/meal_data.dart';
import 'package:digigym/models/grocery_amount.dart';
import 'package:digigym/models/grocery_item.dart';
import 'package:digigym/models/meal.dart';
import 'package:digigym/models/nutrition.dart';
import 'package:digigym/services/grocery_list_controller.dart';
import 'package:digigym/services/meal_plan_grocery_adapter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:digigym_backend_client/digigym_backend_client.dart'
    show MealPlanItem;

import 'duo_313_groceries_test.dart' show GroceryMemoryStore;

GroceryCatalogEntry catalog(String id) =>
    groceryCatalog.singleWhere((e) => e.id == id);
GroceryItem ingredient(String id, double ounces, {String? name}) => GroceryItem(
  id: id,
  ingredientId: id,
  name: name ?? id,
  category: GroceryCategory.produce,
  amount: GroceryAmount(ounces, GroceryUnit.ounce),
  quantities: [IngredientQuantity(ounces, IngredientUnit.ounce)],
  sourceRefs: ['fixture:$id'],
);

void main() {
  test('supported custom-plan servings use the same safe purchase projection without changing the plan', () {
    final recipe = mealCatalog.first;
    final items = [
      for (final day in [0, 6])
        MealPlanItem(
          id: day + 1,
          planId: 1,
          dayOfWeek: day,
          mealCategory: 'Lunch',
          name: recipe.name,
          portion: FoodTemplate.meal(recipe).portion,
        ),
    ];
    final before = jsonEncode(items.map((i) => i.toJson()).toList());
    final source = GroceryPlanSnapshot.custom(1, 'Actual servings', items);
    final c = GroceryListController(accountKey: 'plan-purchase');
    addTearDown(c.dispose);
    c.apply(c.preview(source));
    expect(c.items.any((i) => i.shoppingDefault), isTrue);
    for (final item in c.items.where((i) => i.shoppingDefault)) {
      final original = aggregateGroceryIngredients(source.ingredients)
          .singleWhere((i) => i.id == item.id);
      expect(
        item.amount!.baseValue,
        greaterThanOrEqualTo(original.amount!.baseValue),
      );
      expect(item.sourceRefs, hasLength(2));
    }
    expect(jsonEncode(items.map((i) => i.toJson()).toList()), before);
  });
  test(
    'all ninety purchase defaults are valid, unique, supported and reusable',
    () {
      expect(groceryCatalog, hasLength(90));
      expect(groceryCatalog.map((e) => e.id).toSet(), hasLength(90));
      expect(
        groceryCatalog.map((e) => e.category).toSet(),
        GroceryCategory.values.toSet(),
      );
      final c = GroceryListController(accountKey: 'defaults');
      addTearDown(c.dispose);
      for (final entry in groceryCatalog) {
        expect(GroceryAmount.parse(entry.amount.number, entry.unit), isNotNull);
        final item = c.addCatalog(entry);
        expect(item.amount!.toJson(), entry.amount.toJson());
        expect(item.catalogId, entry.id);
        expect(item.category, entry.category);
        expect(c.catalogMember(entry)!.id, item.id);
      }
      expect(c.items, hasLength(90));
      expect(c.personalLibrary, hasLength(90));
      for (final id in [
        'avocados',
        'bananas',
        'apples',
        'oranges',
        'garlic',
        'tomatoes',
        'sweet-potatoes',
      ]) {
        expect(catalog(id).unit, GroceryUnit.whole);
      }
      for (final id in [
        'potatoes',
        'broccoli',
        'chicken-breast',
        'salmon',
        'ground-beef',
        'white-rice',
      ]) {
        expect(catalog(id).unit, GroceryUnit.pound);
      }
      expect(catalog('eggs').amount.label, '12 count');
      expect(catalog('whole-milk').unit, GroceryUnit.gallon);
      expect(catalog('olive-oil').unit, GroceryUnit.fluidOunce);
      expect(catalog('canned-tomatoes').amount.label, '1 can');
    },
  );

  test('membership uses stable identities across amount overrides without product or preparation guesses', () {
    final c = GroceryListController(accountKey: 'identity');
    addTearDown(c.dispose);
    c.apply(
      c.preview(
        GroceryPlanSnapshot('fixture', 'Fixture', [
          ingredient('avocado', 2.5, name: 'Avocado'),
          ingredient('chicken-cooked', 6, name: 'Chicken breast (cooked)'),
          ingredient('firm-tofu', 6, name: 'Firm tofu'),
        ]),
      ),
    );
    final avocado = c.catalogMember(catalog('avocados'))!;
    c.edit(
      avocado.id,
      name: avocado.name,
      amount: GroceryAmount(4, GroceryUnit.whole),
      category: avocado.category,
    );
    expect(c.catalogMember(catalog('avocados'))!.amount!.label, '4 whole');
    expect(c.catalogMember(catalog('chicken-cooked')), isNotNull);
    expect(c.catalogMember(catalog('chicken-breast')), isNull);
    expect(c.catalogMember(catalog('tofu')), isNull);
    expect(c.catalogMember(catalog('frozen-broccoli')), isNull);
    c.addItem(
      'Avocado powder',
      GroceryAmount(4, GroceryUnit.ounce),
      GroceryCategory.pantry,
    );
    c.addItem(
      'APPLES',
      GroceryAmount(1, GroceryUnit.bag),
      GroceryCategory.produce,
    );
    expect(c.catalogMember(catalog('apples')), isNotNull);
    expect(c.catalogMember(catalog('bananas')), isNull);
  });

  test('new recipe purchases round aggregated compatible requirements once, keeping exact recipe data', () {
    final c = GroceryListController(accountKey: 'aggregate');
    addTearDown(c.dispose);
    final rows = [ingredient('broccoli', 5), ingredient('broccoli', 5)];
    final original = rows.map((i) => i.toJson()).toList();
    final source = GroceryPlanSnapshot(
      'plan:fixture',
      'Two recipe servings',
      rows,
    );
    c.apply(c.preview(source));
    final purchase = c.items.single;
    expect(purchase.id, 'ingredient:broccoli:weight');
    expect(purchase.amount!.label, '1 lb');
    expect(purchase.shoppingDefault, isTrue);
    expect(purchase.quantityLabel, '1 lb · suggested purchase');
    expect(
      mergeIngredientQuantities(purchase.quantities).single.baseAmount,
      closeTo(10 * 28.349523125, .000001),
    );
    expect(rows.map((i) => i.toJson()).toList(), original);
    expect(c.sourceMatches(source), isTrue);
    expect(c.preview(source).changesList, isFalse);
    final larger = GroceryPlanSnapshot('plan:fixture', source.name, [
      ingredient('broccoli', 33),
    ]);
    expect(c.preview(larger).changed, 1);
    c.apply(c.preview(larger));
    expect(c.items.single.amount!.label, '3 lb');
    expect(
      c.items.single.amount!.baseValue,
      greaterThanOrEqualTo(33 * 28.349523125),
    );
  });

  test('unknown, density, whole yield and preparation changes retain valid original units', () {
    final c = GroceryListController(accountKey: 'conservative');
    addTearDown(c.dispose);
    for (final id in [
      'avocado',
      'olive-oil',
      'tomato',
      'unknown',
      'salmon-cooked',
      'lentils-cooked',
    ]) {
      final row = ingredient(id, 2.5);
      c.clearList();
      c.apply(c.preview(GroceryPlanSnapshot(id, id, [row])));
      expect(c.items.single.amount!.label, '2.5 oz', reason: id);
      expect(c.items.single.shoppingDefault, isFalse);
      expect(c.items.single.quantities.single.amount, 2.5);
    }
    expect(groceryForIngredient('rice-cooked')!.id, 'rice-cooked');
    expect(groceryForIngredient('salmon-cooked'), isNull);
  });

  test('membership persists independently of checks, saved preferences, Reset and Clear', () async {
    final store = GroceryMemoryStore();
    final c = GroceryListController(accountKey: 'persist', storage: store);
    await c.initialize();
    final apples = c.addCatalog(catalog('apples'));
    final custom = c.addItem(
      'My tea mix',
      GroceryAmount(2, GroceryUnit.bag),
      GroceryCategory.pantry,
    );
    final saved = c.personalLibrary.singleWhere((i) => i.name == custom.name);
    c.setPurchased(apples.id, true);
    c.setPurchased(custom.id, true);
    c.edit(
      custom.id,
      name: custom.name,
      amount: GroceryAmount(7, GroceryUnit.box),
      category: custom.category,
    );
    await c.flush();
    c.dispose();
    final restored = GroceryListController(
      accountKey: 'persist',
      storage: store,
    );
    addTearDown(restored.dispose);
    await restored.initialize();
    expect(restored.catalogMember(catalog('apples')), isNotNull);
    expect(restored.personalMember(saved)!.amount!.label, '7 box');
    expect(
      restored.personalLibrary
          .singleWhere((i) => i.id == saved.id)
          .preferredAmount
          .label,
      '2 bag',
    );
    restored.resetCheckmarks();
    expect(restored.catalogMember(catalog('apples')), isNotNull);
    expect(restored.personalMember(saved), isNotNull);
    final recents = restored.recent.map((i) => i.toJson()).toList();
    restored.clearList();
    expect(restored.catalogMember(catalog('apples')), isNull);
    expect(restored.personalMember(saved), isNull);
    expect(
      restored.personalLibrary
          .singleWhere((i) => i.id == saved.id)
          .preferredAmount
          .label,
      '2 bag',
    );
    expect(restored.recent.map((i) => i.toJson()).toList(), recents);
  });

  test('legacy source rows and manual whole overrides are not migrated on load or unchanged preview', () async {
    final store = GroceryMemoryStore();
    final initial = GroceryListController(accountKey: 'legacy', storage: store);
    await initial.initialize();
    final source = GroceryPlanSnapshot('recommended', 'Fixture', [
      ingredient('avocado', 2.5),
      ingredient('broccoli', 8.8),
    ]);
    initial.apply(initial.preview(source));
    final avocado = initial.catalogMember(catalog('avocados'))!;
    initial.edit(
      avocado.id,
      name: avocado.name,
      amount: GroceryAmount(4, GroceryUnit.whole),
      category: avocado.category,
    );
    await initial.flush();
    final doc =
        jsonDecode(store.values[initial.storageKey]!) as Map<String, dynamic>;
    for (final row in doc['generated'] as List) {
      row.remove('shoppingDefault');
      if (row['ingredientId'] == 'broccoli') {
        row['amount'] = GroceryAmount(8.8, GroceryUnit.ounce).toJson();
      }
    }
    final legacyRaw = jsonEncode(doc);
    store.values[initial.storageKey] = legacyRaw;
    initial.dispose();
    final restored = GroceryListController(
      accountKey: 'legacy',
      storage: store,
    );
    addTearDown(restored.dispose);
    await restored.initialize();
    expect(store.values[restored.storageKey], legacyRaw);
    expect(
      restored.catalogMember(catalog('avocados'))!.amount!.label,
      '4 whole',
    );
    expect(
      restored.catalogMember(catalog('broccoli'))!.amount!.label,
      '8.8 oz',
    );
    expect(restored.preview(source).changesList, isFalse);
    restored.resetCheckmarks();
    expect(
      restored.catalogMember(catalog('avocados'))!.amount!.label,
      '4 whole',
    );
  });

  test('suggested purchases serialize, retain source requirements and never override manual choices', () async {
    final store = GroceryMemoryStore();
    final c = GroceryListController(accountKey: 'suggestion', storage: store);
    await c.initialize();
    final source = GroceryPlanSnapshot.recommended([mealCatalog.first]);
    final originalNutrition = mealCatalog.first.nutrition.calories;
    c.apply(c.preview(source));
    final row = c.items.firstWhere((i) => i.shoppingDefault);
    final originalQuantities = row.quantities;
    c.edit(
      row.id,
      name: row.name,
      amount: GroceryAmount(3, GroceryUnit.pack),
      category: row.category,
    );
    await c.flush();
    c.dispose();
    final restored = GroceryListController(
      accountKey: 'suggestion',
      storage: store,
    );
    addTearDown(restored.dispose);
    await restored.initialize();
    final same = restored.items.singleWhere((i) => i.id == row.id);
    expect(same.shoppingDefault, isTrue);
    expect(same.overridden, isTrue);
    expect(same.quantityLabel, '3 pack');
    expect(
      same.quantities.map((q) => q.amount),
      originalQuantities.map((q) => q.amount),
    );
    restored.apply(restored.preview(source));
    expect(
      restored.items.singleWhere((i) => i.id == row.id).amount!.label,
      '3 pack',
    );
    expect(mealCatalog.first.nutrition.calories, originalNutrition);
  });
}

import 'dart:convert';

import 'package:digigym/data/grocery_catalog.dart';
import 'package:digigym/data/meal_data.dart';
import 'package:digigym/data/recommended_grocery_defaults.dart';
import 'package:digigym/models/grocery_amount.dart';
import 'package:digigym/models/grocery_item.dart';
import 'package:digigym/models/meal.dart';
import 'package:digigym/screens/meal_details_screen.dart';
import 'package:digigym/services/grocery_list_controller.dart';
import 'package:digigym/widgets/grocery_plan_actions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'grocery_catalog_initialization_test.dart'
    show RecordingGroceryStore, document, savedDocument;

GroceryItem ingredientItem(MealIngredient item) => GroceryItem(
  id: item.ingredient.id,
  ingredientId: item.ingredient.id,
  name: item.ingredient.name,
  category: item.ingredient.category,
  quantities: [item.quantity],
);

class _RetainedController extends GroceryListController {
  _RetainedController({required super.accountKey, required super.storage}) {
    ready = true;
  }
  @override
  Future<void> initialize() async {}
}

void main() {
  test(
    'all 26 ingredients in 16 built-in meals have unique library defaults',
    () async {
      final c = GroceryListController(accountKey: 'recommended-defaults');
      addTearDown(c.dispose);
      await c.initialize();
      final ingredients = {
        for (final meal in mealCatalog)
          for (final item in meal.ingredients) item.ingredient.id: item,
      };
      expect(mealCatalog, hasLength(16));
      expect(ingredients, hasLength(26));
      expect(recommendedGroceryDefaults, hasLength(11));
      expect(c.personalLibrary, hasLength(101));
      for (final item in ingredients.values) {
        final saved = c.libraryFor(ingredientItem(item));
        expect(saved, isNotNull, reason: item.ingredient.id);
        final catalog = groceryLibraryForIngredient(item.ingredient.id);
        if (catalog != null) {
          expect(saved!.catalogId, catalog.id);
          expect(saved.preferredAmount.toJson(), catalog.amount.toJson());
        } else {
          final original = mealCatalog
              .expand((meal) => meal.ingredients)
              .firstWhere((i) => i.ingredient.id == item.ingredient.id);
          expect(saved!.ingredientId, item.ingredient.id);
          expect(saved.name, item.ingredient.name);
          expect(saved.category, item.ingredient.category);
          expect(saved.preferredAmount.unit, GroceryUnit.gram);
          expect(saved.preferredAmount.value, original.quantity.amount);
          expect(original.quantity.unit, IngredientUnit.gram);
        }
      }
      expect(c.personalLibrary.map((i) => i.id).toSet(), hasLength(101));
      expect(c.items, isEmpty);
      expect(c.savedLists, isEmpty);
      // Library aliases must not change existing purchase conversions/handling.
      expect(groceryForIngredient('eggs'), isNull);
      expect(groceryForIngredient('salmon-cooked'), isNull);
    },
  );

  test(
    'legacy ingredient-only preferences reuse matching catalog identities',
    () async {
      final store = RecordingGroceryStore();
      final c = GroceryListController(
        accountKey: 'legacy-identities',
        storage: store,
      );
      addTearDown(c.dispose);
      final preferences = [
        for (final id in [
          'eggs',
          'greek-yogurt',
          'whole-wheat-bread',
          'peanut-butter',
        ])
          GroceryLibraryItem(
            id: 'legacy:$id',
            name: 'My $id',
            category: GroceryCategory.pantry,
            preferredAmount: GroceryAmount(3, GroceryUnit.pack),
            ingredientId: id,
          ),
      ];
      store.values[c.storageKey] = jsonEncode(
        savedDocument(
          c.accountKey,
          personal: preferences.map((i) => i.toJson()).toList(),
        ),
      );
      await c.initialize();
      expect(c.personalLibrary, hasLength(101));
      for (final old in preferences) {
        final ingredient = mealCatalog
            .expand((meal) => meal.ingredients)
            .firstWhere((i) => i.ingredient.id == old.ingredientId);
        expect(
          c.libraryFor(ingredientItem(ingredient))!.toJson(),
          old.toJson(),
        );
      }
      expect(c.items, isEmpty);
      expect(c.savedLists, isEmpty);
    },
  );
  test('version-1 upgrade preserves every preference and list and honors deletions', () async {
    final store = RecordingGroceryStore();
    final old = GroceryListController(accountKey: 'upgrade', storage: store);
    addTearDown(old.dispose);
    await old.initialize();
    final banana = old.addCatalog(groceryCatalog.first);
    old.setPurchased(banana.id, true);
    old.removePersonal(old.libraryFor(banana)!.id);
    old.addItem(
      'My tea blend',
      GroceryAmount(7, GroceryUnit.bag),
      GroceryCategory.pantry,
    );
    final lentils = old.personalLibrary.singleWhere(
      (i) => i.ingredientId == 'lentils-cooked',
    );
    old.editPersonal(
      lentils.id,
      name: 'My prepared lentils',
      amount: GroceryAmount(3, GroceryUnit.can),
      category: GroceryCategory.pantry,
    );
    old.saveCurrentList('Unchanged snapshot');
    await old.flush();
    final before = document(store, old);
    before['catalogLibraryVersion'] = 1;
    before['personalLibrary'] = (before['personalLibrary'] as List)
        .where((row) => row['ingredientId'] == null || row['id'] == lentils.id)
        .toList();
    store.values[old.storageKey] = jsonEncode(before);
    final c = GroceryListController(accountKey: 'upgrade', storage: store);
    addTearDown(c.dispose);
    await c.initialize();
    expect(c.error, isNull);
    final after = document(store, c);
    expect(after['catalogLibraryVersion'], 2);
    for (final row in before['personalLibrary'] as List) {
      expect(
        c.personalLibrary.singleWhere((i) => i.id == row['id']).toJson(),
        row,
      );
    }
    expect(
      c.personalLibrary.where((i) => i.ingredientId == 'lentils-cooked'),
      hasLength(1),
    );
    expect(
      c.libraryFor(
        GroceryItem(
          id: 'banana',
          name: 'Bananas',
          category: GroceryCategory.produce,
          catalogId: 'bananas',
        ),
      ),
      isNull,
    );
    Map<String, dynamic> listsOnly(Map<String, dynamic> value) => Map.of(value)
      ..remove('catalogLibraryVersion')
      ..remove('personalLibrary');
    expect(listsOnly(after), listsOnly(before));
    final added = c.personalLibrary.singleWhere(
      (i) => i.ingredientId == 'soy-milk',
    );
    c.removePersonal(added.id);
    await c.flush();
    final saved = store.values[c.storageKey];
    final writes = store.writes.length;
    await c.refreshCatalogLibrary();
    final reopened = GroceryListController(
      accountKey: 'upgrade',
      storage: store,
    );
    addTearDown(reopened.dispose);
    await reopened.initialize();
    expect(reopened.personalLibrary.any((i) => i.id == added.id), isFalse);
    expect(store.values[c.storageKey], saved);
    expect(store.writes, hasLength(writes));
    final other = GroceryListController(
      accountKey: 'other-account',
      storage: store,
    );
    addTearDown(other.dispose);
    await other.initialize();
    expect(other.personalLibrary.any((i) => i.name == 'My tea blend'), isFalse);
    expect(store.values[c.storageKey], saved);
  });

  test('retained controller refresh adds only version-2 defaults and persists once', () async {
    final store = RecordingGroceryStore();
    final c = _RetainedController(accountKey: 'retained-v1', storage: store);
    addTearDown(c.dispose);
    // Simulate the ready controller from before hot reload, with an intentional
    // version-1 catalog deletion and a saved, edited preference.
    for (final item in groceryCatalog.skip(1)) {
      c.saveGrocery(item.name, item.amount, item.category, catalogId: item.id);
    }
    final row = c.addItem(
      'Keep checked',
      GroceryAmount(2, GroceryUnit.box),
      GroceryCategory.pantry,
    );
    c.setPurchased(row.id, true);
    c.saveCurrentList('Keep saved');
    await c.flush();
    final before = document(store, c)..['catalogLibraryVersion'] = 1;
    store.values[c.storageKey] = jsonEncode(before);
    await Future.wait([c.refreshCatalogLibrary(), c.refreshCatalogLibrary()]);
    expect(c.personalLibrary, hasLength(101));
    expect(c.personalLibrary.any((i) => i.catalogId == 'bananas'), isFalse);
    expect(c.items.single.toJson(), row.copyWith(purchased: true).toJson());
    expect(document(store, c)['savedLists'], before['savedLists']);
    expect(document(store, c)['catalogLibraryVersion'], 2);
    final writes = store.writes.length;
    await c.refreshCatalogLibrary();
    expect(store.writes, hasLength(writes));
  });

  testWidgets(
    'recipe action confirms active shopping additions and preserves duplicates and library',
    (t) async {
      final store = RecordingGroceryStore();
      final c = GroceryListController(
        accountKey: 'recipe-action',
        storage: store,
      );
      addTearDown(c.dispose);
      await c.initialize();
      final meal = mealCatalog.first;
      final broccoli = c.addCatalog(
        groceryCatalog.singleWhere((i) => i.id == 'broccoli'),
      );
      c.setPurchased(broccoli.id, true);
      c.saveCurrentList('Keep saved');
      await c.flush();
      final shopping = c.items.map((i) => i.toJson()).toList();
      final library = c.personalLibrary.map((i) => i.toJson()).toList();
      final saved = c.savedLists.single.toJson();
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => addRecipeGroceries(context, c, meal),
                child: const Text('Add to Shopping List'),
              ),
            ),
          ),
        ),
      );
      await t.tap(find.text('Add to Shopping List'));
      await t.pumpAndSettle();
      expect(find.text('Update shopping list?'), findsOneWidget);
      expect(c.items.map((i) => i.toJson()).toList(), shopping);
      await t.tap(find.text('Cancel'));
      await t.pumpAndSettle();
      expect(c.items.map((i) => i.toJson()).toList(), shopping);
      await t.tap(find.text('Add to Shopping List'));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('grocery-confirm-update')));
      await t.pumpAndSettle();
      expect(c.items, hasLength(meal.ingredients.length));
      expect(
        c.items.singleWhere((i) => i.id == broccoli.id).toJson(),
        shopping.single,
      );
      for (final ingredient in meal.ingredients.where(
        (i) => i.ingredient.id != 'broccoli',
      )) {
        final row = c.items.singleWhere(
          (i) => i.ingredientId == ingredient.ingredient.id,
        );
        expect(row.quantities.single.unit, ingredient.quantity.unit);
        expect(row.quantities.single.amount, ingredient.quantity.amount);
        expect(row.purchased, isFalse);
      }
      final added = c.items.map((i) => i.toJson()).toList();
      await t.tap(find.text('Add to Shopping List'));
      await t.pumpAndSettle();
      expect(find.text('Existing purchases kept'), findsOneWidget);
      await t.tap(find.text('Done'));
      await t.pumpAndSettle();
      expect(c.items.map((i) => i.toJson()).toList(), added);
      expect(c.personalLibrary.map((i) => i.toJson()).toList(), library);
      expect(c.savedLists.single.toJson(), saved);
      expect(c.error, isNull);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets('Android retains the existing ingredient-action label', (
    t,
  ) async {
    await t.pumpWidget(
      MaterialApp(
        theme: ThemeData(platform: TargetPlatform.android),
        home: Scaffold(
          body: MealDetailsContent(
            meal: mealCatalog.first,
            duoRecommended: true,
            onAddIngredients: () {},
          ),
        ),
      ),
    );
    expect(find.text('Add Ingredients to Groceries'), findsOneWidget);
    expect(find.text('Add to Shopping List'), findsNothing);
    expect(t.takeException(), isNull);
  });
}

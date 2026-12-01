import 'dart:convert';

import 'package:digigym/data/backend_meal_ingredients.dart';
import 'package:digigym/data/genesis_grocery_defaults.dart';
import 'package:digigym/models/grocery_amount.dart';
import 'package:digigym/models/grocery_item.dart';
import 'package:digigym/models/meal.dart';
import 'package:digigym/services/backend_meal_recommendations.dart';
import 'package:digigym/services/grocery_list_controller.dart';
import 'package:digigym/services/meal_plan_grocery_adapter.dart';
import 'package:flutter_test/flutter_test.dart';

import 'grocery_catalog_initialization_test.dart'
    show RecordingGroceryStore, document, savedDocument;
import 'support/genesis_meal_options.dart';

GroceryPlanSnapshot recipeSnapshot(int index) {
  final recipe = backendRecipeMeal(genesisMealOptions[index + 3]);
  return GroceryPlanSnapshot.recipes(recipe.id, recipe.name, [recipe]);
}

void main() {
  test('twelve distinct defaults cover all thirty Genesis references without adding purchases', () async {
    final store = RecordingGroceryStore();
    final c = GroceryListController(accountKey: 'coverage', storage: store);
    addTearDown(c.dispose);
    await c.initialize();
    expect(genesisGroceryDefaults, hasLength(12));
    expect(
      genesisGroceryDefaults.map((i) => i.ingredientId).toSet(),
      hasLength(12),
    );
    expect(genesisGroceryDefaults.map((i) => i.name).toSet(), {
      'Shelled edamame',
      'Brown rice (cooked)',
      'Mixed vegetables',
      'Red onion',
      'Lemon juice',
      'Snap peas',
      'Low-sodium teriyaki sauce',
      'Feta cheese',
      'Walnuts',
      'Balsamic dressing',
      'Asparagus',
      'Sweet potato (roasted)',
    });
    expect(c.personalLibrary, hasLength(113));
    expect(c.personalLibrary.map((i) => i.id).toSet(), hasLength(113));
    final references = <String>{};
    for (var index = 0; index < 6; index++) {
      for (final item in recipeSnapshot(index).ingredients) {
        references.addAll(item.sourceRefs);
        final saved = c.libraryFor(item);
        expect(saved, isNotNull, reason: item.name);
        expect(saved!.category, item.category);
      }
    }
    expect(references, hasLength(30));
    for (final item in genesisGroceryDefaults) {
      final original = genesisMealOptions
          .skip(3)
          .expand((m) => m.ingredients)
          .firstWhere((i) => i.id == item.ingredientId);
      final saved = c.libraryFor(item)!;
      expect(saved.name, original.name);
      expect(saved.category, backendMealIngredients[original.id]!.category);
      expect(saved.preferredAmount.value, original.amount);
      expect(saved.preferredAmount.unit.name, original.unit.name);
      expect(c.personalLibrary.where((i) => i.name == item.name), hasLength(1));
      expect(c.searchPersonal(item.name).map((i) => i.id), contains(saved.id));
    }
    // Preparation and product distinctions are never folded into these aliases.
    for (final pair in [
      ('tofu-bowl-rice', 'rice-cooked'),
      ('tofu-bowl-rice', 'brown-rice'),
      ('med-salad-onion', 'onions'),
      ('med-salad-lemon', 'lemons'),
    ]) {
      final added = c.libraryFor(
        genesisGroceryDefaults.singleWhere((i) => i.ingredientId == pair.$1),
      )!;
      final original = c.personalLibrary.singleWhere(
        (i) => i.ingredientId == pair.$2 || i.catalogId == pair.$2,
      );
      expect(added.id, isNot(original.id));
    }
    expect(c.items, isEmpty);
    expect(c.savedLists, isEmpty);
    expect(c.recent, isEmpty);
    expect(document(store, c)['catalogLibraryVersion'], 3);
  });

  test('version-two upgrade adds only missing defaults and preserves every existing list and preference', () async {
    final store = RecordingGroceryStore();
    final old = GroceryListController(accountKey: 'upgrade', storage: store);
    await old.initialize();
    final custom = old.addItem(
      'Keep my purchase',
      GroceryAmount(2, GroceryUnit.bottle),
      GroceryCategory.pantry,
    );
    old.setPurchased(custom.id, true);
    old.saveCurrentList('Keep my saved list');
    old.saveGrocery(
      'My own grocery',
      GroceryAmount(3, GroceryUnit.pack),
      GroceryCategory.protein,
    );
    await old.flush();
    final before = document(store, old);
    final newIds = genesisGroceryDefaults.map((i) => i.ingredientId).toSet();
    final previous = (before['personalLibrary'] as List)
        .where((i) => !newIds.contains(i['ingredientId']))
        .toList();
    // A previously deleted old catalog default must stay deleted.
    previous.removeWhere((i) => i['catalogId'] == 'onions');
    before['personalLibrary'] = previous;
    before['catalogLibraryVersion'] = 2;
    store.values[old.storageKey] = jsonEncode(before);
    old.dispose();
    final c = GroceryListController(accountKey: 'upgrade', storage: store);
    addTearDown(c.dispose);
    await c.initialize();
    final after = document(store, c);
    for (final entry in previous) {
      expect(
        (after['personalLibrary'] as List).singleWhere(
          (i) => i['id'] == entry['id'],
        ),
        entry,
      );
    }
    expect(c.personalLibrary, hasLength(previous.length + 12));
    expect(c.personalLibrary.where((i) => i.catalogId == 'onions'), isEmpty);
    expect(
      {...after}
        ..remove('personalLibrary')
        ..remove('catalogLibraryVersion'),
      {...before}
        ..remove('personalLibrary')
        ..remove('catalogLibraryVersion'),
    );
    final first = jsonEncode(after);
    final writes = store.writes.length;
    await c.refreshCatalogLibrary();
    await c.initialize();
    expect(jsonEncode(document(store, c)), first);
    expect(store.writes, hasLength(writes));
    final removed = c.libraryFor(genesisGroceryDefaults.first)!;
    c.removePersonal(removed.id);
    await c.flush();
    await c.refreshCatalogLibrary();
    expect(c.libraryFor(genesisGroceryDefaults.first), isNull);
  });

  test('verified aliases and exact custom groceries retain identities and purchase preferences', () async {
    final store = RecordingGroceryStore();
    const account = 'existing-alias';
    final existing = [
      GroceryLibraryItem(
        id: 'old-rice',
        name: 'My cooked brown rice',
        category: GroceryCategory.grains,
        ingredientId: 'teriyaki-brown-rice',
        preferredAmount: GroceryAmount(500, GroceryUnit.gram),
      ),
      GroceryLibraryItem(
        id: 'my-lemon',
        name: 'Lemon juice',
        category: GroceryCategory.pantry,
        preferredAmount: GroceryAmount(1, GroceryUnit.bottle),
      ),
    ];
    final c = GroceryListController(accountKey: account, storage: store);
    addTearDown(c.dispose);
    store.values[c.storageKey] = jsonEncode(
      savedDocument(account, personal: existing.map((i) => i.toJson()).toList())
        ..['catalogLibraryVersion'] = 2,
    );
    await c.initialize();
    expect(c.personalLibrary, hasLength(12)); // Two retained + ten new.
    for (final item in existing) {
      expect(
        c.personalLibrary.singleWhere((i) => i.id == item.id).toJson(),
        item.toJson(),
      );
    }
    for (var index = 0; index < 6; index++) {
      for (final item in recipeSnapshot(index).ingredients) {
        if (item.name == 'Brown rice (cooked)') {
          expect(c.libraryFor(item)!.id, 'old-rice');
        }
        if (item.name == 'Lemon juice') {
          expect(c.libraryFor(item)!.id, 'my-lemon');
        }
      }
    }
    c.apply(c.preview(recipeSnapshot(1)));
    final juice = c.items.singleWhere((i) => i.name == 'Lemon juice');
    expect(juice.amount!.unit, GroceryUnit.milliliter);
    expect(juice.amount!.value, 10);
    expect(
      c.personalLibrary
          .singleWhere((i) => i.id == 'my-lemon')
          .preferredAmount
          .unit,
      GroceryUnit.bottle,
    );
  });

  test('all six shopping actions retain source IDs, g/mL and nutrition without duplicate library rows', () async {
    final c = GroceryListController(
      accountKey: 'shopping',
      storage: RecordingGroceryStore(),
    );
    addTearDown(c.dispose);
    await c.initialize();
    final originals = jsonEncode(
      genesisMealOptions.map((m) => m.toJson()).toList(),
    );
    final library = jsonEncode(
      c.personalLibrary.map((i) => i.toJson()).toList(),
    );
    for (var index = 0; index < 6; index++) {
      final snapshot = recipeSnapshot(index);
      c.apply(c.preview(snapshot));
      expect(c.items, hasLength(snapshot.ingredients.length));
      for (final item in snapshot.ingredients) {
        final actual = c.items.singleWhere(
          (i) => i.sourceRefs.contains(item.sourceRefs.single),
        );
        expect(actual.ingredientId, item.ingredientId);
        expect(actual.amount!.toJson(), item.amount!.toJson());
        expect(actual.name, item.name);
        expect(actual.preciseRecipeAmount, isTrue);
        expect(actual.shoppingDefault, isFalse);
      }
      final first = jsonEncode(c.items.map((i) => i.toJson()).toList());
      c.apply(c.preview(snapshot));
      expect(jsonEncode(c.items.map((i) => i.toJson()).toList()), first);
      expect(
        jsonEncode(c.personalLibrary.map((i) => i.toJson()).toList()),
        library,
      );
      final option = genesisMealOptions[index + 3];
      final nutrition = backendRecipeMeal(option).nutrition;
      expect(nutrition.calories, option.calories);
      expect(nutrition.proteinGrams, option.proteinGrams);
      expect(nutrition.carbohydrateGrams, option.carbohydrateGrams);
      expect(nutrition.fatGrams, option.fatGrams);
    }
    expect(
      jsonEncode(genesisMealOptions.map((m) => m.toJson()).toList()),
      originals,
    );
    expect(c.savedLists, isEmpty);
  });
}

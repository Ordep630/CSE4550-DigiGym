import 'dart:convert';

import 'package:digigym/data/grocery_catalog.dart';
import 'package:digigym/data/meal_data.dart';
import 'package:digigym/models/grocery_amount.dart';
import 'package:digigym/models/grocery_item.dart';
import 'package:digigym/models/meal.dart';
import 'package:digigym/services/grocery_list_controller.dart';
import 'package:digigym/services/meal_plan_grocery_adapter.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_313_groceries_test.dart' show GroceryMemoryStore;

List<Map<String, dynamic>> rows(GroceryListController c) =>
    c.items.map((i) => i.toJson()).toList();
List<Map<String, dynamic>> library(GroceryListController c) =>
    c.personalLibrary.map((i) => i.toJson()).toList();

void main() {
  test('legacy pure-generation quantities retain their original dimension in the library', () {
    final c = GroceryListController(accountKey: 'legacy-quantities');
    addTearDown(c.dispose);
    c.reconcile([mealCatalog.first]);
    for (final item in c.items) {
      final original = mergeIngredientQuantities(item.quantities);
      expect(original, hasLength(1));
      expect(
        c.libraryFor(item)!.preferredAmount.toJson(),
        GroceryAmount.ingredient(original.single).toJson(),
      );
      expect(item.amount, isNull);
    }
  });
  test('exact manual catalog aliases share one preference; replacement preserves deliberately separate snapshot rows', () {
    final c = GroceryListController(accountKey: 'aliases');
    addTearDown(c.dispose);
    c.addItem(
      'Bananas',
      GroceryAmount(7, GroceryUnit.whole),
      GroceryCategory.produce,
    );
    final pref = c.personalLibrary.single;
    c.addCatalog(groceryCatalog.first);
    expect(c.personalLibrary.single.id, pref.id);
    expect(c.personalLibrary.single.preferredAmount.label, '7 whole');
    final template = c.saveCurrentList('Separate purchases');
    expect(template.entries, hasLength(2));
    c.loadSavedList(template.id, replace: true);
    expect(c.items, hasLength(2));
    expect(c.items.map((i) => i.amount!.label).toSet(), {'7 whole', '3 whole'});
  });
  test('old records migrate additively and idempotently, preserving every shopping field and prior preference', () async {
    final store = GroceryMemoryStore();
    final c = GroceryListController(accountKey: 'old', storage: store);
    await c.initialize();
    final source = GroceryPlanSnapshot.recommended(mealCatalog);
    c.apply(c.preview(source));
    final avocado = c.items.firstWhere((i) => i.ingredientId == 'avocado');
    c.edit(
      avocado.id,
      name: avocado.name,
      amount: GroceryAmount(4, GroceryUnit.whole),
      category: avocado.category,
    );
    final snack = c.addItem(
      'Snack',
      GroceryAmount(2, GroceryUnit.pack),
      GroceryCategory.pantry,
    );
    c.edit(
      snack.id,
      name: snack.name,
      amount: GroceryAmount(7, GroceryUnit.pack),
      category: snack.category,
    );
    c.setPurchased(snack.id, true);
    final before = rows(c);
    await c.flush();
    final old = jsonDecode(store.values[c.storageKey]!) as Map<String, dynamic>;
    old.remove('personalLibraryVersion');
    old.remove('catalogLibraryVersion');
    old.remove('savedLists');
    old['personalLibrary'] = [
      c.personalLibrary.singleWhere((i) => i.name == 'Snack').toJson()
        ..remove('catalogId')
        ..remove('ingredientId')
        ..remove('sourceRefs'),
    ];
    store.values[c.storageKey] = jsonEncode(old);
    c.dispose();
    final migrated = GroceryListController(accountKey: 'old', storage: store);
    await migrated.initialize();
    await migrated.flush();
    expect(rows(migrated), before);
    for (final entry in groceryCatalog) {
      expect(
        migrated.libraryFor(
          GroceryItem(
            id: entry.id,
            name: entry.name,
            category: entry.category,
            catalogId: entry.id,
          ),
        ),
        isNotNull,
      );
    }
    expect(
      migrated.personalLibrary
          .singleWhere((i) => i.name == 'Avocado')
          .preferredAmount
          .label,
      '4 whole',
    );
    expect(
      migrated.personalLibrary
          .singleWhere((i) => i.name == 'Snack')
          .preferredAmount
          .label,
      '2 pack',
    );
    final prefs = library(migrated);
    migrated.dispose();
    final next = GroceryListController(accountKey: 'old', storage: store);
    addTearDown(next.dispose);
    await next.initialize();
    expect(rows(next), before);
    expect(library(next), prefs);
    expect(next.sourceMatches(source), isTrue);
  });

  test('catalog custom and library-only saving preserve independent quantities checks and stable membership', () {
    final c = GroceryListController(accountKey: 'prefs');
    addTearDown(c.dispose);
    expect(c.personalLibrary, isEmpty);
    final banana = c.addCatalog(groceryCatalog.first);
    final pref = c.personalLibrary.single;
    c.edit(
      banana.id,
      name: banana.name,
      amount: GroceryAmount(9, GroceryUnit.whole),
      category: banana.category,
    );
    c.setPurchased(banana.id, true);
    expect(c.personalLibrary.single.preferredAmount.label, '3 whole');
    final edited = c.editPersonal(
      pref.id,
      name: 'Usual bananas',
      amount: GroceryAmount(6, GroceryUnit.whole),
      category: GroceryCategory.produce,
    );
    expect(c.personalMember(edited)!.id, banana.id);
    expect(c.items.single.amount!.label, '9 whole');
    expect(c.items.single.purchased, isTrue);
    c.remove(banana.id);
    expect(c.personalLibrary, hasLength(1));
    final added = c.addPersonal(edited);
    expect(added.amount!.label, '6 whole');
    expect(added.purchased, isFalse);
    expect(c.addPersonal(edited).id, added.id);
    expect(c.items, hasLength(1));
    final snack = c.addCustom('Usual snack');
    final snackPreference = c.libraryFor(snack)!;
    c.edit(
      snack.id,
      name: 'Trip-only label',
      amount: GroceryAmount(2, GroceryUnit.count),
      category: GroceryCategory.grains,
    );
    expect(c.personalMember(snackPreference)!.id, snack.id);
    expect(
      c.personalLibrary.singleWhere((i) => i.id == snackPreference.id).name,
      'Usual snack',
    );
    expect(c.personalLibrary, hasLength(2));
    final before = rows(c);
    c.saveGrocery(
      'Broccoli',
      GroceryAmount(1, GroceryUnit.pound),
      GroceryCategory.produce,
      catalogId: 'broccoli',
    );
    c.saveGrocery(
      'Broccoli',
      GroceryAmount(8, GroceryUnit.pound),
      GroceryCategory.produce,
      catalogId: 'broccoli',
    );
    expect(rows(c), before);
    expect(c.personalLibrary, hasLength(3));
    expect(
      c.personalLibrary
          .singleWhere((i) => i.catalogId == 'broccoli')
          .preferredAmount
          .label,
      '1 lb',
    );
    expect(groceryCatalog, hasLength(90));
  });

  test('deliberate library deletion never cascades into lists or resurrects after restart', () async {
    final store = GroceryMemoryStore();
    final c = GroceryListController(accountKey: 'delete', storage: store);
    await c.initialize();
    final shopping = c.addCatalog(groceryCatalog.first);
    final saved = c.libraryFor(shopping)!;
    final list = c.saveCurrentList('Weekly');
    final before = rows(c);
    c.removePersonal(saved.id);
    expect(rows(c), before);
    expect(c.savedLists.single.toJson(), list.toJson());
    await c.flush();
    c.dispose();
    final next = GroceryListController(accountKey: 'delete', storage: store);
    addTearDown(next.dispose);
    await next.initialize();
    expect(next.personalLibrary, hasLength(100));
    expect(next.personalLibrary.any((i) => i.id == saved.id), isFalse);
    expect(rows(next), before);
    next.clearList();
    next.loadSavedList(list.id, replace: true);
    expect(next.personalLibrary, hasLength(100));
    expect(next.personalLibrary.any((i) => i.id == saved.id), isFalse);
    expect(next.items, hasLength(1));
  });

  test('snapshots omit checks validate names and require explicit duplicate overwrite', () {
    final c = GroceryListController(accountKey: 'save');
    addTearDown(c.dispose);
    expect(() => c.saveCurrentList('Empty'), throwsStateError);
    final item = c.addItem(
      'Eggs',
      GroceryAmount(12, GroceryUnit.count),
      GroceryCategory.dairyAndEggs,
    );
    c.setPurchased(item.id, true);
    final before = rows(c);
    final prefs = library(c);
    expect(() => c.saveCurrentList(' '), throwsArgumentError);
    final saved = c.saveCurrentList('Weekly');
    expect(
      (saved.toJson()['entries'] as List).single.containsKey('purchased'),
      isFalse,
    );
    expect(saved.entries.single.purchased, isFalse);
    expect(rows(c), before);
    expect(library(c), prefs);
    expect(() => c.saveCurrentList('weekly'), throwsStateError);
    c.edit(
      item.id,
      name: item.name,
      amount: GroceryAmount(24, GroceryUnit.count),
      category: item.category,
    );
    expect(saved.entries.single.amount!.label, '12 count');
    final updated = c.saveCurrentList('Weekly', overwriteId: saved.id);
    expect(updated.id, saved.id);
    expect(updated.createdAt, saved.createdAt);
    expect(updated.entries.single.amount!.label, '24 count');
    expect(c.savedLists, hasLength(1));
  });

  test('repeated merge preserves manual quantities checks and adds missing groceries unchecked', () {
    final c = GroceryListController(accountKey: 'merge');
    addTearDown(c.dispose);
    c.addCatalog(groceryCatalog.first);
    c.addCatalog(groceryCatalog[1]);
    final saved = c.saveCurrentList('Fruit');
    c.clearList();
    final current = c.addCatalog(groceryCatalog.first);
    c.edit(
      current.id,
      name: current.name,
      amount: GroceryAmount(8, GroceryUnit.whole),
      category: current.category,
    );
    c.setPurchased(current.id, true);
    final before = c.items.single.toJson();
    final prefs = library(c);
    c.loadSavedList(saved.id, replace: false);
    c.loadSavedList(saved.id, replace: false);
    expect(c.items, hasLength(2));
    expect(
      c.items
          .singleWhere((i) => i.catalogId == groceryCatalog.first.id)
          .toJson(),
      before,
    );
    expect(
      c.items.singleWhere((i) => i.catalogId == groceryCatalog[1].id).purchased,
      isFalse,
    );
    expect(library(c), prefs);
  });

  test('unmapped incompatible manual measurements stay distinct through repeated merge', () {
    final c = GroceryListController(accountKey: 'units');
    addTearDown(c.dispose);
    c.addItem(
      'Market special',
      GroceryAmount(1, GroceryUnit.pound),
      GroceryCategory.pantry,
    );
    final saved = c.saveCurrentList('Weight');
    c.clearList();
    c.addItem(
      'Market special',
      GroceryAmount(1, GroceryUnit.bottle),
      GroceryCategory.pantry,
    );
    c.loadSavedList(saved.id, replace: false);
    c.loadSavedList(saved.id, replace: false);
    expect(c.items, hasLength(2));
    expect(c.items.map((i) => i.amount!.unit).toSet(), {
      GroceryUnit.pound,
      GroceryUnit.bottle,
    });
  });

  test('replace uses unchecked independent copies and keeps source requirements and templates', () {
    final c = GroceryListController(accountKey: 'replace');
    addTearDown(c.dispose);
    c.apply(c.preview(GroceryPlanSnapshot.recommended([mealCatalog.first])));
    for (final i in c.items) {
      c.setPurchased(i.id, true);
    }
    final saved = c.saveCurrentList('Prep');
    final json = saved.toJson();
    c.addCustom('Current only');
    final prefs = library(c);
    c.loadSavedList(saved.id, replace: true);
    expect(c.items.length, saved.entries.length);
    expect(c.purchasedCount, 0);
    expect(c.progress, 0);
    expect(c.hasGenerated, isFalse);
    expect(c.savedLists.single.toJson(), json);
    expect(library(c), prefs);
    expect(
      c.items.map((i) => i.amount!.toJson()),
      saved.entries.map((i) => i.amount!.toJson()),
    );
  });

  test('rename delete Reset Clear and restart retain independent templates and account isolation', () async {
    final store = GroceryMemoryStore();
    final c = GroceryListController(accountKey: 'templates', storage: store);
    await c.initialize();
    final item = c.addCatalog(groceryCatalog.first);
    final saved = c.saveCurrentList('Weekly');
    c.setPurchased(item.id, true);
    c.resetCheckmarks();
    c.renameSavedList(saved.id, 'Essentials');
    c.saveCurrentList('Other');
    expect(() => c.renameSavedList(saved.id, 'other'), throwsArgumentError);
    c.clearList();
    await c.flush();
    final prefs = library(c);
    c.dispose();
    final next = GroceryListController(accountKey: 'templates', storage: store);
    addTearDown(next.dispose);
    await next.initialize();
    expect(next.items, isEmpty);
    expect(next.savedLists, hasLength(2));
    expect(library(next), prefs);
    next.deleteSavedList(saved.id);
    expect(next.savedLists, hasLength(1));
    expect(library(next), prefs);
    expect(next.items, isEmpty);
    await next.flush();
    final other = GroceryListController(accountKey: 'other', storage: store);
    addTearDown(other.dispose);
    await other.initialize();
    expect(other.personalLibrary, hasLength(101));
    expect(other.savedLists, isEmpty);
    final foreign = store.values[next.storageKey]!;
    store.values[other.storageKey] = foreign;
    await other.retryLoad();
    expect(other.ready, isFalse);
    expect(store.values[other.storageKey], foreign);
    final incomplete = jsonEncode({'version': 1, 'account': 'other'});
    store.values[other.storageKey] = incomplete;
    await other.retryLoad();
    expect(other.ready, isFalse);
    expect(store.values[other.storageKey], incomplete);
  });

  test('only explicitly accepted ingredients enter the library and recipes remain unchanged', () {
    final c = GroceryListController(accountKey: 'recipe');
    addTearDown(c.dispose);
    final source = GroceryPlanSnapshot.recommended([mealCatalog.first]);
    final before = source.ingredients.map((i) => i.toJson()).toList();
    final preview = c.preview(source);
    expect(c.personalLibrary, isEmpty);
    expect(c.items, isEmpty);
    c.apply(preview);
    expect(c.personalLibrary.length, c.items.length);
    expect(source.ingredients.map((i) => i.toJson()).toList(), before);
    final saved = c.personalLibrary.first;
    c.removePersonal(saved.id);
    c.acknowledgeUnchangedSource(source);
    expect(c.personalLibrary.any((i) => i.id == saved.id), isFalse);
  });
}

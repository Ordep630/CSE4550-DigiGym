import 'dart:convert';

import 'package:digigym/data/grocery_catalog.dart';
import 'package:digigym/data/meal_data.dart';
import 'package:digigym/models/grocery_amount.dart';
import 'package:digigym/models/meal.dart';
import 'package:digigym/services/grocery_list_controller.dart';
import 'package:digigym/services/meal_plan_grocery_adapter.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_313_groceries_test.dart' show GroceryMemoryStore;

void main() {
  test('personal library is independent from list quantities checks removals and catalog', () async {
    final store = GroceryMemoryStore();
    final c = GroceryListController(accountKey: 'library', storage: store);
    await c.initialize();
    final item = c.addItem(
      'Weekend oats',
      GroceryAmount(2, GroceryUnit.bag),
      GroceryCategory.pantry,
    );
    final template = c.personalLibrary.single;
    c.setPurchased(item.id, true);
    c.edit(
      item.id,
      name: item.name,
      amount: GroceryAmount(7, GroceryUnit.bag),
      category: item.category,
    );
    expect(template.preferredAmount.label, '2 bag');
    expect(c.personalLibrary.single.toJson(), template.toJson());
    expect(c.progress, 1);
    c.remove(item.id);
    expect(c.items, isEmpty);
    expect(c.progress, 0);
    expect(c.personalLibrary.single.id, template.id);
    final added = c.addPersonal(template);
    expect(added.amount!.label, '2 bag');
    expect(added.purchased, isFalse);
    expect(c.personalLibrary, hasLength(1));
    expect(groceryCatalog, hasLength(90));
    c.addCatalog(groceryCatalog.first);
    expect(c.items, hasLength(2));
    expect(c.personalLibrary, hasLength(2));
    await c.flush();
    c.dispose();
    final restored = GroceryListController(
      accountKey: 'library',
      storage: store,
    );
    addTearDown(restored.dispose);
    await restored.initialize();
    expect(
      restored.personalLibrary.singleWhere((i) => i.id == template.id).toJson(),
      template.toJson(),
    );
    expect(restored.items.length, 2);
  });

  test('stable personal IDs avoid exact-name/category duplicates and support search', () {
    final c = GroceryListController(accountKey: 'a');
    addTearDown(c.dispose);
    c.addItem(
      ' My  oats ',
      GroceryAmount(2, GroceryUnit.pound),
      GroceryCategory.pantry,
    );
    final saved = c.personalLibrary.single;
    c.addItem(
      'my oats',
      GroceryAmount(4, GroceryUnit.pound),
      GroceryCategory.pantry,
    );
    expect(c.personalLibrary, hasLength(1));
    expect(c.personalLibrary.any((i) => i.id == saved.id), isTrue);
    expect(c.personalLibrary.single.preferredAmount.label, '2 lb');
    expect(c.searchPersonal('OATS my'), hasLength(1));
    expect(
      c.searchPersonal('oats', category: GroceryCategory.produce),
      isEmpty,
    );
    c.addItem(
      'Bananas',
      GroceryAmount(6, GroceryUnit.whole),
      GroceryCategory.produce,
    );
    expect(c.personalLibrary, hasLength(2));
  });

  test('old version-1 data is read verbatim with reusable preferences from manual history', () async {
    final store = GroceryMemoryStore();
    final original = GroceryListController(accountKey: 'old', storage: store);
    await original.initialize();
    final source = GroceryPlanSnapshot.recommended([mealCatalog.first]);
    original.apply(original.preview(source));
    final manual = original.addItem(
      'Old preferred snack',
      GroceryAmount(2, GroceryUnit.count),
      GroceryCategory.pantry,
    );
    original.setPurchased(original.items.first.id, true);
    original.edit(
      manual.id,
      name: manual.name,
      amount: GroceryAmount(3, GroceryUnit.count),
      category: manual.category,
    );
    original.remove(original.items.firstWhere((i) => !i.custom).id);
    final removedCustom = original.addCustom('Previous saved item');
    original.remove(removedCustom.id);
    await original.flush();
    final before = original.items.map((i) => i.toJson()).toList();
    final legacy =
        jsonDecode(store.values[original.storageKey]!) as Map<String, dynamic>;
    legacy.remove('personalLibrary');
    legacy.remove('personalLibraryVersion');
    final legacyRaw = jsonEncode(legacy);
    store.values[original.storageKey] = legacyRaw;
    original.dispose();
    final c = GroceryListController(accountKey: 'old', storage: store);
    addTearDown(c.dispose);
    await c.initialize();
    expect(c.ready, isTrue);
    expect(c.items.map((i) => i.toJson()).toList(), before);
    expect(c.sourceMatches(source), isTrue);
    await c.flush();
    final migrated =
        jsonDecode(store.values[c.storageKey]!) as Map<String, dynamic>;
    expect(migrated['generated'], legacy['generated']);
    expect(migrated['custom'], legacy['custom']);
    expect(migrated['personalLibraryVersion'], 2);
    expect(
      c.personalLibrary.map((i) => i.name),
      containsAll(['Old preferred snack', 'Previous saved item']),
    );
    c.setPurchased(manual.id, true);
    c.resetCheckmarks();
    await c.flush();
    expect(
      (jsonDecode(store.values[c.storageKey]!) as Map).containsKey(
        'personalLibrary',
      ),
      isTrue,
    );
  });

  test('reset changes only current checkmarks and persists with metadata and library intact', () async {
    final store = GroceryMemoryStore();
    final c = GroceryListController(accountKey: 'reset', storage: store);
    await c.initialize();
    final source = GroceryPlanSnapshot.recommended([mealCatalog.first]);
    c.apply(c.preview(source));
    c.addItem(
      'Reset snack',
      GroceryAmount(1.5, GroceryUnit.bag),
      GroceryCategory.pantry,
    );
    for (final i in c.items) {
      c.setPurchased(i.id, true);
    }
    final expected = c.items
        .map((i) => {...i.toJson(), 'purchased': false})
        .toList();
    final library = c.personalLibrary.map((i) => i.toJson()).toList();
    expect(c.resetCheckmarks(), isTrue);
    expect(c.items.map((i) => i.toJson()).toList(), expected);
    expect(c.progress, 0);
    expect(c.sourceMatches(source), isTrue);
    expect(c.personalLibrary.map((i) => i.toJson()).toList(), library);
    expect(c.resetCheckmarks(), isFalse);
    await c.flush();
    c.dispose();
    final restored = GroceryListController(accountKey: 'reset', storage: store);
    addTearDown(restored.dispose);
    await restored.initialize();
    expect(restored.items.map((i) => i.toJson()).toList(), expected);
  });

  test('clear persists an empty list but keeps library recents catalog and prior removals', () async {
    final store = GroceryMemoryStore();
    final c = GroceryListController(accountKey: 'clear', storage: store);
    await c.initialize();
    final source = GroceryPlanSnapshot.recommended([mealCatalog.first]);
    c.apply(c.preview(source));
    final deliberatelyRemoved = c.items.first.id;
    c.remove(deliberatelyRemoved);
    c.addItem(
      'Clear snack',
      GroceryAmount(2, GroceryUnit.pack),
      GroceryCategory.pantry,
    );
    final saved = c.personalLibrary.singleWhere((i) => i.name == 'Clear snack');
    final recent = c.recent.map((i) => i.toJson()).toList();
    expect(c.clearList(), isTrue);
    expect(c.items, isEmpty);
    expect(c.progress, 0);
    expect(c.hasGenerated, isFalse);
    expect(c.sourceId, isNull);
    expect(c.personalLibrary.any((i) => i.id == saved.id), isTrue);
    expect(c.recent.map((i) => i.toJson()).toList(), recent);
    expect(groceryCatalog.length, 90);
    expect(c.clearList(), isFalse);
    await c.flush();
    c.dispose();
    final restored = GroceryListController(accountKey: 'clear', storage: store);
    addTearDown(restored.dispose);
    await restored.initialize();
    expect(restored.items, isEmpty);
    expect(restored.personalLibrary.any((i) => i.id == saved.id), isTrue);
    expect(restored.preview(source).changesList, isTrue);
    expect(restored.items, isEmpty, reason: 'A preview is not a purchase.');
    restored.apply(restored.preview(source));
    expect(restored.items.any((i) => i.id == deliberatelyRemoved), isFalse);
    expect(
      restored.items,
      isNotEmpty,
      reason: 'Explicit generation is available again.',
    );
  });

  test(
    'personal library and cleared state never attach to another account',
    () async {
      final store = GroceryMemoryStore();
      final a = GroceryListController(accountKey: 'a', storage: store);
      await a.initialize();
      a.addCustom('Only account A');
      a.clearList();
      await a.flush();
      final b = GroceryListController(accountKey: 'b', storage: store);
      await b.initialize();
      expect(b.items, isEmpty);
      expect(b.personalLibrary, isEmpty);
      expect(a.personalLibrary, hasLength(1));
      a.dispose();
      b.dispose();
    },
  );

  test('all twenty units serialize with correct groups and bounded numeric validation', () {
    expect(GroceryUnit.values, hasLength(20));
    expect(
      GroceryUnit.values.where((u) => u.group == GroceryUnitGroup.volume),
      hasLength(8),
    );
    expect(
      GroceryUnit.values.where((u) => u.group == GroceryUnitGroup.packaging),
      hasLength(6),
    );
    for (final unit in GroceryUnit.values) {
      final amount = GroceryAmount(2, unit);
      expect(GroceryAmount.fromJson(amount.toJson()).toJson(), amount.toJson());
      for (final bad in ['', '-1', '0', '1e4', 'NaN', '1.2345']) {
        expect(
          GroceryAmount.parse(bad, unit),
          isNull,
          reason: '${unit.name} $bad',
        );
      }
    }
    expect(GroceryAmount.parse('0.125', GroceryUnit.teaspoon), isNotNull);
    expect(GroceryAmount.parse('0.5', GroceryUnit.bag), isNotNull);
    expect(GroceryAmount.parse('1.5', GroceryUnit.whole), isNull);
    expect(GroceryAmount(1, GroceryUnit.cup).label, '1 cup');
    expect(GroceryAmount(2, GroceryUnit.cup).label, '2 cups');
    expect(
      () => GroceryAmount.fromJson({'micros': 1000000, 'unit': 'unknown'}),
      throwsArgumentError,
    );
  });

  test('compatible math is correct while count packages weight and volume stay distinct', () {
    expect(
      GroceryAmount(1, GroceryUnit.pound).converted(GroceryUnit.ounce)!.value,
      16,
    );
    expect(
      GroceryAmount(
        1,
        GroceryUnit.cup,
      ).converted(GroceryUnit.fluidOunce)!.value,
      closeTo(8, .000001),
    );
    expect(
      GroceryAmount(
        3,
        GroceryUnit.teaspoon,
      ).converted(GroceryUnit.tablespoon)!.value,
      1,
    );
    for (final unit in [
      GroceryUnit.whole,
      GroceryUnit.count,
      ...GroceryUnit.values.where((u) => u.group == GroceryUnitGroup.packaging),
      GroceryUnit.liter,
    ]) {
      expect(GroceryAmount(2.5, GroceryUnit.ounce).converted(unit), isNull);
    }
    expect(
      GroceryAmount(1, GroceryUnit.bag).converted(GroceryUnit.box),
      isNull,
    );
    expect(
      GroceryAmount(1, GroceryUnit.whole).converted(GroceryUnit.count),
      isNull,
    );
  });
}

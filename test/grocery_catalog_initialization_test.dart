import 'dart:async';
import 'dart:convert';

import 'package:digigym/data/grocery_catalog.dart';
import 'package:digigym/models/grocery_amount.dart';
import 'package:digigym/models/grocery_item.dart';
import 'package:digigym/models/meal.dart';
import 'package:digigym/services/grocery_list_controller.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_313_groceries_test.dart' show GroceryMemoryStore;

class RecordingGroceryStore extends GroceryMemoryStore {
  final writes = <String>[];
  @override
  Future<void> set(String key, String? value) async {
    await super.set(key, value);
    writes.add(key);
  }
}

class _BlockedWriteStore extends RecordingGroceryStore {
  final started = Completer<void>();
  final release = Completer<void>();
  int active = 0, maximumActive = 0;
  @override
  Future<void> set(String key, String? value) async {
    active++;
    if (active > maximumActive) maximumActive = active;
    try {
      if (!started.isCompleted) {
        started.complete();
        await release.future;
      }
      await super.set(key, value);
    } finally {
      active--;
    }
  }
}

class _BlockedReadStore extends RecordingGroceryStore {
  final oldRead = Completer<String?>();
  String? blockedKey;
  @override
  Future<String?> get(String key) =>
      key == blockedKey ? oldRead.future : super.get(key);
}

Map<String, dynamic> savedDocument(
  String account, {
  List<Map<String, dynamic>> personal = const [],
}) => {
  'version': 1,
  'account': account,
  'generated': [],
  'custom': [],
  'removed': [],
  'recent': [],
  'personalLibrary': personal,
  'personalLibraryVersion': 2,
  'savedLists': [],
  'nextCustom': 0,
  'sourceId': null,
  'sourceName': null,
  'contributions': {},
};

GroceryItem catalogItem(GroceryCatalogEntry entry) => GroceryItem(
  id: entry.id,
  name: entry.name,
  category: entry.category,
  amount: entry.amount,
  catalogId: entry.id,
);

Map<String, dynamic> document(
  RecordingGroceryStore store,
  GroceryListController c,
) => jsonDecode(store.values[c.storageKey]!) as Map<String, dynamic>;

void main() {
  test(
    'fresh account receives all 90 defaults once, only in its library',
    () async {
      final store = RecordingGroceryStore();
      final c = GroceryListController(accountKey: 'fresh', storage: store);
      addTearDown(c.dispose);
      await c.initialize();
      expect(c.ready, isTrue);
      expect(c.error, isNull);
      expect(c.personalLibrary, hasLength(90));
      for (final entry in groceryCatalog) {
        final saved = c.libraryFor(catalogItem(entry))!;
        expect(saved.name, entry.name);
        expect(saved.category, entry.category);
        expect(saved.preferredAmount.toJson(), entry.amount.toJson());
      }
      expect(c.items, isEmpty);
      expect(c.savedLists, isEmpty);
      expect(c.recent, isEmpty);
      expect(document(store, c)['catalogLibraryVersion'], 1);
      expect(store.writes, [c.storageKey]);
      final before = store.values[c.storageKey];
      await c.initialize();
      final next = GroceryListController(accountKey: 'fresh', storage: store);
      addTearDown(next.dispose);
      await next.initialize();
      expect(
        next.personalLibrary.map((i) => i.toJson()),
        c.personalLibrary.map((i) => i.toJson()),
      );
      expect(store.writes, hasLength(1));
      expect(store.values[c.storageKey], before);
    },
  );

  test(
    'existing identities and edited preferences survive an additive merge',
    () async {
      final store = RecordingGroceryStore();
      final fixture = GroceryListController(accountKey: 'existing');
      addTearDown(fixture.dispose);
      final bananas = fixture.saveGrocery(
        'Bananas',
        GroceryAmount(3, GroceryUnit.whole),
        GroceryCategory.produce,
        catalogId: 'bananas',
      );
      fixture.editPersonal(
        bananas.id,
        name: 'My breakfast fruit',
        amount: GroceryAmount(7, GroceryUnit.box),
        category: GroceryCategory.pantry,
      );
      fixture.saveGrocery(
        ' APPLES ',
        GroceryAmount(2, GroceryUnit.pound),
        GroceryCategory.produce,
      );
      fixture.saveGrocery(
        'My spice blend',
        GroceryAmount(5, GroceryUnit.teaspoon),
        GroceryCategory.pantry,
      );
      final shopping = fixture.addItem(
        'Trip snack',
        GroceryAmount(2, GroceryUnit.pack),
        GroceryCategory.pantry,
      );
      fixture.setPurchased(shopping.id, true);
      final list = fixture.saveCurrentList('Keep this snapshot');
      final before = savedDocument(
        'existing',
        personal: fixture.personalLibrary.map((i) => i.toJson()).toList(),
      );
      final generated = GroceryItem(
        id: 'old-suggestion',
        name: 'Keep generated row',
        category: GroceryCategory.produce,
        amount: GroceryAmount(9, GroceryUnit.ounce),
        sourceRefs: const ['old-plan'],
      ).toJson();
      before.addAll({
        'custom': fixture.items.map((i) => i.toJson()).toList(),
        'generated': [generated],
        'removed': ['old-suggestion'],
        'recent': fixture.recent.map((i) => i.toJson()).toList(),
        'savedLists': [list.toJson()],
        'sourceId': 'old-plan',
        'sourceName': 'Saved source',
        'contributions': {
          'active-plan': [generated],
        },
        'nextCustom': 1,
      });
      store.values[fixture.storageKey] = jsonEncode(before);
      final c = GroceryListController(accountKey: 'existing', storage: store);
      addTearDown(c.dispose);
      await c.initialize();
      for (final pref in fixture.personalLibrary) {
        expect(
          c.personalLibrary.singleWhere((i) => i.id == pref.id).toJson(),
          pref.toJson(),
        );
      }
      for (final entry in groceryCatalog) {
        expect(c.libraryFor(catalogItem(entry)), isNotNull, reason: entry.id);
      }
      expect(c.personalLibrary, hasLength(92));
      expect(
        c.personalLibrary.where((i) => i.catalogId == 'bananas'),
        hasLength(1),
      );
      expect(
        c.personalLibrary.where((i) => i.name.toLowerCase() == 'apples'),
        hasLength(1),
      );
      final dry = groceryCatalog.firstWhere((i) => i.id == 'white-rice');
      final cooked = groceryCatalog.firstWhere((i) => i.id == 'rice-cooked');
      expect(
        c.libraryFor(catalogItem(dry))!.id,
        isNot(c.libraryFor(catalogItem(cooked))!.id),
      );
      final after = document(store, c)
        ..remove('catalogLibraryVersion')
        ..remove('personalLibrary');
      expect(
        after,
        Map<String, dynamic>.from(before)..remove('personalLibrary'),
      );
    },
  );

  test(
    'deleted defaults stay deleted without changing either saved list',
    () async {
      final store = RecordingGroceryStore();
      final c = GroceryListController(accountKey: 'deleted', storage: store);
      await c.initialize();
      final saved = c.libraryFor(catalogItem(groceryCatalog.first))!;
      c.addPersonal(saved);
      final list = c.saveCurrentList('Weekly');
      final shopping = c.items.map((i) => i.toJson()).toList();
      c.removePersonal(saved.id);
      await c.flush();
      c.dispose();
      final writes = store.writes.length;
      final next = GroceryListController(accountKey: 'deleted', storage: store);
      addTearDown(next.dispose);
      await next.initialize();
      expect(next.personalLibrary, hasLength(89));
      expect(next.libraryFor(catalogItem(groceryCatalog.first)), isNull);
      expect(next.items.map((i) => i.toJson()).toList(), shopping);
      expect(next.savedLists.single.toJson(), list.toJson());
      expect(store.writes, hasLength(writes));
    },
  );

  test('failed persistence leaves the stored document and marker untouched until retry', () async {
    final store = RecordingGroceryStore()..failWrite = true;
    final c = GroceryListController(accountKey: 'retry', storage: store);
    addTearDown(c.dispose);
    final before = jsonEncode(savedDocument('retry'));
    store.values[c.storageKey] = before;
    await c.initialize();
    expect(c.ready, isTrue);
    expect(c.error, isNotNull);
    expect(c.personalLibrary, hasLength(90));
    expect(store.values[c.storageKey], before);
    expect(document(store, c).containsKey('catalogLibraryVersion'), isFalse);
    store.failWrite = false;
    await c.retrySave();
    expect(c.error, isNull);
    expect(document(store, c)['catalogLibraryVersion'], 1);
    expect((document(store, c)['personalLibrary'] as List), hasLength(90));
  });

  test(
    'initialization shares the write queue with subsequent preference edits',
    () async {
      final store = _BlockedWriteStore();
      final c = GroceryListController(accountKey: 'queued', storage: store);
      addTearDown(c.dispose);
      final initialized = c.initialize();
      await store.started.future;
      final saved = c.libraryFor(catalogItem(groceryCatalog.first))!;
      c.editPersonal(
        saved.id,
        name: 'My bananas',
        amount: GroceryAmount(8, GroceryUnit.whole),
        category: GroceryCategory.produce,
      );
      c.removePersonal(c.libraryFor(catalogItem(groceryCatalog[1]))!.id);
      store.release.complete();
      await initialized;
      await c.flush();
      expect(store.maximumActive, 1);
      final next = GroceryListController(accountKey: 'queued', storage: store);
      addTearDown(next.dispose);
      await next.initialize();
      expect(
        next.libraryFor(catalogItem(groceryCatalog.first))!.name,
        'My bananas',
      );
      expect(
        next
            .libraryFor(catalogItem(groceryCatalog.first))!
            .preferredAmount
            .label,
        '8 whole',
      );
      expect(next.libraryFor(catalogItem(groceryCatalog[1])), isNull);
      expect(document(store, c)['catalogLibraryVersion'], 1);
    },
  );

  test(
    'failed or corrupt reads never seed or overwrite an account document',
    () async {
      for (final raw in [
        '{',
        jsonEncode(savedDocument('wrong-owner')),
        jsonEncode(savedDocument('broken')..['personalLibrary'] = [{}]),
      ]) {
        final store = RecordingGroceryStore();
        final c = GroceryListController(accountKey: 'broken', storage: store);
        addTearDown(c.dispose);
        store.values[c.storageKey] = raw;
        await c.initialize();
        expect(c.ready, isFalse);
        expect(c.personalLibrary, isEmpty);
        expect(store.values[c.storageKey], raw);
        expect(store.writes, isEmpty);
      }
      final store = RecordingGroceryStore()..failRead = true;
      final c = GroceryListController(accountKey: 'read-retry', storage: store);
      addTearDown(c.dispose);
      await c.initialize();
      expect(c.ready, isFalse);
      expect(store.writes, isEmpty);
      store.failRead = false;
      await c.retryLoad();
      expect(c.personalLibrary, hasLength(90));
    },
  );

  test(
    'a late read from a disposed account cannot seed or mix another library',
    () async {
      final store = _BlockedReadStore();
      final old = GroceryListController(
        accountKey: 'old-account',
        storage: store,
      );
      store.blockedKey = old.storageKey;
      final oldLoad = old.initialize();
      old.dispose();
      final current = GroceryListController(
        accountKey: 'new-account',
        storage: store,
      );
      addTearDown(current.dispose);
      await current.initialize();
      current.saveGrocery(
        'New account only',
        GroceryAmount(1, GroceryUnit.bag),
        GroceryCategory.pantry,
      );
      await current.flush();
      store.oldRead.complete(jsonEncode(savedDocument('old-account')));
      await oldLoad;
      expect(old.personalLibrary, isEmpty);
      expect(store.values.containsKey(old.storageKey), isFalse);
      expect(current.personalLibrary, hasLength(91));
      final other = GroceryListController(
        accountKey: 'third-account',
        storage: store,
      );
      addTearDown(other.dispose);
      await other.initialize();
      expect(other.personalLibrary, hasLength(90));
      expect(
        other.personalLibrary.any((i) => i.name == 'New account only'),
        isFalse,
      );
      expect(
        other.personalLibrary
            .map((i) => i.id)
            .toSet()
            .intersection(current.personalLibrary.map((i) => i.id).toSet()),
        isEmpty,
      );
    },
  );

  test('session-only initialization provides defaults without adding shopping entries', () async {
    final c = GroceryListController(accountKey: 'session-only');
    addTearDown(c.dispose);
    await c.initialize();
    await c.initialize();
    expect(c.personalLibrary, hasLength(90));
    expect(c.items, isEmpty);
    expect(c.savedLists, isEmpty);
  });
}

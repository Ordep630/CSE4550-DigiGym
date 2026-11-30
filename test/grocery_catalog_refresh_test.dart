import 'dart:async';
import 'dart:convert';

import 'package:digigym/data/grocery_catalog.dart';
import 'package:digigym/models/grocery_amount.dart';
import 'package:digigym/models/meal.dart';
import 'package:digigym/services/grocery_list_controller.dart';
import 'package:flutter_test/flutter_test.dart';

import 'grocery_catalog_initialization_test.dart'
    show RecordingGroceryStore, savedDocument, document;

// Models a controller whose initialization future completed before the catalog
// migration was hot reloaded. Its existing in-memory data is already ready.
class _RetainedGroceryController extends GroceryListController {
  _RetainedGroceryController({
    required super.accountKey,
    required super.storage,
  }) {
    ready = true;
  }
  @override
  Future<void> initialize() async {}
}

class _DelayedReadStore extends RecordingGroceryStore {
  final started = Completer<void>();
  final release = Completer<String?>();
  @override
  Future<String?> get(String key) {
    started.complete();
    return release.future;
  }
}

void main() {
  test('catalog refresh preserves a retained controller and every non-library field', () async {
    final store = RecordingGroceryStore();
    final c = _RetainedGroceryController(
      accountKey: 'retained',
      storage: store,
    );
    addTearDown(c.dispose);
    c.addItem(
      'My tea',
      GroceryAmount(7, GroceryUnit.bag),
      GroceryCategory.pantry,
    );
    final banana = c.addCatalog(groceryCatalog.first);
    c.setPurchased(banana.id, true);
    c.editPersonal(
      c.libraryFor(banana)!.id,
      name: 'My bananas',
      amount: GroceryAmount(9, GroceryUnit.whole),
      category: GroceryCategory.produce,
    );
    c.saveCurrentList('Keep saved');
    await c.flush();
    final before = document(store, c)..remove('catalogLibraryVersion');
    store.values[c.storageKey] = jsonEncode(before);
    final recent = c.recent.map((i) => i.toJson()).toList();
    final preferences = c.personalLibrary.map((i) => i.toJson()).toList();
    await Future.wait([c.refreshCatalogLibrary(), c.refreshCatalogLibrary()]);
    expect(c.error, isNull);
    expect(c.personalLibrary, hasLength(114));
    expect(c.recent.map((i) => i.toJson()).toList(), recent);
    for (final old in preferences) {
      expect(
        c.personalLibrary.singleWhere((i) => i.id == old['id']).toJson(),
        old,
      );
    }
    final after = document(store, c);
    expect(after['catalogLibraryVersion'], 3);
    expect(
      Map<String, dynamic>.from(after)
        ..remove('catalogLibraryVersion')
        ..remove('personalLibrary'),
      Map<String, dynamic>.from(before)..remove('personalLibrary'),
    );
    final count = store.writes.length;
    await c.refreshCatalogLibrary();
    expect(store.writes, hasLength(count));
    expect(document(store, c), after);
  });

  test(
    'retained refresh honors a stored completion marker and deleted defaults',
    () async {
      final store = RecordingGroceryStore();
      final c = _RetainedGroceryController(
        accountKey: 'already-done',
        storage: store,
      );
      addTearDown(c.dispose);
      final raw = jsonEncode(
        savedDocument('already-done')..['catalogLibraryVersion'] = 3,
      );
      store.values[c.storageKey] = raw;
      await c.refreshCatalogLibrary();
      expect(c.personalLibrary, isEmpty);
      expect(c.items, isEmpty);
      expect(store.writes, isEmpty);
      expect(store.values[c.storageKey], raw);
    },
  );

  test(
    'failed retained refresh remains retryable without completing the marker',
    () async {
      final store = RecordingGroceryStore()..failWrite = true;
      final c = _RetainedGroceryController(
        accountKey: 'retained-fail',
        storage: store,
      );
      addTearDown(c.dispose);
      final raw = jsonEncode(savedDocument('retained-fail'));
      store.values[c.storageKey] = raw;
      await c.refreshCatalogLibrary();
      expect(c.error, isNotNull);
      expect(store.values[c.storageKey], raw);
      store.failWrite = false;
      await c.retrySave();
      expect(c.error, isNull);
      expect(document(store, c)['catalogLibraryVersion'], 3);
      expect(c.personalLibrary, hasLength(113));
    },
  );

  test(
    'catalog refresh stops when its account is disposed during the marker read',
    () async {
      final store = _DelayedReadStore();
      final c = _RetainedGroceryController(
        accountKey: 'retained-old',
        storage: store,
      );
      final refresh = c.refreshCatalogLibrary();
      await store.started.future;
      c.dispose();
      store.release.complete(jsonEncode(savedDocument('retained-old')));
      await refresh;
      expect(c.personalLibrary, isEmpty);
      expect(store.writes, isEmpty);
    },
  );
}

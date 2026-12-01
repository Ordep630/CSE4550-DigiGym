import 'dart:convert';

import 'package:digigym/services/grocery_list_controller.dart';
import 'package:flutter_test/flutter_test.dart';

import 'grocery_catalog_initialization_test.dart'
    show RecordingGroceryStore, savedDocument;

void main() {
  test(
    'saved history uses creation date newest first without rewriting storage',
    () async {
      final store = RecordingGroceryStore();
      final c = GroceryListController(
        accountKey: 'history-order',
        storage: store,
      );
      addTearDown(c.dispose);
      final document = savedDocument(c.accountKey)
        ..['catalogLibraryVersion'] = 1
        ..['savedLists'] = [
          for (final (id, name, day) in [
            ('old', 'A oldest', 1),
            ('new', 'Z newest', 3),
            ('middle', 'M middle', 2),
          ])
            {
              'id': id,
              'name': name,
              'createdAt': DateTime.utc(2026, 11, day).toIso8601String(),
              'updatedAt': DateTime.utc(2026, 11, 27).toIso8601String(),
              'entries': [],
            },
        ];
      final raw = jsonEncode(document);
      store.values[c.storageKey] = raw;
      await c.initialize();
      expect(c.savedLists.map((list) => list.id), ['new', 'middle', 'old']);
      expect(store.values[c.storageKey], raw);
      expect(store.writes, isEmpty);
      c.renameSavedList('old', 'Renamed oldest');
      await c.flush();
      expect(c.savedLists.map((list) => list.id), ['new', 'middle', 'old']);
      final reloaded = GroceryListController(
        accountKey: c.accountKey,
        storage: store,
      );
      addTearDown(reloaded.dispose);
      await reloaded.initialize();
      expect(reloaded.savedLists.map((list) => list.id), [
        'new',
        'middle',
        'old',
      ]);
      expect(reloaded.savedLists.last.createdAt, DateTime.utc(2026, 11, 1));
    },
  );
}

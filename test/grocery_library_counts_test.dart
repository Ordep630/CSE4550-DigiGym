import 'package:digigym/data/grocery_catalog.dart';
import 'package:digigym/models/grocery_amount.dart';
import 'package:digigym/models/meal.dart';
import 'package:digigym/services/grocery_list_controller.dart';
import 'package:digigym/widgets/duo_layout.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_3131_refinements_test.dart' as prior;
import 'duo_3134_grocery_widgets_test.dart' show section;
import 'duo_313_groceries_test.dart' show GroceryMemoryStore;
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

Finder k(String value) => find.byKey(ValueKey(value));
final sidebar = find.byKey(const PageStorageKey('duo-shopping-controls'));
Finder sidebarScroll() =>
    find.descendant(of: sidebar, matching: find.byType(Scrollable)).first;

Map<GroceryCategory, int> defaults() => {
  for (final category in GroceryCategory.values)
    category: groceryCatalog.where((i) => i.category == category).length,
};

Future<void> expectCounts(
  WidgetTester t,
  bool wide,
  Map<GroceryCategory, int> expected,
) async {
  final total = expected.values.fold(0, (sum, value) => sum + value);
  final categories = <GroceryCategory?>[
    null,
    ...GroceryCategory.values.where((c) => (expected[c] ?? 0) > 0),
  ];
  if (wide) {
    t.state<ScrollableState>(sidebarScroll()).position.jumpTo(0);
    await t.pumpAndSettle();
    for (final category in categories) {
      final row = k('personal-sidebar-${category?.name ?? 'all'}');
      await t.scrollUntilVisible(
        row.hitTestable(),
        80,
        scrollable: sidebarScroll(),
      );
      final tile = t.widget<ListTile>(row);
      expect((tile.title as Text).data, category?.label ?? 'All Categories');
      expect(
        (tile.trailing as Text).data,
        '${category == null ? total : expected[category]}',
      );
    }
  } else {
    await prior.tap(t, k('personal-category-menu'));
    final entries = t
        .widgetList<PopupMenuItem<String>>(find.byType(PopupMenuItem<String>))
        .toList();
    expect(
      entries.map((i) => i.value),
      categories.map((c) => c?.name ?? 'all'),
    );
    for (final category in categories) {
      final entry = t.widget<PopupMenuItem<String>>(
        k('personal-category-${category?.name ?? 'all'}'),
      );
      final label = category?.label ?? 'All Categories';
      final count = category == null ? total : expected[category];
      expect((entry.child as Text).data, '$label ($count)');
    }
    await t.tapAt(const Offset(5, 5));
    await t.pumpAndSettle();
  }
  expect(t.takeException(), isNull);
}

Future<void> pantry(WidgetTester t, bool wide) async {
  if (wide) {
    t.state<ScrollableState>(sidebarScroll()).position.jumpTo(0);
    await t.pumpAndSettle();
    await t.scrollUntilVisible(
      k('personal-sidebar-pantry').hitTestable(),
      80,
      scrollable: sidebarScroll(),
    );
    await prior.tap(t, k('personal-sidebar-pantry'));
  } else {
    await prior.tap(t, k('personal-category-menu'));
    await prior.tap(t, k('personal-category-pantry'));
  }
}

void main() {
  setUpAll(loadWorkoutVisualFonts);
  for (final wide in [false, true]) {
    for (final dark in [false, true]) {
      testWidgets(
        'library counts update from saved entries only wide=$wide dark=$dark',
        (t) async {
          final store = GroceryMemoryStore();
          final c = GroceryListController(accountKey: 'counts', storage: store);
          addTearDown(c.dispose);
          await c.initialize();
          final custom = c.saveGrocery(
            'A custom item',
            GroceryAmount(2, GroceryUnit.bag),
            GroceryCategory.pantry,
          );
          c.addPersonal(
            c.personalLibrary.singleWhere((i) => i.catalogId == 'bananas'),
          );
          c.saveCurrentList('Weekly');
          await c.flush();
          final raw = store.values[c.storageKey];
          await prior.host(
            t,
            c,
            pose: wide ? DuoPose.expandedLandscape : DuoPose.closedPortrait,
            dark: dark,
            scale: 1.5,
          );
          TextStyle? shoppingStyle;
          double? countRight;
          if (wide) {
            final count = find.descendant(
              of: k('grocery-sidebar-all'),
              matching: find.text('1'),
            );
            shoppingStyle = DefaultTextStyle.of(t.element(count)).style;
            countRight = t.getRect(count).right;
          }
          await section(t, wide, 'library');
          final expected = defaults()
            ..update(GroceryCategory.pantry, (n) => n + 1);
          if (wide) {
            final count = find.descendant(
              of: k('personal-sidebar-all'),
              matching: find.text('${groceryCatalog.length + 1}'),
            );
            expect(DefaultTextStyle.of(t.element(count)).style, shoppingStyle);
            expect(t.getRect(count).right, countRight);
          }
          await expectCounts(t, wide, expected);
          expect(store.values[c.storageKey], raw);
          await pantry(t, wide);
          expect(k('personal-row-${custom.id}'), findsOneWidget);
          final banana = c.personalLibrary.singleWhere(
            (i) => i.catalogId == 'bananas',
          );
          expect(k('personal-row-${banana.id}'), findsNothing);
          final extra = c.saveGrocery(
            'Another saved item',
            GroceryAmount(4, GroceryUnit.whole),
            GroceryCategory.produce,
          );
          expected.update(GroceryCategory.produce, (n) => n + 1);
          await t.pumpAndSettle();
          await expectCounts(t, wide, expected);
          c.editPersonal(
            custom.id,
            name: custom.name,
            amount: custom.preferredAmount,
            category: GroceryCategory.produce,
          );
          expected.update(GroceryCategory.pantry, (n) => n - 1);
          expected.update(GroceryCategory.produce, (n) => n + 1);
          await t.pumpAndSettle();
          await expectCounts(t, wide, expected);
          expect(k('personal-row-${custom.id}'), findsNothing);
          c.removePersonal(extra.id);
          expected.update(GroceryCategory.produce, (n) => n - 1);
          await t.pumpAndSettle();
          await expectCounts(t, wide, expected);
          c.addCatalog(groceryCatalog.first);
          c.saveCurrentList('Second snapshot');
          await t.pumpAndSettle();
          expect(c.items, hasLength(2));
          expect(c.savedLists, hasLength(2));
          await expectCounts(t, wide, expected);
          expect(c.personalLibrary, hasLength(groceryCatalog.length + 1));
          expect(t.takeException(), isNull);
        },
      );
    }

    testWidgets(
      'category counts follow account changes and support an empty library wide=$wide',
      (t) async {
        final store = GroceryMemoryStore();
        final a = GroceryListController(
          accountKey: 'account-a',
          storage: store,
        );
        final b = GroceryListController(
          accountKey: 'account-b',
          storage: store,
        );
        final empty = GroceryListController(accountKey: 'empty-library');
        addTearDown(a.dispose);
        addTearDown(b.dispose);
        addTearDown(empty.dispose);
        await a.initialize();
        await b.initialize();
        a.saveGrocery(
          'A private grocery',
          GroceryAmount(1, GroceryUnit.count),
          GroceryCategory.produce,
        );
        b.saveGrocery(
          'B private grocery',
          GroceryAmount(1, GroceryUnit.count),
          GroceryCategory.protein,
        );
        final pose = wide ? DuoPose.expandedLandscape : DuoPose.closedPortrait;
        await prior.host(t, a, pose: pose);
        await section(t, wide, 'library');
        await expectCounts(
          t,
          wide,
          defaults()..update(GroceryCategory.produce, (n) => n + 1),
        );
        await prior.host(t, b, pose: pose);
        if (wide) {
          t.state<ScrollableState>(sidebarScroll()).position.jumpTo(0);
          await t.pumpAndSettle();
        }
        await section(t, wide, 'library');
        a.saveGrocery(
          'A late grocery',
          GroceryAmount(1, GroceryUnit.count),
          GroceryCategory.produce,
        );
        await t.pumpAndSettle();
        await expectCounts(
          t,
          wide,
          defaults()..update(GroceryCategory.protein, (n) => n + 1),
        );
        expect(find.text('A private grocery'), findsNothing);
        await prior.host(t, empty, pose: pose);
        await section(t, wide, 'library');
        await expectCounts(t, wide, {});
        expect(find.text('No saved groceries yet.'), findsOneWidget);
        expect(t.takeException(), isNull);
      },
    );
  }
}

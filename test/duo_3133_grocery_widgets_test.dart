import 'package:digigym/data/grocery_catalog.dart';
import 'package:digigym/models/grocery_amount.dart';
import 'package:digigym/models/meal.dart';
import 'package:digigym/screens/add_groceries_screen.dart';
import 'package:digigym/services/grocery_list_controller.dart';
import 'package:digigym/widgets/duo_layout.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_3131_refinements_test.dart' as prior;
import 'duo_313_groceries_test.dart' show GroceryMemoryStore;
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

Finder k(String name) => find.byKey(ValueKey(name));
Future<void> tap(WidgetTester t, Finder f) => prior.tap(t, f);
Finder iconIn(Finder root, IconData icon) =>
    find.descendant(of: root, matching: find.byIcon(icon));

void main() {
  setUpAll(loadWorkoutVisualFonts);
  for (final wide in [false, true]) {
    for (final dark in [false, true]) {
      testWidgets(
        'simplified catalog, pinned controls and membership wide=$wide dark=$dark',
        (t) async {
          final c = GroceryListController(accountKey: 'catalog');
          addTearDown(c.dispose);
          final savedItem = c.addItem(
            'Reusable snack',
            GroceryAmount(2, GroceryUnit.bag),
            GroceryCategory.pantry,
          );
          c.remove(savedItem.id);
          final template = c.personalLibrary.single;
          await prior.host(
            t,
            c,
            pose: wide ? DuoPose.expandedLandscape : DuoPose.closedPortrait,
            dark: dark,
          );
          final summary = t.getRect(k('grocery-summary'));
          final add = t.getRect(k('grocery-add'));
          expect(add.width, closeTo(summary.width - 36, .01));
          expect(add.height, greaterThanOrEqualTo(48));
          expect(find.text('Add Item'), findsOneWidget);
          expect(
            find.byKey(const ValueKey('grocery-source-label')),
            findsNothing,
          );
          final shoppingTitle = wide
              ? t.widget<Text>(find.text('Shopping List')).style
              : null;
          final titleRect = wide ? t.getRect(find.text('Shopping List')) : null;
          await tap(t, k('grocery-add'));
          expect(find.byType(AddGroceriesScreen), findsOneWidget);
          expect(find.text('Common Groceries'), findsOneWidget);
          expect(find.text('Saved Groceries'), findsOneWidget);
          expect(find.text('Recently Added'), findsNothing);
          expect(find.text('90 common items'), findsNothing);
          expect(
            find.text('Grocery Library · built-in groceries'),
            findsNothing,
          );
          expect(find.byTooltip('Add Custom Item'), findsOneWidget);
          expect(
            find.widgetWithText(TextButton, 'Add Custom Item'),
            findsNothing,
          );
          if (wide) {
            expect(k('grocery-add'), findsNothing);
            expect(
              t.getRect(k('grocery-summary')).height,
              lessThan(summary.height),
            );
            expect(k('grocery-catalog-category'), findsNothing);
            expect(
              t.widget<Text>(find.text('Add Groceries')).style,
              shoppingTitle,
            );
            expect(
              t.getRect(find.text('Add Groceries')).topLeft,
              titleRect!.topLeft,
            );
            expect(find.text('All Categories'), findsOneWidget);
          } else {
            expect(k('grocery-catalog-category'), findsOneWidget);
          }
          final plus = k('grocery-quick-bananas');
          expect(iconIn(plus, Icons.add_circle_outline), findsOneWidget);
          await tap(t, plus);
          expect(c.items, hasLength(1));
          expect(iconIn(plus, Icons.check_circle), findsOneWidget);
          await tap(t, plus);
          expect(find.text('Edit Grocery Item'), findsOneWidget);
          expect(c.items, hasLength(1));
          await t.enterText(k('grocery-custom-quantity'), '6');
          await tap(t, k('grocery-save-item'));
          expect(c.items.single.amount!.label, '6 whole');
          c.setPurchased(c.items.single.id, true);
          await t.pumpAndSettle();
          expect(iconIn(plus, Icons.check_circle), findsOneWidget);
          c.resetCheckmarks();
          await t.pumpAndSettle();
          expect(iconIn(plus, Icons.check_circle), findsOneWidget);
          c.remove(c.items.single.id);
          await t.pumpAndSettle();
          expect(iconIn(plus, Icons.add_circle_outline), findsOneWidget);
          await t.scrollUntilVisible(
            k('grocery-personal-add-${template.id}'),
            -200,
            scrollable: find
                .descendant(
                  of: k('grocery-catalog-list'),
                  matching: find.byType(Scrollable),
                )
                .first,
          );
          await tap(t, k('grocery-personal-add-${template.id}'));
          expect(
            iconIn(
              k('grocery-personal-add-${template.id}'),
              Icons.check_circle,
            ),
            findsOneWidget,
          );
          c.clearList();
          await t.pumpAndSettle();
          expect(
            iconIn(
              k('grocery-personal-add-${template.id}'),
              Icons.add_circle_outline,
            ),
            findsOneWidget,
          );
          expect(c.personalLibrary.any((i) => i.id == template.id), isTrue);
          final searchBefore = t.getRect(k('grocery-catalog-search'));
          final scroll = find
              .descendant(
                of: k('grocery-catalog-list'),
                matching: find.byType(Scrollable),
              )
              .first;
          await t.scrollUntilVisible(
            k('grocery-quick-coconut-water'),
            300,
            scrollable: scroll,
            maxScrolls: 80,
          );
          await t.pumpAndSettle();
          expect(t.getRect(k('grocery-catalog-search')), searchBefore);
          expect(
            k('grocery-quick-coconut-water').hitTestable(),
            findsOneWidget,
          );
          await t.enterText(k('grocery-catalog-search'), 'avocado');
          await t.pumpAndSettle();
          expect(k('grocery-catalog-avocados'), findsOneWidget);
          expect(k('grocery-catalog-bananas'), findsNothing);
          expect(t.takeException(), isNull);
        },
      );
    }
  }

  testWidgets(
    'wide catalog categories and list filters are independent through fold and close',
    (t) async {
      final c = GroceryListController(accountKey: 'master-detail');
      addTearDown(c.dispose);
      final chicken = c.addCatalog(
        groceryCatalog.singleWhere((e) => e.id == 'chicken-breast'),
      );
      c.addCatalog(groceryCatalog.first);
      final pose = await prior.host(t, c);
      await tap(t, k('grocery-sidebar-protein'));
      final before = t.getRect(k('grocery-summary'));
      await tap(t, k('grocery-add'));
      expect(k('grocery-sidebar-protein'), findsNothing);
      await tap(t, k('grocery-catalog-sidebar-produce'));
      await t.enterText(k('grocery-catalog-search'), 'apple');
      await t.pumpAndSettle();
      expect(k('grocery-catalog-apples'), findsOneWidget);
      expect(k('grocery-catalog-chicken-breast'), findsNothing);
      t.view.physicalSize = const Size(466, 778);
      pose.value = DuoPose.closedPortrait;
      await t.pumpAndSettle();
      expect(
        t.widget<TextField>(k('grocery-catalog-search')).controller!.text,
        'apple',
      );
      expect(find.text('Produce'), findsOneWidget);
      t.view.physicalSize = const Size(956, 672);
      pose.value = DuoPose.expandedLandscape;
      await t.pumpAndSettle();
      expect(
        t.widget<ListTile>(k('grocery-catalog-sidebar-produce')).selected,
        isTrue,
      );
      await tap(t, k('grocery-catalog-sidebar-protein'));
      expect(find.textContaining('No groceries match'), findsOneWidget);
      await t.enterText(k('grocery-catalog-search'), '');
      await t.pumpAndSettle();
      expect(k('grocery-catalog-chicken-breast'), findsOneWidget);
      await tap(t, find.byTooltip('Close Add Groceries'));
      expect(t.widget<ListTile>(k('grocery-sidebar-protein')).selected, isTrue);
      expect(k('grocery-row-${chicken.id}'), findsOneWidget);
      expect(k('grocery-add'), findsOneWidget);
      expect(t.getRect(k('grocery-summary')), before);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'single custom icon opens correctly titled form; history stays stored but hidden',
    (t) async {
      final c = GroceryListController(accountKey: 'custom');
      addTearDown(c.dispose);
      await prior.host(t, c, pose: DuoPose.closedPortrait);
      await tap(t, k('grocery-add'));
      expect(find.text('Saved Groceries'), findsNothing);
      await tap(t, k('grocery-add-custom'));
      expect(find.text('Add Custom Item'), findsOneWidget);
      await t.enterText(k('grocery-custom-name'), 'My saved snack');
      await t.enterText(k('grocery-custom-quantity'), '2');
      await tap(t, k('grocery-save-item'));
      expect(c.personalLibrary, hasLength(1));
      expect(c.recent.single.name, 'My saved snack');
      expect(find.text('Saved Groceries'), findsOneWidget);
      expect(find.text('Recently Added'), findsNothing);
      expect(find.byTooltip('Add Custom Item'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'reloaded memberships and large text keyboard layout keep fixed controls usable',
    (t) async {
      final store = GroceryMemoryStore();
      final c = GroceryListController(accountKey: 'reload', storage: store);
      await c.initialize();
      final banana = c.addCatalog(groceryCatalog.first);
      c.setPurchased(banana.id, true);
      await c.flush();
      c.dispose();
      final restored = GroceryListController(
        accountKey: 'reload',
        storage: store,
      );
      addTearDown(restored.dispose);
      await restored.initialize();
      await prior.host(t, restored, scale: 1.5, keyboard: 220, dark: true);
      await tap(t, k('grocery-add'));
      expect(
        iconIn(k('grocery-quick-bananas'), Icons.check_circle),
        findsOneWidget,
      );
      expect(k('grocery-catalog-search').hitTestable(), findsOneWidget);
      expect(k('grocery-add-custom').hitTestable(), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
}

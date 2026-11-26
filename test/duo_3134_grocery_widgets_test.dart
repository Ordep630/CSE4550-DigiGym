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

Finder k(String value) => find.byKey(ValueKey(value));
Future<void> tap(WidgetTester t, Finder f) => prior.tap(t, f);
Future<void> section(WidgetTester t, bool wide, String value) =>
    tap(t, k(wide ? 'grocery-section-$value' : 'grocery-tab-$value'));
Future<void> closeCatalog(WidgetTester t, bool wide) async {
  if (wide) {
    await tap(t, find.byTooltip('Close Add Groceries'));
  } else {
    await t.pageBack();
    await t.pumpAndSettle();
  }
}

void main() {
  setUpAll(loadWorkoutVisualFonts);
  for (final wide in [false, true]) {
    for (final dark in [false, true]) {
      testWidgets(
        'independent personal preferences and contextual catalog wide=$wide dark=$dark',
        (t) async {
          final c = GroceryListController(accountKey: 'views');
          addTearDown(c.dispose);
          c.addCatalog(groceryCatalog.first);
          final pref = c.saveGrocery(
            'Broccoli',
            GroceryAmount(1, GroceryUnit.pound),
            GroceryCategory.produce,
            catalogId: 'broccoli',
          );
          await prior.host(
            t,
            c,
            pose: wide ? DuoPose.expandedLandscape : DuoPose.closedPortrait,
            dark: dark,
          );
          expect(k('groceries-tabs'), wide ? findsNothing : findsOneWidget);
          if (!wide) {
            expect(find.byType(Tab), findsNWidgets(2));
          }
          await section(t, wide, 'library');
          expect(
            find.text('Your groceries are saved here until you remove them.'),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: k('personal-row-${pref.id}'),
              matching: find.byType(Checkbox),
            ),
            findsNothing,
          );
          await tap(t, k('personal-shopping-${pref.id}'));
          expect(c.items, hasLength(2));
          expect(c.personalMember(pref)!.amount!.label, '1 lb');
          await tap(
            t,
            find.descendant(
              of: k('personal-row-${pref.id}'),
              matching: find.text('Broccoli'),
            ),
          );
          expect(find.text('Edit Saved Grocery'), findsOneWidget);
          await t.enterText(k('grocery-custom-quantity'), '3');
          await tap(t, k('grocery-save-item'));
          expect(
            c.personalLibrary
                .singleWhere((i) => i.id == pref.id)
                .preferredAmount
                .label,
            '3 lb',
          );
          expect(c.personalMember(pref)!.amount!.label, '1 lb');
          await tap(t, k('personal-shopping-${pref.id}'));
          expect(find.text('Edit Grocery Item'), findsOneWidget);
          await tap(t, find.text('Cancel'));
          expect(
            k('personal-add-grocery'),
            wide ? findsNothing : findsOneWidget,
          );
          await tap(t, k(wide ? 'grocery-add' : 'personal-add-grocery'));
          expect(find.text('Saving to My Groceries'), findsOneWidget);
          await t.enterText(k('grocery-catalog-search'), 'Apples');
          await t.pumpAndSettle();
          await tap(t, k('grocery-quick-apples'));
          expect(c.items, hasLength(2));
          expect(c.personalLibrary.any((i) => i.catalogId == 'apples'), isTrue);
          await closeCatalog(t, wide);
          await section(t, wide, 'list');
          await tap(t, k('grocery-add'));
          expect(find.text('Adding to My List'), findsOneWidget);
          await t.enterText(k('grocery-catalog-search'), 'Oranges');
          await t.pumpAndSettle();
          await tap(t, k('grocery-quick-oranges'));
          expect(c.items, hasLength(3));
          expect(
            c.personalLibrary.any((i) => i.catalogId == 'oranges'),
            isTrue,
          );
          expect(c.purchasedCount, 0);
          expect(t.takeException(), isNull);
        },
      );
    }
    testWidgets(
      'saved-list naming overwrite replace cancel merge rename delete wide=$wide',
      (t) async {
        final c = GroceryListController(accountKey: 'saved-ui');
        addTearDown(c.dispose);
        final banana = c.addCatalog(groceryCatalog.first);
        c.addCatalog(groceryCatalog[1]);
        await prior.host(
          t,
          c,
          pose: wide ? DuoPose.expandedLandscape : DuoPose.closedPortrait,
        );
        await tap(t, k('grocery-list-options'));
        expect(find.text('Saved Lists'), findsAtLeastNWidgets(1));
        await tap(t, k('grocery-save-current-list'));
        await tap(t, k('saved-list-save-name'));
        expect(find.text('Enter a list name.'), findsOneWidget);
        await t.enterText(k('saved-list-name'), 'Weekly');
        await tap(t, k('saved-list-save-name'));
        expect(c.savedLists, hasLength(1));
        await tap(t, k('grocery-list-options'));
        await tap(t, k('grocery-save-current-list'));
        await t.enterText(k('saved-list-name'), 'Weekly');
        await tap(t, k('saved-list-save-name'));
        expect(find.text('Replace saved list?'), findsOneWidget);
        await tap(t, find.text('Cancel'));
        expect(c.savedLists, hasLength(1));
        c.remove(banana.id);
        await t.pumpAndSettle();
        final before = c.items.map((i) => i.toJson()).toList();
        await tap(t, k('grocery-list-options'));
        await tap(t, k('grocery-saved-lists'));
        final saved = c.savedLists.single;
        await tap(t, k('saved-list-${saved.id}'));
        await tap(t, k('saved-list-replace'));
        expect(find.text('Replace My List?'), findsOneWidget);
        await tap(t, find.text('Cancel'));
        expect(c.items.map((i) => i.toJson()).toList(), before);
        await tap(t, k('saved-list-${saved.id}'));
        await tap(t, k('saved-list-merge'));
        expect(c.items, hasLength(2));
        expect(k('grocery-add'), findsOneWidget);
        await tap(t, k('grocery-list-options'));
        await tap(t, k('grocery-saved-lists'));
        await tap(t, find.byTooltip('Manage Weekly'));
        await tap(t, find.text('Rename'));
        await t.enterText(k('saved-list-name'), 'Essentials');
        await tap(t, k('saved-list-save-name'));
        expect(c.savedLists.single.name, 'Essentials');
        await tap(t, find.byTooltip('Manage Essentials'));
        await tap(t, find.text('Delete'));
        await tap(t, k('saved-list-confirm-delete'));
        expect(c.savedLists, isEmpty);
        expect(c.items, hasLength(2));
        expect(c.personalLibrary, hasLength(2));
        expect(find.text('No saved lists yet.'), findsOneWidget);
        expect(t.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'folded swipe and section/catalog/form transitions preserve stable section and draft',
    (t) async {
      final c = GroceryListController(accountKey: 'postures');
      addTearDown(c.dispose);
      c.addCatalog(groceryCatalog.first);
      c.saveCurrentList('Weekly');
      final pose = await prior.host(t, c);
      await section(t, true, 'library');
      pose.value = DuoPose.closedPortrait;
      t.view.physicalSize = const Size(466, 678);
      await t.pumpAndSettle();
      expect(k('grocery-tab-library'), findsOneWidget);
      expect(
        find.text('Your groceries are saved here until you remove them.'),
        findsOneWidget,
      );
      await t.drag(find.byType(TabBarView), const Offset(500, 0));
      await t.pumpAndSettle();
      expect(k('grocery-add').hitTestable(), findsOneWidget);
      await section(t, false, 'library');
      await tap(t, k('personal-add-grocery'));
      await t.enterText(k('grocery-catalog-search'), 'rice');
      await t.pumpAndSettle();
      await tap(t, k('grocery-add-custom'));
      await t.enterText(k('grocery-custom-name'), 'Unsaved draft');
      pose.value = DuoPose.expandedLandscape;
      t.view.physicalSize = const Size(956, 672);
      await t.pumpAndSettle();
      expect(
        t.widget<TextFormField>(k('grocery-custom-name')).controller!.text,
        'Unsaved draft',
      );
      await tap(t, find.text('Cancel'));
      expect(find.byType(AddGroceriesScreen), findsOneWidget);
      expect(
        t.widget<TextField>(k('grocery-catalog-search')).controller!.text,
        'rice',
      );
      expect(find.text('Saving to My Groceries'), findsOneWidget);
      await closeCatalog(t, true);
      expect(k('grocery-add'), findsOneWidget);
      await section(t, true, 'savedLists');
      pose.value = DuoPose.closedPortrait;
      t.view.physicalSize = const Size(466, 678);
      await t.pumpAndSettle();
      expect(k('saved-list-${c.savedLists.single.id}'), findsOneWidget);
      pose.value = DuoPose.expandedLandscape;
      t.view.physicalSize = const Size(956, 672);
      await t.pumpAndSettle();
      expect(k('groceries-tabs'), findsNothing);
      expect(k('saved-list-${c.savedLists.single.id}'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'library filtering deletion safeguards empty saved menu and long keyboard layouts',
    (t) async {
      final store = GroceryMemoryStore();
      final c = GroceryListController(accountKey: 'long', storage: store);
      await c.initialize();
      addTearDown(c.dispose);
      for (var i = 0; i < 30; i++) {
        c.saveGrocery(
          'Saved ${i.toString().padLeft(2, '0')}',
          GroceryAmount(1, GroceryUnit.pack),
          GroceryCategory.pantry,
        );
      }
      c.saveGrocery(
        'Produce one',
        GroceryAmount(2, GroceryUnit.whole),
        GroceryCategory.produce,
      );
      await prior.host(
        t,
        c,
        pose: DuoPose.closedPortrait,
        dark: true,
        scale: 1.5,
        keyboard: 220,
      );
      await tap(t, k('grocery-list-options'));
      expect(
        t.widget<PopupMenuItem>(k('grocery-save-current-list')).enabled,
        isFalse,
      );
      await t.tapAt(const Offset(5, 5));
      await t.pumpAndSettle();
      await section(t, false, 'library');
      await tap(t, k('personal-category-menu'));
      await tap(t, find.text('Produce').last);
      expect(find.text('Produce one'), findsOneWidget);
      expect(find.text('Saved 00'), findsNothing);
      await tap(t, find.byTooltip('Remove saved Produce one'));
      await tap(t, find.text('Cancel'));
      expect(c.personalLibrary, hasLength(31));
      await tap(t, find.byTooltip('Remove saved Produce one'));
      await tap(t, k('personal-confirm-delete'));
      expect(c.personalLibrary, hasLength(30));
      expect(c.items, isEmpty);
      await tap(t, k('personal-category-menu'));
      await tap(t, find.text('All Categories').last);
      await t.scrollUntilVisible(
        find.text('Saved 29').hitTestable(),
        200,
        scrollable: find
            .descendant(
              of: find.byKey(const PageStorageKey('my-groceries-scroll')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(find.text('Saved 29').hitTestable(), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
}

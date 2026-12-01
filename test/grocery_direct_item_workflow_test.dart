import 'dart:convert';

import 'package:digigym/models/grocery_amount.dart';
import 'package:digigym/models/meal.dart';
import 'package:digigym/screens/add_groceries_screen.dart';
import 'package:digigym/services/grocery_list_controller.dart';
import 'package:digigym/widgets/duo_layout.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_3131_refinements_test.dart' as prior;
import 'duo_3132_grocery_widgets_test.dart' show chooseUnit;
import 'duo_3134_grocery_widgets_test.dart' show section;
import 'duo_313_groceries_test.dart' show GroceryMemoryStore;
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

Finder k(String value) => find.byKey(ValueKey(value));

void main() {
  setUpAll(loadWorkoutVisualFonts);
  for (final wide in [false, true]) {
    for (final libraryOnly in [false, true]) {
      if (!libraryOnly) continue;
      testWidgets(
        'direct popup validation cancel duplicates and library selection wide=$wide library=$libraryOnly',
        (t) async {
          final store = GroceryMemoryStore();
          final c = GroceryListController(accountKey: 'direct', storage: store);
          addTearDown(c.dispose);
          await c.initialize();
          final existing = c.addItem(
            'Custom duplicate',
            GroceryAmount(2, GroceryUnit.bag),
            GroceryCategory.pantry,
          );
          c.setPurchased(existing.id, true);
          final saved = c.saveCurrentList('Keep snapshot');
          await c.flush();
          final rawBefore = store.values[c.storageKey];
          final storageBefore = Map<String, String>.of(store.values);
          final preferences = c.personalLibrary.map((i) => i.toJson()).toList();
          await prior.host(
            t,
            c,
            pose: wide ? DuoPose.expandedLandscape : DuoPose.closedPortrait,
            dark: wide,
            scale: 1.3,
            keyboard: 200,
          );
          if (libraryOnly) await section(t, wide, 'library');
          final add = k('personal-add-grocery');
          void expectLibrarySelected() {
            if (wide) return;
            final tabs = t.widget<TabBar>(k('groceries-tabs'));
            expect(
              tabs.tabs[tabs.controller!.index].key,
              const ValueKey('grocery-tab-library'),
            );
            expect(tabs.controller!.indexIsChanging, isFalse);
            expect(
              tabs.controller!.animation!.value,
              tabs.controller!.index.toDouble(),
            );
          }

          Future<void> openAddGrocery() async {
            if (wide) {
              await prior.tap(t, add);
              return;
            }
            expectLibrarySelected();
            expect(add, findsOneWidget);
            expect(add.hitTestable(), findsOneWidget);
            // This stationary control is already visible. ensureVisible would
            // scroll its horizontal TabBarView toward Saved Lists.
            await t.tap(add);
            await t.pumpAndSettle();
            expectLibrarySelected();
          }

          await openAddGrocery();
          expect(find.text('Add Custom Item'), findsOneWidget);
          expect(find.byType(AddGroceriesScreen), findsNothing);
          expect(k('grocery-catalog-search'), findsNothing);
          await prior.tap(t, k('grocery-save-item'));
          expect(find.text('Enter an item name.'), findsOneWidget);
          await t.enterText(k('grocery-custom-name'), 'Dismissed draft');
          await t.enterText(k('grocery-custom-quantity'), '0');
          await prior.tap(t, k('grocery-save-item'));
          expect(
            find.text('Use a positive number, up to 3 decimal places.'),
            findsOneWidget,
          );
          await prior.tap(t, find.text('Cancel'));
          await c.flush();
          expectLibrarySelected();
          expect(find.text('Add Custom Item'), findsNothing);
          expect(k('grocery-custom-name'), findsNothing);
          expect(store.values, storageBefore);
          expect(store.values[c.storageKey], rawBefore);
          expect(c.items.single.id, existing.id);
          expect(c.items.single.amount!.label, '2 bag');
          expect(c.items.single.purchased, isTrue);
          expect(c.savedLists.single.toJson(), saved.toJson());
          expect(
            c.personalLibrary.map((i) => i.toJson()).toList(),
            preferences,
          );
          await openAddGrocery();
          expect(find.text('Add Custom Item'), findsOneWidget);
          expect(
            t.widget<TextFormField>(k('grocery-custom-name')).controller!.text,
            isEmpty,
          );
          expect(
            t
                .widget<TextFormField>(k('grocery-custom-quantity'))
                .controller!
                .text,
            '1',
          );
          expect(find.text('Enter an item name.'), findsNothing);
          expect(
            find.text('Use a positive number, up to 3 decimal places.'),
            findsNothing,
          );
          await t.enterText(k('grocery-custom-name'), 'Custom duplicate');
          await chooseUnit(t, GroceryUnit.bag);
          await t.enterText(k('grocery-custom-quantity'), '3');
          await prior.tap(t, k('grocery-save-item'));
          if (libraryOnly) {
            expect(find.text('Add Custom Item'), findsNothing);
            expect(c.items.single.amount!.label, '2 bag');
            expect(
              c.personalLibrary.map((i) => i.toJson()).toList(),
              preferences,
            );
          } else {
            expect(find.text('Already on your list'), findsOneWidget);
            expect(find.text('Add separately'), findsOneWidget);
            await prior.tap(t, find.text('Cancel').last);
            expect(find.text('Add Custom Item'), findsOneWidget);
            expect(store.values[c.storageKey], rawBefore);
            await prior.tap(t, k('grocery-save-item'));
            await prior.tap(t, find.text('Increase amount'));
            expect(c.items.single.amount!.label, '5 bag');
          }
          await c.flush();
          await t.pumpAndSettle();
          expect(find.text('Add Custom Item'), findsNothing);
          expect(c.items.single.purchased, isTrue);
          expect(c.savedLists.single.toJson(), saved.toJson());
          expect(c.personalLibrary, hasLength(preferences.length));
          // The real keyboard closes with the form. Clear the fixed test
          // inset before exercising the library behind the dismissed dialog.
          await prior.host(
            t,
            c,
            pose: wide ? DuoPose.expandedLandscape : DuoPose.closedPortrait,
            dark: wide,
            scale: 1.3,
          );
          if (!libraryOnly) await section(t, wide, 'library');
          final banana = c.personalLibrary.singleWhere(
            (i) => i.catalogId == 'bananas',
          );
          await prior.tap(t, k('personal-shopping-${banana.id}'));
          expect(c.items, hasLength(2));
          expect(
            c.personalMember(banana)!.amount!.toJson(),
            banana.preferredAmount.toJson(),
          );
          final selected = t.widget<IconButton>(
            k('personal-shopping-${banana.id}'),
          );
          expect((selected.icon as Icon).icon, Icons.check_circle);
          await prior.tap(t, k('personal-shopping-${banana.id}'));
          expect(find.text('Remove from Shopping List?'), findsOneWidget);
          await prior.tap(t, find.text('Cancel'));
          expect(c.items, hasLength(2));
          await c.flush();
          expect(
            jsonDecode(store.values[c.storageKey]!)['catalogLibraryVersion'],
            jsonDecode(rawBefore!)['catalogLibraryVersion'],
          );
          expect(c.savedLists.single.toJson(), saved.toJson());
          expect(t.takeException(), isNull);
        },
      );
    }
  }
}

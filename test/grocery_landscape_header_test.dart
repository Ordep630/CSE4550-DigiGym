import 'dart:convert';

import 'package:digigym/data/grocery_catalog.dart';
import 'package:digigym/models/meal.dart';
import 'package:digigym/screens/grocery_library_view.dart';
import 'package:digigym/services/grocery_list_controller.dart';
import 'package:digigym/theme/digigym_dashboard_theme.dart';
import 'package:digigym/widgets/duo_layout.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_3131_refinements_test.dart' as prior;
import 'duo_3134_grocery_widgets_test.dart' show section;
import 'duo_313_groceries_test.dart' show GroceryMemoryStore;
import 'grocery_stationary_summary_test.dart' show paintedRegion;
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

Finder k(String value) => find.byKey(ValueKey(value));

void main() {
  setUpAll(loadWorkoutVisualFonts);
  for (final dark in [false, true]) {
    testWidgets(
      'unfolded shopping controls pin and clip independently dark=$dark',
      (t) async {
        final store = GroceryMemoryStore();
        final c = GroceryListController(
          accountKey: 'pinned-landscape',
          storage: store,
        );
        addTearDown(c.dispose);
        await c.initialize();
        for (var i = 0; i < 30; i++) {
          c.addCustom('Produce $i', category: GroceryCategory.produce);
        }
        await c.flush();
        final document = store.values[c.storageKey];
        await prior.host(t, c, dark: dark);
        final summary = t.getRect(k('grocery-summary'));
        final navigation = t.getRect(k('grocery-section-navigation'));
        final filters = k('grocery-filter-row');
        final bounds = t.getRect(filters);
        final options = k('grocery-list-options');
        expect(t.getRect(options).center.dy, bounds.center.dy);
        expect(t.getRect(options).right, bounds.right);
        for (final status in ['all', 'toBuy', 'purchased']) {
          expect(
            t.getRect(k('grocery-filter-$status')).center.dy,
            bounds.center.dy,
          );
        }
        final nested = t.state<NestedScrollViewState>(
          find.byType(NestedScrollView),
        );
        final entries = find.byKey(const PageStorageKey('duo-shopping-items'));
        await t.drag(entries, const Offset(0, -400));
        await t.pumpAndSettle();
        expect(
          nested.outerController.offset,
          nested.outerController.position.maxScrollExtent,
        );
        expect(nested.innerController.offset, greaterThan(0));
        final pinned = t.getRect(filters);
        expect(
          pinned.top,
          t
              .getRect(
                find.byKey(const PageStorageKey('unfolded-shopping-scroll')),
              )
              .top,
        );
        expect(pinned.size, bounds.size);
        final pixels = await paintedRegion(t, pinned);
        await t.drag(entries, const Offset(0, -120));
        await t.pumpAndSettle();
        expect(t.getRect(filters), pinned);
        expect(listEquals(pixels, await paintedRegion(t, pinned)), isTrue);
        expect(t.getRect(k('grocery-summary')), summary);
        expect(t.getRect(k('grocery-section-navigation')), navigation);
        final sidebar = find.descendant(
          of: find.byKey(const PageStorageKey('duo-shopping-controls')),
          matching: find.byType(Scrollable),
        );
        expect(t.state<ScrollableState>(sidebar).position.pixels, 0);
        await prior.tap(t, options);
        await prior.tap(t, k('grocery-save-current-list'));
        expect(find.text('Save Current List'), findsOneWidget);
        await prior.tap(t, find.text('Cancel'));
        expect(t.getRect(filters), pinned);
        expect(store.values[c.storageKey], document);
        expect(t.takeException(), isNull);
      },
    );
    testWidgets(
      'compact landscape library action and Shopping List labels fit large text dark=$dark',
      (t) async {
        final store = GroceryMemoryStore();
        final c = GroceryListController(accountKey: 'header', storage: store);
        addTearDown(c.dispose);
        await c.initialize();
        c.addCatalog(groceryCatalog.first);
        final saved = c.saveCurrentList('Weekly');
        await c.flush();
        final before = store.values[c.storageKey];
        final pose = await prior.host(t, c, dark: dark, scale: 1.5);
        expect(k('grocery-add'), findsNothing);
        expect(find.text('Add Item'), findsNothing);
        expect(find.text('My List'), findsNothing);
        expect(
          find.descendant(
            of: k('grocery-section-list'),
            matching: find.text('Shopping List'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: k('grocery-summary'),
            matching: find.byType(Divider),
          ),
          findsNothing,
        );
        expect(
          t.getRect(k('grocery-summary')).bottom -
              t.getRect(find.text('1 left to buy')).bottom,
          closeTo(18, .01),
        );
        final shoppingRow = t.widget<ListTile>(
          k('grocery-edit-${c.items.single.id}'),
        );
        final shoppingNameStyle = (shoppingRow.title as Text).style;
        final shoppingQuantityStyle = (shoppingRow.subtitle as Text).style;
        final shoppingCategory = t
            .widget<Text>(
              find.descendant(
                of: find.byKey(const PageStorageKey('duo-shopping-items')),
                matching: find.text('Produce'),
              ),
            )
            .style;
        await section(t, true, 'library');
        final view = find.byType(GroceryLibraryView);
        final title = find.descendant(
          of: view,
          matching: find.text('My Groceries'),
        );
        final fittedTitle = find
            .ancestor(of: title, matching: find.byType(FittedBox))
            .first;
        final add = k('personal-add-grocery');
        final button = t.widget<IconButton>(add);
        final bounds = t.getRect(add);
        final headingBounds = t.getRect(fittedTitle);
        final pane = t.getRect(view);
        expect(headingBounds.left, pane.left);
        expect(headingBounds.right + 8, closeTo(bounds.left, .01));
        expect(headingBounds.center.dy, closeTo(bounds.center.dy, .01));
        expect(bounds.right, lessThanOrEqualTo(pane.right));
        expect(bounds.size, const Size(48, 48));
        final face = find.descendant(of: add, matching: find.byType(Material));
        expect(t.getSize(face), const Size(36, 36));
        expect(button.tooltip, 'Add Grocery');
        expect(
          button.style!.backgroundColor!.resolve({}),
          DigiGymSurfaces.light.accent,
        );
        expect(button.style!.foregroundColor!.resolve({}), Colors.white);
        expect(
          button.style!.shape!.resolve({}),
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(11.7)),
        );
        final instructions = k('personal-library-instructions');
        expect(instructions, findsOneWidget);
        final libraryRow = t.widget<ListTile>(
          find.descendant(
            of: k(
              'personal-row-${c.personalLibrary.firstWhere((item) => item.category == GroceryCategory.produce).id}',
            ),
            matching: find.byType(ListTile),
          ),
        );
        expect((libraryRow.title as Text).style, shoppingNameStyle);
        expect((libraryRow.subtitle as Text).style, shoppingQuantityStyle);
        expect(
          t
              .widget<Text>(
                find.descendant(of: view, matching: find.text('Produce')),
              )
              .style,
          shoppingCategory,
        );
        final headerBounds = t.getRect(k('personal-library-header'));
        final scroll = find.descendant(
          of: view,
          matching: find.byType(Scrollable),
        );
        final pixels = await paintedRegion(t, headerBounds);
        await t.drag(scroll, const Offset(0, -180));
        await t.pumpAndSettle();
        expect(t.getRect(k('personal-library-header')), headerBounds);
        expect(instructions.hitTestable(), findsNothing);
        expect(
          listEquals(pixels, await paintedRegion(t, headerBounds)),
          isTrue,
        );
        t.state<ScrollableState>(scroll).position.jumpTo(0);
        await t.pumpAndSettle();
        await prior.tap(t, add);
        expect(find.text('Add Custom Item'), findsOneWidget);
        expect(find.text('Save grocery'), findsOneWidget);
        await prior.tap(t, find.text('Cancel'));
        expect(store.values[c.storageKey], before);
        await prior.tap(t, add);
        await t.enterText(k('grocery-custom-name'), 'Header library grocery');
        await t.enterText(k('grocery-custom-quantity'), '3');
        await prior.tap(t, k('grocery-save-item'));
        await c.flush();
        await t.pumpAndSettle();
        expect(c.items, hasLength(1));
        expect(c.personalLibrary, hasLength(102));
        expect(c.savedLists.single.toJson(), saved.toJson());
        final apple = c.personalLibrary.singleWhere(
          (i) => i.catalogId == 'apples',
        );
        final appleAction = k('personal-shopping-${apple.id}');
        expect(
          t.widget<IconButton>(appleAction).tooltip,
          'Add Apples to Shopping List',
        );
        await prior.tap(t, appleAction);
        expect(c.items, hasLength(2));
        expect(
          c.personalMember(apple)!.amount!.toJson(),
          apple.preferredAmount.toJson(),
        );
        await section(t, true, 'savedLists');
        await prior.tap(t, k('saved-list-load-${saved.id}'));
        expect(find.text('Replace Shopping List'), findsOneWidget);
        expect(find.text('Add to Shopping List'), findsOneWidget);
        expect(find.textContaining('My List'), findsNothing);
        await prior.tap(t, find.text('Cancel'));
        await section(t, true, 'library');
        t.view.physicalSize = const Size(466, 778);
        pose.value = DuoPose.closedPortrait;
        await t.pumpAndSettle();
        expect(find.byType(Tab), findsNWidgets(3));
        await section(t, false, 'savedLists');
        expect(k('saved-list-${saved.id}'), findsOneWidget);
        expect(find.byType(BackButton), findsNothing);
        await section(t, false, 'list');
        expect(
          find.descendant(
            of: find.byType(TabBar),
            matching: find.text('Shopping List'),
          ),
          findsOneWidget,
        );
        expect(find.text('My List'), findsNothing);
        expect(k('grocery-add'), findsNothing);
        expect(c.savedLists.single.toJson(), saved.toJson());
        await c.flush();
        expect(
          jsonDecode(store.values[c.storageKey]!)['catalogLibraryVersion'],
          2,
        );
        expect(t.takeException(), isNull);
      },
    );
  }
}

import 'dart:convert';

import 'package:digigym/data/grocery_catalog.dart';
import 'package:digigym/models/meal.dart';
import 'package:digigym/screens/grocery_library_view.dart';
import 'package:digigym/services/grocery_list_controller.dart';
import 'package:digigym/theme/digigym_dashboard_theme.dart';
import 'package:digigym/widgets/duo_layout.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_3131_refinements_test.dart' as prior;
import 'duo_3134_grocery_widgets_test.dart' show section;
import 'duo_313_groceries_test.dart' show GroceryMemoryStore;
import 'grocery_stationary_summary_test.dart' show paintedRegion;
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

Finder k(String value) => find.byKey(ValueKey(value));

Future<void> libraryTop(WidgetTester t) async {
  final scroll = find.descendant(
    of: find.byType(GroceryLibraryView),
    matching: find.byType(Scrollable),
  );
  t.state<ScrollableState>(scroll).position.jumpTo(0);
  await t.pumpAndSettle();
}

void main() {
  setUpAll(loadWorkoutVisualFonts);
  for (final dark in [false, true]) {
    testWidgets(
      'folded checklist and stationary compact library header preserve shopping and saved data dark=$dark',
      (t) async {
        final store = GroceryMemoryStore();
        final c = GroceryListController(
          accountKey: 'folded-ui',
          storage: store,
        );
        addTearDown(c.dispose);
        await c.initialize();
        c.addCatalog(groceryCatalog.first);
        final saved = c.saveCurrentList('Keep weekly');
        await c.flush();
        final before = store.values[c.storageKey];
        await prior.host(t, c, pose: DuoPose.closedPortrait, dark: dark);
        expect(k('grocery-add'), findsNothing);
        expect(find.text('Add Item'), findsNothing);
        expect(k('grocery-summary'), findsOneWidget);
        expect(k('grocery-list-options'), findsOneWidget);
        expect(k('grocery-filter-all'), findsOneWidget);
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
        await section(t, false, 'library');
        final add = k('personal-add-grocery');
        final bounds = t.getRect(add);
        final pane = t.getRect(find.byType(GroceryLibraryView));
        final header = k('personal-library-header');
        final headerBounds = t.getRect(header);
        final filterBounds = t.getRect(k('personal-category-menu'));
        expect(headerBounds.left, pane.left + 20);
        expect(headerBounds.right, pane.right - 20);
        expect(
          headerBounds.top,
          closeTo(t.getRect(k('groceries-tabs')).bottom + 20, .01),
        );
        expect(bounds.size, const Size(48, 48));
        expect(bounds.right + 8, closeTo(filterBounds.left, .01));
        expect(filterBounds.right, headerBounds.right);
        expect(bounds.center.dy, filterBounds.center.dy);
        expect(
          headerBounds.right,
          lessThanOrEqualTo(t.view.physicalSize.width - 84),
        );
        final heading = find.descendant(
          of: header,
          matching: find.text('My Groceries'),
        );
        expect(t.getRect(heading).center.dy, bounds.center.dy);
        expect(t.widget<Text>(heading).style!.fontWeight, FontWeight.w600);
        expect(
          find.text('Your groceries are saved here until you remove them.'),
          findsNothing,
        );
        expect(find.text('Add Grocery'), findsNothing);
        final button = t.widget<IconButton>(add);
        expect(button.tooltip, 'Add Grocery');
        expect(
          button.style!.backgroundColor!.resolve({}),
          DigiGymSurfaces.light.accent,
        );
        expect(button.style!.foregroundColor!.resolve({}), Colors.white);
        final face = find.descendant(of: add, matching: find.byType(Material));
        expect(t.getSize(face), const Size(36, 36));
        expect(t.getRect(face).center, bounds.center);
        expect(
          button.style!.shape!.resolve({}),
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(11.7)),
        );
        final instructions = k('personal-library-instructions');
        final description = t.widget<Text>(instructions);
        expect(
          description.data,
          'Tap + beside a grocery to add it to your Shopping List, or create your own above.',
        );
        expect(description.textAlign, TextAlign.left);
        expect(
          description.style!.color,
          Theme.of(t.element(instructions)).colorScheme.onSurfaceVariant,
        );
        expect(t.getRect(instructions).left, headerBounds.left);
        expect(t.getRect(instructions).right, headerBounds.right);
        expect(
          t.getRect(instructions).top,
          closeTo(headerBounds.bottom + 8, .01),
        );
        expect(
          find.descendant(of: add, matching: find.byIcon(Icons.add_rounded)),
          findsOneWidget,
        );
        expect(
          t.getSize(
            find.descendant(of: add, matching: find.byIcon(Icons.add_rounded)),
          ),
          const Size(22, 22),
        );
        final scroll = find.descendant(
          of: find.byType(GroceryLibraryView),
          matching: find.byType(Scrollable),
        );
        expect(
          find.ancestor(
            of: header,
            matching: find.byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
            ),
          ),
          findsNothing,
        );
        final pixels = await paintedRegion(t, headerBounds);
        await t.drag(scroll, const Offset(0, -180));
        await t.pumpAndSettle();
        expect(t.getRect(header), headerBounds);
        expect(instructions.hitTestable(), findsNothing);
        expect(
          listEquals(pixels, await paintedRegion(t, headerBounds)),
          isTrue,
          reason: 'Grocery cards must not paint through the stationary header.',
        );
        final position = t.state<ScrollableState>(scroll).position.pixels;
        expect(position, greaterThan(0));
        await section(t, false, 'list');
        await section(t, false, 'library');
        expect(t.state<ScrollableState>(scroll).position.pixels, position);
        final lastCategory = GroceryCategory.values.lastWhere(
          (category) =>
              c.personalLibrary.any((item) => item.category == category),
        );
        final last = c.personalLibrary.lastWhere(
          (item) => item.category == lastCategory,
        );
        await t.scrollUntilVisible(
          k('personal-row-${last.id}').hitTestable(),
          450,
          scrollable: scroll,
          maxScrolls: 30,
        );
        await t.pumpAndSettle();
        expect(k('personal-row-${last.id}').hitTestable(), findsOneWidget);
        expect(t.getRect(header), headerBounds);
        await libraryTop(t);
        expect(t.getRect(header), headerBounds);
        expect(instructions.hitTestable(), findsOneWidget);
        // The outer touch area remains active beyond the smaller green face.
        await t.tapAt(bounds.centerLeft + const Offset(1, 0));
        await t.pumpAndSettle();
        expect(find.text('Add Custom Item'), findsOneWidget);
        expect(find.text('Save grocery'), findsOneWidget);
        await prior.tap(t, find.text('Cancel'));
        expect(store.values[c.storageKey], before);
        await prior.tap(t, add);
        await t.enterText(k('grocery-custom-name'), 'A library grocery');
        await t.enterText(k('grocery-custom-quantity'), '3');
        await prior.tap(t, k('grocery-save-item'));
        await c.flush();
        await t.pumpAndSettle();
        expect(find.text('Add Custom Item'), findsNothing);
        expect(c.items, hasLength(1));
        expect(c.personalLibrary, hasLength(102));
        final custom = c.personalLibrary.singleWhere(
          (i) => i.name == 'A library grocery',
        );
        await libraryTop(t);
        await prior.tap(t, k('personal-category-menu'));
        await prior.tap(t, k('personal-category-pantry'));
        await prior.tap(t, k('personal-shopping-${custom.id}'));
        expect(
          c.personalMember(custom)!.amount!.toJson(),
          custom.preferredAmount.toJson(),
        );
        expect(c.items, hasLength(2));
        await libraryTop(t);
        await prior.tap(t, k('personal-category-menu'));
        await prior.tap(t, k('personal-category-produce'));
        final apple = c.personalLibrary.singleWhere(
          (i) => i.catalogId == 'apples',
        );
        await prior.tap(t, k('personal-shopping-${apple.id}'));
        await prior.tap(t, k('personal-shopping-${apple.id}'));
        expect(find.text('Remove from Shopping List?'), findsOneWidget);
        await prior.tap(t, find.text('Cancel'));
        expect(c.items, hasLength(3));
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

  for (final pose in [
    DuoPose.closedLandscapeUpperLeft,
    DuoPose.closedLandscapeLowerRight,
  ]) {
    testWidgets(
      'folded landscape uses native posture for grocery actions ${pose.name}',
      (t) async {
        final c = GroceryListController(accountKey: 'landscape');
        addTearDown(c.dispose);
        await prior.host(t, c, pose: pose);
        expect(k('grocery-add'), findsNothing);
        await section(t, false, 'library');
        final add = k('personal-add-grocery');
        expect(t.widget(add), isA<IconButton>());
        expect(t.getSize(add), const Size(48, 48));
        expect(
          t.getRect(add).right + 8,
          closeTo(t.getRect(k('personal-category-menu')).left, .01),
        );
        expect(t.takeException(), isNull);
      },
    );
  }

  for (final pose in [DuoPose.expandedLandscape, DuoPose.expandedPortrait]) {
    for (final dark in [false, true]) {
      testWidgets(
        'grocery add controls follow unfolded posture ${pose.name} dark=$dark',
        (t) async {
          final c = GroceryListController(accountKey: 'unfolded');
          addTearDown(c.dispose);
          await prior.host(t, c, pose: pose, dark: dark);
          final wide = pose == DuoPose.expandedLandscape;
          final add = k('grocery-add');
          if (wide) {
            expect(add, findsNothing);
          } else {
            final bounds = t.getRect(add);
            final summary = t.getRect(k('grocery-summary'));
            expect(bounds.width, closeTo(summary.width - 36, .01));
            expect(bounds.height, 48);
            final button = t.widget<FilledButton>(add);
            final surfaces = DigiGymSurfaces.of(t.element(add));
            expect(button.style!.backgroundColor!.resolve({}), surfaces.accent);
            expect(
              button.style!.foregroundColor!.resolve({}),
              surfaces.onAccent,
            );
            await prior.tap(t, add);
            expect(find.text('Add Custom Item'), findsOneWidget);
            expect(find.text('Add item'), findsOneWidget);
            await prior.tap(t, find.text('Cancel'));
          }
          await section(t, wide, 'library');
          expect(
            k('duo-shopping-workspace'),
            wide ? findsOneWidget : findsNothing,
          );
          expect(k('personal-add-grocery'), findsOneWidget);
          if (!wide) {
            expect(t.widget(k('personal-add-grocery')), isA<TextButton>());
          } else {
            expect(t.widget(k('personal-add-grocery')), isA<IconButton>());
          }
          expect(find.text('My List'), findsNothing);
          expect(c.items, isEmpty);
          expect(t.takeException(), isNull);
        },
      );
    }
  }
}

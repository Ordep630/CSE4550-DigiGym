import 'dart:ui' as ui;

import 'package:digigym/data/grocery_catalog.dart';
import 'package:digigym/models/meal.dart';
import 'package:digigym/services/grocery_list_controller.dart';
import 'package:digigym/widgets/duo_layout.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_3131_refinements_test.dart' as prior;
import 'duo_313_groceries_test.dart' show GroceryMemoryStore;
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

Finder k(String value) => find.byKey(ValueKey(value));
Finder scrollIn(Finder pane) =>
    find.descendant(of: pane, matching: find.byType(Scrollable)).first;
final controls = find.byKey(const PageStorageKey('duo-shopping-controls'));
final shopping = find.byKey(const PageStorageKey('duo-shopping-items'));
final library = find.byKey(const PageStorageKey('my-groceries-scroll'));

Future<List<int>> paintedRegion(WidgetTester t, Rect region) async {
  final boundary = t.renderObject<RenderRepaintBoundary>(k('review-boundary'));
  final local = Rect.fromPoints(
    boundary.globalToLocal(region.topLeft),
    boundary.globalToLocal(region.bottomRight),
  );
  return (await t.runAsync(() async {
    final image = await boundary.toImage();
    try {
      final data = (await image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      ))!;
      final bytes = data.buffer.asUint8List();
      final pixels = <int>[];
      for (var y = local.top.ceil(); y < local.bottom.floor(); y++) {
        pixels.addAll(
          bytes.sublist(
            (y * image.width + local.left.ceil()) * 4,
            (y * image.width + local.right.floor()) * 4,
          ),
        );
      }
      return pixels;
    } finally {
      image.dispose();
    }
  }))!;
}

Future<GroceryListController> seeded() async {
  final c = GroceryListController(
    accountKey: 'fixed-summary',
    storage: GroceryMemoryStore(),
  );
  addTearDown(c.dispose);
  await c.initialize();
  for (final category in GroceryCategory.values) {
    c.addCatalog(groceryCatalog.firstWhere((e) => e.category == category));
  }
  c.saveCurrentList('Weekly');
  await c.flush();
  return c;
}

void main() {
  setUpAll(loadWorkoutVisualFonts);
  for (final dark in [false, true]) {
    testWidgets(
      'fixed summary and horizontal navigation clip independent sidebar scrolling and retain destination state dark=$dark',
      (t) async {
        final c = await seeded();
        final preferences = c.personalLibrary.map((i) => i.toJson()).toList();
        final saved = c.savedLists.single.toJson();
        await prior.host(t, c, dark: dark, scale: 1.25);
        final summary = t.getRect(k('grocery-summary'));
        final navigation = k('grocery-section-navigation');
        final navigationBounds = t.getRect(navigation);
        final sidebarBounds = t.getRect(controls);
        expect(navigationBounds.top, closeTo(summary.bottom + 12, .01));
        expect(navigationBounds.left, summary.left);
        expect(navigationBounds.width, summary.width);
        final sections = ['list', 'library', 'savedLists'];
        final labels = ['Shopping List', 'My Groceries', 'Saved Lists'];
        final selectedFilter = t.widget<ChoiceChip>(k('grocery-filter-all'));
        final unselectedFilter = t.widget<ChoiceChip>(
          k('grocery-filter-toBuy'),
        );
        for (var index = 0; index < sections.length; index++) {
          final button = k('grocery-section-${sections[index]}');
          final chip = t.widget<ChoiceChip>(button);
          final bounds = t.getRect(button);
          expect(chip.selected, index == 0);
          expect(chip.selectedColor, selectedFilter.selectedColor);
          expect(chip.backgroundColor, unselectedFilter.backgroundColor);
          expect(
            chip.side,
            index == 0 ? selectedFilter.side : unselectedFilter.side,
          );
          expect(
            chip.labelStyle!.color,
            index == 0
                ? selectedFilter.labelStyle!.color
                : unselectedFilter.labelStyle!.color,
          );
          expect(bounds.top, navigationBounds.top);
          expect(bounds.height, navigationBounds.height);
          expect(bounds.width, closeTo((navigationBounds.width - 12) / 3, .01));
          if (index > 0) {
            expect(
              bounds.left,
              closeTo(
                t.getRect(k('grocery-section-${sections[index - 1]}')).right +
                    6,
                .01,
              ),
            );
          }
          final label = t.getRect(
            find.descendant(of: button, matching: find.text(labels[index])),
          );
          expect(label.left, greaterThanOrEqualTo(bounds.left));
          expect(label.right, lessThanOrEqualTo(bounds.right));
        }
        expect(sidebarBounds.left, summary.left);
        expect(sidebarBounds.width, summary.width);
        expect(
          find.ancestor(
            of: k('grocery-summary'),
            matching: find.byType(Scrollable),
          ),
          findsNothing,
        );
        expect(t.widget<ListView>(controls).clipBehavior, Clip.hardEdge);
        expect(
          find.ancestor(of: navigation, matching: find.byType(Scrollable)),
          findsNothing,
        );
        expect(k('grocery-add'), findsNothing);
        final divider = k('grocery-sidebar-divider');
        final dividerBounds = t.getRect(divider);
        expect(
          t.widget<Divider>(divider).color,
          Theme.of(t.element(divider)).dividerColor,
        );
        expect(t.widget<Divider>(divider).thickness, 1);
        expect(sidebarBounds.top, dividerBounds.bottom);
        expect(
          find.ancestor(of: divider, matching: find.byType(Scrollable)),
          findsNothing,
        );
        expect(
          t.getRect(divider).top,
          greaterThanOrEqualTo(
            t.getRect(k('grocery-section-savedLists')).bottom,
          ),
        );
        expect(
          t.getRect(divider).bottom,
          lessThanOrEqualTo(t.getRect(k('grocery-sidebar-all')).top),
        );
        expect(t.getRect(divider).width, sidebarBounds.width);
        final sidebarState = t.state<ScrollableState>(scrollIn(controls));
        final rightState = t.state<ScrollableState>(scrollIn(shopping));
        await t.runAsync(
          () => precacheImage(
            const AssetImage('assets/images/grocery_basket_approved.png'),
            t.element(k('grocery-summary')),
          ),
        );
        await t.pumpAndSettle();
        final fixedRegion = Rect.fromLTRB(
          navigationBounds.left,
          summary.top,
          navigationBounds.right,
          sidebarBounds.top,
        );
        final fixedPixels = await paintedRegion(t, fixedRegion);
        // Partially scroll the selected category through the viewport's top.
        sidebarState.position.jumpTo(24);
        await t.pumpAndSettle();
        expect(
          listEquals(fixedPixels, await paintedRegion(t, fixedRegion)),
          isTrue,
          reason: 'Category ink must not paint behind the fixed controls.',
        );
        sidebarState.position.jumpTo(0);
        await t.pumpAndSettle();
        await t.drag(scrollIn(controls), const Offset(0, -160));
        await t.pumpAndSettle();
        expect(sidebarState.position.pixels, greaterThan(0));
        expect(t.getRect(k('grocery-summary')), summary);
        expect(t.getRect(navigation), navigationBounds);
        expect(t.getRect(divider), dividerBounds);
        expect(rightState.position.pixels, 0);
        final sidebarOffset = sidebarState.position.pixels;
        await t.drag(scrollIn(shopping), const Offset(0, -180));
        await t.pumpAndSettle();
        expect(rightState.position.pixels, greaterThan(0));
        expect(sidebarState.position.pixels, sidebarOffset);
        expect(t.getRect(k('grocery-summary')), summary);
        expect(t.getRect(navigation), navigationBounds);
        await t.scrollUntilVisible(
          k('grocery-sidebar-beverages').hitTestable(),
          80,
          scrollable: scrollIn(controls),
        );
        await t.tap(k('grocery-sidebar-beverages'));
        await t.pumpAndSettle();
        expect(
          t.widget<ListTile>(k('grocery-sidebar-beverages')).selected,
          isTrue,
        );
        expect(t.getRect(k('grocery-summary')), summary);
        sidebarState.position.jumpTo(10);
        await t.pumpAndSettle();
        await t.tap(k('grocery-section-library'));
        await t.pumpAndSettle();
        expect(
          t.widget<ChoiceChip>(k('grocery-section-library')).selected,
          isTrue,
        );
        expect(
          t.widget<ChoiceChip>(k('grocery-section-list')).selected,
          isFalse,
        );
        expect(t.getRect(navigation), navigationBounds);
        expect(
          t.state<ScrollableState>(scrollIn(controls)),
          same(sidebarState),
        );
        expect(sidebarState.position.pixels, 10);
        expect(t.getRect(k('grocery-summary')), summary);
        expect(k('personal-add-grocery'), findsOneWidget);
        final libraryState = t.state<ScrollableState>(scrollIn(library));
        await t.drag(scrollIn(library), const Offset(0, -180));
        await t.pumpAndSettle();
        final libraryOffset = libraryState.position.pixels;
        expect(libraryOffset, greaterThan(0));
        expect(sidebarState.position.pixels, 10);
        expect(t.getRect(k('grocery-summary')), summary);
        await t.tap(k('grocery-section-list'));
        await t.pumpAndSettle();
        expect(
          t.widget<ChoiceChip>(k('grocery-section-list')).selected,
          isTrue,
        );
        expect(sidebarState.position.pixels, 10);
        await t.scrollUntilVisible(
          k('grocery-sidebar-beverages').hitTestable(),
          80,
          scrollable: scrollIn(controls),
        );
        expect(
          t.widget<ListTile>(k('grocery-sidebar-beverages')).selected,
          isTrue,
        );
        sidebarState.position.jumpTo(10);
        await t.pumpAndSettle();
        await t.tap(k('grocery-section-savedLists'));
        await t.pumpAndSettle();
        expect(
          t.widget<ChoiceChip>(k('grocery-section-savedLists')).selected,
          isTrue,
        );
        expect(k('saved-list-${c.savedLists.single.id}'), findsOneWidget);
        expect(t.getRect(k('grocery-summary')), summary);
        expect(k('grocery-sidebar-divider'), findsOneWidget);
        // The shorter Saved Lists sidebar naturally clamps its offset. Returning
        // to the library preserves that pane's independent scroll position.
        await prior.tap(t, k('grocery-section-library'));
        expect(t.state<ScrollableState>(scrollIn(library)), same(libraryState));
        expect(libraryState.position.pixels, libraryOffset);
        expect(t.getRect(k('grocery-summary')), summary);
        c.setPurchased(c.items.first.id, true);
        await t.pumpAndSettle();
        expect(find.text('1 / ${c.items.length}'), findsOneWidget);
        expect(
          t
              .widget<LinearProgressIndicator>(k('grocery-shopping-progress'))
              .value,
          1 / c.items.length,
        );
        expect(t.getRect(k('grocery-summary')), summary);
        expect(c.savedLists.single.toJson(), saved);
        expect(c.personalLibrary.map((i) => i.toJson()).toList(), preferences);
        expect(t.takeException(), isNull);
      },
    );
  }

  for (final pose in [DuoPose.closedPortrait, DuoPose.expandedPortrait]) {
    testWidgets(
      'portrait summary remains inside the existing scrolling list ${pose.name}',
      (t) async {
        final c = await seeded();
        await prior.host(t, c, pose: pose);
        expect(k('grocery-section-navigation'), findsNothing);
        expect(k('grocery-sidebar-divider'), findsNothing);
        expect(controls, findsNothing);
        final vertical = find.ancestor(
          of: k('grocery-summary'),
          matching: find.byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          ),
        );
        expect(vertical, findsOneWidget);
        final before = t.getRect(k('grocery-summary'));
        await t.drag(vertical, const Offset(0, -120));
        await t.pumpAndSettle();
        if (k('grocery-summary').evaluate().isNotEmpty) {
          expect(t.getRect(k('grocery-summary')).top, lessThan(before.top));
        }
        expect(t.takeException(), isNull);
      },
    );
  }
}

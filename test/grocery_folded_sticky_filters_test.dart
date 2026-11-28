import 'package:digigym/models/meal.dart';
import 'package:digigym/services/grocery_list_controller.dart';
import 'package:digigym/widgets/duo_layout.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_3131_refinements_test.dart' as prior;
import 'duo_313_groceries_test.dart' show GroceryMemoryStore;
import 'grocery_stationary_summary_test.dart' show paintedRegion;
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

Finder k(String value) => find.byKey(ValueKey(value));

void main() {
  setUpAll(loadWorkoutVisualFonts);
  for (final dark in [false, true]) {
    testWidgets(
      'folded filters pin without content bleed and retain all actions dark=$dark',
      (t) async {
        final store = GroceryMemoryStore();
        final c = GroceryListController(accountKey: 'sticky', storage: store);
        addTearDown(c.dispose);
        await c.initialize();
        for (var i = 0; i < 30; i++) {
          c.addCustom('Produce $i', category: GroceryCategory.produce);
        }
        c.addCustom('Tea', category: GroceryCategory.pantry);
        final purchased = c.items.first;
        c.setPurchased(purchased.id, true);
        c.saveCurrentList('Keep snapshot');
        await c.flush();
        final document = store.values[c.storageKey];
        await prior.host(t, c, pose: DuoPose.closedPortrait, dark: dark);
        final tabs = t.getRect(k('groceries-tabs'));
        final summary = t.getRect(k('grocery-summary'));
        final filters = t.getRect(k('grocery-filter-row'));
        final controls = [
          'grocery-filter-all',
          'grocery-filter-toBuy',
          'grocery-filter-purchased',
          'grocery-category-menu',
          'grocery-list-options',
        ];
        final controlSizes = {
          for (final key in controls) key: t.getSize(k(key)),
        };
        expect(summary.top, closeTo(tabs.bottom + 20, .01));
        expect(filters.top, closeTo(summary.bottom + 12, .01));
        expect(filters.height, 48);
        expect(filters.left, summary.left);
        expect(filters.right, summary.right);
        expect(
          filters.right,
          lessThanOrEqualTo(t.view.physicalSize.width - 84),
        );
        var nested = t.state<NestedScrollViewState>(
          find.byType(NestedScrollView),
        );
        final entries = find.byKey(
          const PageStorageKey('folded-shopping-items'),
        );
        await t.drag(entries, const Offset(0, -500));
        await t.pumpAndSettle();
        expect(
          nested.outerController.offset,
          closeTo(nested.outerController.position.maxScrollExtent, .01),
        );
        expect(nested.innerController.offset, greaterThan(0));
        final pinned = t.getRect(k('grocery-filter-row'));
        expect(pinned.top, closeTo(tabs.bottom, .01));
        expect(pinned.size, filters.size);
        expect(k('grocery-summary').hitTestable(), findsNothing);
        for (final key in controls) {
          expect(t.getSize(k(key)), controlSizes[key]);
        }
        final pixels = await paintedRegion(t, pinned);
        await t.drag(entries, const Offset(0, -180));
        await t.pumpAndSettle();
        expect(t.getRect(k('grocery-filter-row')), pinned);
        expect(
          listEquals(pixels, await paintedRegion(t, pinned)),
          isTrue,
          reason: 'Scrolling grocery cards must not paint through the filters.',
        );
        final outerOffset = nested.outerController.offset;
        final innerOffset = nested.innerController.offset;
        await t.tap(k('grocery-tab-library'));
        await t.pumpAndSettle();
        expect(k('personal-add-grocery'), findsOneWidget);
        expect(t.getSize(k('personal-add-grocery')).height, 48);
        await t.tap(k('grocery-tab-list'));
        await t.pumpAndSettle();
        nested = t.state<NestedScrollViewState>(find.byType(NestedScrollView));
        expect(nested.outerController.offset, outerOffset);
        expect(nested.innerController.offset, innerOffset);
        expect(t.getRect(k('grocery-filter-row')), pinned);

        await t.tap(k('grocery-filter-toBuy'));
        await t.pumpAndSettle();
        expect(
          t.widget<ChoiceChip>(k('grocery-filter-toBuy')).selected,
          isTrue,
        );
        expect(k('grocery-row-${purchased.id}'), findsNothing);
        await t.tap(k('grocery-filter-purchased'));
        await t.pumpAndSettle();
        expect(k('grocery-row-${purchased.id}'), findsOneWidget);
        await t.tap(k('grocery-category-menu'));
        await t.pumpAndSettle();
        await t.tap(k('grocery-category-pantry-filter'));
        await t.pumpAndSettle();
        expect(find.text('No purchased items in Pantry.'), findsOneWidget);
        await t.tap(k('grocery-filter-toBuy'));
        await t.pumpAndSettle();
        expect(find.text('Tea'), findsOneWidget);
        await t.tap(k('grocery-list-options'));
        await t.pumpAndSettle();
        expect(k('grocery-save-current-list'), findsOneWidget);
        expect(k('grocery-saved-lists'), findsOneWidget);
        expect(k('grocery-reset-checkmarks'), findsOneWidget);
        expect(k('grocery-clear-list'), findsOneWidget);
        await t.tapAt(Offset(5, tabs.top));
        await t.pumpAndSettle();
        expect(t.getRect(k('grocery-filter-row')), pinned);
        await t.tap(k('grocery-category-menu'));
        await t.pumpAndSettle();
        await t.tap(k('grocery-category-all'));
        await t.pumpAndSettle();
        await t.tap(k('grocery-filter-all'));
        await t.pumpAndSettle();
        await t.drag(entries, const Offset(0, 1000));
        await t.pumpAndSettle();
        expect(nested.outerController.offset, 0);
        expect(nested.innerController.offset, 0);
        expect(t.getRect(k('grocery-summary')), summary);
        expect(t.getRect(k('grocery-filter-row')), filters);
        expect(store.values[c.storageKey], document);
        expect(t.takeException(), isNull);
      },
    );
  }
}

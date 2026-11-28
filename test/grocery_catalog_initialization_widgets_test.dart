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

void main() {
  setUpAll(loadWorkoutVisualFonts);
  for (final wide in [false, true]) {
    testWidgets(
      'initialized library retains category filters and shopping actions wide=$wide',
      (t) async {
        final c = GroceryListController(
          accountKey: 'visible',
          storage: GroceryMemoryStore(),
        );
        addTearDown(c.dispose);
        await c.initialize();
        final custom = c.saveGrocery(
          'My custom snack',
          GroceryAmount(2, GroceryUnit.pack),
          GroceryCategory.pantry,
        );
        await c.flush();
        await prior.host(
          t,
          c,
          pose: wide ? DuoPose.expandedLandscape : DuoPose.closedPortrait,
          dark: wide,
        );
        await section(t, wide, 'library');
        expect(c.personalLibrary, hasLength(91));
        expect(c.items, isEmpty);
        expect(c.savedLists, isEmpty);
        expect(k('grocery-generate'), findsNothing);
        if (wide) {
          await prior.tap(t, k('personal-sidebar-produce'));
        } else {
          await prior.tap(t, k('personal-category-menu'));
          await prior.tap(t, k('personal-category-produce'));
        }
        final banana = c.personalLibrary.singleWhere(
          (i) => i.catalogId == groceryCatalog.first.id,
        );
        expect(k('personal-row-${banana.id}'), findsOneWidget);
        expect(k('personal-row-${custom.id}'), findsNothing);
        await prior.tap(t, k('personal-shopping-${banana.id}'));
        expect(
          c.items.single.amount!.toJson(),
          banana.preferredAmount.toJson(),
        );
        expect(c.items.single.catalogId, 'bananas');
        final membership = t.widget<IconButton>(
          k('personal-shopping-${banana.id}'),
        );
        expect((membership.icon as Icon).icon, Icons.check_circle);
        await prior.tap(t, k('personal-shopping-${banana.id}'));
        expect(find.text('Remove from Shopping List?'), findsOneWidget);
        await prior.tap(t, find.text('Cancel'));
        expect(c.items, hasLength(1));
        expect(c.personalLibrary, hasLength(91));
        expect(c.savedLists, isEmpty);
        expect(t.takeException(), isNull);
      },
    );
  }
}

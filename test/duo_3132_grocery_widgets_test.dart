import 'package:digigym/data/grocery_catalog.dart';
import 'package:digigym/models/grocery_amount.dart';
import 'package:digigym/models/grocery_item.dart';
import 'package:digigym/models/meal.dart';
import 'package:digigym/models/user_profile.dart';
import 'package:digigym/services/grocery_list_controller.dart';
import 'package:digigym/services/meal_plan_grocery_adapter.dart';
import 'package:digigym/services/meal_recommendation_service.dart';
import 'package:digigym/widgets/duo_layout.dart';
import 'package:digigym/widgets/grocery_unit_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_3131_refinements_test.dart' as prior;
import 'duo_313_groceries_test.dart' show GroceryMemoryStore;
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

Finder k(String key) => find.byKey(ValueKey(key));
Future<void> tap(WidgetTester t, Finder finder) => prior.tap(t, finder);
Future<void> chooseUnit(WidgetTester t, GroceryUnit unit) async {
  await tap(t, k('grocery-unit'));
  final scroll = find
      .descendant(
        of: k('grocery-unit-options'),
        matching: find.byType(Scrollable),
      )
      .first;
  await t.scrollUntilVisible(
    k('grocery-unit-${unit.name}'),
    160,
    scrollable: scroll,
    maxScrolls: 30,
  );
  await t.pumpAndSettle();
  expect(k('grocery-unit-${unit.name}').hitTestable(), findsOneWidget);
  await tap(t, k('grocery-unit-${unit.name}'));
}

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
        'list options reset cancel clear preserve library wide=$wide dark=$dark',
        (t) async {
          final store = GroceryMemoryStore();
          final c = GroceryListController(
            accountKey: 'options',
            storage: store,
          );
          await c.initialize();
          addTearDown(c.dispose);
          c.addCatalog(groceryCatalog.first);
          c.addItem(
            'Weekend oats',
            GroceryAmount(2, GroceryUnit.bag),
            GroceryCategory.pantry,
          );
          for (final item in c.items) {
            c.setPurchased(item.id, true);
          }
          final before = c.items.map((i) => i.toJson()).toList();
          final library = c.personalLibrary.map((i) => i.toJson()).toList();
          await prior.host(
            t,
            c,
            pose: wide ? DuoPose.expandedLandscape : DuoPose.closedPortrait,
            dark: dark,
          );
          expect(k('grocery-list-options'), findsOneWidget);
          expect(t.getSize(k('grocery-list-options')), const Size(48, 48));
          expect(
            find.descendant(
              of: k('grocery-summary'),
              matching: k('grocery-add'),
            ),
            findsNothing,
          );
          if (wide) {
            expect(
              find.descendant(
                of: k('grocery-section-list'),
                matching: find.text('Shopping List'),
              ),
              findsOneWidget,
            );
          }
          await tap(t, k('grocery-list-options'));
          expect(find.text('Reset Checkmarks'), findsOneWidget);
          expect(find.text('Clear List'), findsOneWidget);
          expect(
            find.byWidgetPredicate((w) => w is PopupMenuItem),
            findsNWidgets(4),
          );
          await tap(t, k('grocery-reset-checkmarks'));
          expect(find.text('Reset checkmarks?'), findsOneWidget);
          await tap(t, find.text('Cancel'));
          expect(c.items.map((i) => i.toJson()).toList(), before);
          await tap(t, k('grocery-list-options'));
          await tap(t, k('grocery-reset-checkmarks'));
          await tap(t, k('grocery-confirm-reset'));
          expect(c.purchasedCount, 0);
          expect(c.items, hasLength(2));
          expect(
            c.items.map((i) => i.toJson()).toList(),
            before.map((i) => {...i, 'purchased': false}).toList(),
          );
          expect(c.personalLibrary.map((i) => i.toJson()).toList(), library);
          await tap(t, k('grocery-list-options'));
          await tap(t, k('grocery-clear-list'));
          expect(find.text('Clear shopping list?'), findsOneWidget);
          if (!wide && !dark) {
            await prior.capture(t, 'fixture-clear-confirmation');
          }
          await tap(t, find.text('Cancel'));
          expect(c.items, hasLength(2));
          await tap(t, k('grocery-list-options'));
          await tap(t, k('grocery-clear-list'));
          await tap(t, k('grocery-confirm-clear'));
          expect(c.items, isEmpty);
          expect(c.progress, 0);
          expect(find.textContaining('0 items'), findsOneWidget);
          expect(c.personalLibrary.map((i) => i.toJson()).toList(), library);
          expect(groceryCatalog, hasLength(90));
          if (!wide && !dark) {
            await prior.capture(t, 'fixture-07-empty-after-clear');
          }
          expect(k('grocery-add'), findsNothing);
          await prior.selectSection(t, wide, 'library');
          expect(k('personal-add-grocery').hitTestable(), findsOneWidget);
          await t.tap(k('personal-add-grocery'));
          await t.pumpAndSettle();
          expect(find.text('Add Custom Item'), findsOneWidget);
          expect(find.text('Save grocery'), findsOneWidget);
          await tap(t, find.text('Cancel'));
          if (!wide) {
            expect(t.widget<TabBar>(k('groceries-tabs')).controller!.index, 1);
          }
          expect(c.items, isEmpty);
          final saved = c.libraryFor(
            GroceryItem(
              id: groceryCatalog.first.id,
              name: groceryCatalog.first.name,
              category: groceryCatalog.first.category,
              catalogId: groceryCatalog.first.id,
            ),
          )!;
          final scroll = find.descendant(
            of: find.byKey(const PageStorageKey('my-groceries-scroll')),
            matching: find.byType(Scrollable),
          );
          t.state<ScrollableState>(scroll).position.jumpTo(0);
          await t.pumpAndSettle();
          final membership = k('personal-shopping-${saved.id}');
          await t.scrollUntilVisible(
            membership.hitTestable(),
            180,
            scrollable: scroll,
          );
          await t.pumpAndSettle();
          expect(t.widget<IconButton>(membership).onPressed, isNotNull);
          await tap(t, membership);
          expect(
            c.items.single.amount!.toJson(),
            saved.preferredAmount.toJson(),
          );
          expect(c.items.single.purchased, isFalse);
          expect(c.personalLibrary.map((i) => i.toJson()).toList(), library);
          expect(t.takeException(), isNull);
        },
      );

      testWidgets(
        'all origins share a compact grouped picker and explicit purchase changes wide=$wide dark=$dark',
        (t) async {
          final c = GroceryListController(accountKey: 'units');
          addTearDown(c.dispose);
          final sourceItem = GroceryItem(
            id: 'avocado',
            ingredientId: 'avocado',
            name: 'Avocado',
            category: GroceryCategory.produce,
            amount: GroceryAmount(2.5, GroceryUnit.ounce),
            quantities: const [IngredientQuantity(2.5, IngredientUnit.ounce)],
            sourceRefs: const ['plan:1:item:1'],
          );
          c.apply(
            c.preview(
              GroceryPlanSnapshot('plan:1', 'Fixture plan', [sourceItem]),
            ),
          );
          final item = c.items.single;
          c.setPurchased(item.id, true);
          final original = item.quantities
              .map((q) => [q.amount, q.unit])
              .toList();
          await prior.host(
            t,
            c,
            pose: wide ? DuoPose.expandedLandscape : DuoPose.closedPortrait,
            dark: dark,
            scale: wide ? 1.5 : 1,
            keyboard: wide ? 220 : 0,
          );
          await tap(t, k('grocery-edit-${item.id}'));
          expect(find.byType(GroceryUnitSelector), findsOneWidget);
          await tap(t, k('grocery-unit'));
          expect(find.text('Weight'), findsOneWidget);
          final dialog = t.getRect(k('grocery-unit-picker-surface'));
          expect(dialog.width, lessThanOrEqualTo(360));
          expect(dialog.height, lessThanOrEqualTo(380));
          expect(
            find.byType(DropdownButtonFormField<GroceryUnit>),
            findsNothing,
          );
          final scroll = find
              .descendant(
                of: k('grocery-unit-options'),
                matching: find.byType(Scrollable),
              )
              .first;
          await t.scrollUntilVisible(
            k('grocery-unit-whole'),
            150,
            scrollable: scroll,
          );
          await t.pumpAndSettle();
          await tap(t, k('grocery-unit-whole'));
          expect(
            t
                .widget<TextFormField>(k('grocery-custom-quantity'))
                .controller!
                .text,
            isEmpty,
          );
          expect(c.items.single.amount!.unit, GroceryUnit.ounce);
          await tap(t, k('grocery-save-item'));
          expect(
            find.text('Use a positive number, up to 3 decimal places.'),
            findsOneWidget,
          );
          await t.enterText(k('grocery-custom-quantity'), '2');
          await tap(t, k('grocery-save-item'));
          expect(c.items.single.amount!.label, '2 whole');
          expect(c.items.single.purchased, isTrue);
          expect(
            c.items.single.quantities.map((q) => [q.amount, q.unit]).toList(),
            original,
          );
          expect(c.items.single.sourceRefs, sourceItem.sourceRefs);
          await tap(t, k('grocery-edit-${item.id}'));
          await chooseUnit(t, GroceryUnit.pack);
          expect(
            t
                .widget<TextFormField>(k('grocery-custom-quantity'))
                .controller!
                .text,
            isEmpty,
          );
          await t.enterText(k('grocery-custom-quantity'), '3');
          await tap(t, k('grocery-save-item'));
          expect(c.items.single.amount!.label, '3 pack');
          expect(c.progress, 1);
          expect(c.personalLibrary.single.preferredAmount.label, '2.5 oz');
          expect(t.takeException(), isNull);
        },
      );
    }

    testWidgets(
      'saved library entries survive list removal with independent defaults wide=$wide',
      (t) async {
        final c = GroceryListController(accountKey: 'saved');
        addTearDown(c.dispose);
        final item = c.addItem(
          'My reusable snack',
          GroceryAmount(2, GroceryUnit.bag),
          GroceryCategory.pantry,
        );
        c.remove(item.id);
        final template = c.personalLibrary.single;
        await prior.host(
          t,
          c,
          pose: wide ? DuoPose.expandedLandscape : DuoPose.closedPortrait,
        );
        expect(find.text('0 / 0'), findsOneWidget);
        await prior.selectSection(t, wide, 'library');
        expect(k('personal-row-${template.id}'), findsOneWidget);
        await tap(t, k('personal-shopping-${template.id}'));
        expect(c.items.single.amount!.label, '2 bag');
        await prior.selectSection(t, wide, 'list');
        await tap(t, k('grocery-edit-${c.items.single.id}'));
        expect(find.byType(GroceryUnitSelector), findsOneWidget);
        await t.enterText(k('grocery-custom-quantity'), '7');
        await tap(t, k('grocery-save-item'));
        expect(c.items.single.amount!.label, '7 bag');
        expect(c.personalLibrary.single.preferredAmount.label, '2 bag');
        await tap(t, find.byTooltip('Remove My reusable snack'));
        expect(c.items, isEmpty);
        await prior.selectSection(t, wide, 'library');
        final membership = k('personal-shopping-${template.id}');
        expect(
          (t.widget<IconButton>(membership).icon as Icon).icon,
          Icons.add_circle_outline,
        );
        await tap(t, membership);
        expect(c.items.single.amount!.label, '2 bag');
        expect(c.items.single.purchased, isFalse);
        expect(c.personalLibrary.single.id, template.id);
        await tap(t, membership);
        expect(find.text('Remove from Shopping List?'), findsOneWidget);
        await tap(t, find.text('Cancel'));
        expect(c.items.single.amount!.label, '2 bag');
        expect(c.personalLibrary.single.preferredAmount.label, '2 bag');
        expect(t.takeException(), isNull);
      },
    );
  }

  testWidgets('reset has no confirmation when nothing is checked', (t) async {
    final c = GroceryListController(accountKey: 'nothing');
    addTearDown(c.dispose);
    c.addCatalog(groceryCatalog.first);
    await prior.host(t, c);
    await tap(t, k('grocery-list-options'));
    expect(
      t.widget<PopupMenuItem<dynamic>>(k('grocery-reset-checkmarks')).enabled,
      isFalse,
    );
    expect(find.text('Reset checkmarks?'), findsNothing);
    expect(c.items.single.purchased, isFalse);
  });

  testWidgets(
    'compatible editor conversion preserves math and user may choose packaging from a catalog item',
    (t) async {
      final c = GroceryListController(accountKey: 'math');
      addTearDown(c.dispose);
      final item = c.addItem(
        'Weight fixture',
        GroceryAmount(1, GroceryUnit.pound),
        GroceryCategory.pantry,
      );
      await prior.host(t, c);
      await tap(t, k('grocery-edit-${item.id}'));
      await chooseUnit(t, GroceryUnit.ounce);
      expect(
        t.widget<TextFormField>(k('grocery-custom-quantity')).controller!.text,
        '16',
      );
      await chooseUnit(t, GroceryUnit.box);
      expect(
        t.widget<TextFormField>(k('grocery-custom-quantity')).controller!.text,
        isEmpty,
      );
      await t.enterText(k('grocery-custom-quantity'), '2');
      await tap(t, k('grocery-save-item'));
      expect(c.items.single.amount!.label, '2 box');
      expect(c.personalLibrary.single.preferredAmount.label, '1 lb');
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'cleared persisted lists and saved groceries survive reopening without ingredient actions',
    (t) async {
      final store = GroceryMemoryStore();
      final c = GroceryListController(accountKey: 'opt-in', storage: store);
      await c.initialize();
      final user = UserProfile(name: 'Fixture', email: 'fixture@example.test');
      c.apply(
        c.preview(
          GroceryPlanSnapshot.recommended(
            const MealRecommendationService().recommend(user),
          ),
        ),
      );
      c.addCustom('Preserved personal grocery');
      final library = c.personalLibrary.map((i) => i.toJson()).toList();
      c.clearList();
      await c.flush();
      c.dispose();
      final restored = GroceryListController(
        accountKey: 'opt-in',
        storage: store,
      );
      addTearDown(restored.dispose);
      await restored.initialize();
      await prior.host(t, restored, user: user);
      expect(restored.items, isEmpty);
      expect(find.text('Generate Ingredients'), findsNothing);
      await prior.host(t, restored, user: user, pose: DuoPose.closedPortrait);
      expect(restored.items, isEmpty);
      expect(restored.personalLibrary.map((i) => i.toJson()).toList(), library);
      expect(k('grocery-generate'), findsNothing);
      expect(restored.items, isEmpty);
      expect(restored.personalLibrary.map((i) => i.toJson()).toList(), library);
      expect(t.takeException(), isNull);
    },
  );
}

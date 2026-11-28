import 'dart:convert';

import 'package:digigym/models/grocery_amount.dart';
import 'package:digigym/models/grocery_item.dart';
import 'package:digigym/models/meal.dart';
import 'package:digigym/screens/grocery_screen.dart';
import 'package:digigym/services/grocery_list_controller.dart';
import 'package:digigym/widgets/dashboard_glass_card.dart';
import 'package:digigym/widgets/duo_layout.dart';
import 'package:digigym/widgets/grocery_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_3131_refinements_test.dart' as prior;
import 'duo_3134_grocery_widgets_test.dart' show section;
import 'duo_313_groceries_test.dart' show GroceryMemoryStore;
import 'grocery_catalog_initialization_test.dart' show savedDocument;
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

Finder k(String value) => find.byKey(ValueKey(value));
final apples = GroceryLibraryItem(
  id: 'pref-apples',
  name: 'A apples',
  category: GroceryCategory.produce,
  preferredAmount: GroceryAmount(4, GroceryUnit.whole),
  catalogId: 'apples',
);
final bananas = GroceryLibraryItem(
  id: 'pref-bananas',
  name: 'B bananas',
  category: GroceryCategory.produce,
  preferredAmount: GroceryAmount(3, GroceryUnit.whole),
  catalogId: 'bananas',
);
final tea = GroceryLibraryItem(
  id: 'pref-tea',
  name: 'Z tea',
  category: GroceryCategory.pantry,
  preferredAmount: GroceryAmount(20, GroceryUnit.count),
  catalogId: 'tea-bags',
);

Future<GroceryListController> fixture(
  GroceryMemoryStore store,
  String account, {
  bool generated = false,
}) async {
  final c = GroceryListController(accountKey: account, storage: store);
  addTearDown(c.dispose);
  final document = savedDocument(
    account,
    personal: [apples.toJson(), bananas.toJson(), tea.toJson()],
  )..['catalogLibraryVersion'] = 1;
  if (generated) {
    final row = GroceryItem(
      id: 'generated-apples',
      name: 'Shopping-only apples',
      category: GroceryCategory.produce,
      amount: GroceryAmount(9, GroceryUnit.whole),
      catalogId: 'apples',
      libraryId: apples.id,
      sourceRefs: const ['old-plan'],
    ).toJson();
    document['generated'] = [row];
    document['contributions'] = {
      'active-plan': [row],
    };
    document['sourceId'] = 'old-plan';
    document['sourceName'] = 'Existing plan';
  }
  store.values[c.storageKey] = jsonEncode(document);
  await c.initialize();
  final current = generated ? c.personalMember(apples)! : c.addPersonal(apples);
  if (!generated) {
    c.edit(
      current.id,
      name: 'Shopping-only apples',
      amount: GroceryAmount(9, GroceryUnit.whole),
      category: GroceryCategory.produce,
    );
  }
  c.setPurchased(current.id, true);
  c.addPersonal(tea);
  c.saveCurrentList('Keep snapshot');
  await c.flush();
  return c;
}

IconData? membershipIcon(WidgetTester t) =>
    (t.widget<IconButton>(k('personal-shopping-${apples.id}')).icon as Icon)
        .icon;

void main() {
  setUpAll(loadWorkoutVisualFonts);
  for (final wide in [false, true]) {
    for (final dark in [false, true]) {
      testWidgets(
        'library separators and confirmed membership removal preserve row actions wide=$wide dark=$dark',
        (t) async {
          final store = GroceryMemoryStore();
          final c = await fixture(store, 'row-actions');
          final originalMember = c.personalMember(apples)!;
          final preferences = c.personalLibrary.map((i) => i.toJson()).toList();
          final saved = c.savedLists.single.toJson();
          final raw = store.values[c.storageKey];
          await prior.host(
            t,
            c,
            pose: wide ? DuoPose.expandedLandscape : DuoPose.closedPortrait,
            dark: dark,
            scale: 1.25,
          );
          await section(t, wide, 'library');
          final row = k('personal-row-${apples.id}');
          final rowSize = t.getSize(row);
          final card = find
              .ancestor(of: row, matching: find.byType(DashboardGlassCard))
              .first;
          final children =
              (t.widget<DashboardGlassCard>(card).child as Column).children;
          expect(children, hasLength(3));
          expect(children.first, isA<Row>());
          expect(children[1], isA<Divider>());
          expect(children.last, isA<Row>());
          final separator = k('personal-divider-${bananas.id}');
          final divider = t.widget<Divider>(separator);
          final themeColor = Theme.of(t.element(separator)).dividerColor;
          expect(
            divider.color,
            themeColor.withValues(alpha: themeColor.a * .6),
          );
          expect(divider.height, 1);
          expect(divider.thickness, 1);
          expect(t.getRect(separator).left, t.getRect(row).left);
          expect(t.getRect(separator).right, t.getRect(row).right);
          expect(t.getRect(separator).top, closeTo(t.getRect(row).bottom, .01));
          expect(
            t.getRect(separator).bottom,
            closeTo(t.getRect(k('personal-row-${bananas.id}')).top, .01),
          );
          final single = find
              .ancestor(
                of: k('personal-row-${tea.id}'),
                matching: find.byType(DashboardGlassCard),
              )
              .first;
          expect(
            find.descendant(of: single, matching: find.byType(Divider)),
            findsNothing,
          );
          final action = k('personal-shopping-${apples.id}');
          expect(membershipIcon(t), Icons.check_circle);
          await prior.tap(t, action);
          expect(find.text('Remove from Shopping List?'), findsOneWidget);
          expect(find.byType(GroceryDialog), findsOneWidget);
          expect(find.text('Edit Grocery Item'), findsNothing);
          expect(find.text('Edit Saved Grocery'), findsNothing);
          await prior.tap(t, k('personal-shopping-remove-cancel'));
          expect(store.values[c.storageKey], raw);
          expect(
            c.personalLibrary.map((i) => i.toJson()).toList(),
            preferences,
          );
          expect(c.savedLists.single.toJson(), saved);
          expect(t.getSize(row), rowSize);
          final check = t.widget<IconButton>(action).onPressed!;
          check();
          check();
          await t.pumpAndSettle();
          expect(find.text('Remove from Shopping List?'), findsOneWidget);
          expect(find.byType(GroceryDialog), findsOneWidget);
          final remove = t
              .widget<FilledButton>(k('personal-shopping-confirm-remove'))
              .onPressed!;
          remove();
          remove();
          await t.pumpAndSettle();
          await c.flush();
          await t.pumpAndSettle();
          expect(find.byType(GroceryScreen), findsOneWidget);
          expect(c.items, hasLength(1));
          expect(c.items.any((i) => i.id == originalMember.id), isFalse);
          expect(
            c.personalLibrary.map((i) => i.toJson()).toList(),
            preferences,
          );
          expect(c.savedLists.single.toJson(), saved);
          expect(membershipIcon(t), Icons.add_circle_outline);
          expect(t.getSize(row), rowSize);
          final persisted = jsonDecode(store.values[c.storageKey]!) as Map;
          expect(
            persisted['personalLibrary'],
            jsonDecode(raw!)['personalLibrary'],
          );
          expect(persisted['savedLists'], jsonDecode(raw)['savedLists']);
          expect(persisted['catalogLibraryVersion'], 1);
          if (!wide) await section(t, false, 'list');
          expect(find.text('0 / 1'), findsOneWidget);
          expect(c.purchasedCount, 0);
          if (!wide) await section(t, false, 'library');
          final plus = t.widget<IconButton>(action).onPressed!;
          plus();
          plus();
          await t.pumpAndSettle();
          await c.flush();
          await t.pumpAndSettle();
          expect(c.items, hasLength(2));
          expect(
            c.personalMember(apples)!.amount!.toJson(),
            apples.preferredAmount.toJson(),
          );
          expect(c.personalMember(apples)!.purchased, isFalse);
          expect(membershipIcon(t), Icons.check_circle);
          expect(find.byType(GroceryDialog), findsNothing);
          await prior.tap(
            t,
            find.descendant(of: row, matching: find.text(apples.name)),
          );
          expect(find.text('Edit Saved Grocery'), findsOneWidget);
          expect(find.text('Remove from Shopping List?'), findsNothing);
          await prior.tap(t, find.text('Cancel'));
          final beforeX = store.values[c.storageKey];
          await prior.tap(t, find.byTooltip('Remove saved ${apples.name}'));
          expect(find.text('Remove saved grocery?'), findsOneWidget);
          await prior.tap(t, find.text('Cancel'));
          expect(store.values[c.storageKey], beforeX);
          final shoppingBeforeX = c.items.map((i) => i.toJson()).toList();
          await prior.tap(t, find.byTooltip('Remove saved ${apples.name}'));
          await prior.tap(t, k('personal-confirm-delete'));
          await c.flush();
          await t.pumpAndSettle();
          expect(c.personalLibrary, hasLength(2));
          expect(c.items.map((i) => i.toJson()).toList(), shoppingBeforeX);
          expect(c.savedLists.single.toJson(), saved);
          expect(k('personal-row-${apples.id}'), findsNothing);
          expect(find.byType(Divider), wide ? findsOneWidget : findsNothing);
          expect(t.takeException(), isNull);
        },
      );
    }
  }

  testWidgets(
    'confirmation preserves generated grocery history while hiding its shopping entry',
    (t) async {
      final store = GroceryMemoryStore();
      final c = await fixture(store, 'generated', generated: true);
      final saved = c.savedLists.single.toJson();
      await prior.host(t, c);
      await section(t, true, 'library');
      await prior.tap(t, k('personal-shopping-${apples.id}'));
      await prior.tap(t, k('personal-shopping-confirm-remove'));
      await c.flush();
      await t.pumpAndSettle();
      expect(c.personalMember(apples), isNull);
      expect(c.personalLibrary, hasLength(3));
      expect(c.savedLists.single.toJson(), saved);
      final persisted = jsonDecode(store.values[c.storageKey]!) as Map;
      expect(persisted['generated'], hasLength(1));
      expect(persisted['removed'], contains('generated-apples'));
      final reloaded = GroceryListController(
        accountKey: c.accountKey,
        storage: store,
      );
      addTearDown(reloaded.dispose);
      await reloaded.initialize();
      expect(reloaded.personalMember(apples), isNull);
      expect(reloaded.personalLibrary, hasLength(3));
      expect(reloaded.savedLists.single.toJson(), saved);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'a pending removal cannot act after switching the displayed account',
    (t) async {
      final store = GroceryMemoryStore();
      final a = await fixture(store, 'account-a');
      final b = await fixture(store, 'account-b');
      final aBefore = store.values[a.storageKey];
      final bBefore = store.values[b.storageKey];
      await prior.host(t, a);
      await section(t, true, 'library');
      await prior.tap(t, k('personal-shopping-${apples.id}'));
      await prior.host(t, b);
      await prior.tap(t, k('personal-shopping-confirm-remove'));
      await t.pumpAndSettle();
      expect(a.items, hasLength(2));
      expect(b.items, hasLength(2));
      expect(store.values[a.storageKey], aBefore);
      expect(store.values[b.storageKey], bBefore);
      expect(t.takeException(), isNull);
    },
  );
}

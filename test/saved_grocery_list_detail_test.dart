import 'package:digigym/models/grocery_amount.dart';
import 'package:digigym/models/meal.dart';
import 'package:digigym/screens/saved_grocery_list_detail_screen.dart';
import 'package:digigym/screens/saved_grocery_lists_screen.dart';
import 'package:digigym/services/grocery_list_controller.dart';
import 'package:digigym/widgets/dashboard_glass_card.dart';
import 'package:digigym/widgets/duo_layout.dart';
import 'package:digigym/widgets/grocery_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_3131_refinements_test.dart' as prior;
import 'duo_313_groceries_test.dart' show GroceryMemoryStore;
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

Finder k(String value) => find.byKey(ValueKey(value));

void main() {
  setUpAll(loadWorkoutVisualFonts);
  for (final dark in [false, true]) {
    testWidgets(
      'folded saved snapshot preview separates taps and survives unfolding dark=$dark',
      (t) async {
        final store = GroceryMemoryStore();
        final c = GroceryListController(
          accountKey: 'saved-preview',
          storage: store,
        );
        addTearDown(c.dispose);
        await c.initialize();
        final first = c.addItem(
          'Apples with a long saved description that should wrap within the grocery card',
          GroceryAmount(6, GroceryUnit.ounce),
          GroceryCategory.produce,
        );
        final second = c.addItem(
          'Bananas',
          GroceryAmount(1.25, GroceryUnit.pound),
          GroceryCategory.produce,
        );
        for (var i = 0; i < 15; i++) {
          c.addItem(
            'Produce $i',
            GroceryAmount(i + 1, GroceryUnit.whole),
            GroceryCategory.produce,
          );
        }
        final last = c.addItem(
          'Tea',
          GroceryAmount(20, GroceryUnit.count),
          GroceryCategory.pantry,
        );
        final saved = c.saveCurrentList(
          'Weekend market groceries and household essentials for the entire family',
        );
        for (var index = 0; index < 16; index++) {
          c.saveCurrentList('Saved list $index');
        }
        final snapshot = saved.toJson();
        c.edit(
          first.id,
          name: 'Active-only edit',
          amount: GroceryAmount(9, GroceryUnit.whole),
          category: GroceryCategory.pantry,
        );
        c.remove(second.id);
        c.setPurchased(last.id, true);
        await c.flush();
        final document = store.values[c.storageKey];
        final active = c.items.map((item) => item.toJson()).toList();
        final library = c.personalLibrary.map((item) => item.toJson()).toList();
        final pose = await prior.host(
          t,
          c,
          pose: DuoPose.closedPortrait,
          dark: dark,
          scale: 1.25,
          nativeGeometry: true,
        );
        await prior.tap(t, k('grocery-list-options'));
        await prior.tap(t, k('grocery-saved-lists'));
        final card = k('saved-list-${saved.id}');
        final collectionScroll = find.descendant(
          of: find.byType(SavedGroceryListsScreen),
          matching: find.byType(Scrollable),
        );
        expect(t.getRect(collectionScroll).bottom, t.view.physicalSize.height);
        await t.scrollUntilVisible(
          card.hitTestable(),
          300,
          scrollable: collectionScroll,
          maxScrolls: 30,
        );
        final collectionPosition = t
            .state<ScrollableState>(collectionScroll)
            .position;
        collectionPosition.jumpTo(collectionPosition.maxScrollExtent);
        await t.pumpAndSettle();
        expect(
          t.getRect(card).bottom,
          lessThanOrEqualTo(t.view.physicalSize.height - 20 - 20),
        );
        expect(card, findsOneWidget);

        await prior.tap(t, k('saved-list-load-${saved.id}'));
        expect(find.text('Load Saved List'), findsOneWidget);
        expect(find.byType(SavedGroceryListDetailScreen), findsNothing);
        await prior.tap(t, find.text('Cancel'));
        await prior.tap(t, find.byTooltip('Manage ${saved.name}'));
        expect(find.byType(SavedGroceryListDetailScreen), findsNothing);
        await prior.tap(t, find.text('Rename'));
        expect(find.text('Rename Saved List'), findsOneWidget);
        await prior.tap(t, find.text('Cancel'));

        await prior.tap(
          t,
          find.descendant(of: card, matching: find.text(saved.name)),
        );
        expect(find.byType(SavedGroceryListDetailScreen), findsOneWidget);
        expect(find.byType(GroceryDialog), findsNothing);
        expect(t.widget<Text>(k('saved-list-detail-name')).data, saved.name);
        final detail = find.byType(SavedGroceryListDetailScreen);
        final load = k('saved-list-load-${saved.id}');
        final manage = k('saved-list-manage-${saved.id}');
        expect(find.descendant(of: detail, matching: load), findsOneWidget);
        expect(t.getSize(load), const Size(48, 48));
        expect(t.getSize(manage), const Size(48, 48));
        final heading = t.getRect(k('saved-list-detail-heading'));
        expect(t.getRect(manage).right, heading.right);
        expect(
          t.getRect(k('saved-list-detail-name')).right + 8,
          closeTo(t.getRect(load).left, .01),
        );
        expect(
          t.getRect(k('saved-list-detail-name')).center.dy,
          t.getRect(load).center.dy,
        );
        await prior.tap(t, load);
        expect(find.text('Load Saved List'), findsOneWidget);
        expect(
          find.text('“${saved.name}” · ${saved.entries.length} groceries'),
          findsOneWidget,
        );
        await prior.tap(t, k('saved-list-load-cancel'));
        await prior.tap(t, manage);
        await prior.tap(t, find.text('Rename'));
        await prior.tap(t, find.text('Cancel'));
        await prior.tap(t, manage);
        await prior.tap(t, find.text('Delete'));
        await prior.tap(t, find.text('Cancel'));
        expect(store.values[c.storageKey], document);
        expect(
          t.widget<Text>(k('saved-list-detail-count')).data,
          '${saved.entries.length} groceries',
        );
        expect(find.byType(Checkbox), findsNothing);
        final firstRow = k('saved-list-detail-row-${first.id}');
        final tile = t.widget<ListTile>(firstRow);
        expect((tile.title as Text).data, first.name);
        expect((tile.subtitle as Text).data, first.quantityLabel);
        expect(tile.onTap, isNull);
        expect(tile.onLongPress, isNull);
        expect(find.text('Active-only edit'), findsNothing);
        final savedSecond = t.widget<ListTile>(
          k('saved-list-detail-row-${second.id}'),
        );
        expect((savedSecond.subtitle as Text).data, second.quantityLabel);
        final group = k('saved-list-detail-category-produce');
        expect(
          t.widget<DashboardGlassCard>(group).padding,
          const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        );
        expect(
          find.descendant(of: group, matching: find.byType(Divider)),
          findsNWidgets(16),
        );
        final divider = k('saved-list-detail-divider-${second.id}');
        final separator = t.widget<Divider>(divider);
        final color = Theme.of(t.element(divider)).dividerColor;
        expect(separator.color, color.withValues(alpha: color.a * .6));
        expect(separator.height, 1);
        expect(separator.thickness, 1);
        expect(t.getRect(group).left, 20);
        expect(
          t.getRect(group).right,
          lessThanOrEqualTo(t.view.physicalSize.width - 84 - 20),
        );
        expect(
          t.getRect(find.byType(BackButton)).right,
          lessThanOrEqualTo(t.view.physicalSize.width - 84),
        );
        final scroll = find.descendant(
          of: find.byType(SavedGroceryListDetailScreen),
          matching: find.byType(Scrollable),
        );
        expect(t.getRect(scroll).bottom, t.view.physicalSize.height);
        await t.scrollUntilVisible(
          k('saved-list-detail-row-${last.id}'),
          400,
          scrollable: scroll,
          maxScrolls: 30,
        );
        await t.pumpAndSettle();
        final position = t.state<ScrollableState>(scroll).position;
        position.jumpTo(position.maxScrollExtent);
        await t.pumpAndSettle();
        expect(
          t.getRect(k('saved-list-detail-row-${last.id}')).bottom,
          lessThanOrEqualTo(t.view.physicalSize.height - 20 - 20),
        );
        final savedLast = t.widget<ListTile>(
          k('saved-list-detail-row-${last.id}'),
        );
        expect((savedLast.subtitle as Text).data, last.quantityLabel);
        expect(
          find.descendant(
            of: k('saved-list-detail-category-pantry'),
            matching: find.byType(Divider),
          ),
          findsNothing,
        );
        expect(store.values[c.storageKey], document);
        await t.pageBack();
        await t.pumpAndSettle();
        await t.scrollUntilVisible(
          card.hitTestable(),
          300,
          scrollable: find.descendant(
            of: find.byType(SavedGroceryListsScreen),
            matching: find.byType(Scrollable),
          ),
          maxScrolls: 30,
        );
        expect(card, findsOneWidget);
        expect(find.byType(SavedGroceryListsScreen), findsOneWidget);

        final open = t.widget<ListTile>(card).onTap!;
        open();
        open();
        await t.pumpAndSettle();
        expect(find.byType(SavedGroceryListDetailScreen), findsOneWidget);
        pose.value = DuoPose.expandedLandscape;
        t.view.physicalSize = const Size(956, 672);
        await t.pump();
        await t.pump();
        expect(find.byType(SavedGroceryListDetailScreen), findsOneWidget);
        expect(
          t
              .widget<SavedGroceryListDetailScreen>(
                find.byType(SavedGroceryListDetailScreen),
              )
              .embedded,
          isTrue,
        );
        expect(t.widget<Text>(k('saved-list-detail-name')).data, saved.name);
        expect(find.byType(BackButton), findsNothing);
        expect(t.takeException(), isNull);
        pose.value = DuoPose.closedPortrait;
        t.view.physicalSize = const Size(466, 678);
        await t.pump();
        await t.pump();
        expect(
          t
              .widget<SavedGroceryListDetailScreen>(
                find.byType(SavedGroceryListDetailScreen),
              )
              .embedded,
          isFalse,
        );
        expect(
          ModalRoute.of(t.element(k('saved-list-detail-name')))!
              .transitionDuration,
          Duration.zero,
        );
        expect(t.widget<Text>(k('saved-list-detail-name')).data, saved.name);
        await t.pageBack();
        await t.pumpAndSettle();
        await t.scrollUntilVisible(
          card.hitTestable(),
          300,
          scrollable: find.descendant(
            of: find.byType(SavedGroceryListsScreen),
            matching: find.byType(Scrollable),
          ),
          maxScrolls: 30,
        );
        expect(card, findsOneWidget);
        pose.value = DuoPose.expandedLandscape;
        t.view.physicalSize = const Size(956, 672);
        await t.pumpAndSettle();
        expect(
          t.widget<ChoiceChip>(k('grocery-section-savedLists')).selected,
          isTrue,
        );
        expect(k('grocery-summary'), findsOneWidget);
        expect(
          t
              .widget<SavedGroceryListsScreen>(
                find.byType(SavedGroceryListsScreen),
              )
              .embedded,
          isTrue,
        );
        await t.scrollUntilVisible(
          card.hitTestable(),
          200,
          scrollable: find.descendant(
            of: find.byType(SavedGroceryListsScreen),
            matching: find.byType(Scrollable),
          ),
          maxScrolls: 30,
        );
        await prior.tap(t, card);
        expect(find.byType(GroceryDialog), findsNothing);
        await prior.tap(t, k('saved-list-load-${saved.id}'));
        expect(find.text('Load Saved List'), findsOneWidget);
        expect(
          t
              .widget<SavedGroceryListDetailScreen>(
                find.byType(SavedGroceryListDetailScreen),
              )
              .embedded,
          isTrue,
        );
        await prior.tap(t, find.text('Cancel'));
        expect(store.values[c.storageKey], document);
        expect(
          c.savedLists.singleWhere((list) => list.id == saved.id).toJson(),
          snapshot,
        );
        expect(c.items.map((item) => item.toJson()).toList(), active);
        expect(
          c.personalLibrary.map((item) => item.toJson()).toList(),
          library,
        );
        expect(t.takeException(), isNull);
      },
    );
  }
}

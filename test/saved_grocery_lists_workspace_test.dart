import 'package:digigym/models/grocery_amount.dart';
import 'package:digigym/models/meal.dart';
import 'package:digigym/screens/saved_grocery_list_detail_screen.dart';
import 'package:digigym/screens/saved_grocery_lists_screen.dart';
import 'package:digigym/services/grocery_list_controller.dart';
import 'package:digigym/theme/digigym_dashboard_theme.dart';
import 'package:digigym/widgets/duo_layout.dart';
import 'package:digigym/widgets/grocery_dialog.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_3131_refinements_test.dart' as prior;
import 'duo_313_groceries_test.dart' show GroceryMemoryStore;
import 'grocery_stationary_summary_test.dart' show paintedRegion;
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

Finder k(String value) => find.byKey(ValueKey(value));
Finder scrollIn(Finder pane) =>
    find.descendant(of: pane, matching: find.byType(Scrollable)).first;

void main() {
  setUpAll(loadWorkoutVisualFonts);
  for (final dark in [false, true]) {
    testWidgets(
      'unfolded saved lists select independent read-only snapshots and handle deletion dark=$dark',
      (t) async {
        final store = GroceryMemoryStore();
        final c = GroceryListController(
          accountKey: 'saved-workspace',
          storage: store,
        );
        addTearDown(c.dispose);
        await c.initialize();
        final raw = c.addItem(
          'Chicken (raw)',
          GroceryAmount(250, GroceryUnit.gram),
          GroceryCategory.protein,
        );
        c.addItem(
          'Chicken (cooked)',
          GroceryAmount(125, GroceryUnit.gram),
          GroceryCategory.protein,
        );
        for (var i = 0; i < 20; i++) {
          c.addItem(
            'Produce $i',
            GroceryAmount(i + 1, GroceryUnit.ounce),
            GroceryCategory.produce,
          );
        }
        for (var i = 0; i < 15; i++) {
          c.edit(
            raw.id,
            name: raw.name,
            amount: GroceryAmount((200 + i).toDouble(), GroceryUnit.gram),
            category: raw.category,
          );
          c.saveCurrentList('Market $i');
        }
        await c.flush();
        final document = store.values[c.storageKey];
        final active = c.items.map((i) => i.toJson()).toList();
        final library = c.personalLibrary.map((i) => i.toJson()).toList();
        final first = c.savedLists.first;
        final last = c.savedLists.last;
        final pose = await prior.host(t, c, dark: dark, scale: 1.25);
        final summary = t.getRect(k('grocery-summary'));
        final navigation = t.getRect(k('grocery-section-navigation'));
        final divider = t.getRect(k('grocery-sidebar-divider'));
        await prior.tap(t, k('grocery-section-savedLists'));
        expect(t.getRect(k('grocery-summary')), summary);
        expect(t.getRect(k('grocery-section-navigation')), navigation);
        expect(t.getRect(k('grocery-sidebar-divider')), divider);
        final collection = find.byType(SavedGroceryListsScreen);
        final preview = find.byType(SavedGroceryListDetailScreen);
        expect(
          t.widget<SavedGroceryListsScreen>(collection).selectionMode,
          isTrue,
        );
        expect(
          t.widget<SavedGroceryListDetailScreen>(preview).embedded,
          isTrue,
        );
        expect(t.widget<Text>(k('saved-list-detail-name')).data, first.name);
        final selectedTile = t.widget<ListTile>(k('saved-list-${first.id}'));
        expect(selectedTile.selected, isTrue);
        expect(selectedTile.trailing, isNull);
        expect(selectedTile.selectedTileColor, Colors.transparent);
        final accent = DigiGymActionColors.of(
          t.element(k('saved-list-${first.id}')),
        );
        expect((selectedTile.title as Text).style!.color, accent);
        expect(
          (selectedTile.subtitle as Text).style!.color,
          Theme.of(t.element(collection)).colorScheme.onSurfaceVariant,
        );
        final outline =
            t
                    .widget<Container>(k('saved-list-outline-${first.id}'))
                    .foregroundDecoration
                as BoxDecoration;
        expect(
          outline.borderRadius,
          BorderRadius.circular(DigiGymDashboardTheme.cardRadius),
        );
        expect(
          (outline.border! as Border).top.color,
          accent.withValues(alpha: .5),
        );
        expect((outline.border! as Border).top.width, 1);
        expect(
          find.descendant(of: collection, matching: find.text('Saved Lists')),
          findsNothing,
        );
        expect(find.byType(BackButton), findsNothing);
        expect(find.byType(Checkbox), findsNothing);
        final left = t.getRect(collection);
        final right = t.getRect(preview);
        expect(left.left, summary.left);
        expect(left.width, summary.width);
        expect(left.top, divider.bottom);
        expect(
          t.getRect(k('saved-list-outline-${first.id}')).top,
          left.top + 16,
        );
        expect(right.left, greaterThan(left.right));
        expect(
          right.right,
          lessThanOrEqualTo(t.view.physicalSize.width - 84 - 20),
        );
        final heading = k('saved-list-detail-heading');
        final load = k('saved-list-load-${first.id}');
        final manage = k('saved-list-manage-${first.id}');
        expect(find.descendant(of: collection, matching: load), findsNothing);
        expect(find.descendant(of: preview, matching: load), findsOneWidget);
        expect(t.getRect(manage).right, t.getRect(heading).right);
        expect(t.getSize(load), const Size(48, 48));
        expect(t.getSize(manage), const Size(48, 48));
        expect(
          t.getRect(k('saved-list-detail-name')).right + 8,
          closeTo(t.getRect(load).left, .01),
        );
        expect(
          t.getRect(load).center.dy,
          t.getRect(k('saved-list-detail-name')).center.dy,
        );
        final leftPosition = t
            .state<ScrollableState>(scrollIn(collection))
            .position;
        final rightPosition = t
            .state<ScrollableState>(scrollIn(preview))
            .position;
        await t.drag(scrollIn(preview), const Offset(0, -160));
        await t.pumpAndSettle();
        expect(rightPosition.pixels, greaterThan(0));
        expect(leftPosition.pixels, 0);
        await t.runAsync(
          () => precacheImage(
            const AssetImage('assets/images/grocery_basket_approved.png'),
            t.element(k('grocery-summary')),
          ),
        );
        await t.pumpAndSettle();
        final fixed = Rect.fromLTRB(
          summary.left,
          summary.top,
          summary.right,
          divider.bottom,
        );
        final pixels = await paintedRegion(t, fixed);
        final rightOffset = rightPosition.pixels;
        await t.drag(scrollIn(collection), const Offset(0, -140));
        await t.pumpAndSettle();
        expect(leftPosition.pixels, greaterThan(0));
        expect(rightPosition.pixels, rightOffset);
        expect(listEquals(pixels, await paintedRegion(t, fixed)), isTrue);
        await t.scrollUntilVisible(
          k('saved-list-${last.id}').hitTestable(),
          140,
          scrollable: scrollIn(collection),
          maxScrolls: 30,
        );
        await prior.tap(t, k('saved-list-${last.id}'));
        expect(t.widget<Text>(k('saved-list-detail-name')).data, last.name);
        expect(
          t.widget<Text>(k('saved-list-detail-count')).data,
          '${last.entries.length} groceries',
        );
        expect(find.byType(GroceryDialog), findsNothing);
        expect(find.byType(BackButton), findsNothing);
        expect(
          t
              .widget<Container>(k('saved-list-outline-${last.id}'))
              .foregroundDecoration,
          isNotNull,
        );
        final lastLeftOffset = t
            .state<ScrollableState>(scrollIn(collection))
            .position
            .pixels;
        await prior.tap(t, k('grocery-section-library'));
        await prior.tap(t, k('grocery-section-savedLists'));
        expect(t.widget<Text>(k('saved-list-detail-name')).data, last.name);
        expect(
          t.state<ScrollableState>(scrollIn(collection)).position.pixels,
          lastLeftOffset,
        );
        await t.scrollUntilVisible(
          k('saved-list-detail-row-${raw.id}').hitTestable(),
          400,
          scrollable: scrollIn(preview),
          maxScrolls: 30,
        );
        final savedRaw = t.widget<ListTile>(
          k('saved-list-detail-row-${raw.id}'),
        );
        expect((savedRaw.title as Text).data, raw.name);
        expect(
          (savedRaw.subtitle as Text).data,
          last.entries.singleWhere((i) => i.id == raw.id).quantityLabel,
        );
        expect(find.text('Chicken (cooked)'), findsOneWidget);
        expect(savedRaw.onTap, isNull);
        t.state<ScrollableState>(scrollIn(collection)).position.jumpTo(0);
        t.state<ScrollableState>(scrollIn(preview)).position.jumpTo(0);
        await t.pumpAndSettle();
        await prior.tap(t, k('saved-list-load-${last.id}'));
        expect(find.text('Load Saved List'), findsOneWidget);
        expect(
          find.text('“${last.name}” · ${last.entries.length} groceries'),
          findsOneWidget,
        );
        await prior.tap(t, find.text('Cancel'));
        await prior.tap(t, find.byTooltip('Manage ${last.name}'));
        await prior.tap(t, find.text('Rename'));
        await prior.tap(t, find.text('Cancel'));
        expect(store.values[c.storageKey], document);
        pose.value = DuoPose.closedPortrait;
        t.view.physicalSize = const Size(466, 678);
        await t.pump();
        await t.pump();
        expect(
          t.widget<SavedGroceryListDetailScreen>(preview).embedded,
          isFalse,
        );
        expect(
          t.widget<SavedGroceryListDetailScreen>(preview).list.id,
          last.id,
        );
        expect(
          find.descendant(
            of: preview,
            matching: k('saved-list-load-${last.id}'),
          ),
          findsOneWidget,
        );
        expect(
          ModalRoute.of(t.element(preview))!.transitionDuration,
          Duration.zero,
        );
        pose.value = DuoPose.expandedLandscape;
        t.view.physicalSize = const Size(956, 672);
        await t.pump();
        await t.pump();
        expect(
          t.widget<SavedGroceryListDetailScreen>(preview).embedded,
          isTrue,
        );
        expect(
          t.widget<SavedGroceryListDetailScreen>(preview).list.id,
          last.id,
        );
        expect(find.byType(BackButton), findsNothing);
        await t.pumpAndSettle();
        await prior.tap(t, find.byTooltip('Manage ${last.name}'));
        await prior.tap(t, find.text('Delete'));
        await prior.tap(t, k('saved-list-confirm-delete'));
        expect(
          t.widget<SavedGroceryListDetailScreen>(preview).list.name,
          isNot(last.name),
        );
        expect(c.savedLists.any((i) => i.id == last.id), isFalse);
        for (final list in c.savedLists.toList()) {
          c.deleteSavedList(list.id);
        }
        await c.flush();
        await t.pumpAndSettle();
        expect(find.byType(SavedGroceryListDetailScreen), findsNothing);
        expect(find.text('No saved lists yet.'), findsNWidgets(2));
        expect(find.byTooltip('Manage ${first.name}'), findsNothing);
        expect(c.items.map((i) => i.toJson()).toList(), active);
        expect(c.personalLibrary.map((i) => i.toJson()).toList(), library);
        expect(t.getRect(k('grocery-summary')), summary);
        expect(t.getRect(k('grocery-section-navigation')), navigation);
        expect(t.takeException(), isNull);
      },
    );
  }
  testWidgets(
    'Android can save another list through the existing saved-list menu',
    (t) async {
      final store = GroceryMemoryStore();
      final c = GroceryListController(
        accountKey: 'android-saved-lists',
        storage: store,
      );
      addTearDown(c.dispose);
      await c.initialize();
      final item = c.addItem(
        'Test sauce',
        GroceryAmount(25, GroceryUnit.milliliter),
        GroceryCategory.pantry,
      );
      final original = c.saveCurrentList('Original');
      await c.flush();
      final snapshot = original.toJson();
      c.edit(
        item.id,
        name: item.name,
        amount: GroceryAmount(50, GroceryUnit.milliliter),
        category: item.category,
      );
      await c.flush();
      await t.pumpWidget(
        MaterialApp(
          theme: ThemeData(platform: TargetPlatform.android),
          home: SavedGroceryListsScreen(controller: c, onLoaded: () {}),
        ),
      );
      await t.tap(k('saved-list-manage-${original.id}'));
      await t.pumpAndSettle();
      expect(find.text('Save Current List'), findsOneWidget);
      await t.tap(find.text('Save Current List'));
      await t.pumpAndSettle();
      await t.enterText(k('saved-list-name'), 'Second');
      await t.tap(k('saved-list-save-name'));
      await t.pumpAndSettle();
      await c.flush();
      expect(c.savedLists, hasLength(2));
      expect(
        c.savedLists.singleWhere((l) => l.id == original.id).toJson(),
        snapshot,
      );
      expect(
        c.savedLists
            .singleWhere((l) => l.name == 'Second')
            .entries
            .single
            .amount!
            .unit,
        GroceryUnit.milliliter,
      );
      expect(c.items.single.amount!.value, 50);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );
}

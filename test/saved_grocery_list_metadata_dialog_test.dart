import 'dart:convert';

import 'package:digigym/models/grocery_amount.dart';
import 'package:digigym/models/grocery_item.dart';
import 'package:digigym/models/meal.dart';
import 'package:digigym/models/saved_grocery_list.dart';
import 'package:digigym/screens/saved_grocery_list_detail_screen.dart';
import 'package:digigym/services/grocery_list_controller.dart';
import 'package:digigym/theme/digigym_dashboard_theme.dart';
import 'package:digigym/widgets/duo_layout.dart';
import 'package:digigym/widgets/grocery_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_3131_refinements_test.dart' as prior;
import 'grocery_catalog_initialization_test.dart'
    show RecordingGroceryStore, savedDocument;
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

Finder k(String value) => find.byKey(ValueKey(value));

Future<(GroceryListController, SavedGroceryList, RecordingGroceryStore, String)>
fixture(String account, {bool missingDates = false}) async {
  final store = RecordingGroceryStore();
  final controller = GroceryListController(accountKey: account, storage: store);
  addTearDown(controller.dispose);
  final saved = SavedGroceryList(
    id: 'list:fixed-date',
    name: 'Weekend Pantry',
    createdAt: DateTime.utc(2020, 11, 28, 3, 20),
    updatedAt: DateTime.utc(2026, 11, 27, 21, 45),
    entries: [
      GroceryItem(
        id: 'saved-apples',
        name: 'Apples',
        category: GroceryCategory.produce,
        amount: GroceryAmount(2.5, GroceryUnit.pound),
      ),
      GroceryItem(
        id: 'saved-tea',
        name: 'Tea',
        category: GroceryCategory.pantry,
        amount: GroceryAmount(20, GroceryUnit.count),
      ),
    ],
  );
  final row = saved.toJson();
  if (missingDates) {
    row.remove('createdAt');
    row.remove('updatedAt');
  }
  final document = savedDocument(account)
    ..['catalogLibraryVersion'] = 1
    ..['savedLists'] = [row]
    ..['custom'] = [
      GroceryItem(
        id: 'custom:0',
        name: 'Current grocery',
        custom: true,
        category: GroceryCategory.pantry,
        amount: GroceryAmount(1, GroceryUnit.bag),
      ).toJson(),
    ]
    ..['nextCustom'] = 1;
  final raw = jsonEncode(document);
  store.values[controller.storageKey] = raw;
  await controller.initialize();
  return (controller, saved, store, raw);
}

void main() {
  setUpAll(loadWorkoutVisualFonts);
  test('missing persisted dates are never invented or backfilled', () async {
    final (controller, _, store, raw) = await fixture(
      'missing-dates',
      missingDates: true,
    );
    expect(controller.ready, isFalse);
    expect(controller.error, isNotNull);
    expect(store.values[controller.storageKey], raw);
    expect(store.writes, isEmpty);
  });
  for (final wide in [false, true]) {
    for (final dark in [false, true]) {
      testWidgets(
        'authentic local creation date and stacked load actions wide=$wide dark=$dark',
        (t) async {
          final (controller, saved, store, raw) = await fixture(
            'metadata-$wide-$dark',
          );
          expect(controller.ready, isTrue);
          expect(controller.savedLists.single.createdAt, saved.createdAt);
          await prior.host(
            t,
            controller,
            pose: wide ? DuoPose.expandedLandscape : DuoPose.closedPortrait,
            dark: dark,
            scale: 1.25,
          );
          if (wide) {
            await prior.tap(t, k('grocery-section-savedLists'));
          } else {
            await prior.tap(t, k('grocery-list-options'));
            await prior.tap(t, k('grocery-saved-lists'));
          }
          final card = k('saved-list-${saved.id}');
          final caption = t.widget<ListTile>(card).subtitle as Text;
          // The fixture crosses midnight when UTC becomes the user's local time.
          expect(caption.data, '2 groceries · Nov 27, 2020, 7:20 PM');
          expect(
            caption.style!.color,
            Theme.of(t.element(card)).colorScheme.onSurfaceVariant,
          );
          expect(caption.maxLines, isNull);
          await prior.tap(t, card);
          expect(find.byType(GroceryDialog), findsNothing);
          expect(find.byType(SavedGroceryListDetailScreen), findsOneWidget);
          if (!wide) {
            await t.pageBack();
            await t.pumpAndSettle();
          }
          await prior.tap(t, k('saved-list-load-${saved.id}'));
          expect(find.text('Load Saved List'), findsOneWidget);
          final content = find.text('“${saved.name}” · 2 groceries');
          expect(content, findsOneWidget);
          final add = k('saved-list-merge');
          final replace = k('saved-list-replace');
          final cancel = k('saved-list-load-cancel');
          final addBounds = t.getRect(add);
          final replaceBounds = t.getRect(replace);
          final cancelBounds = t.getRect(cancel);
          expect(t.widget(add), isA<FilledButton>());
          expect(t.widget(replace), isA<OutlinedButton>());
          expect(t.widget(cancel), isA<TextButton>());
          expect(addBounds.width, replaceBounds.width);
          expect(addBounds.height, 48);
          expect(replaceBounds.height, 48);
          expect(addBounds.left, t.getRect(content).left);
          expect(addBounds.right, t.getRect(content).right);
          expect(replaceBounds.top, closeTo(addBounds.bottom + 8, .01));
          expect(
            cancelBounds.top,
            greaterThanOrEqualTo(replaceBounds.bottom + 4),
          );
          expect(cancelBounds.center.dx, addBounds.center.dx);
          expect(
            addBounds.right,
            lessThanOrEqualTo(t.view.physicalSize.width - 84),
          );
          expect(
            t.widget<FilledButton>(add).style!.backgroundColor!.resolve({}),
            DigiGymSurfaces.light.accent,
          );
          expect(
            t.widget<FilledButton>(add).style!.foregroundColor!.resolve({}),
            Colors.white,
          );
          expect(
            t.widget<TextButton>(cancel).style!.foregroundColor!.resolve({}),
            Theme.of(t.element(content)).colorScheme.onSurfaceVariant,
          );
          await prior.tap(t, cancel);
          expect(find.byType(GroceryDialog), findsNothing);
          expect(controller.items.single.name, 'Current grocery');
          expect(controller.savedLists.single.toJson(), saved.toJson());
          expect(store.values[controller.storageKey], raw);
          expect(store.writes, isEmpty);
          expect(t.takeException(), isNull);
        },
      );
    }
  }
}

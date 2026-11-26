import 'dart:io';
import 'dart:ui' as ui;

import 'package:digigym/data/grocery_catalog.dart';
import 'package:digigym/data/meal_data.dart';
import 'package:digigym/models/grocery_amount.dart';
import 'package:digigym/models/nutrition.dart';
import 'package:digigym/models/user_profile.dart';
import 'package:digigym/screens/add_groceries_screen.dart';
import 'package:digigym/screens/grocery_screen.dart';
import 'package:digigym/services/grocery_list_controller.dart';
import 'package:digigym/services/meal_plan_grocery_adapter.dart';
import 'package:digigym/services/meal_recommendation_service.dart';
import 'package:digigym/services/nutrition_controller.dart';
import 'package:digigym/theme/digigym_dashboard_theme.dart';
import 'package:digigym/widgets/digigym_atmospheric_background.dart';
import 'package:digigym/widgets/duo_layout.dart';
import 'package:digigym/widgets/grocery_plan_actions.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_313_groceries_test.dart' show GroceryMemoryStore;
import 'support/memory_nutrition_source.dart';
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

Finder k(String name) => find.byKey(ValueKey(name));
Future<void> tap(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.tap(f);
  await t.pumpAndSettle();
}

Future<void> capture(WidgetTester t, String name) async {
  const dir = String.fromEnvironment('DIGIGYM_REVIEW_DIR');
  if (dir.isEmpty) return;
  final boundary = t.renderObject<RenderRepaintBoundary>(k('review-boundary'));
  await t.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await File('$dir/$name.png').writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

Future<ValueNotifier<DuoPose>> host(
  WidgetTester t,
  GroceryListController c, {
  DuoPose pose = DuoPose.expandedLandscape,
  bool dark = false,
  double scale = 1,
  double keyboard = 0,
  UserProfile? user,
  NutritionController? nutrition,
}) async {
  final layout = ValueNotifier(pose);
  addTearDown(layout.dispose);
  addTearDown(t.view.resetDevicePixelRatio);
  addTearDown(t.view.resetPhysicalSize);
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = pose == DuoPose.closedPortrait
      ? const Size(466, 678)
      : pose == DuoPose.expandedPortrait
      ? const Size(672, 956)
      : (pose == DuoPose.closedLandscapeUpperLeft ||
            pose == DuoPose.closedLandscapeLowerRight)
      ? const Size(678, 466)
      : const Size(956, 672);
  final base = ThemeData(platform: TargetPlatform.iOS, useMaterial3: true);
  await t.pumpWidget(
    MaterialApp(
      theme: DigiGymDashboardTheme.content(
        dark
            ? DigiGymDashboardTheme.dark(base)
            : DigiGymDashboardTheme.light(base),
      ),
      builder: (context, child) => RepaintBoundary(
        key: const ValueKey('review-boundary'),
        child: ValueListenableBuilder<DuoPose>(
          valueListenable: layout,
          builder: (context, pose, _) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              padding: const EdgeInsets.only(right: 84, bottom: 20),
              viewPadding: const EdgeInsets.only(right: 84, bottom: 20),
              viewInsets: EdgeInsets.only(bottom: keyboard),
              textScaler: TextScaler.linear(scale),
            ),
            child: DuoLayout(
              pose: pose,
              sideNavigation: pose == DuoPose.expandedLandscape,
              expandedLandscape: pose == DuoPose.expandedLandscape,
              child: child!,
            ),
          ),
        ),
      ),
      home: DigiGymAtmosphericBackground(
        child: SafeArea(
          top: false,
          bottom: false,
          child: GroceryScreen(controller: c, user: user, nutrition: nutrition),
        ),
      ),
    ),
  );
  await t.pumpAndSettle();
  return layout;
}

void main() {
  setUpAll(loadWorkoutVisualFonts);
  test('source comparison ignores shopping edits and remembers masked changes after reload', () async {
    final store = GroceryMemoryStore();
    final c = GroceryListController(accountKey: 'comparison', storage: store);
    await c.initialize();
    final initial = GroceryPlanSnapshot.recommended([mealCatalog.first]);
    c.apply(c.preview(initial));
    final manual = c.addCatalog(groceryCatalog.first);
    final generated = c.items.where((i) => !i.custom).toList();
    for (final i in generated) {
      c.edit(
        i.id,
        name: i.name,
        amount: GroceryAmount(99, GroceryUnit.ounce),
        category: i.category,
      );
      c.setPurchased(i.id, true);
    }
    c.remove(generated.last.id);
    expect(c.sourceMatches(initial), isTrue);
    final changed = GroceryPlanSnapshot(
      'plan:42',
      'A different plan',
      initial.ingredients
          .map((i) => i.copyWith(amount: GroceryAmount(500, GroceryUnit.ounce)))
          .toList(),
    );
    expect(c.sourceMatches(changed), isFalse);
    expect(c.preview(changed).changesList, isFalse);
    final before = c.items.map((i) => i.toJson()).toList();
    c.acknowledgeUnchangedSource(changed);
    expect(c.sourceMatches(changed), isTrue);
    expect(c.items.map((i) => i.toJson()).toList(), before);
    expect(c.items.any((i) => i.id == manual.id), isTrue);
    await c.flush();
    c.dispose();
    final restored = GroceryListController(
      accountKey: 'comparison',
      storage: store,
    );
    addTearDown(restored.dispose);
    await restored.initialize();
    expect(restored.sourceMatches(changed), isTrue);
    expect(restored.items.any((i) => i.id == generated.last.id), isFalse);
    expect(
      restored.items.where((i) => !i.custom).every((i) => i.purchased),
      isTrue,
    );
    expect(
      () => restored.acknowledgeUnchangedSource(
        GroceryPlanSnapshot.recommended([mealCatalog.last]),
      ),
      throwsStateError,
    );
  });

  testWidgets(
    'no source has no action; current recommendations and shopping edits never request maintenance',
    (t) async {
      final c = GroceryListController(accountKey: 'a');
      addTearDown(c.dispose);
      await host(t, c, pose: DuoPose.closedPortrait);
      expect(k('grocery-generate'), findsNothing);
      final user = UserProfile(name: 'Test', email: 'fixture@example.test');
      await host(t, c, pose: DuoPose.closedPortrait, user: user);
      expect(find.text('Generate Ingredients'), findsOneWidget);
      c.apply(
        c.preview(
          GroceryPlanSnapshot.recommended(
            const MealRecommendationService().recommend(user),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('Suggested from recommended meals'), findsNothing);
      expect(c.visibleSourceName, isNotNull);
      expect(k('grocery-generate'), findsNothing);
      final i = c.items.first;
      c.setPurchased(i.id, true);
      c.edit(
        i.id,
        name: i.name,
        amount: GroceryAmount(42, GroceryUnit.ounce),
        category: i.category,
      );
      c.remove(c.items.last.id);
      c.addCustom('My own shopping');
      await t.pumpAndSettle();
      expect(k('grocery-generate'), findsNothing);
      expect(find.byType(Dialog), findsNothing);
      for (final i in c.items.where((i) => !i.custom).toList()) {
        c.remove(i.id);
      }
      await t.pumpAndSettle();
      expect(k('grocery-source-label'), findsNothing);
      expect(c.visibleSourceName, isNull);
      expect(find.text('Suggested from recommended meals'), findsNothing);
      expect(t.takeException(), isNull);
    },
  );

  for (final pose in DuoPose.values) {
    for (final dark in [false, true]) {
      testWidgets(
        'one wide Add Item inside summary without source copy, ${pose.name} dark=$dark',
        (t) async {
          final c = GroceryListController(accountKey: 'a');
          addTearDown(c.dispose);
          await host(t, c, pose: pose, dark: dark);
          expect(k('grocery-add'), findsOneWidget);
          expect(
            find.descendant(
              of: k('grocery-summary'),
              matching: k('grocery-add'),
            ),
            findsOneWidget,
          );
          expect(
            t.getSize(k('grocery-add')).width,
            closeTo(t.getSize(k('grocery-summary')).width - 36, .01),
          );
          expect(t.getSize(k('grocery-add')).height, greaterThanOrEqualTo(48));
          expect(k('grocery-source-label'), findsNothing);
          expect(find.text('Add Item'), findsOneWidget);
          expect(t.widget<FilledButton>(k('grocery-add')).onPressed, isNotNull);
          expect(t.takeException(), isNull);
        },
      );
    }
  }

  testWidgets(
    'inline catalog preserves left geometry filters, scroll and multiple additions; no barrier',
    (t) async {
      final c = GroceryListController(accountKey: 'a');
      addTearDown(c.dispose);
      final banana = c.addCatalog(groceryCatalog.first);
      c.setPurchased(banana.id, true);
      for (final e in groceryCatalog.skip(1).take(25)) {
        c.addCatalog(e);
      }
      await host(t, c);
      await tap(t, k('grocery-filter-purchased'));
      await tap(t, k('grocery-sidebar-produce'));
      final summary = t.getRect(k('grocery-summary'));
      await tap(t, k('grocery-add'));
      expect(t.getRect(k('grocery-summary')).topLeft, summary.topLeft);
      expect(t.getRect(k('grocery-summary')).width, summary.width);
      expect(t.getRect(k('grocery-summary')).height, lessThan(summary.height));
      expect(k('grocery-add'), findsNothing);
      expect(
        find.byWidgetPredicate((w) => w is ModalBarrier && w.color != null),
        findsNothing,
      );
      expect(k('grocery-inline-catalog'), findsOneWidget);
      await t.enterText(k('grocery-catalog-search'), 'milk');
      await t.pumpAndSettle();
      await tap(t, k('grocery-catalog-sidebar-dairyAndEggs'));
      expect(find.text('Common Groceries'), findsOneWidget);
      expect(k('grocery-catalog-whole-milk'), findsOneWidget);
      expect(k('grocery-catalog-chicken-breast'), findsNothing);
      await tap(t, k('grocery-quick-whole-milk'));
      await tap(t, k('grocery-quick-low-fat-milk'));
      expect(k('grocery-inline-catalog'), findsOneWidget);
      await tap(t, find.byTooltip('Close Add Groceries'));
      expect(
        t.widget<ChoiceChip>(k('grocery-filter-purchased')).selected,
        isTrue,
      );
      expect(t.widget<ListTile>(k('grocery-sidebar-produce')).selected, isTrue);
      expect(k('grocery-row-${banana.id}'), findsOneWidget);
      expect(t.getRect(k('grocery-summary')), summary);
      expect(c.items.where((i) => i.catalogId == 'low-fat-milk'), hasLength(1));
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'catalog moves between route and pane preserving query category and an unsaved form',
    (t) async {
      final c = GroceryListController(accountKey: 'a');
      addTearDown(c.dispose);
      final pose = await host(t, c);
      await tap(t, k('grocery-add'));
      await t.enterText(k('grocery-catalog-search'), 'milk');
      await t.pumpAndSettle();
      await tap(t, k('grocery-catalog-sidebar-dairyAndEggs'));
      await tap(t, k('grocery-add-custom'));
      await t.enterText(k('grocery-custom-name'), 'Unsaved posture item');
      await t.enterText(k('grocery-custom-quantity'), '7');
      t.view.physicalSize = const Size(466, 778);
      pose.value = DuoPose.closedPortrait;
      await t.pumpAndSettle();
      expect(
        t.widget<TextFormField>(k('grocery-custom-name')).controller!.text,
        'Unsaved posture item',
      );
      await tap(t, k('grocery-save-item'));
      expect(c.items.single.amount!.value, 7);
      expect(find.byType(AddGroceriesScreen), findsOneWidget);
      expect(
        t.widget<TextField>(k('grocery-catalog-search')).controller!.text,
        'milk',
      );
      expect(find.text('Common Groceries'), findsOneWidget);
      expect(k('grocery-catalog-whole-milk'), findsOneWidget);
      expect(k('grocery-catalog-chicken-breast'), findsNothing);
      t.view.physicalSize = const Size(956, 672);
      pose.value = DuoPose.expandedLandscape;
      await t.pumpAndSettle();
      expect(k('grocery-inline-catalog'), findsOneWidget);
      expect(find.byType(AddGroceriesScreen), findsOneWidget);
      expect(
        find.byWidgetPredicate((w) => w is ModalBarrier && w.color != null),
        findsNothing,
      );
      expect(find.text('Common Groceries'), findsOneWidget);
      expect(k('grocery-catalog-whole-milk'), findsOneWidget);
      expect(k('grocery-catalog-chicken-breast'), findsNothing);
      await tap(t, k('grocery-add-custom'));
      await t.enterText(k('grocery-custom-name'), 'Second unsaved item');
      t.view.physicalSize = const Size(466, 778);
      pose.value = DuoPose.closedPortrait;
      await t.pumpAndSettle();
      t.view.physicalSize = const Size(956, 672);
      pose.value = DuoPose.expandedLandscape;
      await t.pumpAndSettle();
      await tap(t, k('grocery-save-item'));
      expect(c.items, hasLength(2));
      await tap(t, find.byTooltip('Close Add Groceries'));
      expect(find.byType(AddGroceriesScreen), findsNothing);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'inline last item and custom editor reachable with large text and keyboard',
    (t) async {
      final c = GroceryListController(accountKey: 'a');
      addTearDown(c.dispose);
      await host(t, c, scale: 1.5, keyboard: 220);
      await tap(t, k('grocery-add'));
      final scrollable = find
          .descendant(
            of: k('grocery-catalog-list'),
            matching: find.byType(Scrollable),
          )
          .first;
      await t.scrollUntilVisible(
        k('grocery-quick-coconut-water'),
        400,
        scrollable: scrollable,
        maxScrolls: 100,
      );
      await t.pumpAndSettle();
      expect(k('grocery-quick-coconut-water').hitTestable(), findsOneWidget);
      await tap(t, k('grocery-quick-coconut-water'));
      await tap(t, find.byTooltip('Close Add Groceries'));
      expect(c.items.single.catalogId, 'coconut-water');
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'meaningful source changes require confirmation and preserve manual overrides and checks',
    (t) async {
      final source = MemoryNutritionSource();
      final store = GroceryMemoryStore();
      final data = NutritionController(
        source: source,
        accountId: source.ownerId!,
        mealPlanPreferenceStorage: store,
      );
      final c = GroceryListController(accountKey: source.ownerId!);
      addTearDown(data.dispose);
      addTearDown(c.dispose);
      final plan = await source.createPlan(
        'Long custom meal plan name that wraps safely beside the Add grocery button',
      );
      final item = await source.savePlanItem(
        planId: plan.id!,
        day: 0,
        category: 'Lunch',
        name: mealCatalog.first.name,
        portion: FoodTemplate.meal(mealCatalog.first).portion,
      );
      await data.initialize();
      await data.mealPlanPreference.initialize();
      await data.useMealPlan(plan.id!);
      final manual = c.addCustom('Keep this manual entry');
      c.apply(
        c.preview(GroceryPlanSnapshot.custom(plan.id!, plan.name, [item])),
      );
      await host(t, c, nutrition: data);
      expect(k('grocery-generate'), findsNothing);
      await capture(t, 'fixture-13-source-current');
      final first = c.items.firstWhere((i) => !i.custom);
      c.setPurchased(first.id, true);
      c.edit(
        first.id,
        name: first.name,
        amount: GroceryAmount(99, GroceryUnit.ounce),
        category: first.category,
      );
      final removed = c.items.lastWhere((i) => !i.custom && i.id != first.id);
      c.remove(removed.id);
      await source.savePlanItem(
        planId: plan.id!,
        day: 1,
        category: 'Dinner',
        name: mealCatalog.first.name,
        // Change the required purchase size, not only recipe amounts within
        // the same new catalog purchase-size bucket.
        portion: FoodTemplate.meal(mealCatalog.first).portion
            .copyWith(quantity: 4),
      );
      await data.loadItems(plan.id!);
      await t.pumpAndSettle();
      expect(find.text('Update Ingredients'), findsOneWidget);
      expect(k('grocery-source-label'), findsNothing);
      expect(
        t.getTopLeft(k('grocery-generate')).dy,
        greaterThanOrEqualTo(t.getBottomLeft(k('grocery-summary')).dy),
      );
      await capture(t, 'fixture-14-meaningful-update');
      await tap(t, k('grocery-generate'));
      expect(
        find.textContaining('Your meal selections have changed.'),
        findsOneWidget,
      );
      expect(find.textContaining('0 new'), findsNothing);
      await capture(t, 'fixture-15-meaningful-confirmation');
      // A late save/check notification is not a source change and must not
      // invalidate the user's approval of this same ingredient source.
      c.setPurchased(manual.id, true);
      await t.pumpAndSettle();
      await tap(t, k('grocery-confirm-update'));
      expect(k('grocery-generate'), findsNothing);
      expect(c.items.any((i) => i.id == manual.id), isTrue);
      expect(c.items.singleWhere((i) => i.id == manual.id).purchased, isTrue);
      expect(c.items.singleWhere((i) => i.id == first.id).purchased, isTrue);
      expect(c.items.singleWhere((i) => i.id == first.id).amount!.value, 99);
      expect(c.items.any((i) => i.id == removed.id), isFalse);
      expect(source.rows, isEmpty);
      expect(source.writes, 0);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'shopping detail scroll offset survives opening and closing the inline catalog',
    (t) async {
      final c = GroceryListController(accountKey: 'scroll');
      addTearDown(c.dispose);
      for (final entry in groceryCatalog.take(45)) {
        c.addCatalog(entry);
      }
      await host(t, c);
      Finder detail() => find
          .descendant(
            of: find.byKey(const PageStorageKey('duo-shopping-items')),
            matching: find.byType(Scrollable),
          )
          .first;
      t.state<ScrollableState>(detail()).position.jumpTo(400);
      await t.pumpAndSettle();
      final offset = t.state<ScrollableState>(detail()).position.pixels;
      await tap(t, k('grocery-add'));
      await tap(t, find.byTooltip('Close Add Groceries'));
      expect(t.state<ScrollableState>(detail()).position.pixels, offset);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'a form opened on the folded catalog survives unfolding beneath it',
    (t) async {
      final c = GroceryListController(accountKey: 'folded-editor');
      addTearDown(c.dispose);
      final pose = await host(t, c, pose: DuoPose.closedPortrait);
      await tap(t, k('grocery-add'));
      await t.enterText(k('grocery-catalog-search'), 'eggs');
      await t.pumpAndSettle();
      await tap(t, k('grocery-add-custom'));
      await t.enterText(k('grocery-custom-name'), 'Folded unsaved entry');
      await t.enterText(k('grocery-custom-quantity'), '3');
      t.view.physicalSize = const Size(956, 672);
      pose.value = DuoPose.expandedLandscape;
      await t.pumpAndSettle();
      expect(
        t.widget<TextFormField>(k('grocery-custom-name')).controller!.text,
        'Folded unsaved entry',
      );
      await tap(t, k('grocery-save-item'));
      expect(c.items.single.amount!.value, 3);
      expect(k('grocery-inline-catalog'), findsOneWidget);
      expect(
        t.widget<TextField>(k('grocery-catalog-search')).controller!.text,
        'eggs',
      );
      await tap(t, find.byTooltip('Close Add Groceries'));
      expect(find.byType(AddGroceriesScreen), findsNothing);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'rapid removals and Undo do not leave a stale notification timer',
    (t) async {
      final c = GroceryListController(accountKey: 'undo');
      addTearDown(c.dispose);
      c.addCatalog(groceryCatalog.first);
      c.addCatalog(groceryCatalog[1]);
      await host(t, c);
      await tap(t, find.byTooltip('Remove Bananas'));
      await tap(t, find.byTooltip('Remove Apples'));
      expect(find.text('Undo'), findsOneWidget);
      await tap(t, find.text('Undo'));
      expect(c.items.single.name, 'Apples');
      await t.pump(const Duration(seconds: 6));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('no-op confirmation helper returns without showing a dialog', (
    t,
  ) async {
    final c = GroceryListController(accountKey: 'a');
    addTearDown(c.dispose);
    final snapshot = GroceryPlanSnapshot.recommended([mealCatalog.first]);
    c.apply(c.preview(snapshot));
    late BuildContext context;
    await t.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (value) {
            context = value;
            return const SizedBox();
          },
        ),
      ),
    );
    expect(
      await confirmGroceryUpdate(context, c.preview(snapshot), refined: true),
      isFalse,
    );
    expect(find.byType(Dialog), findsNothing);
  });
}

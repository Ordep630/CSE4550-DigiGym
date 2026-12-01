import 'package:digigym/data/meal_data.dart';
import 'package:digigym/services/meal_plan_grocery_adapter.dart';
import 'package:digigym/data/grocery_catalog.dart';
import 'package:digigym/models/grocery_amount.dart';
import 'package:digigym/screens/add_groceries_screen.dart';
import 'package:digigym/screens/grocery_screen.dart';
import 'package:digigym/services/grocery_list_controller.dart';
import 'package:digigym/theme/digigym_dashboard_theme.dart';
import 'package:digigym/widgets/digigym_atmospheric_background.dart';
import 'package:digigym/widgets/duo_layout.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;
import 'duo_313_groceries_test.dart' show GroceryMemoryStore;

Finder key(String id) => find.byKey(ValueKey(id));
Future<void> tap(WidgetTester t, Finder target) async {
  await t.ensureVisible(target);
  await t.tap(target);
  await t.pumpAndSettle();
}

Future<void> host(
  WidgetTester t,
  GroceryListController c, {
  bool wide = false,
  bool dark = false,
  double scale = 1,
  double keyboard = 0,
}) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = wide ? const Size(956, 672) : const Size(466, 678);
  final base = ThemeData(platform: TargetPlatform.iOS, useMaterial3: true);
  final theme = DigiGymDashboardTheme.content(
    dark ? DigiGymDashboardTheme.dark(base) : DigiGymDashboardTheme.light(base),
  );
  await t.pumpWidget(
    MaterialApp(
      theme: theme,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          padding: const EdgeInsets.only(right: 84, bottom: 20),
          viewPadding: const EdgeInsets.only(right: 84, bottom: 20),
          viewInsets: EdgeInsets.only(bottom: keyboard),
          textScaler: TextScaler.linear(scale),
        ),
        child: DuoLayout(
          pose: wide ? DuoPose.expandedLandscape : DuoPose.closedPortrait,
          sideNavigation: wide,
          expandedLandscape: wide,
          child: child!,
        ),
      ),
      home: DigiGymAtmosphericBackground(
        child: SafeArea(
          top: false,
          bottom: false,
          child: GroceryScreen(controller: c),
        ),
      ),
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  setUpAll(loadWorkoutVisualFonts);
  for (final dark in [false, true]) {
    testWidgets(
      'folded plus filters catalog search category and quick add $dark',
      (t) async {
        addTearDown(t.view.resetPhysicalSize);
        addTearDown(t.view.resetDevicePixelRatio);
        final c = GroceryListController(accountKey: 'a');
        addTearDown(c.dispose);
        await host(t, c, dark: dark);
        expect(key('grocery-add'), findsOneWidget);
        final add = t.getRect(key('grocery-add')),
            filter = t.getRect(key('grocery-category-menu'));
        expect(
          add.width,
          closeTo(t.getSize(key('grocery-summary')).width - 36, .01),
        );
        expect(add.height, greaterThanOrEqualTo(48));
        expect(
          find.descendant(
            of: key('grocery-summary'),
            matching: key('grocery-add'),
          ),
          findsOneWidget,
        );
        expect(add.bottom, lessThan(filter.top));
        expect(add.right, lessThanOrEqualTo(382));
        expect(
          t.getRect(key('grocery-filter-purchased')).right,
          lessThan(filter.left),
        );
        await tap(t, key('grocery-add'));
        expect(find.byType(AddGroceriesScreen), findsOneWidget);
        await t.enterText(key('grocery-catalog-search'), 'BANANA');
        await t.pumpAndSettle();
        expect(find.text('Common Groceries'), findsOneWidget);
        expect(find.text('Bananas'), findsOneWidget);
        await tap(t, key('grocery-quick-bananas'));
        expect(c.items.single.amount!.label, '3 whole');
        await tap(t, key('grocery-quick-bananas'));
        expect(find.text('Edit Grocery Item'), findsOneWidget);
        c.setPurchased(c.items.single.id, true);
        await t.enterText(key('grocery-custom-quantity'), '6');
        await tap(t, key('grocery-save-item'));
        expect(c.items.single.amount!.label, '6 whole');
        expect(c.items.single.purchased, isTrue);
        await t.enterText(key('grocery-catalog-search'), 'zzmissing');
        await t.pumpAndSettle();
        expect(find.textContaining('No groceries match'), findsOneWidget);
        await t.enterText(key('grocery-catalog-search'), '');
        await t.pumpAndSettle();
        await tap(t, key('grocery-catalog-category'));
        await tap(t, find.text('Frozen Foods').last);
        expect(find.text('Common Groceries'), findsOneWidget);
        expect(find.byType(ListTile), findsNWidgets(6));
        expect(find.text('Frozen broccoli'), findsOneWidget);
        expect(find.text('Bananas'), findsNothing);
        expect(t.takeException(), isNull);
      },
    );
    testWidgets(
      'item body edits separately from checkbox and progress uses all current entries $dark',
      (t) async {
        addTearDown(t.view.resetPhysicalSize);
        addTearDown(t.view.resetDevicePixelRatio);
        final c = GroceryListController(accountKey: 'a');
        addTearDown(c.dispose);
        final bananas = c.addCatalog(groceryCatalog.first);
        final eggs = c.addCatalog(
          groceryCatalog.singleWhere((e) => e.id == 'eggs'),
        );
        await host(t, c, dark: dark);
        await tap(t, key('grocery-edit-${bananas.id}'));
        expect(c.purchasedCount, 0);
        await t.enterText(key('grocery-custom-quantity'), '-1');
        await tap(t, key('grocery-save-item'));
        expect(find.textContaining('Use a positive number'), findsOneWidget);
        await t.enterText(key('grocery-custom-quantity'), '6');
        await tap(t, key('grocery-save-item'));
        expect(c.items.first.amount!.label, '6 whole');
        expect(c.purchasedCount, 0);
        await tap(t, key('grocery-check-${bananas.id}'));
        expect(c.progress, .5);
        expect(find.text('1 left to buy'), findsOneWidget);
        expect(
          t
              .widget<LinearProgressIndicator>(key('grocery-shopping-progress'))
              .color,
          dark ? const Color(0xFFAA83EB) : const Color(0xFF7952AD),
        );
        await tap(t, key('grocery-filter-purchased'));
        expect(key('grocery-row-${eggs.id}'), findsNothing);
        expect(key('grocery-row-${bananas.id}'), findsOneWidget);
        await tap(t, key('grocery-filter-toBuy'));
        expect(key('grocery-row-${bananas.id}'), findsNothing);
        expect(key('grocery-row-${eggs.id}'), findsOneWidget);
        await tap(t, find.byTooltip('Remove Eggs'));
        expect(c.items.length, 1);
        expect(c.progress, 1);
        await tap(t, find.text('Undo'));
        expect(c.items.length, 2);
        expect(c.progress, .5);
        expect(t.takeException(), isNull);
      },
    );
    testWidgets(
      'wide layout keeps proportions and opens inline catalog $dark',
      (t) async {
        addTearDown(t.view.resetPhysicalSize);
        addTearDown(t.view.resetDevicePixelRatio);
        final c = GroceryListController(accountKey: 'a');
        addTearDown(c.dispose);
        c.addCatalog(groceryCatalog.first);
        await host(t, c, wide: true, dark: dark);
        expect(key('duo-shopping-workspace'), findsOneWidget);
        expect(t.getSize(key('grocery-add')).width, greaterThan(48));
        await tap(t, key('grocery-add'));
        expect(find.byType(Dialog), findsNothing);
        expect(find.byType(AddGroceriesScreen), findsOneWidget);
        await tap(t, key('grocery-add-custom'));
        await t.enterText(key('grocery-custom-name'), 'Review oats');
        await t.enterText(key('grocery-custom-quantity'), '2');
        await tap(t, key('grocery-save-item'));
        expect(c.items.any((i) => i.name == 'Review oats'), isTrue);
        await tap(t, find.byTooltip('Close Add Groceries'));
        expect(key('duo-shopping-workspace'), findsOneWidget);
        expect(c.items.length, 2);
        expect(t.takeException(), isNull);
      },
    );
    testWidgets(
      'catalog final item and custom form remain reachable with keyboard and large text $dark',
      (t) async {
        addTearDown(t.view.resetPhysicalSize);
        addTearDown(t.view.resetDevicePixelRatio);
        final c = GroceryListController(accountKey: 'a');
        addTearDown(c.dispose);
        await host(t, c, dark: dark, scale: 1.5, keyboard: 220);
        await t.scrollUntilVisible(
          key('grocery-add'),
          150,
          scrollable: find.byType(Scrollable).first,
        );
        await tap(t, key('grocery-add'));
        final scroll = t.state<ScrollableState>(
          find
              .descendant(
                of: key('grocery-catalog-list'),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await t.scrollUntilVisible(
          key('grocery-quick-coconut-water'),
          300,
          scrollable: find
              .descendant(
                of: key('grocery-catalog-list'),
                matching: find.byType(Scrollable),
              )
              .first,
          maxScrolls: 100,
        );
        await t.pumpAndSettle();
        expect(
          key('grocery-quick-coconut-water').hitTestable(),
          findsOneWidget,
        );
        await tap(t, key('grocery-quick-coconut-water'));
        expect(c.items.single.amount!.unit, GroceryUnit.liter);
        scroll.position.jumpTo(0);
        await t.pumpAndSettle();
        await tap(t, key('grocery-add-custom'));
        await t.enterText(key('grocery-custom-name'), 'Keyboard test');
        await tap(t, key('grocery-save-item'));
        expect(c.items.any((i) => i.name == 'Keyboard test'), isTrue);
        expect(t.takeException(), isNull);
      },
    );
  }
  testWidgets('manual-only lists never retain a misleading former plan label', (
    t,
  ) async {
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final c = GroceryListController(accountKey: 'a');
    addTearDown(c.dispose);
    c.apply(c.preview(GroceryPlanSnapshot.recommended([mealCatalog.first])));
    c.addCatalog(groceryCatalog.first);
    await host(t, c);
    expect(find.text('Suggested from recommended meals'), findsNothing);
    expect(c.visibleSourceName, isNotNull);
    for (final item in c.items.where((i) => !i.custom).toList()) {
      c.remove(item.id);
    }
    await t.pumpAndSettle();
    expect(c.items.single.custom, isTrue);
    expect(find.text('Suggested from recommended meals'), findsNothing);
    expect(c.hasGenerated, isTrue);
    c.apply(c.preview(GroceryPlanSnapshot.recommended([mealCatalog.first])));
    await t.pumpAndSettle();
    expect(c.items, hasLength(1));
    expect(find.text('Suggested from recommended meals'), findsNothing);
    expect(t.takeException(), isNull);
  });
  testWidgets(
    'navigation posture and application recreation retain one saved list',
    (t) async {
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final store = GroceryMemoryStore();
      final c = GroceryListController(accountKey: 'a', storage: store);
      await c.initialize();
      final bananas = c.addCatalog(groceryCatalog.first);
      c.setPurchased(bananas.id, true);
      await c.flush();
      await host(t, c);
      await host(t, c, wide: true);
      await host(t, c);
      expect(c.items.single.purchased, isTrue);
      await t.pumpWidget(const SizedBox());
      c.dispose();
      final restored = GroceryListController(accountKey: 'a', storage: store);
      addTearDown(restored.dispose);
      await restored.initialize();
      await host(t, restored);
      expect(find.text('0 left to buy'), findsOneWidget);
      expect(restored.items.single.purchased, isTrue);
      expect(t.takeException(), isNull);
    },
  );
}

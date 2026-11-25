import 'package:digigym/models/meal.dart';
import 'package:digigym/screens/grocery_screen.dart';
import 'package:digigym/services/grocery_list_controller.dart';
import 'package:digigym/theme/digigym_dashboard_theme.dart';
import 'package:digigym/widgets/digigym_form_components.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Finder keyed(String key) => find.byKey(ValueKey(key));

GroceryListController groceries([String account = 'test-a']) =>
    GroceryListController(accountKey: account)
      ..addCustom('Avocado', category: GroceryCategory.produce)
      ..addCustom('Broccoli', category: GroceryCategory.produce)
      ..addCustom('Beans', category: GroceryCategory.protein)
      ..addCustom('Rice', category: GroceryCategory.grains);

Future<void> host(
  WidgetTester tester,
  GroceryListController controller, {
  bool light = false,
  double width = 430,
  double scale = 1,
}) async {
  tester.view.physicalSize = Size(width, 1050);
  tester.view.devicePixelRatio = 1;
  final base = ThemeData(useMaterial3: true, platform: TargetPlatform.android);
  final theme = DigiGymDashboardTheme.content(
    light
        ? DigiGymDashboardTheme.light(base)
        : DigiGymDashboardTheme.dark(base),
  );
  await tester.pumpWidget(
    MaterialApp(
      theme: theme,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(scale),
          padding: const EdgeInsets.only(top: 24, bottom: 34),
        ),
        child: child!,
      ),
      home: GroceryScreen(controller: controller),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> tap(WidgetTester tester, String key) async {
  await tester.ensureVisible(keyed(key));
  await tester.tap(keyed(key));
  await tester.pumpAndSettle();
}

Future<void> category(WidgetTester tester, String name) async {
  await tap(tester, 'grocery-category-menu');
  await tap(
    tester,
    name == 'all' ? 'grocery-category-all' : 'grocery-category-$name-filter',
  );
}

void main() {
  setUpAll(() async {
    await (FontLoader(
      DigiGymDashboardTheme.textFont,
    )..addFont(rootBundle.load('assets/fonts/Inter-Variable.ttf'))).load();
  });
  tearDown(() {
    TestWidgetsFlutterBinding.instance.platformDispatcher.clearAllTestValues();
  });

  for (final light in [false, true]) {
    testWidgets('shopping card uses real progress and themed glass: $light', (
      tester,
    ) async {
      final c = groceries();
      addTearDown(c.dispose);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await host(tester, c, light: light);
      final heading = tester.widget<Text>(find.text('YOUR SHOPPING LIST'));
      expect(heading.style!.fontWeight, FontWeight.w600);
      expect(heading.style!.letterSpacing, 1.2);
      expect(keyed('grocery-add'), findsOneWidget);
      expect(tester.widget(keyed('grocery-add')), isA<DigiGymPrimaryButton>());
      expect(
        tester.widget<Checkbox>(keyed('grocery-check-custom:0')).activeColor,
        light ? null : DigiGymDarkColors.loginGreen,
      );
      final status = tester.widget<ChoiceChip>(keyed('grocery-filter-all'));
      expect(
        status.labelStyle!.color,
        light
            ? Theme.of(tester.element(keyed('grocery-filter-all')))
                  .colorScheme
                  .primary
            : DigiGymDarkColors.loginGreen,
      );
      expect(keyed('grocery-category-filters'), findsNothing);
      expect(
        tester.getRect(keyed('grocery-category-menu')).left,
        greaterThan(tester.getRect(keyed('grocery-filter-purchased')).right),
      );
      expect(find.textContaining('session only'), findsNothing);
      final image = tester.widget<Image>(keyed('grocery-basket-watermark'));
      expect(
        (image.image as AssetImage).assetName,
        'assets/images/grocery_basket_approved.png',
      );
      expect(image.fit, BoxFit.contain);
      LinearProgressIndicator bar() =>
          tester.widget(keyed('grocery-shopping-progress'));
      expect(bar().value, 0);
      expect(
        bar().color,
        light ? const Color(0xFF7952AD) : const Color(0xFFAA83EB),
      );
      c.setPurchased(c.items.first.id, true);
      await tester.pumpAndSettle();
      expect(bar().value, .25);
      expect(find.text('items checked off'), findsOneWidget);
      expect(find.text('3 left to buy'), findsOneWidget);
      for (final item in c.items) {
        c.setPurchased(item.id, true);
      }
      await tester.pumpAndSettle();
      expect(bar().value, 1);
      expect(find.text('0 left to buy'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('category and status intersect without mutating the list', (
    tester,
  ) async {
    final c = groceries();
    addTearDown(c.dispose);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    c.setPurchased('custom:0', true);
    c.setPurchased('custom:2', true);
    await host(tester, c);
    final before = c.items.map((i) => (i.id, i.purchased)).toList();
    await category(tester, 'produce');
    await tap(tester, 'grocery-filter-toBuy');
    expect(keyed('grocery-row-custom:1'), findsOneWidget);
    expect(keyed('grocery-row-custom:0'), findsNothing);
    expect(keyed('grocery-row-custom:2'), findsNothing);
    expect(c.items.map((i) => (i.id, i.purchased)).toList(), before);
    await tap(tester, 'grocery-check-custom:1');
    expect(find.text('No items left to buy in Produce.'), findsOneWidget);
    expect(find.text('items checked off'), findsOneWidget);
    await tap(tester, 'grocery-filter-purchased');
    expect(keyed('grocery-row-custom:0'), findsOneWidget);
    expect(keyed('grocery-row-custom:1'), findsOneWidget);
    await tap(tester, 'grocery-check-custom:1');
    expect(keyed('grocery-row-custom:1'), findsNothing);
    await category(tester, 'all');
    expect(keyed('grocery-row-custom:2'), findsOneWidget);
    await tap(tester, 'grocery-filter-all');
    expect(find.text('Produce'), findsOneWidget);
    expect(c.items.length, 4);
    expect(tester.takeException(), isNull);
  });

  testWidgets('removing the last category item keeps an honest empty filter', (
    tester,
  ) async {
    final c = GroceryListController(accountKey: 'remove-test')
      ..addCustom('Broccoli', category: GroceryCategory.produce)
      ..addCustom('Rice', category: GroceryCategory.grains);
    addTearDown(c.dispose);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await host(tester, c);
    await category(tester, 'produce');
    await tester.tap(find.byTooltip('Remove Broccoli'));
    await tester.pumpAndSettle();
    await tap(tester, 'grocery-category-menu');
    expect(find.text('Produce (0)'), findsOneWidget);
    await tap(tester, 'grocery-category-produce-filter');
    expect(find.text('No items in Produce.'), findsOneWidget);
    expect(find.text('1 left to buy'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(keyed('grocery-row-custom:0'), findsOneWidget);
    await tap(tester, 'grocery-category-menu');
    expect(find.text('Produce (1)'), findsOneWidget);
    await tap(tester, 'grocery-category-produce-filter');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Add Item reuses validation and reveals the new item', (
    tester,
  ) async {
    final c = groceries();
    addTearDown(c.dispose);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await host(tester, c);
    await category(tester, 'produce');
    await tap(tester, 'grocery-filter-purchased');
    await tap(tester, 'grocery-add');
    await tap(tester, 'grocery-add-custom');
    await tester.tap(find.text('Add item'));
    await tester.pumpAndSettle();
    expect(find.text('Enter an item name.'), findsOneWidget);
    await tester.enterText(keyed('grocery-custom-name'), 'Chickpeas');
    await tester.tap(find.text('Add item'));
    await tester.pumpAndSettle();
    expect(c.items.length, 5);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(keyed('grocery-row-custom:4'), findsOneWidget);
    expect(
      tester.widget<ChoiceChip>(keyed('grocery-filter-all')).selected,
      isTrue,
    );
    expect(
      tester
          .widget<PopupMenuButton<String>>(keyed('grocery-category-menu'))
          .tooltip,
      'Category: Pantry',
    );
    expect(
      tester
          .widget<Semantics>(keyed('grocery-category-filter-state'))
          .properties
          .selected,
      isTrue,
    );
    expect(find.text('5 left to buy'), findsOneWidget);
  });

  testWidgets('empty list is safe and changing accounts resets filter state', (
    tester,
  ) async {
    final a = groceries();
    final b = GroceryListController(accountKey: 'test-b');
    addTearDown(a.dispose);
    addTearDown(b.dispose);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await host(tester, a);
    await category(tester, 'produce');
    await tap(tester, 'grocery-filter-purchased');
    await host(tester, b);
    expect(
      tester
          .widget<Semantics>(keyed('grocery-category-filter-state'))
          .properties
          .selected,
      isFalse,
    );
    expect(
      tester.widget<ChoiceChip>(keyed('grocery-filter-all')).selected,
      isTrue,
    );
    expect(find.text('0 / 0'), findsOneWidget);
    expect(
      tester
          .widget<LinearProgressIndicator>(keyed('grocery-shopping-progress'))
          .value,
      0,
    );
    expect(keyed('groceries-empty'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('narrow enlarged text scrolls to final items without overflow', (
    tester,
  ) async {
    final c = groceries()..addCustom('Last pantry item');
    addTearDown(c.dispose);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await host(tester, c, width: 320, scale: 2);
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(
      keyed('grocery-row-custom:4'),
      300,
      scrollable: find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
    expect(keyed('grocery-row-custom:4').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

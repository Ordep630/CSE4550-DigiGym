import 'dart:async';
import 'dart:convert';

import 'package:digigym/models/grocery_amount.dart';
import 'package:digigym/models/meal.dart';
import 'package:digigym/models/user_profile.dart';
import 'package:digigym/screens/grocery_screen.dart';
import 'package:digigym/screens/saved_grocery_list_detail_screen.dart';
import 'package:digigym/screens/saved_grocery_lists_screen.dart';
import 'package:digigym/services/grocery_list_controller.dart';
import 'package:digigym/theme/digigym_dashboard_theme.dart';
import 'package:digigym/theme/groceries_theme.dart';
import 'package:digigym/theme/meals_theme.dart';
import 'package:digigym/widgets/dashboard_glass_card.dart';
import 'package:digigym/widgets/duo_layout.dart';
import 'package:digigym/widgets/grocery_empty_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_313_groceries_test.dart' show GroceryMemoryStore;
import 'duo_home_layout_test.dart' as native;
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

Finder key(String value) => find.byKey(ValueKey(value));
Future<void> host(
  WidgetTester t,
  GroceryListController c, {
  required bool wide,
  required bool dark,
  double scale = 1,
  TargetPlatform platform = TargetPlatform.iOS,
}) async {
  final regions = wide ? native.rightRegions : native.outerPortraitRegions;
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = regions.size;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  final base = ThemeData(platform: platform);
  await t.pumpWidget(
    MaterialApp(
      theme: DigiGymDashboardTheme.content(
        dark
            ? DigiGymDashboardTheme.dark(base)
            : DigiGymDashboardTheme.light(base),
      ),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          padding: regions.safeArea,
          viewPadding: regions.safeArea,
          textScaler: TextScaler.linear(scale),
          systemGestureInsets: const EdgeInsets.only(bottom: 24),
        ),
        child: DuoLayout(
          pose: regions.pose,
          navigationRegions: regions,
          sideNavigation: wide,
          expandedLandscape: wide,
          child: child!,
        ),
      ),
      home: GroceryScreen(
        controller: c,
        user: UserProfile(
          accountId: c.accountKey,
          name: 'Test',
          email: 'groceries@example.test',
        ),
      ),
    ),
  );
  await t.pumpAndSettle();
}

Future<void> section(WidgetTester t, bool wide, String value) async {
  final control = key(wide ? 'grocery-section-$value' : 'grocery-tab-$value');
  expect(control, findsOneWidget);
  if (control.hitTestable().evaluate().isEmpty && !wide) {
    final tabs = find.descendant(
      of: key('groceries-tabs'),
      matching: find.byWidgetPredicate(
        (w) =>
            w is Scrollable &&
            (w.axisDirection == AxisDirection.right ||
                w.axisDirection == AxisDirection.left),
      ),
    );
    await t
        .state<ScrollableState>(tabs)
        .position
        .ensureVisible(t.renderObject(control));
    await t.pumpAndSettle();
  }
  expect(control.hitTestable(), findsOneWidget);
  await t.tap(control);
  await t.pumpAndSettle();
}

void empty(WidgetTester t, String title) {
  final label = find.text(title);
  expect(label, findsOneWidget);
  expect(
    find.ancestor(of: label, matching: find.byType(DashboardGlassCard)),
    findsNothing,
  );
  final state = find.ancestor(
    of: label,
    matching: find.byType(GroceryEmptyState),
  );
  final group = find.ancestor(of: label, matching: find.byType(Column)).first;
  expect(t.getCenter(group).dx, closeTo(t.getCenter(state).dx, .01));
  expect(t.getCenter(group).dy, closeTo(t.getCenter(state).dy, .01));
}

void accent(WidgetTester t, Finder control, bool dark) {
  final context = t.element(control);
  final theme = Theme.of(context);
  expect(
    theme.colorScheme.primary,
    dark
        ? MealsTheme.diaryAccent(Brightness.dark)
        : DigiGymSurfaces.light.accent,
  );
  if (dark) {
    expect(
      theme.outlinedButtonTheme.style!.side!.resolve({})!.color,
      MealsTheme.diaryAccent(Brightness.dark),
    );
    expect(
      theme.filledButtonTheme.style!.backgroundColor!.resolve({}),
      MealsTheme.diaryAccent(Brightness.dark),
    );
    expect(
      theme.textTheme.titleLarge!.color,
      DigiGymDarkColors.softPrimaryText,
    );
    expect(theme.colorScheme.onSurfaceVariant, DigiGymDarkColors.secondaryText);
    expect(
      theme.extension<DigiGymSurfaces>()!.glass,
      DigiGymSurfaces.dark.glass,
    );
  }
}

class LoadingStore extends GroceryMemoryStore {
  final gate = Completer<void>();
  @override
  Future<String?> get(String key) async {
    await gate.future;
    return super.get(key);
  }
}

void main() {
  setUpAll(loadWorkoutVisualFonts);
  for (final wide in [false, true]) {
    for (final dark in [false, true]) {
      testWidgets(
        'Duo grocery sage and centered empty states preserve data and callbacks wide=$wide dark=$dark',
        (t) async {
          final store = GroceryMemoryStore();
          final c = GroceryListController(
            accountKey: 'sage-$wide-$dark',
            storage: store,
          );
          await c.initialize();
          addTearDown(c.dispose);
          await host(t, c, wide: wide, dark: dark, scale: dark ? 1.6 : 1);
          final regions = wide
              ? native.rightRegions
              : native.outerPortraitRegions;
          final usableRight = regions.size.width - regions.safeArea.right;
          final outer = DigiGymSurfaces.of(
            t.element(find.byType(GroceryScreen)),
          );
          expect(
            outer.navigationActive,
            dark
                ? DigiGymSurfaces.dark.navigationActive
                : DigiGymSurfaces.light.navigationActive,
          );
          final initial = Map<String, String>.of(store.values);
          empty(t, 'Your List Is Empty');
          expect(find.text('Add groceries to get started.'), findsOneWidget);
          expect(find.textContaining('0 items\n'), findsNothing);
          expect(
            t.getRect(find.byType(GroceryEmptyState)).right,
            lessThanOrEqualTo(usableRight),
          );
          accent(t, key('grocery-filter-all'), dark);
          final summary = t.getRect(key('grocery-summary'));
          await section(t, wide, 'savedLists');
          empty(t, 'No Saved Lists');
          expect(
            find.text('Save a shopping list to reuse it later.'),
            findsOneWidget,
          );
          expect(find.text('No saved lists yet.'), findsNothing);
          final button = key('save-current-grocery-list');
          expect(t.widget<OutlinedButton>(button).onPressed, isNull);
          final bounds = t.getRect(button);
          expect(bounds.right, lessThanOrEqualTo(usableRight));
          if (wide) {
            expect(t.getRect(key('grocery-summary')), summary);
            expect(bounds.center.dx, closeTo(summary.center.dx, .01));
            expect(
              bounds.center.dy,
              closeTo(
                t.getCenter(find.byType(SavedGroceryListsScreen)).dy,
                .01,
              ),
            );
            expect(
              bounds.top,
              greaterThan(t.getRect(key('grocery-section-navigation')).bottom),
            );
            expect(
              t.getRect(key('saved-lists-empty')).left,
              greaterThan(summary.right),
            );
          } else {
            expect(bounds.right, closeTo(usableRight - 20, .01));
          }
          expect(store.values, initial);
          await section(t, wide, 'list');
          final item = c.addItem(
            'Keep quantity',
            GroceryAmount(125, GroceryUnit.milliliter),
            GroceryCategory.pantry,
          );
          c.setPurchased(item.id, true);
          await c.flush();
          await t.pumpAndSettle();
          expect(find.text('Your List Is Empty'), findsNothing);
          expect(
            t.widget<Checkbox>(key('grocery-check-${item.id}')).activeColor,
            dark ? DigiGymDarkColors.loginGreen : null,
          );
          await t.tap(key('grocery-filter-toBuy'));
          await t.pumpAndSettle();
          expect(find.text('Your List Is Empty'), findsNothing);
          expect(find.textContaining('No items left to buy'), findsOneWidget);
          await t.tap(key('grocery-filter-all'));
          await t.pumpAndSettle();
          await section(t, wide, 'library');
          final add = key('personal-add-grocery');
          expect(add.hitTestable(), findsOneWidget);
          final addStyle = t.widget<IconButton>(add).style!;
          expect(
            addStyle.backgroundColor!.resolve({}),
            dark
                ? MealsTheme.diaryAccent(Brightness.dark)
                : DigiGymSurfaces.light.accent,
          );
          final firstProduce = c.personalLibrary.firstWhere(
            (i) => i.category == GroceryCategory.produce,
          );
          final included = c.addPersonal(firstProduce);
          await c.flush();
          await t.pumpAndSettle();
          final membership = key('personal-shopping-${firstProduce.id}');
          final check = t.widget<Icon>(
            find.descendant(of: membership, matching: find.byType(Icon)),
          );
          expect(check.icon, Icons.check_circle);
          expect(
            check.color,
            dark
                ? MealsTheme.diaryAccent(Brightness.dark)
                : DigiGymSurfaces.light.accent,
          );
          c.remove(included.id);
          await c.flush();
          await t.pumpAndSettle();
          final beforeDialog = Map<String, String>.of(store.values);
          await t.tap(add);
          await t.pumpAndSettle();
          accent(t, key('grocery-save-item'), dark);
          await t.tap(key('grocery-unit'));
          await t.pumpAndSettle();
          accent(t, key('grocery-unit-picker'), dark);
          await t.tap(find.byTooltip('Close unit picker'));
          await t.pumpAndSettle();
          await t.tap(find.text('Cancel'));
          await t.pumpAndSettle();
          await c.flush();
          expect(store.values, beforeDialog);
          await section(t, wide, 'savedLists');
          final items = jsonEncode(c.items.map((i) => i.toJson()).toList());
          final library = jsonEncode(
            c.personalLibrary.map((i) => i.toJson()).toList(),
          );
          expect(t.widget<OutlinedButton>(button).onPressed, isNotNull);
          await t.tap(button);
          await t.pumpAndSettle();
          accent(t, key('saved-list-save-name'), dark);
          await t.enterText(key('saved-list-name'), 'Weekly');
          await t.tap(key('saved-list-save-name'));
          await t.pumpAndSettle();
          await c.flush();
          expect(c.savedLists, hasLength(1));
          expect(button, findsNothing);
          expect(find.text('No Saved Lists'), findsNothing);
          expect(key('saved-list-${c.savedLists.single.id}'), findsOneWidget);
          if (wide) {
            expect(find.byType(SavedGroceryListDetailScreen), findsOneWidget);
          } else {
            await t.tap(key('saved-list-${c.savedLists.single.id}'));
            await t.pumpAndSettle();
            expect(find.byType(SavedGroceryListDetailScreen), findsOneWidget);
            expect(
              t.widget<BackButton>(find.byType(BackButton)).color,
              dark
                  ? MealsTheme.diaryAccent(Brightness.dark)
                  : DigiGymActionColors.of(t.element(find.byType(BackButton))),
            );
            await t.pageBack();
            await t.pumpAndSettle();
          }
          expect(jsonEncode(c.items.map((i) => i.toJson()).toList()), items);
          expect(
            jsonEncode(c.personalLibrary.map((i) => i.toJson()).toList()),
            library,
          );
          // Additional saves reuse the existing list-management menu and dialog.
          await t.tap(key('saved-list-manage-${c.savedLists.single.id}'));
          await t.pumpAndSettle();
          await t.tap(find.text('Save Current List'));
          await t.pumpAndSettle();
          await t.enterText(key('saved-list-name'), 'Another week');
          await t.tap(key('saved-list-save-name'));
          await t.pumpAndSettle();
          expect(c.savedLists, hasLength(2));
          expect(button, findsNothing);
          c.deleteSavedList(c.savedLists.first.id);
          await c.flush();
          await t.pumpAndSettle();
          expect(button, findsNothing);
          c.deleteSavedList(c.savedLists.single.id);
          await c.flush();
          await t.pumpAndSettle();
          empty(t, 'No Saved Lists');
          expect(button, findsOneWidget);
          await section(t, wide, 'list');
          c.remove(item.id);
          await c.flush();
          await t.pumpAndSettle();
          empty(t, 'Your List Is Empty');
          expect(t.takeException(), isNull);
          await t.pumpWidget(const SizedBox());
        },
      );
    }
  }

  testWidgets('loading and read errors never show genuine-empty placeholders', (
    t,
  ) async {
    final store = LoadingStore();
    final c = GroceryListController(accountKey: 'loading', storage: store);
    final loading = c.initialize();
    addTearDown(c.dispose);
    await host(t, c, wide: false, dark: true);
    expect(c.ready, isFalse);
    expect(find.byType(GroceryEmptyState), findsNothing);
    store.failRead = true;
    store.gate.complete();
    await loading;
    await t.pumpAndSettle();
    expect(c.ready, isFalse);
    expect(find.byType(GroceryEmptyState), findsNothing);
    store.failRead = false;
    await c.retryLoad();
    await t.pumpAndSettle();
    empty(t, 'Your List Is Empty');
    await t.pumpWidget(const SizedBox());
  });

  for (final dark in [false, true]) {
    testWidgets(
      'Android keeps its existing grocery empty presentation dark=$dark',
      (t) async {
        final c = GroceryListController(accountKey: 'android');
        addTearDown(c.dispose);
        await host(
          t,
          c,
          wide: false,
          dark: dark,
          platform: TargetPlatform.android,
        );
        expect(find.byType(GroceryEmptyState), findsNothing);
        expect(find.textContaining('0 items\n'), findsOneWidget);
        expect(
          GroceriesTheme.sageAccentOf(t.element(find.byType(GroceryScreen))),
          isNull,
        );
        expect(
          Theme.of(t.element(find.byType(GroceryScreen))).colorScheme.primary,
          DigiGymActionColors.of(t.element(find.byType(GroceryScreen))),
        );
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );
  }
}

import 'dart:io';

import 'package:digigym/client.dart' as real;
import 'package:digigym/main.dart' as production;
import 'package:digigym/screens/home_screen.dart';
import 'package:digigym/screens/login_screen.dart';
import 'package:digigym/screens/meal_details_screen.dart';
import 'package:digigym/screens/meal_plan_editor.dart';
import 'package:digigym/screens/nutrition_workspace.dart';
import 'package:digigym/screens/food_entry_editor.dart';
import 'package:digigym/services/nutrition_controller.dart';
import 'package:digigym/theme/appearance_controller.dart';
import 'package:digigym/widgets/meal_recommendation_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:serverpod_auth_idp_flutter/serverpod_auth_idp_flutter.dart';

void registerNutritionWorkflow(IntegrationTestWidgetsFlutterBinding binding) {
  testWidgets('Android nutrition persists through the real isolated Serverpod API', (
    tester,
  ) async {
    const url = String.fromEnvironment('SERVER_URL');
    if (!Platform.isAndroid || !url.startsWith('http://10.0.2.2:')) {
      throw StateError(
        'Nutrition workflow requires an Android emulator and the isolated test-host URL.',
      );
    }
    Finder key(String value) => find.byKey(ValueKey(value));
    Future<void> pump() async {
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
    }

    Future<void> screenshot(String name) async {
      // On a live Android surface, rendering and the native screenshot request
      // can overlap the TabBarView transition. Wait for real frames as well as
      // pumping before capturing the final tab, rather than an intermediate frame.
      await Future<void>.delayed(const Duration(seconds: 1));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await binding.takeScreenshot(name);
    }

    Future<void> wait(bool Function() ready, String label) async {
      for (var i = 0; i < 120 && !ready(); i++) {
        await tester.pump(const Duration(milliseconds: 250));
      }
      expect(ready(), isTrue, reason: label);
      await pump();
    }

    Future<void> tap(Finder finder) async {
      final vertical = find.byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
      );
      if (finder.evaluate().isEmpty) {
        tester.state<ScrollableState>(vertical.first).position.jumpTo(0);
        await pump();
      }
      if (finder.evaluate().isEmpty) {
        await tester.scrollUntilVisible(
          finder,
          200,
          scrollable: vertical.first,
        );
      }
      await Scrollable.ensureVisible(
        tester.element(finder.first),
        alignment: .3,
      );
      await pump();
      await tester.tap(finder.first);
      await pump();
    }

    Future<void> tab(int index) => tap(
      find
          .ancestor(
            of: key('navigation-icon-$index'),
            matching: find.byType(InkWell),
          )
          .first,
    );
    Future<void> signIn() async {
      await wait(
        () => find.byType(LoginScreen).evaluate().isNotEmpty,
        'Real Login is visible',
      );
      await tester.enterText(
        key('login-email'),
        'android-nutrition@example.test',
      );
      await tester.enterText(key('login-password'), 'NutritionAndroidTest1!');
      FocusManager.instance.primaryFocus?.unfocus();
      await SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
      await pump();
      await tap(find.widgetWithText(ElevatedButton, 'Login'));
      await wait(
        () => find.byType(HomeScreen).evaluate().isNotEmpty,
        'Authenticated Home loads',
      );
      expect(real.client.auth.isAuthenticated, isTrue);
      debugPrint('NUTRITION: real synthetic-account login passed');
    }

    // Only this emulator's stored test session is cleared. The application still
    // uses its real production composition, manual Login and authenticated API.
    await SecureClientAuthSuccessStorage().set(null);
    await production.main();
    await signIn();
    final appearance = AppearanceScope.maybeOf(
      tester.element(find.byType(HomeScreen)),
    )!;
    await appearance.select(ThemeMode.dark);
    await pump();
    await tab(2);
    await wait(
      () => find.byType(NutritionWorkspace).evaluate().isNotEmpty,
      'Meals nutrition workspace loads',
    );
    NutritionController data = tester
        .widget<NutritionWorkspace>(find.byType(NutritionWorkspace))
        .controller;
    await wait(
      () => !data.loading && !data.libraryLoading,
      'Nutrition loads from isolated database',
    );
    const expectedAccount = String.fromEnvironment('NUTRITION_TEST_ACCOUNT');
    expect(
      expectedAccount,
      isNotEmpty,
      reason: 'Pass the disposable host account UUID.',
    );
    expect(data.accountId, expectedAccount);
    // Make this test repeatable only inside its explicitly identified synthetic
    // account. Keep the host's seed foods and remove this test's prior outputs.
    for (final row
        in data.entries
            .where((row) => row.portion?.sourceType != 'test-fixture')
            .toList()) {
      await data.source.deleteFoodEntry(row.id!);
    }
    for (final plan in data.plans.toList()) {
      await data.source.deletePlan(plan.id!);
    }
    await data.initialize();
    expect(data.error, isNull);
    expect(data.libraryError, isNull);
    final baseline = data.totals!.calories;
    debugPrint('NUTRITION: persisted diary loaded ($baseline Cal)');
    expect(
      baseline,
      1425,
    ); // Explicitly seeded disposable-account fixture only.
    final meal = tester
        .widget<NutritionWorkspace>(find.byType(NutritionWorkspace))
        .recommendations
        .first;

    await tap(find.text('My Plans'));
    await tap(key('create-meal-plan'));
    await tester.enterText(key('meal-plan-name'), 'Balanced Week');
    await tap(key('save-plan-name'));
    await wait(
      () => find.byType(MealPlanEditor).evaluate().isNotEmpty && !data.busy,
      'Plan is persisted',
    );
    await tap(key('add-planned-meal'));
    await tap(find.text(meal.name));
    await wait(
      () => find.byType(FoodEntryEditor).evaluate().isNotEmpty,
      'Planned food editor opens',
    );
    await tester.enterText(key('food-quantity'), '1.5');
    FocusManager.instance.primaryFocus?.unfocus();
    await SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
    await pump();
    await tap(key('save-food'));
    await wait(
      () => find.byType(FoodEntryEditor).evaluate().isEmpty && !data.busy,
      'Planned serving persists',
    );
    expect(data.todayTotals!.calories, baseline);
    final plan = data.plans.singleWhere((plan) => plan.name == 'Balanced Week');
    final planned = data.itemsFor(plan.id!).single;
    expect(planned.portion.quantity, 1.5);
    await binding.convertFlutterSurfaceToImage();
    await pump();
    await screenshot('nutrition_week_editor_dark');
    await tester.pageBack();
    await pump();

    for (final mode in [ThemeMode.dark, ThemeMode.light]) {
      await appearance.select(mode);
      await pump();
      for (final (section, name) in [
        ('Food Diary', 'food_diary'),
        ('Discover', 'discover'),
        ('My Plans', 'my_plans'),
      ]) {
        await tap(find.text(section));
        if (section == 'Food Diary') {
          final scroll = find
              .byWidgetPredicate(
                (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
              )
              .first;
          tester.state<ScrollableState>(scroll).position.jumpTo(0);
          await pump();
        }
        expect(tester.takeException(), isNull);
        await screenshot('nutrition_${name}_${mode.name}');
        debugPrint('NUTRITION: captured $name ${mode.name}');
      }
    }
    await appearance.select(ThemeMode.dark);
    await pump();
    await tap(find.text('Discover'));
    await tester.enterText(key('discover-food-search'), 'chicken');
    await tester.pump(const Duration(milliseconds: 700));
    await wait(
      () => !data.searchingCatalog && data.catalogMessage != null,
      'Online catalogue gracefully falls back',
    );
    expect(
      data.foods(
        tester
            .widget<NutritionWorkspace>(find.byType(NutritionWorkspace))
            .recommendations,
        'chicken',
      ),
      isNotEmpty,
    );
    await tester.enterText(key('discover-food-search'), '');
    FocusManager.instance.primaryFocus?.unfocus();
    await SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
    await pump();
    await tap(find.byType(MealRecommendationCard).first);
    await wait(
      () => find.byType(MealDetailsScreen).evaluate().isNotEmpty,
      'Existing recommendation details opens',
    );
    await tap(key('log-recommended-meal'));
    await tester.enterText(key('food-quantity'), '2');
    FocusManager.instance.primaryFocus?.unfocus();
    await SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
    await pump();
    await tap(key('save-food'));
    await wait(
      () => !data.busy && find.byType(FoodEntryEditor).evaluate().isEmpty,
      'Recommended meal is saved',
    );
    expect(data.todayTotals!.calories, baseline + meal.calories * 2);
    await tester.pageBack();
    await pump();
    await tap(find.text('Food Diary'));
    await tap(find.text(meal.name));
    await tester.enterText(key('food-quantity'), '1');
    FocusManager.instance.primaryFocus?.unfocus();
    await SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
    await pump();
    await tap(key('save-food'));
    await wait(
      () => !data.busy && find.byType(FoodEntryEditor).evaluate().isEmpty,
      'Diary edit is persisted',
    );
    expect(data.todayTotals!.calories, baseline + meal.calories);
    final savedEntry = data.entries.singleWhere((row) => row.name == meal.name);
    final card = key('diary-entry-${savedEntry.id}');
    await tap(
      find.descendant(of: card, matching: find.byType(PopupMenuButton<String>)),
    );
    await tap(find.text('Delete'));
    await tap(find.widgetWithText(FilledButton, 'Delete'));
    await wait(
      () => !data.busy && data.todayTotals!.calories == baseline,
      'Diary deletion is persisted',
    );
    await tap(find.byTooltip('Previous day'));
    await wait(() => !data.loading, 'Historical day loads');
    expect(data.totals!.calories, 0);
    await tap(find.byTooltip('Next day'));
    await wait(() => !data.loading, 'Today reloads');
    expect(data.totals!.calories, baseline);

    await tap(find.text('My Plans'));
    await tap(find.text('Balanced Week'));
    await wait(
      () => data.itemsFor(plan.id!).isNotEmpty,
      'Saved plan items reload',
    );
    await tap(key('log-plan-item-${planned.id}'));
    await tap(key('save-food'));
    await wait(
      () => !data.busy && find.byType(FoodEntryEditor).evaluate().isEmpty,
      'Planned meal creates actual consumed entry',
    );
    final afterPlan = baseline + (meal.calories * 1.5).round();
    expect(data.todayTotals!.calories, afterPlan);
    expect(find.text('Logged today'), findsOneWidget);
    await tester.pageBack();
    await pump();
    for (final index in [0, 1, 3, 4]) {
      await tab(index);
      expect(tester.takeException(), isNull);
    }
    await tap(key('profile-logout'));
    await tap(key('confirm-logout'));
    await wait(
      () => find.byType(LoginScreen).evaluate().isNotEmpty,
      'Logout clears account UI',
    );
    await signIn();
    await tab(2);
    await wait(
      () => find.byType(NutritionWorkspace).evaluate().isNotEmpty,
      'Meals returns after Login',
    );
    data = tester
        .widget<NutritionWorkspace>(find.byType(NutritionWorkspace))
        .controller;
    await wait(
      () => !data.loading && !data.libraryLoading,
      'Persisted food and plans reload',
    );
    expect(data.todayTotals!.calories, afterPlan);
    expect(data.plans.any((p) => p.id == plan.id), isTrue);
    binding.reportData!['verification'] = {
      'syntheticAccountOnly': true,
      'realAuthentication': true,
      'baselineCalories': baseline,
      'afterPlanCalories': afterPlan,
      'foodCount': data.entries.length,
      'addEditDeleteDateNavigation': true,
      'plansPersisted': true,
      'planDoesNotCountUntilLogged': true,
      'logoutLoginPersistence': true,
      'nativeBottomNavigationUnchanged': true,
    };
  }, timeout: const Timeout(Duration(minutes: 10)));
}

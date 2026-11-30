import 'dart:async';
import 'dart:convert';

import 'package:digigym/data/meal_data.dart';
import 'package:digigym/models/meal.dart';
import 'package:digigym/models/user_profile.dart';
import 'package:digigym/screens/meal_details_screen.dart';
import 'package:digigym/screens/nutrition_workspace.dart';
import 'package:digigym/services/backend_meal_recommendations.dart';
import 'package:digigym/services/meal_recommendation_service.dart';
import 'package:digigym/services/nutrition_controller.dart';
import 'package:digigym/theme/digigym_dashboard_theme.dart';
import 'package:digigym/theme/meals_theme.dart';
import 'package:digigym/widgets/dashboard_glass_card.dart';
import 'package:digigym/widgets/duo_layout.dart';
import 'package:digigym/widgets/meal_recommendation_card.dart';
import 'package:digigym_backend_client/digigym_backend_client.dart' as backend;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'backend_meal_recommendations_widgets_test.dart'
    show RecipeFixture, tapIn, vertical;
import 'duo_3_integration_test.dart' as integration;
import 'duo_32_refinements_test.dart' show mount;
import 'duo_home_layout_test.dart' as native;
import 'duo_workout_posture_navigation_test.dart'
    show unfoldWithoutBackAnimation;
import 'support/genesis_meal_options.dart';
import 'support/memory_nutrition_source.dart';
import 'support/memory_schedule_storage.dart';
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

Finder key(String value) => find.byKey(ValueKey(value));
Finder get workspace => find.byType(NutritionWorkspace);
Finder get details => find.byType(MealDetailsContent);
String selected(WidgetTester t) =>
    t.widget<MealDetailsContent>(details).meal.id;
Future<void> recommended(WidgetTester t, {bool android = false}) async {
  await t.tap(find.widgetWithText(Tab, android ? 'Discover' : 'Recommended'));
  await t.pumpAndSettle();
}

Future<void> choose(WidgetTester t, String id) =>
    tapIn(t, key('meal-$id'), vertical(workspace));

class ControlledSource extends MemoryNutritionSource {
  Future<List<backend.MealOption>> Function() response = () async =>
      genesisMealOptions;
  @override
  Future<List<backend.MealOption>> getMyMealOptions() => response();
}

Future<void> host(
  WidgetTester t,
  NutritionController data,
  UserProfile user,
  List<Meal> meals, {
  TargetPlatform platform = TargetPlatform.iOS,
}) async {
  final regions = native.rightRegions;
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = regions.size;
  await t.pumpWidget(
    MaterialApp(
      theme: DigiGymDashboardTheme.content(
        DigiGymDashboardTheme.dark(ThemeData(platform: platform)),
      ),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(padding: regions.safeArea, viewPadding: regions.safeArea),
        child: DuoLayout(
          pose: regions.pose,
          navigationRegions: regions,
          expandedLandscape: true,
          sideNavigation: true,
          child: child!,
        ),
      ),
      home: MealsTheme(
        child: NutritionWorkspace(
          user: user,
          controller: data,
          recommendations: meals,
        ),
      ),
    ),
  );
  await t.pump();
}

void main() {
  setUpAll(loadWorkoutVisualFonts);
  testWidgets(
    'Duo selection survives Meals tabs, folding and rotation, and resets only after leaving Meals',
    (t) async {
      final f = RecipeFixture();
      await mount(t, f, native.rightRegions);
      await integration.destination(t, 2);
      await recommended(t);
      expect(find.text('Select a Meal'), findsOneWidget);
      expect(find.text('Choose a meal to view its details.'), findsOneWidget);
      expect(details, findsNothing);
      expect(
        t
            .widget<Icon>(
              find.descendant(
                of: key('meal-selection-placeholder'),
                matching: find.byType(Icon),
              ),
            )
            .icon,
        Icons.restaurant_rounded,
      );
      expect(
        t
            .widgetList<MealRecommendationCard>(
              find.byType(MealRecommendationCard),
            )
            .every((c) => c.selected != true),
        isTrue,
      );
      await choose(t, 'salmon-brown-rice');
      expect(selected(t), 'salmon-brown-rice');
      for (final tab in ['Food Diary', 'My Plans', 'Recommended']) {
        await t.tap(find.widgetWithText(Tab, tab));
        await t.pumpAndSettle();
      }
      expect(selected(t), 'salmon-brown-rice');
      await mount(t, f, native.outerPortraitRegions);
      await choose(t, 'salmon-brown-rice');
      expect(selected(t), 'salmon-brown-rice');
      final route = ModalRoute.of(t.element(find.byType(MealDetailsScreen)))!;
      await unfoldWithoutBackAnimation(
        t,
        route,
        () => mount(t, f, native.rightRegions),
      );
      expect(selected(t), 'salmon-brown-rice');
      await mount(t, f, native.innerPortraitRegions);
      await t.pumpAndSettle();
      await mount(t, f, native.rightRegions);
      await t.pumpAndSettle();
      expect(selected(t), 'salmon-brown-rice');
      for (final destination in [0, 1, 3, 4]) {
        await integration.destination(t, destination);
        expect(workspace, findsNothing);
        await integration.destination(t, 2);
        await recommended(t);
        expect(find.text('Select a Meal'), findsOneWidget);
        expect(details, findsNothing);
        await choose(t, 'salmon-brown-rice');
      }
      expect(f.nutrition.writes, 0);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'Duo selection waits through loading/errors and clears only when a meal is known to be unavailable',
    (t) async {
      final source = ControlledSource();
      var data = NutritionController(
        source: source,
        accountId: source.ownerId!,
        mealPlanPreferenceStorage: MemoryScheduleStorage(),
      );
      await data.initialize();
      addTearDown(data.dispose);
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      UserProfile user(String diet) => UserProfile(
        accountId: source.ownerId,
        name: 'Test',
        email: 'test@example.test',
        fitnessGoal: 'Build Muscle',
        dietaryPreference: diet,
      );
      final local = const MealRecommendationService().recommend(
        user('No Preference'),
      );
      await host(t, data, user('No Preference'), local);
      await recommended(t);
      await choose(t, 'salmon-brown-rice');
      expect(selected(t), 'salmon-brown-rice');
      final gate = Completer<List<backend.MealOption>>();
      source.response = () => gate.future;
      await host(t, data, user('No Restrictions'), [...local]);
      await t.pump();
      expect(find.text('Loading Meals'), findsOneWidget);
      expect(find.text('Select a Meal'), findsNothing);
      gate.complete(genesisMealOptions);
      await t.pumpAndSettle();
      expect(selected(t), 'salmon-brown-rice');
      final refreshed = NutritionController(
        source: source,
        accountId: source.ownerId!,
        mealPlanPreferenceStorage: MemoryScheduleStorage(),
      );
      await refreshed.initialize();
      addTearDown(refreshed.dispose);
      await host(t, refreshed, user('No Restrictions'), [...local]);
      await recommended(t);
      expect(selected(t), 'salmon-brown-rice');
      data = refreshed;
      await data.loadLibrary();
      await t.pumpAndSettle();
      expect(selected(t), 'salmon-brown-rice');
      source.response = () async =>
          throw StateError('Isolated refresh failure');
      await host(t, data, user('No Preference'), [...local]);
      await t.pumpAndSettle();
      expect(find.text('Could Not Load Meals'), findsOneWidget);
      source.response = () async => genesisMealOptions;
      await t.tap(find.widgetWithText(TextButton, 'Retry'));
      await t.pumpAndSettle();
      expect(selected(t), 'salmon-brown-rice');
      source.response = () async => genesisMealOptions.take(3).toList();
      await host(t, data, user('No Restrictions'), [...local]);
      await t.pumpAndSettle();
      expect(details, findsNothing);
      expect(find.text('Select a Meal'), findsOneWidget);
      source.response = () async =>
          throw StateError('Isolated unavailable backend');
      await host(t, data, user('No Preference'), const []);
      await t.pumpAndSettle();
      expect(find.text('Could Not Load Meals'), findsOneWidget);
      expect(find.text('No Recommended Meals'), findsNothing);
      final retry = Completer<List<backend.MealOption>>();
      source.response = () => retry.future;
      await t.tap(find.widgetWithText(TextButton, 'Retry'));
      await t.pump();
      await t.pump();
      expect(find.text('Loading Meals'), findsOneWidget);
      retry.complete([]);
      await t.pumpAndSettle();
      expect(find.text('No Recommended Meals'), findsOneWidget);
      expect(find.text('Select a Meal'), findsNothing);
      expect(source.rows, isEmpty);
      expect(source.writes, 0);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );

  testWidgets('Android keeps automatic first recommendation selection', (
    t,
  ) async {
    final source = ControlledSource();
    final data = NutritionController(
      source: source,
      accountId: source.ownerId!,
      mealPlanPreferenceStorage: MemoryScheduleStorage(),
    );
    await data.initialize();
    addTearDown(data.dispose);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final user = UserProfile(
      accountId: source.ownerId,
      name: 'Test',
      email: 'test@example.test',
      fitnessGoal: 'Build Muscle',
    );
    final local = const MealRecommendationService().recommend(user);
    await host(t, data, user, local, platform: TargetPlatform.android);
    await recommended(t, android: true);
    expect(selected(t), local.first.id);
    expect(key('meal-selection-placeholder'), findsNothing);
    await t.pumpWidget(const SizedBox());
  });

  for (final wide in [false, true]) {
    for (final backendRecipe in [false, true]) {
      testWidgets(
        'Duo ingredient names/quantities align without changing recipes wide=$wide backend=$backendRecipe',
        (t) async {
          final meal = backendRecipe
              ? backendRecipeMeal(
                  genesisMealOptions.singleWhere(
                    (m) => m.id == 'salmon-brown-rice',
                  ),
                )
              : mealCatalog.singleWhere((m) => m.id == 'chicken-rice');
          final ingredients = [
            if (meal.sourceIngredients != null)
              for (final i in meal.sourceIngredients!)
                (name: i.name, amount: i.amount.label)
            else
              for (final i in meal.ingredients)
                (name: i.ingredient.name, amount: i.quantity.label),
          ];
          final before = jsonEncode(
            ingredients.map((i) => [i.name, i.amount]).toList(),
          );
          final regions = wide
              ? native.rightRegions
              : native.outerPortraitRegions;
          t.view.devicePixelRatio = 1;
          t.view.physicalSize = regions.size;
          addTearDown(t.view.resetPhysicalSize);
          addTearDown(t.view.resetDevicePixelRatio);
          await t.pumpWidget(
            MaterialApp(
              theme: DigiGymDashboardTheme.content(
                wide
                    ? DigiGymDashboardTheme.dark(
                        ThemeData(platform: TargetPlatform.iOS),
                      )
                    : DigiGymDashboardTheme.light(
                        ThemeData(platform: TargetPlatform.iOS),
                      ),
              ),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  padding: regions.safeArea,
                  textScaler: const TextScaler.linear(1.3),
                ),
                child: DuoLayout(
                  pose: regions.pose,
                  navigationRegions: regions,
                  expandedLandscape: wide,
                  sideNavigation: wide,
                  child: child!,
                ),
              ),
              home: MealsTheme(
                child: Scaffold(
                  body: MealDetailsContent(
                    meal: meal,
                    embedded: wide,
                    duoRecommended: true,
                  ),
                ),
              ),
            ),
          );
          await t.pumpAndSettle();
          await t.scrollUntilVisible(
            find.text(ingredients.last.name),
            150,
            scrollable: vertical(details),
          );
          await t.pumpAndSettle();
          final card = find
              .descendant(
                of: details,
                matching: find.byType(DashboardGlassCard),
              )
              .last;
          final bounds = t.getRect(card);
          for (final ingredient in ingredients) {
            final name = find.descendant(
              of: card,
              matching: find.text(ingredient.name),
            );
            final row = find
                .ancestor(of: name, matching: find.byType(Row))
                .first;
            final amount = find.descendant(
              of: row,
              matching: find.text(ingredient.amount),
            );
            expect(t.getRect(name).left, closeTo(bounds.left + 16, .01));
            expect(t.getRect(amount).right, closeTo(bounds.right - 16, .01));
            expect(
              t.getRect(name).right,
              lessThanOrEqualTo(t.getRect(amount).left - 12 + .01),
            );
          }
          expect(
            jsonEncode(ingredients.map((i) => [i.name, i.amount]).toList()),
            before,
          );
          if (backendRecipe) expect(find.text('10 ml'), findsOneWidget);
          expect(t.takeException(), isNull);
          await t.pumpWidget(const SizedBox());
        },
      );
    }
  }
}

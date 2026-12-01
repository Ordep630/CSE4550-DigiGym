import 'dart:convert';

import 'package:digigym/models/nutrition.dart';
import 'package:digigym/models/user_profile.dart';
import 'package:digigym/screens/meal_details_screen.dart';
import 'package:digigym/screens/meal_plan_editor.dart';
import 'package:digigym/screens/nutrition_workspace.dart';
import 'package:digigym/services/grocery_list_controller.dart';
import 'package:digigym/services/meal_recommendation_service.dart';
import 'package:digigym/services/nutrition_controller.dart';
import 'package:digigym/theme/digigym_dashboard_theme.dart';
import 'package:digigym/widgets/dashboard_glass_card.dart';
import 'package:digigym/widgets/duo_layout.dart';
import 'package:digigym/widgets/meal_information_card.dart';
import 'package:digigym/widgets/meal_nutrition_summary.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_313_groceries_test.dart' show GroceryMemoryStore;
import 'support/memory_nutrition_source.dart';
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

Finder k(String key) => find.byKey(ValueKey(key));
Future<void> tap(WidgetTester t, Finder target) async {
  await t.ensureVisible(target);
  await t.tap(target);
  await t.pumpAndSettle();
}

void main() {
  setUpAll(loadWorkoutVisualFonts);
  final user = UserProfile(
    name: 'UI test',
    email: 'ui@example.test',
    fitnessGoal: 'Build Muscle',
    dietaryPreference: 'No Preference',
  );
  final meals = const MealRecommendationService().recommend(user);
  final now = DateTime(2026, 11, 25, 12);

  ThemeData theme(bool dark) {
    final base = ThemeData(platform: TargetPlatform.iOS, useMaterial3: true);
    return DigiGymDashboardTheme.content(
      dark
          ? DigiGymDashboardTheme.dark(base)
          : DigiGymDashboardTheme.light(base),
    );
  }

  for (final dark in [false, true]) {
    for (final width in [240.0, 400.0]) {
      testWidgets(
        'meal macro pills wrap readable whole decimal and unknown values width=$width dark=$dark',
        (t) async {
          t.view.physicalSize = Size(width, 900);
          t.view.devicePixelRatio = 1;
          addTearDown(t.view.resetPhysicalSize);
          addTearDown(t.view.resetDevicePixelRatio);
          await t.pumpWidget(
            MaterialApp(
              theme: theme(dark),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: const TextScaler.linear(1.8)),
                child: child!,
              ),
              home: Scaffold(
                body: SingleChildScrollView(
                  child: MealInformationCard(
                    name: 'Chicken Rice Bowl with a long descriptive meal name',
                    serving: '1.5 servings · 12:00 PM',
                    calories: '885 Cal',
                    protein: MealMacroPills.amount(55.5),
                    carbs: MealMacroPills.amount(100),
                    fat: MealMacroPills.amount(null),
                  ),
                ),
              ),
            ),
          );
          await t.pumpAndSettle();
          final chips = t
              .widgetList<MealMacroChip>(find.byType(MealMacroChip))
              .toList();
          expect(chips.map((c) => c.label), ['Protein', 'Carbs', 'Fat']);
          expect(chips.map((c) => c.value), ['55.5 g', '100 g', 'Unknown']);
          expect(chips.every((c) => c.valueWeight == FontWeight.w800), isTrue);
          expect(find.text('Fat 0 g'), findsNothing);
          expect(t.takeException(), isNull);
        },
      );
    }
    testWidgets(
      'verified zero and partly unknown totals use the same pills dark=$dark',
      (t) async {
        await t.pumpWidget(
          MaterialApp(
            theme: theme(dark),
            home: const Scaffold(
              body: MealMacroPills(
                protein: '0 g',
                carbs: '41.4 g + unknown',
                fat: 'Unknown',
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(find.text('Protein 0 g'), findsOneWidget);
        expect(find.text('Carbs 41.4 g + unknown'), findsOneWidget);
        expect(find.text('Fat Unknown'), findsOneWidget);
        expect(t.takeException(), isNull);
      },
    );
  }

  Future<(NutritionController, MemoryNutritionSource, GroceryListController)>
  host(WidgetTester t) async {
    t.view.physicalSize = const Size(956, 672);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final source = MemoryNutritionSource();
    final data = NutritionController(
      source: source,
      accountId: source.ownerId!,
      clock: () => now,
      mealPlanPreferenceStorage: GroceryMemoryStore(),
    );
    final groceries = GroceryListController(accountKey: source.ownerId!);
    addTearDown(data.dispose);
    addTearDown(groceries.dispose);
    data.configureMeals(meals);
    await data.initialize();
    await t.pumpWidget(
      MaterialApp(
        theme: theme(false),
        builder: (context, child) => DuoLayout(
          pose: DuoPose.expandedLandscape,
          sideNavigation: true,
          expandedLandscape: true,
          child: child!,
        ),
        home: NutritionWorkspace(
          user: user,
          controller: data,
          recommendations: meals,
          groceries: groceries,
        ),
      ),
    );
    await t.pumpAndSettle();
    return (data, source, groceries);
  }

  testWidgets(
    'planned and separately logged diary cards share pills; confirmation preserves stable card height',
    (t) async {
      final (data, source, groceries) = await host(t);
      final first = data.scheduledMeals.first;
      final original = await source.saveFood(
        name: 'Separate lunch',
        portion: FoodTemplate.meal(meals.first).portion.copyWith(
          sourceType: 'custom',
          sourceId: 'independent-manual-food',
        ),
        consumedAt: now,
        category: 'Lunch',
        requestId: 'original',
      );
      await data.loadDay(now);
      await t.pumpAndSettle();
      final before = jsonEncode(original.toJson());
      final planned = k('scheduled-meal-${first.id}');
      await t.ensureVisible(planned);
      await t.pumpAndSettle();
      final height = t.getSize(planned).height;
      expect(
        find.descendant(of: planned, matching: find.byType(MealMacroChip)),
        findsNWidgets(3),
      );
      await tap(t, k('log-scheduled-${first.id}'));
      await tap(t, k('confirm-log-meal'));
      expect(t.getSize(planned).height, closeTo(height, 2));
      expect(find.text('Logged'), findsOneWidget);
      final logged = k('diary-entry-${original.id}');
      await t.ensureVisible(logged);
      await t.pumpAndSettle();
      expect(t.widget<MealInformationCard>(logged).name, 'Separate lunch');
      expect(
        find.descendant(of: logged, matching: find.byType(MealMacroChip)),
        findsNWidgets(3),
      );
      expect(
        jsonEncode(source.rows.firstWhere((r) => r.id == original.id).toJson()),
        before,
      );
      expect(
        data.totals!.calories,
        original.calories + portionTotals(first.portion).calories,
      );
      expect(groceries.items, isEmpty);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'right columns have independent cards and aligned plan status with no enclosing glass',
    (t) async {
      final (data, source, groceries) = await host(t);
      await tap(t, find.text('Recommended'));
      final details = find.byType(MealDetailsContent);
      expect(
        find.ancestor(of: details, matching: find.byType(DashboardGlassCard)),
        findsNothing,
      );
      expect(
        find.descendant(of: details, matching: find.byType(MealMacroChip)),
        findsNWidgets(3),
      );
      await tap(t, find.text('My Plans'));
      final editor = find.byType(MealPlanEditor);
      expect(
        find.ancestor(of: editor, matching: find.byType(DashboardGlassCard)),
        findsNothing,
      );
      expect(k('planned-nutrition-card'), findsOneWidget);
      expect(
        (t.getTopLeft(k('meal-plan-title')).dy -
                t.getTopLeft(k('meal-plan-active-status')).dy)
            .abs(),
        lessThan(6),
      );
      final day = data.viewedPlanDay(0);
      final row = data.itemsFor(0).firstWhere((i) => i.dayOfWeek == day);
      final card = k('planned-meal-${row.id}');
      await t.ensureVisible(card);
      await t.pumpAndSettle();
      expect(
        find.descendant(of: card, matching: find.byType(MealMacroChip)),
        findsNWidgets(3),
      );
      await tap(
        t,
        find.descendant(of: card, matching: find.byTooltip('Expand meal')),
      );
      expect(
        find.descendant(of: card, matching: find.byType(MealMacroChip)),
        findsNWidgets(3),
      );
      expect(data.viewedPlanDay(0), day);
      expect(source.rows, isEmpty);
      expect(groceries.items, isEmpty);
      expect(t.takeException(), isNull);
    },
  );
}

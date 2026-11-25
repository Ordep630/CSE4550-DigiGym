import 'dart:convert';

import 'package:digigym/data/meal_data.dart';
import 'package:digigym/models/nutrition.dart';
import 'package:digigym/models/user_profile.dart';
import 'package:digigym/services/grocery_list_controller.dart';
import 'package:digigym/services/nutrition_controller.dart';
import 'package:digigym/theme/digigym_dashboard_theme.dart';
import 'package:digigym/widgets/grocery_plan_actions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_313_groceries_test.dart' show GroceryMemoryStore;
import 'support/memory_nutrition_source.dart';

void main() {
  testWidgets(
    'active custom plan Generate and Update are explicit and never log or edit meals',
    (t) async {
      final source = MemoryNutritionSource();
      final storage = GroceryMemoryStore();
      final nutrition = NutritionController(
        source: source,
        accountId: source.ownerId!,
        mealPlanPreferenceStorage: storage,
      );
      final grocery = GroceryListController(
        accountKey: source.ownerId!,
        storage: storage,
      );
      addTearDown(nutrition.dispose);
      addTearDown(grocery.dispose);
      final plan = await source.createPlan('Seven-day test plan');
      final second = await source.createPlan('Other plan');
      await source.savePlanItem(
        planId: plan.id!,
        day: 0,
        category: 'Lunch',
        name: mealCatalog.first.name,
        portion: FoodTemplate.meal(mealCatalog.first).portion,
      );
      await source.savePlanItem(
        planId: plan.id!,
        day: 6,
        category: 'Dinner',
        name: 'Unknown ingredients',
        portion: FoodTemplate.meal(mealCatalog.first).portion
            .copyWith(sourceType: 'custom'),
      );
      await nutrition.initialize();
      await nutrition.mealPlanPreference.initialize();
      await grocery.initialize();
      await nutrition.useMealPlan(plan.id!);
      final before = jsonEncode(
        (await source.planItems(plan.id!)).map((i) => i.toJson()).toList(),
      );
      await t.pumpWidget(
        MaterialApp(
          theme: DigiGymDashboardTheme.light(ThemeData()),
          home: Scaffold(
            body: GroceryPlanActions(
              controller: grocery,
              refined: true,
              nutrition: nutrition,
              user: UserProfile(
                accountId: source.ownerId,
                name: 'Test',
                email: 'test@example.test',
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(grocery.items, isEmpty);
      expect(find.text('Generate Ingredients'), findsOneWidget);
      await t.tap(find.text('Generate Ingredients'));
      await t.pumpAndSettle();
      expect(grocery.items, isEmpty);
      expect(find.textContaining('1 planned meals'), findsOneWidget);
      await t.tap(find.text('Cancel'));
      await t.pumpAndSettle();
      expect(grocery.items, isEmpty);
      await t.tap(find.text('Generate Ingredients'));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('grocery-confirm-update')));
      await t.pumpAndSettle();
      expect(grocery.items, isNotEmpty);
      expect(find.textContaining('1 meals skipped'), findsOneWidget);
      final manual = grocery.addCustom('Keep my unrelated item');
      final first = grocery.items.firstWhere((i) => !i.custom);
      grocery.setPurchased(first.id, true);
      await t.pumpAndSettle();
      final count = grocery.items.length;
      await nutrition.useMealPlan(second.id!);
      await t.pumpAndSettle();
      expect(grocery.items.length, count);
      await t.tap(find.text('Update Ingredients'));
      await t.pumpAndSettle();
      expect(
        find.textContaining('Suggestions no longer needed'),
        findsOneWidget,
      );
      await t.tap(find.text('Cancel'));
      await t.pumpAndSettle();
      expect(grocery.items.length, count);
      await nutrition.useMealPlan(plan.id!);
      await t.pumpAndSettle();
      expect(find.text('Update Ingredients'), findsNothing);
      expect(
        find.byKey(const ValueKey('grocery-confirm-update')),
        findsNothing,
      );
      expect(grocery.items.length, count);
      expect(grocery.items.any((i) => i.id == manual.id), isTrue);
      expect(
        grocery.items.singleWhere((i) => i.id == first.id).purchased,
        isTrue,
      );
      expect(source.rows, isEmpty);
      expect(source.writes, 0);
      expect(
        jsonEncode(
          (await source.planItems(plan.id!)).map((i) => i.toJson()).toList(),
        ),
        before,
      );
      expect(nutrition.activeMealPlanId, plan.id);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'no active plan offers honest recommended options and wrong account plan is not read',
    (t) async {
      final source = MemoryNutritionSource();
      final storage = GroceryMemoryStore();
      final data = NutritionController(
        source: source,
        accountId: source.ownerId!,
        mealPlanPreferenceStorage: storage,
      );
      final grocery = GroceryListController(accountKey: 'other-owner');
      addTearDown(data.dispose);
      addTearDown(grocery.dispose);
      final plan = await source.createPlan('Private other account plan');
      await data.initialize();
      await data.mealPlanPreference.initialize();
      await data.useMealPlan(plan.id!);
      await t.pumpWidget(
        MaterialApp(
          theme: DigiGymDashboardTheme.light(ThemeData()),
          home: Scaffold(
            body: GroceryPlanActions(
              controller: grocery,
              refined: true,
              nutrition: data,
              user: UserProfile(name: 'Test', email: 'test@example.test'),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.textContaining('Private other account plan'), findsNothing);
      expect(find.text('Generate Ingredients'), findsOneWidget);
      expect(grocery.items, isEmpty);
      await t.tap(find.text('Generate Ingredients'));
      await t.pumpAndSettle();
      expect(
        find.textContaining('Add meal ingredients to your shopping list?'),
        findsOneWidget,
      );
      await t.tap(find.byKey(const ValueKey('grocery-confirm-update')));
      await t.pumpAndSettle();
      expect(grocery.sourceId, 'recommended');
      expect(grocery.items, isNotEmpty);
      expect(source.rows, isEmpty);
      expect(t.takeException(), isNull);
    },
  );
}

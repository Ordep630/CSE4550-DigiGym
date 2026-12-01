import 'dart:convert';

import 'package:digigym/data/meal_data.dart';
import 'package:digigym/models/nutrition.dart';
import 'package:digigym/screens/food_entry_editor.dart';
import 'package:digigym/screens/meal_plan_editor.dart';
import 'package:digigym/services/backend_meal_recommendations.dart';
import 'package:digigym/theme/digigym_dashboard_theme.dart';
import 'package:digigym/theme/meals_theme.dart';
import 'package:digigym/widgets/meal_information_card.dart';
import 'package:digigym/widgets/meal_nutrition_summary.dart';
import 'package:digigym/widgets/workout_glass_card.dart';
import 'package:digigym_backend_client/digigym_backend_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_diary_logged_card_layout_test.dart' as diary;
import 'duo_nutrition_summary_cards_test.dart' as summaries;
import 'support/genesis_meal_options.dart';
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

Finder key(String value) => find.byKey(ValueKey(value));
Finder meal(MealPlanItem item) => key('planned-meal-${item.id}');
Finder category(String value) => key('plan-category-$value');
Finder get plan => find.byType(MealPlanEditor);

Future<void> tap(WidgetTester t, Finder target) async {
  await summaries.show(t, target);
  expect(target.hitTestable(), findsOneWidget);
  await t.tap(target);
  await t.pumpAndSettle();
}

Future<List<MealPlanItem>> recipes(diary.DiaryFixture f) async {
  final chicken = mealCatalog.singleWhere((m) => m.id == 'chicken-rice');
  final salmon = backendRecipeMeal(
    genesisMealOptions.singleWhere((m) => m.id == 'salmon-brown-rice'),
  );
  final burrito = mealCatalog.singleWhere((m) => m.id == 'bean-burrito');
  await f.data.mealRecipes.initialize();
  final frozen = await f.data.mealRecipes.save(
    salmon.name,
    FoodTemplate.meal(salmon).portion,
    salmon.sourceIngredients!,
  );
  final foods = [
    (
      name: chicken.name,
      portion: FoodTemplate.meal(chicken).portion.copyWith(quantity: 2),
    ),
    (name: salmon.name, portion: frozen.portion),
    (name: burrito.name, portion: FoodTemplate.meal(burrito).portion),
  ];
  final result = <MealPlanItem>[];
  for (var i = 0; i < foods.length; i++) {
    result.add(
      await f.source.savePlanItem(
        id: f.items[i].id,
        planId: f.plan.id!,
        day: f.now.weekday,
        category: f.items[i].mealCategory,
        name: foods[i].name,
        portion: foods[i].portion,
      ),
    );
  }
  return result;
}

void headerAlignment(WidgetTester t, String name, String calories) {
  final card = category(name);
  final heading = find.descendant(of: card, matching: find.text(name));
  final total = find.descendant(of: card, matching: find.text(calories));
  final bounds = t.getRect(card);
  expect(t.getRect(heading).left, closeTo(bounds.left + 16, .01));
  final paragraph = t.renderObject<RenderParagraph>(total);
  final boxes = paragraph.getBoxesForSelection(
    TextSelection(baseOffset: 0, extentOffset: calories.length),
  );
  final right = paragraph.localToGlobal(Offset(boxes.last.right, 0)).dx;
  expect(right, closeTo(bounds.right - 16, .01));
}

void contentStyle(WidgetTester t, MealPlanItem item) {
  final widget = t.widget<MealInformationCard>(meal(item));
  expect(widget.contentOnly, isTrue);
  expect(widget.compactSpacing, isTrue);
  expect(widget.footer, isNull);
  final title = find.descendant(of: meal(item), matching: find.text(item.name));
  expect(t.widget<Text>(title).style!.fontWeight, FontWeight.w600);
  expect(
    t.widget<Text>(title).style!.fontFamily,
    DigiGymDashboardTheme.textFont,
  );
  final chips = find.descendant(
    of: meal(item),
    matching: find.byType(MealMacroChip),
  );
  expect(chips, findsNWidgets(3));
  for (final entry in chips.evaluate()) {
    final chip = entry.widget as MealMacroChip;
    expect(chip.labelWeight, FontWeight.w400);
    expect(chip.valueWeight, FontWeight.w600);
    final bounds = t.getRect(find.byWidget(chip));
    expect(
      bounds.right,
      lessThanOrEqualTo(t.getRect(meal(item)).right - 16 + .01),
    );
  }
  final pencil = key('edit-planned-meal-${item.id}');
  final chevron = key('expand-planned-meal-${item.id}');
  expect(t.getCenter(pencil).dy, closeTo(t.getCenter(chevron).dy, .01));
  expect(t.getRect(pencil).right, closeTo(t.getRect(chevron).left, .01));
  expect(t.getSize(pencil).width, greaterThanOrEqualTo(44));
  expect(t.getSize(chevron).height, greaterThanOrEqualTo(44));
  expect(
    t.widget<IconButton>(pencil).color,
    MealsTheme.actionColor(t.element(pencil)),
  );
}

void main() {
  setUpAll(loadWorkoutVisualFonts);
  for (final wide in [false, true]) {
    testWidgets(
      'Duo unified custom categories preserve recipes and independent actions wide=$wide',
      (t) async {
        final f = diary.DiaryFixture();
        await f.initialize();
        addTearDown(f.data.dispose);
        final items = await recipes(f);
        final first = items[0], second = items[1], single = items[2];
        await f.source.addFoodEntry('Keep logged intake', 95, f.now);
        await f.data.loadDay(f.data.date);
        final history = jsonEncode(
          f.source.rows.map((r) => r.toJson()).toList(),
        );
        final ingredients = jsonEncode([
          for (final item in items)
            f.data
                .recipeIngredients(item.portion)
                .map((i) => i.toJson())
                .toList(),
        ]);
        final savedPlan = f.plan.toJson();
        await summaries.openPlan(t, f, wide: wide, dark: wide);
        await summaries.show(t, category('Breakfast'));
        headerAlignment(t, 'Breakfast', '1,700 Cal planned');
        expect(
          find.descendant(
            of: category('Breakfast'),
            matching: find.text('1,700 Cal planned'),
          ),
          findsOneWidget,
        );
        expect(
          t.widget<WorkoutGlassCard>(category('Breakfast')).padding,
          EdgeInsets.zero,
        );
        expect(
          find.descendant(
            of: category('Breakfast'),
            matching: find.byType(WorkoutGlassCard),
          ),
          findsNothing,
        );
        expect(
          find.descendant(
            of: category('Breakfast'),
            matching: find.byType(MealInformationCard),
          ),
          findsNWidgets(2),
        );
        final lines = find.descendant(
          of: category('Breakfast'),
          matching: find.byType(Divider),
        );
        expect(lines, findsNWidgets(2));
        expect(t.widget<Divider>(lines.last).height, 1);
        expect(
          t.getRect(meal(second)).top - t.getRect(meal(first)).bottom,
          closeTo(1, .01),
        );
        contentStyle(t, first);
        contentStyle(t, second);
        final closed = t.getSize(meal(first));
        final singleSize = t.getSize(meal(single));
        final closedCategory = t.getSize(category('Breakfast'));
        await tap(t, key('expand-planned-meal-${first.id}'));
        expect(f.data.expandedMealItems, contains(first.id));
        expect(t.getSize(meal(first)).height, greaterThan(closed.height));
        final title = find.descendant(
          of: meal(first),
          matching: find.text(first.name),
        );
        expect(
          t.widget<Text>(title).style!.color,
          MealsTheme.actionColor(t.element(title)),
        );
        expect(
          find.descendant(
            of: meal(first),
            matching: find.text('Ingredients · per serving'),
          ),
          findsOneWidget,
        );
        final rice = find.descendant(
          of: meal(first),
          matching: find.text('Rice (cooked)'),
        );
        final riceAmount = find.descendant(
          of: meal(first),
          matching: find.text('7.1 oz'),
        );
        expect(riceAmount, findsOneWidget);
        expect(
          t.getRect(rice).left,
          closeTo(t.getRect(meal(first)).left + 16, .01),
        );
        expect(
          t.getRect(riceAmount).right,
          closeTo(t.getRect(meal(first)).right - 16, .01),
        );
        expect(t.getRect(rice).right, lessThan(t.getRect(riceAmount).left));
        expect(
          find.descendant(
            of: meal(first),
            matching: find.widgetWithText(TextButton, 'Edit / Replace'),
          ),
          findsNothing,
        );
        expect(
          find.descendant(
            of: meal(first),
            matching: find.text('Edit Ingredients'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(of: meal(first), matching: find.text('Remove')),
          findsOneWidget,
        );
        await tap(t, key('edit-planned-meal-${first.id}'));
        expect(find.text('Edit Planned Meal'), findsOneWidget);
        await t.tap(find.text('Cancel'));
        await t.pumpAndSettle();
        expect(f.data.expandedMealItems, contains(first.id));
        await tap(t, key('expand-planned-meal-${first.id}'));
        expect(f.data.expandedMealItems, isNot(contains(first.id)));
        expect(t.getSize(meal(first)), closed);
        expect(t.getSize(category('Breakfast')), closedCategory);
        expect(t.getSize(meal(single)), singleSize);
        await tap(t, key('edit-planned-meal-${first.id}'));
        await t.enterText(key('schedule-servings'), '1.5');
        await t.pumpAndSettle();
        await t.tap(key('save-scheduled-meal'));
        await t.pumpAndSettle();
        final updated = (await f.source.planItems(f.plan.id!))
            .singleWhere((i) => i.id == first.id);
        expect(updated.portion.quantity, 1.5);
        expect(
          updated.portion.referenceCalories,
          first.portion.referenceCalories,
        );
        expect(f.data.expandedMealItems, isNot(contains(first.id)));
        expect(
          find.descendant(
            of: category('Breakfast'),
            matching: find.text('1,405 Cal planned'),
          ),
          findsOneWidget,
        );
        await tap(t, key('expand-planned-meal-${first.id}'));
        await tap(t, key('edit-meal-ingredients-${first.id}'));
        expect(
          t.widget<FoodEntryEditor>(find.byType(FoodEntryEditor)).planItem!.id,
          first.id,
        );
        await t.pageBack();
        await t.pumpAndSettle();
        await tap(t, key('expand-planned-meal-${second.id}'));
        expect(
          find.descendant(of: meal(second), matching: find.text('10 ml')),
          findsOneWidget,
        );
        expect(
          jsonEncode([
            for (final item in items)
              f.data
                  .recipeIngredients(item.portion)
                  .map((i) => i.toJson())
                  .toList(),
          ]),
          ingredients,
        );
        await tap(
          t,
          find.descendant(of: meal(second), matching: find.text('Remove')),
        );
        expect(find.text('Remove planned meal?'), findsOneWidget);
        await t.tap(find.widgetWithText(FilledButton, 'Delete'));
        await t.pumpAndSettle();
        expect(meal(second), findsNothing);
        expect(
          (await f.source.planItems(f.plan.id!)).map((i) => i.id),
          unorderedEquals([first.id, single.id]),
        );
        expect(
          jsonEncode(f.source.rows.map((r) => r.toJson()).toList()),
          history,
        );
        expect(f.data.todayTotals!.calories, 95);
        expect(f.data.activeMealPlanId, f.plan.id);
        expect(f.source.savedPlans.single.toJson(), savedPlan);
        await summaries.show(t, category('Lunch'));
        headerAlignment(t, 'Lunch', '0 Cal planned');
        expect(
          find.descendant(
            of: category('Lunch'),
            matching: find.text('No meals planned.'),
          ),
          findsOneWidget,
        );
        expect(t.getSize(category('Lunch')).height, lessThan(120));
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );

    testWidgets(
      'Duo built-in plan keeps read-only unified meal cards wide=$wide',
      (t) async {
        final f = diary.DiaryFixture();
        await f.initialize();
        addTearDown(f.data.dispose);
        await summaries.openPlan(t, f, wide: wide, builtIn: true, dark: !wide);
        final before = jsonEncode(
          f.data.itemsFor(0).map((i) => i.toJson()).toList(),
        );
        final item = f.data
            .itemsFor(0)
            .firstWhere(
              (i) => i.dayOfWeek == 1 && i.mealCategory == 'Breakfast',
            );
        await summaries.show(t, meal(item));
        expect(category('Breakfast'), findsOneWidget);
        expect(key('edit-planned-meal-${item.id}'), findsNothing);
        expect(key('add-planned-meal'), findsNothing);
        await tap(t, key('expand-planned-meal-${item.id}'));
        expect(
          find.descendant(
            of: meal(item),
            matching: find.text('Ingredients · per serving'),
          ),
          findsOneWidget,
        );
        expect(find.text('Edit Ingredients'), findsNothing);
        expect(find.text('Remove'), findsNothing);
        await tap(t, key('meal-expand-all'));
        expect(
          f.data.expandedMealItems,
          containsAll(
            f.data.itemsFor(0).where((i) => i.dayOfWeek == 1).map((i) => i.id),
          ),
        );
        expect(
          jsonEncode(f.data.itemsFor(0).map((i) => i.toJson()).toList()),
          before,
        );
        expect(f.source.rows, isEmpty);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );
  }

  testWidgets(
    'Android uses unified plan categories and independent edit and ingredient controls',
    (t) async {
      final f = diary.DiaryFixture();
      await f.initialize();
      addTearDown(f.data.dispose);
      await recipes(f);
      await summaries.openPlan(
        t,
        f,
        wide: false,
        platform: TargetPlatform.android,
      );
      expect(category('Breakfast'), findsOneWidget);
      final item = f.data.itemsFor(f.plan.id!).first;
      await summaries.show(t, meal(item));
      final widget = t.widget<MealInformationCard>(meal(item));
      expect(widget.contentOnly, isTrue);
      expect(widget.compactSpacing, isTrue);
      expect(key('edit-planned-meal-${item.id}'), findsOneWidget);
      await tap(
        t,
        find.descendant(
          of: meal(item),
          matching: find.byTooltip('Expand meal'),
        ),
      );
      expect(
        find.descendant(
          of: meal(item),
          matching: find.text('Ingredients · per serving'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: meal(item), matching: find.text('Edit / Replace')),
        findsNothing,
      );
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );
}

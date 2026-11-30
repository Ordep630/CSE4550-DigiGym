import 'dart:convert';
import 'dart:math' as math;

import 'package:digigym/screens/food_entry_editor.dart';
import 'package:digigym/screens/meal_plan_editor.dart';
import 'package:digigym/theme/digigym_dashboard_theme.dart';
import 'package:digigym/widgets/meal_nutrition_summary.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_diary_logged_card_layout_test.dart' as diary;
import 'duo_nutrition_summary_cards_test.dart' as summaries;
import 'duo_plan_meal_inline_editor_test.dart' show tap;
import 'duo_food_entry_editor_test.dart' as editing;
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

Finder key(String value) => find.byKey(ValueKey(value));
Finder get editor => find.byType(FoodEntryEditor);
Future<void> reveal(WidgetTester t, Finder target) => editing.show(t, target);

void nutritionStyle(WidgetTester t, {required bool known}) {
  final summary = t.widget<MealNutritionValues>(key('portion-preview'));
  expect(summary.calories, known ? 630 : null);
  expect(summary.protein, known ? '25 g' : 'Unknown');
  expect(summary.carbs, 'Unknown');
  expect(summary.fat, known ? '10.5 g' : 'Unknown');
  final values = key('portion-preview');
  final text = t.widget<Text>(
    find.descendant(of: values, matching: find.byType(Text)).first,
  );
  final spans = (text.textSpan! as TextSpan).children!.cast<TextSpan>();
  for (final span in spans) {
    expect(span.style!.fontWeight, FontWeight.w600);
    expect(span.style!.fontFamily, DigiGymDashboardTheme.textFont);
  }
  if (known) {
    expect(
      spans.first.style!.fontSize,
      greaterThan(spans.last.style!.fontSize!),
    );
  }
  final chips = find.descendant(
    of: values,
    matching: find.byType(MealMacroChip),
  );
  expect(chips, findsNWidgets(3));
  for (final e in chips.evaluate()) {
    final chip = e.widget as MealMacroChip;
    expect(chip.labelWeight, FontWeight.w400);
    expect(chip.valueWeight, FontWeight.w600);
  }
}

void bottomPadding(WidgetTester t) {
  final scroll = t.widget<ListView>(key('food-editor-scroll'));
  final media = MediaQuery.of(t.element(editor));
  final clearance = math.max(
    media.viewPadding.bottom,
    math.max(media.padding.bottom, media.systemGestureInsets.bottom),
  );
  expect((scroll.padding as EdgeInsets).bottom, 20 + clearance);
  expect(scroll.primary, isFalse);
}

void main() {
  setUpAll(loadWorkoutVisualFonts);
  for (final wide in [false, true]) {
    for (final dark in [false, true]) {
      testWidgets(
        'Duo Plan Meal reuses portion card, outlined ingredient action and safe scrolling wide=$wide dark=$dark',
        (t) async {
          final f = diary.DiaryFixture();
          await f.initialize();
          addTearDown(f.data.dispose);
          addTearDown(t.view.resetViewInsets);
          await summaries.openPlan(t, f, wide: wide, dark: dark);
          final left = key('meal-plan-select-${f.plan.id}');
          final leftBounds = wide ? t.getRect(left) : null;
          final count = (await f.source.planItems(f.plan.id!)).length;
          final history = jsonEncode(
            f.source.rows.map((r) => r.toJson()).toList(),
          );
          await summaries.show(t, key('add-planned-meal'));
          await tap(t, key('add-planned-meal'));
          await tap(t, key('schedule-custom-meal'));
          expect(editor, findsOneWidget);
          final back = find.descendant(
            of: editor,
            matching: find.byType(BackButton),
          );
          expect(back, wide ? findsNothing : findsOneWidget);
          if (wide) {
            final header = t.getRect(key('duo-food-editor-header'));
            expect(header.top, closeTo(t.getRect(editor).top + 16, .01));
            expect(
              header.height,
              greaterThanOrEqualTo(kMinInteractiveDimension),
            );
            expect(
              t.getRect(find.text('Plan Meal')).left,
              closeTo(header.left, .01),
            );
            expect(
              t.getRect(find.text('Plan Meal')).center.dy,
              closeTo(header.center.dy, .01),
            );
            expect(find.widgetWithText(TextButton, 'Cancel'), findsOneWidget);
            expect(t.getRect(left), leftBounds);
          }
          await reveal(t, key('portion-preview'));
          nutritionStyle(t, known: false);
          bottomPadding(t);
          await reveal(t, key('add-recipe-ingredient'));
          final add = key('add-recipe-ingredient');
          expect(t.widget(add), isA<OutlinedButton>());
          final surface = t.widget<Material>(
            find.descendant(of: add, matching: find.byType(Material)).first,
          );
          expect(surface.color?.a ?? 0, 0);
          expect(surface.shape, isA<StadiumBorder>());
          final icon = find.descendant(
            of: add,
            matching: find.byIcon(Icons.add),
          );
          expect(
            IconTheme.of(t.element(icon)).color,
            Theme.of(t.element(add)).colorScheme.primary,
          );
          await tap(t, add);
          expect(key('recipe-ingredient-name'), findsOneWidget);
          await t.enterText(key('recipe-ingredient-name'), 'UI ingredient');
          await t.enterText(key('recipe-ingredient-quantity'), '20');
          await tap(t, key('save-recipe-ingredient'));
          await reveal(t, key('food-name'));
          await t.enterText(key('food-name'), 'Plan UI meal');
          await reveal(t, key('food-quantity'));
          await t.enterText(key('food-quantity'), '2');
          await reveal(t, find.text('Nutrition details (optional)'));
          await tap(t, find.text('Nutrition details (optional)'));
          await reveal(t, key('food-reference-calories'));
          await t.enterText(key('food-reference-calories'), '315');
          await reveal(t, key('food-protein'));
          await t.enterText(key('food-protein'), '12.5');
          await reveal(t, key('food-fat'));
          await t.enterText(key('food-fat'), '5.25');
          await reveal(t, key('portion-preview'));
          nutritionStyle(t, known: true);
          t.view.viewInsets = const FakeViewPadding(bottom: 200);
          await t.pumpAndSettle();
          await reveal(t, key('save-food'));
          expect(key('save-food').hitTestable(), findsOneWidget);
          expect(
            t.getRect(key('save-food')).bottom,
            lessThanOrEqualTo(t.view.physicalSize.height - 200),
          );
          bottomPadding(t);
          t.view.resetViewInsets();
          await t.pumpAndSettle();
          await reveal(t, key('save-food'));
          await tap(t, key('save-food'));
          expect(editor, findsNothing);
          expect(find.byType(MealPlanEditor), findsOneWidget);
          final items = await f.source.planItems(f.plan.id!);
          expect(items, hasLength(count + 1));
          final saved = items.singleWhere((i) => i.name == 'Plan UI meal');
          expect(saved.portion.quantity, 2);
          expect(saved.portion.referenceCalories, 315);
          expect(saved.portion.referenceProtein, 12.5);
          expect(saved.portion.referenceCarbs, isNull);
          final recipe = f.data.mealRecipes.find(saved.portion.sourceId)!;
          expect(recipe.ingredients.single.name, 'UI ingredient');
          expect(recipe.ingredients.single.amount.value, 20);
          expect(
            jsonEncode(f.source.rows.map((r) => r.toJson()).toList()),
            history,
          );
          if (wide) expect(t.getRect(left), leftBounds);
          expect(t.takeException(), isNull);
          await t.pumpWidget(const SizedBox());
        },
      );
    }
  }
  testWidgets(
    'Android retains its existing Plan Meal text, action and navigation',
    (t) async {
      final f = diary.DiaryFixture();
      await f.initialize();
      addTearDown(f.data.dispose);
      await summaries.openPlan(
        t,
        f,
        wide: true,
        platform: TargetPlatform.android,
      );
      await summaries.show(t, key('add-planned-meal'));
      await tap(t, key('add-planned-meal'));
      await tap(t, key('schedule-custom-meal'));
      await reveal(t, key('portion-preview'));
      expect(t.widget(key('portion-preview')), isA<Text>());
      expect(find.byType(MealNutritionValues), findsNothing);
      await reveal(t, key('add-recipe-ingredient'));
      expect(t.widget(key('add-recipe-ingredient')), isA<TextButton>());
      expect(
        find.descendant(of: editor, matching: find.byType(BackButton)),
        findsOneWidget,
      );
      expect(key('duo-food-editor-header'), findsNothing);
      expect(key('food-editor-scroll'), findsNothing);
      await t.pageBack();
      await t.pumpAndSettle();
      expect(editor, findsNothing);
      expect(f.data.mealRecipes.recipes, isEmpty);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );
}

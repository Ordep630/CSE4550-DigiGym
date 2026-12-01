import 'package:digigym/models/nutrition.dart';
import 'package:digigym/models/meal_recipe.dart' show unknownMealNutrition;
import 'package:digigym/screens/food_entry_editor.dart';
import 'package:digigym/screens/meal_plan_editor.dart';
import 'package:digigym/screens/nutrition_workspace.dart';
import 'package:digigym/theme/digigym_dashboard_theme.dart';
import 'package:digigym/widgets/meal_nutrition_summary.dart';
import 'package:digigym/widgets/workout_glass_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_diary_logged_card_layout_test.dart' as diary;
import 'recommended_workout_routines_widgets_test.dart'
    show revealAndTap, verticalIn;
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

Finder key(String value) => find.byKey(ValueKey(value));
Finder get card => key('planned-nutrition-card');
Finder get editor => find.byType(MealPlanEditor);
Finder get values =>
    find.descendant(of: card, matching: find.byType(MealNutritionValues));

Future<void> show(WidgetTester t, Finder target) async {
  final scroll = verticalIn(editor);
  t.state<ScrollableState>(scroll).position.jumpTo(0);
  await t.pumpAndSettle();
  if (target.evaluate().isEmpty) {
    await t.scrollUntilVisible(target, 160, scrollable: scroll);
  }
  await t
      .state<ScrollableState>(scroll)
      .position
      .ensureVisible(t.renderObject(target));
  await t.pumpAndSettle();
}

Future<void> openPlan(
  WidgetTester t,
  diary.DiaryFixture f, {
  required bool wide,
  bool builtIn = false,
  bool dark = false,
  TargetPlatform platform = TargetPlatform.iOS,
}) async {
  await diary.host(
    t,
    f,
    wide: wide,
    dark: dark,
    scale: 1.3,
    platform: platform,
  );
  if (!wide) {
    await t.pageBack();
    await t.pumpAndSettle();
  }
  await t.tap(find.widgetWithText(Tab, 'My Plans'));
  await t.pumpAndSettle();
  await revealAndTap(
    t,
    key(builtIn ? 'recommended-meal-plan' : 'meal-plan-select-${f.plan.id}'),
    verticalIn(find.byType(NutritionWorkspace)),
  );
  await show(t, card);
}

void typography(WidgetTester t, Finder summary, Finder glass) {
  final widget = t.widget<MealNutritionValues>(summary);
  final calorieText = find
      .descendant(of: summary, matching: find.byType(Text))
      .first;
  final spans = (t.widget<Text>(calorieText).textSpan! as TextSpan).children!
      .cast<TextSpan>()
      .toList();
  expect(spans.first.style!.fontWeight, FontWeight.w600);
  expect(spans.first.style!.fontFamily, DigiGymDashboardTheme.textFont);
  if (widget.calories != null) {
    expect(spans.last.text, ' Cal');
    expect(spans.last.style!.fontWeight, FontWeight.w600);
    expect(
      spans.first.style!.fontSize,
      greaterThan(spans.last.style!.fontSize!),
    );
  }
  final chips = find.descendant(
    of: summary,
    matching: find.byType(MealMacroChip),
  );
  expect(chips, findsNWidgets(3));
  for (final chip in chips.evaluate()) {
    final pill = chip.widget as MealMacroChip;
    expect(pill.labelWeight, FontWeight.w400);
    expect(pill.valueWeight, FontWeight.w600);
    final bounds = t.getRect(find.byWidget(pill));
    expect(bounds.left, greaterThanOrEqualTo(t.getRect(glass).left));
    expect(bounds.right, lessThanOrEqualTo(t.getRect(glass).right));
  }
  expect(t.getRect(calorieText).bottom, lessThan(t.getRect(chips.first).top));
}

void main() {
  setUpAll(loadWorkoutVisualFonts);
  for (final wide in [false, true]) {
    for (final builtIn in [false, true]) {
      testWidgets(
        'Duo plan summary uses scheduled totals and shared semibold styles wide=$wide builtIn=$builtIn',
        (t) async {
          final f = diary.DiaryFixture();
          await f.initialize();
          addTearDown(f.data.dispose);
          final plans = f.source.savedPlans.map((p) => p.toJson()).toList();
          await openPlan(t, f, wide: wide, builtIn: builtIn, dark: !builtIn);
          final plan = t.widget<MealPlanEditor>(editor).plan;
          final totals = DailyNutrition.planned(
            f.data.itemsFor(plan.id!).where((i) => i.dayOfWeek == 1),
          );
          expect(
            find.descendant(of: card, matching: find.text('Planned Nutrition')),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: card,
              matching: find.text(
                'Scheduled for the selected day, not logged intake.',
              ),
            ),
            findsOneWidget,
          );
          final summary = t.widget<MealNutritionValues>(values);
          expect(summary.calories, totals.calories);
          expect(summary.protein, totals.protein.label);
          expect(summary.carbs, totals.carbs.label);
          expect(summary.fat, totals.fat.label);
          expect(
            t.widget<WorkoutGlassCard>(card).padding,
            const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          );
          typography(t, values, card);
          expect(
            t.getRect(card).right,
            lessThanOrEqualTo(t.view.physicalSize.width - 84),
          );
          await show(t, key('plan-day-2'));
          await t.tap(key('plan-day-2'));
          await t.pumpAndSettle();
          await show(t, card);
          expect(f.data.viewedPlanDay(plan.id!), 2);
          final tomorrow = DailyNutrition.planned(
            f.data.itemsFor(plan.id!).where((i) => i.dayOfWeek == 2),
          );
          expect(
            t.widget<MealNutritionValues>(values).calories,
            tomorrow.calories,
          );
          if (!builtIn) {
            expect(t.widget<MealNutritionValues>(values).calories, 0);
          }
          expect(f.source.rows, isEmpty);
          expect(f.data.todayTotals!.calories, 0);
          expect(f.data.activeMealPlanId, f.plan.id);
          expect(f.source.savedPlans.map((p) => p.toJson()).toList(), plans);
          expect(t.takeException(), isNull);
          await t.pumpWidget(const SizedBox());
        },
      );
    }
  }

  testWidgets(
    'Duo planned summary preserves unknown and partially known nutrition',
    (t) async {
      final f = diary.DiaryFixture();
      await f.initialize();
      addTearDown(f.data.dispose);
      await f.source.savePlanItem(
        planId: f.plan.id!,
        day: 3,
        category: 'Lunch',
        name: 'Unknown nutrition',
        portion: f.items.first.portion.copyWith(
          referenceCalories: 0,
          description: unknownMealNutrition,
          referenceProtein: null,
          referenceCarbs: null,
          referenceFat: null,
        ),
      );
      await openPlan(t, f, wide: false);
      await show(t, key('plan-day-3'));
      await t.tap(key('plan-day-3'));
      await t.pumpAndSettle();
      await show(t, card);
      expect(t.widget<MealNutritionValues>(values).calories, isNull);
      expect(
        find.descendant(of: card, matching: find.text('Calories unknown')),
        findsOneWidget,
      );
      await f.source.savePlanItem(
        planId: f.plan.id!,
        day: 3,
        category: 'Breakfast',
        name: 'Known nutrition',
        portion: f.items.first.portion,
      );
      await f.data.loadItems(f.plan.id!);
      await t.pumpAndSettle();
      await show(t, card);
      final partial = t.widget<MealNutritionValues>(values);
      expect(partial.calories, 420);
      expect(partial.additionalUnknownCalories, isTrue);
      expect(
        find.descendant(of: card, matching: find.text('+ unknown calories')),
        findsOneWidget,
      );
      expect(f.source.rows, isEmpty);
      expect(f.data.todayTotals!.calories, 0);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'Android uses approved planned and edit-food calorie and macro summaries',
    (t) async {
      final f = diary.DiaryFixture();
      await f.initialize();
      addTearDown(f.data.dispose);
      await openPlan(t, f, wide: false, platform: TargetPlatform.android);
      expect(values, findsOneWidget);
      expect(find.text('Planned Nutrition'), findsOneWidget);
      expect(find.text('1,260 planned Cal'), findsNothing);
      final row = await f.source.saveFood(
        name: 'Android food',
        portion: f.items.first.portion,
        consumedAt: f.now,
        category: 'Lunch',
        requestId: 'android-summary',
      );
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(
        MaterialApp(
          theme: ThemeData(platform: TargetPlatform.android),
          home: FoodEntryEditor(controller: f.data, entry: row),
        ),
      );
      await t.pumpAndSettle();
      expect(find.byType(MealNutritionValues), findsOneWidget);
      expect(find.text('Nutrition for this portion'), findsOneWidget);
      expect(
        t
            .widget<MealNutritionValues>(find.byType(MealNutritionValues))
            .calories,
        420,
      );
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );
}

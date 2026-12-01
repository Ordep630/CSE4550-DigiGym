import 'dart:convert';

import 'package:digigym/screens/food_entry_editor.dart';
import 'package:digigym/screens/meal_plan_editor.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_diary_logged_card_layout_test.dart' as diary;
import 'duo_nutrition_summary_cards_test.dart' as summaries;
import 'recommended_workout_routines_widgets_test.dart' show verticalIn;
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

Finder key(String value) => find.byKey(ValueKey(value));
Finder get editor => find.byType(FoodEntryEditor);

Future<void> reveal(WidgetTester t, Finder target) async {
  final scroll = verticalIn(editor);
  if (target.evaluate().isEmpty) {
    await t.scrollUntilVisible(target, 140, scrollable: scroll);
  }
  await t
      .state<ScrollableState>(scroll)
      .position
      .ensureVisible(t.renderObject(target));
  await t.pumpAndSettle();
}

Future<void> tap(WidgetTester t, Finder target) async {
  expect(target.hitTestable(), findsOneWidget);
  await t.tap(target);
  await t.pumpAndSettle();
}

void main() {
  setUpAll(loadWorkoutVisualFonts);
  for (final save in [false, true]) {
    testWidgets(
      'unfolded Plan Meal stays in its column and restores plan/day/scroll save=$save',
      (t) async {
        final f = diary.DiaryFixture();
        await f.initialize();
        addTearDown(f.data.dispose);
        await summaries.openPlan(t, f, wide: true, dark: save);
        f.data.selectPlanDay(f.plan.id!, 4);
        await t.pumpAndSettle();
        final planEditor = find.byType(MealPlanEditor);
        final planRoute = ModalRoute.of(t.element(planEditor));
        final left = key('meal-plan-select-${f.plan.id}');
        final leftBounds = t.getRect(left);
        final previous = jsonEncode(
          (await f.source.planItems(f.plan.id!))
              .map((i) => i.toJson())
              .toList(),
        );
        final history = jsonEncode(
          f.source.rows.map((i) => i.toJson()).toList(),
        );
        final add = key('add-planned-meal');
        await summaries.show(t, add);
        final position = t
            .state<ScrollableState>(verticalIn(planEditor))
            .position;
        final offset = position.pixels;
        await tap(t, add);
        await tap(t, key('schedule-custom-meal'));
        expect(editor, findsOneWidget);
        final form = t.widget<FoodEntryEditor>(editor);
        expect(form.embedded, isTrue);
        expect(form.planId, f.plan.id);
        expect(form.planDay, 4);
        expect(form.category, 'Lunch');
        expect(ModalRoute.of(t.element(editor)), same(planRoute));
        expect(find.text('Plan Meal'), findsOneWidget);
        expect(left.hitTestable(), findsOneWidget);
        expect(t.getRect(left), leftBounds);
        expect(t.getRect(editor).left, greaterThan(leftBounds.right));
        expect(position.pixels, offset);
        await t.enterText(key('food-name'), 'Column meal');
        if (save) {
          await reveal(t, find.text('Nutrition details (optional)'));
          await tap(t, find.text('Nutrition details (optional)'));
          await reveal(t, key('food-reference-calories'));
          await t.enterText(key('food-reference-calories'), '315');
          await reveal(t, key('food-protein'));
          await t.enterText(key('food-protein'), '10');
          // The existing embedded form remains scrollable with keyboard insets.
          t.view.viewInsets = const FakeViewPadding(bottom: 180);
          addTearDown(t.view.resetViewInsets);
          await t.pumpAndSettle();
          await reveal(t, key('save-food'));
          expect(key('save-food').hitTestable(), findsOneWidget);
          expect(
            t.getRect(key('save-food')).bottom,
            lessThanOrEqualTo(t.view.physicalSize.height - 180),
          );
          await tap(t, key('save-food'));
          t.view.resetViewInsets();
          await t.pumpAndSettle();
          final rows = await f.source.planItems(f.plan.id!);
          expect(rows, hasLength(f.items.length + 1));
          final created = rows.singleWhere((i) => i.name == 'Column meal');
          expect(created.planId, f.plan.id);
          expect(created.dayOfWeek, 4);
          expect(created.mealCategory, 'Lunch');
          expect(created.portion.referenceCalories, 315);
          expect(created.portion.referenceProtein, 10);
        } else {
          await tap(t, find.widgetWithText(TextButton, 'Cancel'));
          expect(
            jsonEncode(
              (await f.source.planItems(f.plan.id!))
                  .map((i) => i.toJson())
                  .toList(),
            ),
            previous,
          );
          expect(f.data.mealRecipes.recipes, isEmpty);
        }
        expect(editor, findsNothing);
        expect(f.data.viewedPlanDay(f.plan.id!), 4);
        expect(t.widget<MealPlanEditor>(planEditor).plan.id, f.plan.id);
        expect(position.pixels, closeTo(offset, .01));
        expect(t.getRect(left), leftBounds);
        expect(
          jsonEncode(f.source.rows.map((i) => i.toJson()).toList()),
          history,
        );
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );
  }
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets(
      'folded and Android retain dedicated Plan Meal navigation platform=$platform',
      (t) async {
        final f = diary.DiaryFixture();
        await f.initialize();
        addTearDown(f.data.dispose);
        await summaries.openPlan(
          t,
          f,
          wide: platform == TargetPlatform.android,
          platform: platform,
        );
        final planEditor = find.byType(MealPlanEditor);
        final route = ModalRoute.of(t.element(planEditor));
        final previous = jsonEncode(
          (await f.source.planItems(f.plan.id!))
              .map((i) => i.toJson())
              .toList(),
        );
        await summaries.show(t, key('add-planned-meal'));
        await tap(t, key('add-planned-meal'));
        await tap(t, key('schedule-custom-meal'));
        expect(t.widget<FoodEntryEditor>(editor).embedded, isFalse);
        expect(ModalRoute.of(t.element(editor)), isNot(same(route)));
        await t.enterText(key('food-name'), 'Unsaved dedicated meal');
        await t.pageBack();
        await t.pumpAndSettle();
        expect(editor, findsNothing);
        expect(find.byType(MealPlanEditor), findsOneWidget);
        expect(
          jsonEncode(
            (await f.source.planItems(f.plan.id!))
                .map((i) => i.toJson())
                .toList(),
          ),
          previous,
        );
        expect(f.data.mealRecipes.recipes, isEmpty);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );
  }
}

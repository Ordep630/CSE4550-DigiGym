import 'dart:convert';

import 'package:digigym/screens/meal_plan_editor.dart';
import 'package:digigym/theme/meals_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_diary_logged_card_layout_test.dart' as diary;
import 'duo_nutrition_summary_cards_test.dart' as summaries;
import 'recommended_workout_routines_widgets_test.dart' show verticalIn;
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

Finder key(String value) => find.byKey(ValueKey(value));
Finder get editor => find.byType(MealPlanEditor);

Future<void> tap(WidgetTester t, Finder target) async {
  await summaries.show(t, target);
  expect(target.hitTestable(), findsOneWidget);
  await t.tap(target);
  await t.pumpAndSettle();
}

void main() {
  setUpAll(loadWorkoutVisualFonts);
  for (final wide in [false, true]) {
    testWidgets(
      'Duo custom meal plan header reuses activation and name editor wide=$wide',
      (t) async {
        final f = diary.DiaryFixture();
        await f.initialize();
        addTearDown(f.data.dispose);
        await summaries.openPlan(t, f, wide: wide, dark: !wide);
        final items = jsonEncode(
          (await f.source.planItems(f.plan.id!))
              .map((i) => i.toJson())
              .toList(),
        );
        final builtIn = jsonEncode(
          f.data.itemsFor(0).map((i) => i.toJson()).toList(),
        );
        final history = jsonEncode(
          f.source.rows.map((i) => i.toJson()).toList(),
        );
        await f.data.useMealPlan(0);
        await t.pumpAndSettle();
        await summaries.show(t, key('activate-meal-plan'));
        final use = t.widget<FilledButton>(key('activate-meal-plan'));
        expect(
          find.descendant(
            of: key('activate-meal-plan'),
            matching: find.text('Use Plan'),
          ),
          findsOneWidget,
        );
        expect(use.style!.minimumSize!.resolve({}), const Size(0, 34));
        expect(
          use.style!.padding!.resolve({}),
          const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        );
        final pencil = t.widget<IconButton>(key('edit-meal-plan'));
        expect(pencil.tooltip, 'Edit Plan');
        expect(
          pencil.color,
          MealsTheme.actionColor(t.element(key('edit-meal-plan'))),
        );
        expect(
          t.getCenter(key('edit-meal-plan')).dy,
          closeTo(t.getCenter(key('activate-meal-plan')).dy, .01),
        );
        expect(
          t.getRect(key('activate-meal-plan')).right,
          closeTo(t.getRect(key('edit-meal-plan')).left, .01),
        );
        await tap(t, key('activate-meal-plan'));
        expect(f.data.activeMealPlanId, f.plan.id);
        expect(key('activate-meal-plan'), findsNothing);
        expect(key('meal-plan-active-status'), findsOneWidget);
        expect(key('edit-meal-plan'), findsOneWidget);
        await summaries.show(t, key('edit-meal-plan'));
        final scroll = t.state<ScrollableState>(verticalIn(editor)).position;
        final offset = scroll.pixels;
        final day = f.data.viewedPlanDay(f.plan.id!);
        await t.tap(key('edit-meal-plan'));
        await t.pumpAndSettle();
        expect(find.text('Meal plan name'), findsOneWidget);
        expect(
          t.widget<TextFormField>(key('meal-plan-name')).initialValue,
          f.plan.name,
        );
        await t.tap(find.widgetWithText(TextButton, 'Cancel'));
        await t.pumpAndSettle();
        expect(f.source.savedPlans.single.name, f.plan.name);
        expect(scroll.pixels, offset);
        await t.tap(key('edit-meal-plan'));
        await t.pumpAndSettle();
        await t.enterText(key('meal-plan-name'), 'Renamed fixture');
        await t.tap(key('save-plan-name'));
        await t.pumpAndSettle();
        expect(f.source.savedPlans.single.name, 'Renamed fixture');
        expect(t.widget<Text>(key('meal-plan-title')).data, 'Renamed fixture');
        expect(f.data.activeMealPlanId, f.plan.id);
        expect(f.data.viewedPlanDay(f.plan.id!), day);
        expect(scroll.pixels, offset);
        await summaries.show(t, key('planned-nutrition-card'));
        final contentWidth = t.getSize(key('planned-nutrition-card')).width;
        await summaries.show(t, key('add-planned-meal'));
        expect(t.widget(key('add-planned-meal')), isA<OutlinedButton>());
        expect(
          t.getSize(key('add-planned-meal')).width,
          closeTo(contentWidth, .01),
        );
        await tap(t, key('add-planned-meal'));
        expect(find.text('Add to Plan'), findsOneWidget);
        await t.tap(find.widgetWithText(TextButton, 'Cancel'));
        await t.pumpAndSettle();
        expect(
          jsonEncode(
            (await f.source.planItems(f.plan.id!))
                .map((i) => i.toJson())
                .toList(),
          ),
          items,
        );
        expect(
          jsonEncode(f.data.itemsFor(0).map((i) => i.toJson()).toList()),
          builtIn,
        );
        expect(
          jsonEncode(f.source.rows.map((i) => i.toJson()).toList()),
          history,
        );
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );

    testWidgets(
      'Duo built-in meal plan keeps existing controls and editing restrictions wide=$wide',
      (t) async {
        final f = diary.DiaryFixture();
        await f.initialize();
        addTearDown(f.data.dispose);
        await summaries.openPlan(t, f, wide: wide, builtIn: true, dark: wide);
        await summaries.show(t, key('activate-meal-plan'));
        expect(find.text('Set as Active Plan'), findsOneWidget);
        expect(key('edit-meal-plan'), findsNothing);
        expect(key('add-planned-meal'), findsNothing);
        await tap(t, key('activate-meal-plan'));
        expect(f.data.activeMealPlanId, 0);
        expect(key('meal-plan-active-status'), findsOneWidget);
        expect(key('edit-meal-plan'), findsNothing);
        expect(f.source.rows, isEmpty);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );
  }

  testWidgets('Android keeps original meal plan activation and add button', (
    t,
  ) async {
    final f = diary.DiaryFixture();
    await f.initialize();
    addTearDown(f.data.dispose);
    await summaries.openPlan(
      t,
      f,
      wide: false,
      platform: TargetPlatform.android,
    );
    await f.data.useMealPlan(0);
    await t.pumpAndSettle();
    await summaries.show(t, key('activate-meal-plan'));
    expect(t.widget(key('activate-meal-plan')), isA<TextButton>());
    expect(find.text('Set as Active Plan'), findsOneWidget);
    expect(key('edit-meal-plan'), findsNothing);
    await summaries.show(t, key('add-planned-meal'));
    expect(t.widget(key('add-planned-meal')), isA<FilledButton>());
    expect(f.source.savedPlans.single.name, f.plan.name);
    expect(f.data.activeMealPlanId, 0);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });
}

import 'package:digigym/models/nutrition.dart';
import 'package:digigym/screens/food_entry_editor.dart';
import 'package:digigym/screens/meal_details_screen.dart';
import 'package:digigym/screens/meal_plan_editor.dart';
import 'package:digigym/screens/nutrition_workspace.dart';
import 'package:digigym/screens/quick_food_log_dialog.dart';
import 'package:digigym/services/nutrition_controller.dart';
import 'package:digigym/widgets/daily_calorie_progress_card.dart';
import 'package:digigym/widgets/dashboard_glass_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_3_integration_test.dart' as integration;
import 'duo_32_refinements_test.dart' show mount, key;
import 'duo_home_layout_test.dart' as native;
import 'duo_workout_posture_navigation_test.dart'
    show unfoldWithoutBackAnimation, animatedBack;
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

Future<void> tap(WidgetTester t, Finder target, {Finder? within}) async {
  if (target.evaluate().isEmpty) {
    final vertical = find.byWidgetPredicate(
      (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
    );
    await t.scrollUntilVisible(
      target,
      200,
      scrollable: within == null
          ? vertical.first
          : find.descendant(of: within, matching: vertical).first,
    );
  }
  await t.ensureVisible(target);
  await t.pumpAndSettle();
  await t.tap(target);
  await t.pumpAndSettle();
}

Future<NutritionController> meals(
  WidgetTester t,
  integration.IntegrationFixture f,
) async {
  await mount(t, f, native.outerPortraitRegions);
  await integration.destination(t, 2);
  return t
      .widget<NutritionWorkspace>(find.byType(NutritionWorkspace))
      .controller;
}

void main() {
  setUpAll(loadWorkoutVisualFonts);

  testWidgets(
    'Daily Meal Plan yields to the diary columns without Back and keeps the selected date',
    (t) async {
      final f = integration.IntegrationFixture();
      final day = integration.today.subtract(const Duration(days: 1));
      final entry = await f.nutrition.addFoodEntry(
        'Selected day snack',
        127,
        day,
      );
      final data = await meals(t, f);
      await tap(t, find.byTooltip('Previous day'));
      await tap(t, key('view-daily-meal-plan'));
      expect(find.text('Daily Meal Plan'), findsOneWidget);
      await unfoldWithoutBackAnimation(
        t,
        ModalRoute.of(t.element(find.text('Daily Meal Plan')))!,
        () => mount(t, f, native.rightRegions),
      );
      expect(find.widgetWithText(AppBar, 'Daily Meal Plan'), findsNothing);
      expect(key('daily-meal-plan-heading'), findsOneWidget);
      expect(key('duo-nutrition-diary'), findsOneWidget);
      expect(data.section, 0);
      expect(data.date, nutritionLocalDate(day));
      expect(data.totals!.calories, 127);
      expect(
        t
            .widget<DailyCalorieProgressCard>(
              find.byType(DailyCalorieProgressCard),
            )
            .consumed,
        127,
      );
      await t.scrollUntilVisible(
        key('diary-entry-${entry.id}'),
        250,
        scrollable: find
            .descendant(
              of: find.byKey(
                PageStorageKey('diary-entries-${data.accountId}-${data.date}'),
              ),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(find.text(entry.name), findsOneWidget);
      expect(
        t
            .widget<NutritionWorkspace>(find.byType(NutritionWorkspace))
            .controller,
        same(data),
      );
      await mount(t, f, native.outerPortraitRegions);
      await tap(t, key('view-daily-meal-plan'));
      await animatedBack(
        t,
        ModalRoute.of(t.element(find.text('Daily Meal Plan')))!,
      );
      expect(data.date, nutritionLocalDate(day));
      expect(
        Navigator.of(t.element(find.byType(NutritionWorkspace))).canPop(),
        isFalse,
      );
      expect(f.nutrition.rows, hasLength(1));
      expect(f.nutrition.writes, 0);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'Recommended preserves selection, compact headings, safe scrolling and full-width actions across Duo postures',
    (t) async {
      final f = integration.IntegrationFixture();
      final data = await meals(t, f);
      final recipes = t
          .widget<NutritionWorkspace>(find.byType(NutritionWorkspace))
          .recommendations;
      final selected = recipes.last;
      final active = data.activeMealPlanId;
      Finder listingScroll() => find
          .descendant(
            of: find.byKey(
              PageStorageKey('nutrition-discover-${data.accountId}'),
            ),
            matching: find.byType(Scrollable),
          )
          .first;
      Finder detailScroll() => find
          .descendant(
            of: find.byType(MealDetailsContent),
            matching: find.byType(Scrollable),
          )
          .first;
      Future<void> verifyActions() async {
        final grocery = key('recipe-add-groceries');
        if (grocery.evaluate().isEmpty) {
          await t.scrollUntilVisible(grocery, 100, scrollable: detailScroll());
        }
        // Reveal only within this pane. The global ensureVisible helper can
        // also move the ancestor horizontal TabBarView to another Meals tab.
        await t
            .state<ScrollableState>(detailScroll())
            .position
            .ensureVisible(t.renderObject(grocery));
        await t.pumpAndSettle();
        final nutrition = t.getRect(
          find
              .descendant(
                of: find.byType(MealDetailsContent),
                matching: find.byType(DashboardGlassCard),
              )
              .first,
        );
        final log = t.getRect(key('log-recommended-meal'));
        final plan = t.getRect(key('plan-recommended-meal'));
        final ingredients = t.getRect(grocery);
        expect(log.width, closeTo(plan.width, .01));
        expect(log.height, closeTo(plan.height, .01));
        expect(log.top, closeTo(plan.top, .01));
        expect(log.left, closeTo(nutrition.left, .01));
        expect(plan.right, closeTo(nutrition.right, .01));
        expect(ingredients.left, closeTo(nutrition.left, .01));
        expect(ingredients.right, closeTo(nutrition.right, .01));
        expect(ingredients.top, greaterThan(log.bottom));
        expect(
          find.descendant(
            of: key('log-recommended-meal'),
            matching: find.byIcon(Icons.edit_note_rounded),
          ),
          findsOneWidget,
        );
        expect(
          t.widget<FilledButton>(key('log-recommended-meal')).onPressed,
          isNotNull,
        );
        expect(
          t.widget<OutlinedButton>(key('plan-recommended-meal')).onPressed,
          isNotNull,
        );
        expect(t.widget<OutlinedButton>(grocery).onPressed, isNotNull);
        expect(find.text('Add to Shopping List'), findsOneWidget);
        expect(find.text('Add Ingredients to Groceries'), findsNothing);
      }

      Future<void> verifyDetailEnd() async {
        final scroll = detailScroll();
        final position = t.state<ScrollableState>(scroll).position;
        position.jumpTo(position.maxScrollExtent);
        await t.pumpAndSettle();
        final viewport = t.getRect(scroll);
        expect(
          viewport.bottom,
          closeTo(t.view.physicalSize.height / t.view.devicePixelRatio, .01),
        );
        expect(
          t
              .getRect(
                find.text('Ingredient quantities are based on one serving.'),
              )
              .bottom,
          lessThanOrEqualTo(viewport.bottom - 34),
        );
      }

      final foldedHeadingCenter = t.getCenter(key('diary-date')).dy;
      await tap(t, find.widgetWithText(Tab, 'Recommended'));
      expect(key('discover-food-search'), findsNothing);
      expect(
        t.getCenter(key('recommended-meals-heading')).dy,
        closeTo(foldedHeadingCenter, .01),
      );
      expect(
        t.getTopLeft(key('meal-${recipes.first.id}')).dy -
            t.getBottomLeft(key('recommended-meals-subtitle')).dy,
        closeTo(12, .01),
      );
      await t.scrollUntilVisible(
        key('meal-${selected.id}'),
        150,
        scrollable: listingScroll(),
      );
      final foldedList = t.state<ScrollableState>(listingScroll()).position;
      foldedList.jumpTo(foldedList.maxScrollExtent);
      await t.pumpAndSettle();
      expect(
        t.getRect(key('meal-${selected.id}')).bottom,
        lessThanOrEqualTo(t.getRect(listingScroll()).bottom - 34),
      );
      await tap(t, key('meal-${selected.id}'));
      expect(find.byType(MealDetailsScreen), findsOneWidget);
      await verifyActions();
      await verifyDetailEnd();
      await unfoldWithoutBackAnimation(
        t,
        ModalRoute.of(t.element(find.byType(MealDetailsScreen)))!,
        () => mount(t, f, native.rightRegions),
      );
      expect(find.byType(MealDetailsScreen), findsNothing);
      expect(key('duo-nutrition-discover'), findsOneWidget);
      expect(
        t.widget<MealDetailsContent>(find.byType(MealDetailsContent)).meal.id,
        selected.id,
      );
      expect(key('discover-food-search'), findsNothing);
      expect(data.section, 1);
      expect(
        t.getRect(key('meal-${selected.id}')).right,
        lessThan(t.getRect(find.byType(MealDetailsContent)).left),
      );
      t
          .state<ScrollableState>(
            find
                .descendant(
                  of: find.byKey(
                    PageStorageKey('nutrition-discover-${data.accountId}'),
                  ),
                  matching: find.byType(Scrollable),
                )
                .first,
          )
          .position
          .jumpTo(0);
      await t.pumpAndSettle();

      await tap(t, find.widgetWithText(Tab, 'Food Diary'));
      final diaryTitle = key('daily-meal-plan-heading');
      final headingCenter = t.getCenter(diaryTitle).dy;
      final headingBand = t.getRect(
        find
            .ancestor(
              of: diaryTitle,
              matching: find.byWidgetPredicate(
                (widget) =>
                    widget is ConstrainedBox &&
                    widget.constraints.minHeight == kMinInteractiveDimension,
              ),
            )
            .first,
      );
      await tap(t, find.widgetWithText(Tab, 'Recommended'));
      expect(
        t.getCenter(key('recommended-meals-heading')).dy,
        closeTo(headingCenter, .01),
      );
      expect(
        t.getTopLeft(key('meal-${recipes.first.id}')).dy -
            t.getBottomLeft(key('recommended-meals-subtitle')).dy,
        closeTo(12, .01),
      );
      expect(
        t
            .getCenter(
              find.descendant(
                of: find.byType(MealDetailsContent),
                matching: find.text(selected.name),
              ),
            )
            .dy,
        closeTo(headingCenter, .01),
      );
      expect(find.text(selected.description), findsOneWidget);
      final detailTitle = find.descendant(
        of: find.byType(MealDetailsContent),
        matching: find.text(selected.name),
      );
      expect(t.widget<Text>(detailTitle).style!.fontWeight, FontWeight.w600);
      expect(
        t.widget<Text>(detailTitle).style!.fontSize,
        t.widget<Text>(key('recommended-meals-heading')).style!.fontSize,
      );
      expect(
        t.getTopLeft(find.text(selected.description)).dy -
            t.getBottomLeft(detailTitle).dy,
        closeTo(12, .01),
      );
      expect(key('log-recommended-meal'), findsOneWidget);
      expect(key('plan-recommended-meal'), findsOneWidget);
      expect(find.text('Ingredients'), findsOneWidget);
      await verifyActions();
      final leftBefore = t
          .state<ScrollableState>(listingScroll())
          .position
          .pixels;
      await verifyDetailEnd();
      expect(
        t.state<ScrollableState>(listingScroll()).position.pixels,
        leftBefore,
      );
      final rightBefore = t
          .state<ScrollableState>(detailScroll())
          .position
          .pixels;
      final left = t.state<ScrollableState>(listingScroll()).position;
      left.jumpTo(left.maxScrollExtent);
      await t.pumpAndSettle();
      expect(
        t.state<ScrollableState>(detailScroll()).position.pixels,
        rightBefore,
      );
      expect(
        t.getRect(key('meal-${selected.id}')).bottom,
        lessThanOrEqualTo(t.getRect(listingScroll()).bottom - 34),
      );
      left.jumpTo(0);
      await t.pumpAndSettle();

      await tap(t, find.widgetWithText(Tab, 'My Plans'));
      final planHeading = t.getRect(find.text('My Meal Plans'));
      expect(planHeading.top, greaterThanOrEqualTo(headingBand.top));
      expect(planHeading.bottom, lessThanOrEqualTo(headingBand.bottom));
      expect(key('create-meal-plan').hitTestable(), findsOneWidget);
      expect(key('duo-meal-plan-container'), findsOneWidget);

      await tap(t, find.widgetWithText(Tab, 'Recommended'));
      await tap(t, key('meal-${recipes.first.id}'));
      expect(
        t.widget<MealDetailsContent>(find.byType(MealDetailsContent)).meal.id,
        recipes.first.id,
      );
      expect(
        Navigator.of(t.element(find.byType(NutritionWorkspace))).canPop(),
        isFalse,
      );
      await mount(t, f, native.outerPortraitRegions);
      expect(key('discover-food-search'), findsNothing);
      await tap(t, key('meal-${selected.id}'));
      await unfoldWithoutBackAnimation(
        t,
        ModalRoute.of(t.element(find.byType(MealDetailsScreen)))!,
        () => mount(t, f, native.rightRegions),
      );
      expect(
        t.widget<MealDetailsContent>(find.byType(MealDetailsContent)).meal.id,
        selected.id,
      );
      await mount(t, f, native.outerPortraitRegions);
      await tap(t, key('meal-${selected.id}'));
      await animatedBack(
        t,
        ModalRoute.of(t.element(find.byType(MealDetailsScreen)))!,
      );
      expect(data.activeMealPlanId, active);
      expect(f.nutrition.rows, isEmpty);
      expect(f.nutrition.savedPlans, isEmpty);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );

  for (final builtIn in [true, false]) {
    testWidgets(
      'selected meal plan unfolds inline with weekday and expanded ingredients builtIn=$builtIn',
      (t) async {
        final f = integration.IntegrationFixture();
        final custom = builtIn
            ? null
            : await f.nutrition.createPlan('Preview week');
        final data = await meals(t, f);
        final recipes = t
            .widget<NutritionWorkspace>(find.byType(NutritionWorkspace))
            .recommendations;
        if (custom != null) {
          await f.nutrition.savePlanItem(
            planId: custom.id!,
            day: 5,
            category: 'Lunch',
            name: recipes.first.name,
            portion: FoodTemplate.meal(recipes.first).portion,
          );
          await data.loadLibrary();
        }
        final id = custom?.id ?? 0;
        final active = data.activeMealPlanId;
        final selection = key(
          builtIn ? 'recommended-meal-plan' : 'meal-plan-select-$id',
        );
        await tap(t, find.widgetWithText(Tab, 'My Plans'));
        await tap(t, selection);
        final contentRight =
            native.outerPortraitRegions.size.width -
            native.outerPortraitRegions.safeArea.right -
            20;
        final summary = t.getRect(key('planned-nutrition-card'));
        expect(summary.left, closeTo(20, .01));
        expect(summary.right, closeTo(contentRight, .01));
        for (var weekday = 1; weekday <= 7; weekday++) {
          final control = key('plan-day-$weekday');
          expect(control.hitTestable(), findsOneWidget);
          expect(t.getRect(control).left, greaterThanOrEqualTo(summary.left));
          expect(
            t.getRect(control).right,
            lessThanOrEqualTo(contentRight + .01),
          );
        }
        final status = key(
          builtIn ? 'meal-plan-active-status' : 'activate-meal-plan',
        );
        expect(t.getRect(status).right, lessThanOrEqualTo(contentRight + .01));
        if (!builtIn) {
          expect(
            t.getRect(key('add-planned-meal')).right,
            closeTo(contentRight, .01),
          );
        }
        await tap(t, key('plan-day-5'));
        await tap(
          t,
          key('meal-expand-all'),
          within: find.byType(MealPlanEditor),
        );
        final expanded = Set<int>.of(data.expandedMealItems);
        expect(expanded, isNotEmpty);
        await unfoldWithoutBackAnimation(
          t,
          ModalRoute.of(t.element(find.byType(MealPlanEditor)))!,
          () => mount(t, f, native.rightRegions),
        );
        expect(key('duo-meal-plans'), findsOneWidget);
        expect(find.byType(MealPlanEditor), findsOneWidget);
        final editor = t.widget<MealPlanEditor>(find.byType(MealPlanEditor));
        expect(editor.embedded, isTrue);
        expect(editor.plan.id, id);
        expect(editor.controller, same(data));
        expect(data.section, 2);
        expect(data.viewedPlanDay(id), 5);
        expect(data.expandedMealItems, expanded);
        expect(data.activeMealPlanId, active);
        expect(
          t.getRect(selection).right,
          lessThan(t.getRect(find.byType(MealPlanEditor)).left),
        );
        await mount(t, f, native.outerPortraitRegions);
        await tap(t, selection);
        expect(
          t.widget<MealPlanEditor>(find.byType(MealPlanEditor)).plan.id,
          id,
        );
        await animatedBack(
          t,
          ModalRoute.of(t.element(find.byType(MealPlanEditor)))!,
        );
        expect(data.viewedPlanDay(id), 5);
        expect(data.expandedMealItems, expanded);
        expect(
          Navigator.of(t.element(find.byType(NutritionWorkspace))).canPop(),
          isFalse,
        );
        expect(f.nutrition.rows, isEmpty);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );
  }

  testWidgets(
    'Quick Log remains modal with its unsaved values across posture changes',
    (t) async {
      final f = integration.IntegrationFixture();
      await meals(t, f);
      await tap(t, key('quick-log'));
      final state = t.state(find.byType(QuickFoodLogDialog));
      await t.enterText(key('quick-log-name'), 'Unsaved snack');
      await t.enterText(key('quick-log-calories'), '185');
      await t.enterText(key('quick-log-protein'), '7.5');
      await mount(t, f, native.rightRegions);
      expect(t.state(find.byType(QuickFoodLogDialog)), same(state));
      expect(
        t.widget<TextFormField>(key('quick-log-name')).controller!.text,
        'Unsaved snack',
      );
      expect(
        t.widget<TextFormField>(key('quick-log-calories')).controller!.text,
        '185',
      );
      expect(
        t.widget<TextFormField>(key('quick-log-protein')).controller!.text,
        '7.5',
      );
      await mount(t, f, native.outerPortraitRegions);
      expect(t.state(find.byType(QuickFoodLogDialog)), same(state));
      await tap(t, find.text('Cancel'));
      expect(f.nutrition.writes, 0);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );

  for (final editing in [false, true]) {
    testWidgets(
      'food editor stays fullscreen with its draft while unfolding editing=$editing',
      (t) async {
        final f = integration.IntegrationFixture();
        final entry = editing
            ? await f.nutrition.addFoodEntry(
                'Original snack',
                120,
                integration.today,
              )
            : null;
        final data = await meals(t, f);
        if (editing) {
          await tap(t, key('view-daily-meal-plan'));
          await tap(t, find.text(entry!.name));
        } else {
          // Exercise the existing editor independently of Quick Log, which no
          // longer offers a detailed-log navigation shortcut.
          Navigator.of(t.element(find.byType(NutritionWorkspace))).push(
            MaterialPageRoute<void>(
              builder: (_) => FoodEntryEditor(controller: data),
            ),
          );
          await t.pumpAndSettle();
        }
        expect(find.byType(FoodEntryEditor), findsOneWidget);
        final state = t.state(find.byType(FoodEntryEditor));
        await t.enterText(key('food-name'), 'Unsaved food draft');
        await mount(t, f, native.rightRegions);
        expect(t.state(find.byType(FoodEntryEditor)), same(state));
        expect(
          t.widget<TextField>(key('food-name')).controller!.text,
          'Unsaved food draft',
        );
        expect(data.section, 0);
        await mount(t, f, native.outerPortraitRegions);
        expect(t.state(find.byType(FoodEntryEditor)), same(state));
        await mount(t, f, native.rightRegions);
        await animatedBack(
          t,
          ModalRoute.of(t.element(find.byType(FoodEntryEditor)))!,
        );
        expect(find.byType(FoodEntryEditor), findsNothing);
        expect(find.widgetWithText(AppBar, 'Daily Meal Plan'), findsNothing);
        expect(key('daily-meal-plan-heading'), findsOneWidget);
        expect(
          Navigator.of(t.element(find.byType(NutritionWorkspace))).canPop(),
          isFalse,
        );
        expect(f.nutrition.rows.length, editing ? 1 : 0);
        if (entry != null) expect(f.nutrition.rows.single.name, entry.name);
        expect(f.nutrition.writes, 0);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );
  }

  testWidgets(
    'plan scheduling, custom recipe and ingredient drafts survive before the plan moves inline',
    (t) async {
      final f = integration.IntegrationFixture();
      final plan = await f.nutrition.createPlan('Draft week');
      final data = await meals(t, f);
      await tap(t, find.widgetWithText(Tab, 'My Plans'));
      await tap(t, key('meal-plan-select-${plan.id}'));
      final planRoute = ModalRoute.of(t.element(find.byType(MealPlanEditor)))!;
      final statuses = <AnimationStatus>[];
      planRoute.animation!.addStatusListener(statuses.add);
      await tap(
        t,
        key('add-planned-meal'),
        within: find.byType(MealPlanEditor),
      );
      await t.enterText(key('schedule-servings'), '2.75');
      await mount(t, f, native.rightRegions);
      expect(
        t.widget<TextField>(key('schedule-servings')).controller!.text,
        '2.75',
      );
      expect(planRoute.isActive, isTrue);
      await tap(t, key('schedule-custom-meal'));
      expect(find.byType(FoodEntryEditor), findsOneWidget);
      await t.enterText(key('food-name'), 'Unsaved custom recipe');
      await tap(
        t,
        key('add-recipe-ingredient'),
        within: find.byType(FoodEntryEditor),
      );
      await t.enterText(key('recipe-ingredient-name'), 'Unsaved stock');
      await mount(t, f, native.outerPortraitRegions);
      await mount(t, f, native.rightRegions);
      expect(
        t.widget<TextField>(key('recipe-ingredient-name')).controller!.text,
        'Unsaved stock',
      );
      expect(planRoute.isActive, isTrue);
      await tap(t, find.text('Cancel'));
      await t.ensureVisible(key('food-name'));
      expect(
        t.widget<TextField>(key('food-name')).controller!.text,
        'Unsaved custom recipe',
      );
      await animatedBack(
        t,
        ModalRoute.of(t.element(find.byType(FoodEntryEditor)))!,
      );
      expect(planRoute.isActive, isFalse);
      expect(statuses, isNot(contains(AnimationStatus.reverse)));
      expect(find.byType(MealPlanEditor), findsOneWidget);
      expect(
        t.widget<MealPlanEditor>(find.byType(MealPlanEditor)).embedded,
        isTrue,
      );
      expect(
        t.widget<MealPlanEditor>(find.byType(MealPlanEditor)).plan.id,
        plan.id,
      );
      expect(data.section, 2);
      expect(data.activeMealPlanId, 0);
      expect(data.itemsFor(plan.id!), isEmpty);
      expect(data.mealRecipes.recipes, isEmpty);
      final recipes = t
          .widget<NutritionWorkspace>(find.byType(NutritionWorkspace))
          .recommendations;
      final item = await f.nutrition.savePlanItem(
        planId: plan.id!,
        day: 1,
        category: 'Lunch',
        name: recipes.first.name,
        portion: FoodTemplate.meal(recipes.first).portion,
      );
      await data.loadItems(plan.id!);
      await mount(t, f, native.outerPortraitRegions);
      await tap(t, key('meal-plan-select-${plan.id}'));
      await tap(t, key('meal-expand-all'), within: find.byType(MealPlanEditor));
      await tap(
        t,
        key('edit-meal-ingredients-${item.id}'),
        within: find.byType(MealPlanEditor),
      );
      final ingredientEditor = t.state(find.byType(FoodEntryEditor));
      await t.enterText(key('food-name'), 'Unsaved ingredient edit');
      await mount(t, f, native.rightRegions);
      expect(t.state(find.byType(FoodEntryEditor)), same(ingredientEditor));
      expect(
        t.widget<TextField>(key('food-name')).controller!.text,
        'Unsaved ingredient edit',
      );
      await animatedBack(
        t,
        ModalRoute.of(t.element(find.byType(FoodEntryEditor)))!,
      );
      expect(
        t.widget<MealPlanEditor>(find.byType(MealPlanEditor)).embedded,
        isTrue,
      );
      expect(data.itemsFor(plan.id!).single.name, recipes.first.name);
      expect(
        Navigator.of(t.element(find.byType(NutritionWorkspace))).canPop(),
        isFalse,
      );
      expect(f.nutrition.writes, 0);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'meal plan creation keeps its name dialog and opens the new plan inline after unfolding',
    (t) async {
      final f = integration.IntegrationFixture();
      final data = await meals(t, f);
      await tap(t, find.widgetWithText(Tab, 'My Plans'));
      await tap(t, key('create-meal-plan'));
      await t.enterText(key('meal-plan-name'), 'Draft plan name');
      await mount(t, f, native.rightRegions);
      final name = t.widget<TextFormField>(key('meal-plan-name'));
      expect(name.initialValue, '');
      expect(find.text('Draft plan name'), findsOneWidget);
      await tap(t, key('save-plan-name'));
      final editor = t.widget<MealPlanEditor>(find.byType(MealPlanEditor));
      expect(editor.embedded, isTrue);
      expect(editor.plan.name, 'Draft plan name');
      expect(f.nutrition.savedPlans.single.id, editor.plan.id);
      expect(data.activeMealPlanId, 0);
      expect(
        Navigator.of(t.element(find.byType(NutritionWorkspace))).canPop(),
        isFalse,
      );
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );
}

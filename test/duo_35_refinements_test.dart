import 'dart:async';

import 'package:digigym/services/local_meal_plan_preference.dart';
import 'package:digigym/models/custom_workout_plan.dart';
import 'package:digigym/models/daily_overview.dart';
import 'package:digigym/services/local_workout_plans.dart';
import 'package:digigym/screens/custom_workouts_workspace.dart';
import 'package:digigym/screens/meal_plan_editor.dart';
import 'package:digigym/screens/workouts_screen.dart';
import 'package:digigym/screens/workout_exercises_screen.dart';
import 'package:digigym/widgets/daily_overview_card.dart';
import 'package:digigym/widgets/dashboard_number.dart';
import 'package:digigym/widgets/plan_weekday_selector.dart';
import 'package:digigym/widgets/workout_metric_chips.dart';
import 'package:digigym/widgets/workout_overview.dart';
import 'package:digigym/widgets/workout_start_button.dart';
import 'package:digigym/widgets/workout_exercise_list.dart';
import 'package:digigym/widgets/workout_completion_controls.dart';
import 'package:digigym/theme/nutrition_macro_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_3_integration_test.dart' as integration;
import 'duo_32_refinements_test.dart' show mount, key;
import 'duo_home_layout_test.dart' as native;
import 'fit_115_flows_test.dart' show visibleTap;
import 'local_workout_plans_test.dart' show sample;
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

void main() {
  setUpAll(loadWorkoutVisualFonts);
  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets(
      'Workout tabs timer-free card and inline explicit completion ${mode.name}',
      (tester) async {
        final f = integration.IntegrationFixture();
        await f.seed();
        await mount(tester, f, native.outerPortraitRegions, mode: mode);
        await integration.destination(tester, 1);
        for (final text in ['Workout', 'Recommended', 'My Plans']) {
          expect(find.widgetWithText(Tab, text), findsOneWidget);
        }
        for (final label in ['Workout', 'Recommended', 'My Plans']) {
          final text = find.descendant(
            of: find.widgetWithText(Tab, label),
            matching: find.text(label),
          );
          final paragraph = tester.renderObject<RenderParagraph>(text);
          expect(
            paragraph.getMaxIntrinsicWidth(double.infinity),
            lessThanOrEqualTo(paragraph.size.width + 1),
            reason: label,
          );
        }
        expect(find.text('Intermediate Plan'), findsNothing);
        expect(find.byType(WorkoutStartButton), findsNothing);
        final featured = key('workout-featured');
        expect(
          find.descendant(of: featured, matching: key('open-workout-history')),
          findsOneWidget,
        );
        expect(
          tester
              .widget<WorkoutOverview>(find.byType(WorkoutOverview))
              .showTimer,
          isFalse,
        );
        expect(find.byType(WorkoutExerciseList), findsNothing);
        await visibleTap(tester, key('workout-featured-exercises'));
        expect(find.text('Guide'), findsNothing);
        await visibleTap(tester, key('checklist-set-0-0'));
        expect(f.api.completionCalls, 0);
        // The tracking route retains the shared checklist.
        expect(
          tester
              .widget<WorkoutExerciseList>(find.byType(WorkoutExerciseList))
              .checklist!
              .isChecked(
                tester
                    .widget<WorkoutExerciseList>(
                      find.byType(WorkoutExerciseList),
                    )
                    .plan,
                0,
                0,
              ),
          isTrue,
        );
        await tester.scrollUntilVisible(
          key('complete-workout-button'),
          300,
          scrollable: find
              .descendant(
                of: find.byType(WorkoutExercisesScreen),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await visibleTap(tester, key('complete-workout-button'));
        await visibleTap(tester, key('confirm-workout-action'));
        expect(f.api.completionCalls, 1);
        // FitApi's shared default receipt is Nov 18; this screen's clock is
        // Nov 23. Supply the matching server date before applying checkmarks.
        f.api.history.single.completedAt = integration.today.toUtc();
        final controls = tester.widget<WorkoutCompletionControls>(
          find.byType(WorkoutCompletionControls),
        );
        await controls.session.refreshHistory();
        await tester.pumpAndSettle();
        expect(key('complete-workout-button'), findsNothing);
        expect(controls.checklist!.progressFor(controls.plan).fraction, 1);
        Navigator.of(tester.element(find.byType(WorkoutExerciseList))).pop();
        await tester.pumpAndSettle();
        await mount(tester, f, native.rightRegions, mode: mode);
        for (final text in ['Workout', 'Recommended', 'My Plans']) {
          expect(find.widgetWithText(Tab, text), findsOneWidget);
        }
        expect(find.byType(WorkoutStartButton), findsNothing);
        await visibleTap(tester, find.widgetWithText(Tab, 'Recommended'));
        expect(key('duo-workout-discover'), findsOneWidget);
        expect(find.text('View Workout'), findsNothing);
        expect(find.byType(WorkoutExerciseList), findsOneWidget);
        await mount(tester, f, native.outerPortraitRegions, mode: mode);
        expect(find.widgetWithText(Tab, 'Recommended'), findsOneWidget);
        expect(find.text('View Workout'), findsWidgets);
        await visibleTap(tester, find.widgetWithText(Tab, 'My Plans'));
        expect(find.byType(CustomWorkoutsWorkspace), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
    testWidgets(
      'custom active plan synchronizes Workout Week Home and protects backend recording ${mode.name}',
      (tester) async {
        final f = integration.IntegrationFixture();
        await f.seed();
        await mount(tester, f, native.rightRegions, mode: mode);
        await integration.destination(tester, 1);
        final screen = tester.widget<WorkoutsScreen>(
          find.byType(WorkoutsScreen),
        );
        final store = screen.schedule!.customPlans!;
        final plan = sample();
        await store.save(plan);
        await tester.pumpAndSettle();
        await visibleTap(tester, find.widgetWithText(Tab, 'My Plans'));
        await visibleTap(tester, key('custom-plan-${plan.id}'));
        await visibleTap(tester, key('activate-custom-workout'));
        await visibleTap(tester, key('confirm-workout-action'));
        expect(store.activePlanId, plan.id);
        final days = find.descendant(
          of: find.byType(PlanWeekdaySelector),
          matching: find.byType(ChoiceChip),
        );
        expect(days, findsNWidgets(7));
        final top = tester.getRect(days.first).top;
        for (var i = 0; i < 7; i++) {
          expect(tester.getRect(days.at(i)).top, top);
        }
        expect(find.byType(WorkoutMetricChips), findsOneWidget);
        await visibleTap(tester, find.widgetWithText(Tab, 'Workout'));
        expect(
          tester
              .widget<WorkoutOverview>(find.byType(WorkoutOverview))
              .plan
              .title,
          plan.name,
        );
        expect(find.text('Bodyweight Squats'), findsOneWidget);
        expect(key('complete-workout-button'), findsNothing);
        expect(key('checklist-set-0-0'), findsOneWidget);
        await visibleTap(tester, key('checklist-set-0-0'));
        await integration.destination(tester, 0);
        expect(
          tester
              .widget<DailyOverviewCard>(find.byType(DailyOverviewCard))
              .data
              .workoutProgress,
          closeTo(1 / 3, .0001),
        );
        await integration.destination(tester, 1);
        await visibleTap(tester, key('week-day-2026-11-24'));
        expect(find.text('Plank'), findsOneWidget);
        await visibleTap(tester, key('week-day-2026-11-25'));
        expect(find.text('Rest Day'), findsWidgets);
        final restMonday = CustomWorkoutPlan(
          id: plan.id,
          name: plan.name,
          days: [CustomWorkoutDay(), ...plan.days.skip(1)],
        );
        await store.save(restMonday);
        await tester.pumpAndSettle();
        await integration.destination(tester, 0);
        expect(
          tester
              .widget<DailyOverviewCard>(find.byType(DailyOverviewCard))
              .data
              .workoutDay,
          OverviewWorkoutDay.rest,
        );
        final reopened = LocalWorkoutPlans(
          accountId: store.accountId,
          storage: f.customWorkoutStore,
        );
        await reopened.initialize();
        expect(reopened.activePlanId, plan.id);
        reopened.dispose();
        await integration.destination(tester, 1);
        await visibleTap(tester, find.widgetWithText(Tab, 'My Plans'));
        await visibleTap(tester, key('restore-digigym-plan'));
        await visibleTap(tester, key('confirm-workout-action'));
        expect(store.activePlanId, isNull);
        expect(store.plans.single.id, plan.id);
        expect(f.api.completionCalls, 0);
        expect(f.api.history, isEmpty);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
    testWidgets(
      'Meals active preference weekday row semibold numerals and semantic macros ${mode.name}',
      (tester) async {
        final f = integration.IntegrationFixture();
        await f.seed();
        final plan = await f.nutrition.createPlan('Week meals');
        await mount(tester, f, native.rightRegions, mode: mode);
        await integration.destination(tester, 2);
        await visibleTap(tester, find.widgetWithText(Tab, 'My Plans'));
        expect(find.byType(MealPlanEditor), findsOneWidget);
        await visibleTap(tester, key('activate-meal-plan'));
        final editor = tester.widget<MealPlanEditor>(
          find.byType(MealPlanEditor),
        );
        expect(editor.controller.activeMealPlanId, plan.id);
        expect(editor.controller.todayTotals!.calories, 640);
        expect(f.nutrition.rows.length, 1);
        expect(f.nutrition.savedPlans.length, 1);
        expect(
          find.descendant(
            of: find.byType(MealPlanEditor),
            matching: find.byType(DashboardNumber),
          ),
          findsNothing,
        );
        expect(
          tester.widget<Text>(key('planned-calories')).style!.fontWeight,
          FontWeight.w600,
        );
        final controls = find.descendant(
          of: find.byType(PlanWeekdaySelector),
          matching: find.byType(ChoiceChip),
        );
        expect(controls, findsNWidgets(7));
        for (var i = 1; i < 7; i++) {
          expect(
            tester.getRect(controls.at(i)).top,
            tester.getRect(controls.first).top,
          );
        }
        final macroColors = NutritionMacroColors.of(
          tester.element(find.byType(MealPlanEditor)),
        );
        for (final pair in [
          ('Protein', macroColors.protein),
          ('Carbs', macroColors.carbs),
          ('Fat', macroColors.fat),
        ]) {
          final label = find.descendant(
            of: find.byType(MealPlanEditor),
            matching: find.text(pair.$1),
          );
          expect(tester.widget<Text>(label).style!.color, pair.$2);
        }
        await mount(tester, f, native.outerPortraitRegions, mode: mode);
        await visibleTap(tester, key('meal-plan-select-${plan.id}'));
        expect(key('planned-calories'), findsOneWidget);
        expect(editor.controller.activeMealPlanId, plan.id);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }
  testWidgets(
    'reopened Meals waits for the active preference before selecting a preview',
    (tester) async {
      final f = integration.IntegrationFixture();
      await f.nutrition.createPlan('First plan');
      await f.nutrition.createPlan('Preferred plan');
      final ordered = await f.nutrition.listPlans();
      final preferred = ordered.last;
      final preference = LocalMealPlanPreference(
        accountId: f.nutrition.ownerId!,
        storage: f.mealPlanPreferenceStore,
      );
      f.mealPlanPreferenceStore.values[preference.storageKey] =
          '${preferred.id}';
      preference.dispose();
      final gate = Completer<void>();
      f.mealPlanPreferenceStore.readWait = gate.future;
      await mount(tester, f, native.rightRegions);
      await integration.destination(tester, 2);
      await visibleTap(tester, find.widgetWithText(Tab, 'My Plans'));
      gate.complete();
      await tester.pumpAndSettle();
      final editor = tester.widget<MealPlanEditor>(find.byType(MealPlanEditor));
      expect(editor.plan.id, preferred.id);
      expect(editor.controller.activeMealPlanId, preferred.id);
      expect(f.nutrition.rows, isEmpty);
      expect(f.nutrition.savedPlans, hasLength(2));
      await tester.pumpWidget(const SizedBox());
    },
  );
}

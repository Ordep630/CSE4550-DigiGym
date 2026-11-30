import 'dart:convert';

import 'package:digigym/models/custom_workout_plan.dart';
import 'package:digigym/screens/custom_workouts_workspace.dart';
import 'package:digigym/screens/workout_exercises_screen.dart';
import 'package:digigym/screens/workouts_screen.dart';
import 'package:digigym/widgets/plan_weekday_selector.dart';
import 'package:digigym/widgets/workout_completion_controls.dart';
import 'package:digigym/widgets/workout_exercise_list.dart';
import 'package:digigym/widgets/workout_metric_chips.dart';
import 'package:digigym/widgets/workout_overview.dart';
import 'package:digigym/widgets/workout_set_progress.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_3_integration_test.dart' as integration;
import 'duo_32_refinements_test.dart' show mount, key;
import 'duo_home_layout_test.dart' as native;
import 'local_workout_plans_test.dart' show sample;
import 'recommended_workout_routines_widgets_test.dart'
    show revealAndTap, verticalIn;
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

Finder headerRow(Finder button) =>
    find.ancestor(of: button, matching: find.byType(Row)).first;

void main() {
  setUpAll(loadWorkoutVisualFonts);
  for (final wide in [false, true]) {
    testWidgets(
      'Duo hides source attribution and retains its progress track wide=$wide',
      (t) async {
        final f = integration.IntegrationFixture();
        await mount(
          t,
          f,
          wide ? native.rightRegions : native.outerPortraitRegions,
        );
        await integration.destination(t, 2);
        final diaryTrack = key('calorie-progress-track');
        final referenceHeight = t.getSize(diaryTrack).height;
        final radius = t
            .widget<ClipRRect>(
              find
                  .ancestor(of: diaryTrack, matching: find.byType(ClipRRect))
                  .first,
            )
            .borderRadius;
        await integration.destination(t, 1);
        final card = key('workout-featured');
        expect(
          find.descendant(
            of: find.byType(WorkoutSetProgress),
            matching: find.text('DigiGym Plan'),
          ),
          findsNothing,
        );
        final label = key('workout-set-progress-label');
        expect(t.widget<Text>(label).textAlign, TextAlign.right);
        final bar = key('workout-set-progress-bar');
        final widget = t.widget<LinearProgressIndicator>(bar);
        expect(t.getSize(bar).height, referenceHeight);
        expect(widget.borderRadius, radius);
        expect(t.getSize(bar).width, closeTo(t.getSize(card).width - 40, .01));
        final context = t.element(bar);
        final oldLabel = TextPainter(
          text: TextSpan(
            text: 'DigiGym Plan',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
        )..layout();
        expect(
          t.getSize(find.byType(WorkoutSetProgress).first).height,
          closeTo(9 + 8 + oldLabel.height, .01),
        );
        oldLabel.dispose();
        final screen = t.widget<WorkoutsScreen>(find.byType(WorkoutsScreen));
        final plan = t
            .widget<WorkoutOverview>(find.byType(WorkoutOverview).first)
            .plan;
        expect(widget.value, 0);
        await screen.checklist!.toggle(plan, 0, 0);
        await t.pumpAndSettle();
        expect(
          t.widget<LinearProgressIndicator>(bar).value,
          screen.checklist!.progressFor(plan).fraction,
        );
        expect(f.api.completionCalls, 0);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );
  }

  testWidgets(
    'Duo unfolded date preview lives beside Expand All without changing eligibility',
    (t) async {
      final f = integration.IntegrationFixture();
      await mount(t, f, native.rightRegions);
      await integration.destination(t, 1);
      final screen = t.widget<WorkoutsScreen>(find.byType(WorkoutsScreen));
      final pane = find.byKey(
        PageStorageKey((
          'duo-workout-plan',
          screen.user.accountId!,
          'exercises',
        )),
      );
      expect(
        find.descendant(of: pane, matching: find.text('Preview')),
        findsNothing,
      );
      await revealAndTap(
        t,
        key('week-day-2026-11-25'),
        verticalIn(find.byType(WorkoutsScreen)),
      );
      final preview = find.descendant(of: pane, matching: find.text('Preview'));
      final expand = find.descendant(
        of: pane,
        matching: key('workout-expand-all'),
      );
      expect(preview, findsOneWidget);
      expect(t.getRect(preview).left, closeTo(t.getRect(pane).left, .01));
      expect(t.getRect(preview).right, lessThan(t.getRect(expand).left));
      final expandText = find.descendant(
        of: expand,
        matching: find.text('Expand All'),
      );
      final expandStyle = DefaultTextStyle.of(t.element(expandText)).style;
      final previewStyle = t.widget<Text>(preview).style!;
      expect(previewStyle.fontSize, expandStyle.fontSize);
      expect(previewStyle.fontWeight, FontWeight.w400);
      expect(
        previewStyle.color,
        Theme.of(t.element(preview)).textTheme.bodySmall!.color,
      );
      final rowHeight = t.getSize(headerRow(expand)).height;
      final list = find.descendant(
        of: pane,
        matching: find.byType(WorkoutExerciseList),
      );
      expect(t.widget<WorkoutExerciseList>(list).canRecord!(), isFalse);
      expect(t.widget<WorkoutExerciseList>(list).checklist, isNull);
      expect(
        find.descendant(
          of: pane,
          matching: find.byType(WorkoutCompletionControls),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: pane,
          matching: find.textContaining('Preview only'),
        ),
        findsNothing,
      );
      final first = find.descendant(
        of: pane,
        matching: key('checklist-exercise-0'),
      );
      expect(
        t.getRect(first).top - t.getRect(headerRow(expand)).bottom,
        closeTo(4, .01),
      );
      await revealAndTap(
        t,
        key('week-day-2026-11-23'),
        verticalIn(find.byType(WorkoutsScreen)),
      );
      expect(
        find.descendant(of: pane, matching: find.text('Preview')),
        findsNothing,
      );
      expect(t.getSize(headerRow(expand)).height, rowHeight);
      expect(
        find.descendant(of: pane, matching: find.text('Today')),
        findsNothing,
      );
      expect(f.api.completionCalls, 0);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'Duo My Plans labels the saved weekday only in unfolded view mode',
    (t) async {
      final f = integration.IntegrationFixture();
      await mount(t, f, native.rightRegions);
      await integration.destination(t, 1);
      final screen = t.widget<WorkoutsScreen>(find.byType(WorkoutsScreen));
      final store = screen.schedule!.customPlans!;
      final old = sample(name: "Isaac's Plan");
      final custom = CustomWorkoutPlan(
        id: old.id,
        name: old.name,
        days: [
          CustomWorkoutDay(
            rest: false,
            workoutTitle: 'Isaac',
            exercises: old.days[0].exercises,
          ),
          ...old.days.skip(1),
        ],
      );
      await store.save(custom);
      await store.usePlan(custom.id);
      await t.pumpAndSettle();
      final stored = jsonEncode(store.plans.single.toJson());
      await t.tap(find.widgetWithText(Tab, 'My Plans'));
      await t.pumpAndSettle();
      final workspace = find.byType(CustomWorkoutsWorkspace);
      Finder exercises() => find.descendant(
        of: workspace,
        matching: find.byType(WorkoutExerciseList),
      );
      Finder label(String title) =>
          find.descendant(of: exercises(), matching: find.text(title));
      final expand = find.descendant(
        of: workspace,
        matching: key('workout-expand-all'),
      );
      expect(label('Isaac'), findsOneWidget);
      expect(
        t.getRect(label('Isaac')).left,
        closeTo(t.getRect(exercises()).left, .01),
      );
      expect(t.getRect(label('Isaac')).right, lessThan(t.getRect(expand).left));
      expect(
        find.descendant(of: workspace, matching: find.text(custom.name)),
        findsWidgets,
      );
      await t.tap(key('custom-preview-day-2'));
      await t.pumpAndSettle();
      expect(label('Custom Workout'), findsOneWidget);
      await t.tap(key('custom-preview-day-3'));
      await t.pumpAndSettle();
      expect(exercises(), findsNothing);
      await t.tap(key('custom-preview-day-1'));
      await t.pumpAndSettle();
      await t.tap(key('edit-custom-workout'));
      await t.pumpAndSettle();
      expect(find.byType(CustomWorkoutPlanEditor), findsOneWidget);
      expect(exercises(), findsNothing);
      await t.tap(find.byTooltip('Cancel editing'));
      await t.pumpAndSettle();
      await t.tap(key('create-custom-workout'));
      await t.pumpAndSettle();
      expect(
        t
            .widget<CustomWorkoutPlanEditor>(
              find.byType(CustomWorkoutPlanEditor),
            )
            .plan,
        isNull,
      );
      expect(exercises(), findsNothing);
      expect(jsonEncode(store.plans.single.toJson()), stored);
      expect(store.activePlanId, custom.id);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'folded Recommended and My Plans share compact metrics separation',
    (t) async {
      final f = integration.IntegrationFixture();
      await mount(t, f, native.outerPortraitRegions);
      await integration.destination(t, 1);
      final screen = t.widget<WorkoutsScreen>(find.byType(WorkoutsScreen));
      final custom = sample(name: 'My Plan');
      await screen.schedule!.customPlans!.save(custom);
      await t.pumpAndSettle();
      await t.tap(find.widgetWithText(Tab, 'Recommended'));
      await t.pumpAndSettle();
      await revealAndTap(
        t,
        key('workout-library-exercises-0'),
        verticalIn(find.byType(WorkoutsScreen)),
      );
      final details = t.widget<WorkoutExercisesScreen>(
        find.byType(WorkoutExercisesScreen),
      );
      final expand = key('workout-expand-all');
      expect(find.byType(WorkoutRoutineMetrics), findsOneWidget);
      expect(
        t.getRect(headerRow(expand)).top -
            t.getRect(find.text(details.plan.title)).bottom,
        closeTo(workoutDetailsSectionGap, .01),
      );
      await t.tap(find.byType(BackButton));
      await t.pumpAndSettle();
      await t.tap(find.widgetWithText(Tab, 'My Plans'));
      await t.pumpAndSettle();
      await revealAndTap(
        t,
        key('custom-plan-${custom.id}'),
        verticalIn(find.byType(CustomWorkoutsWorkspace)),
      );
      expect(find.byType(WorkoutRoutineMetrics), findsOneWidget);
      expect(find.text(custom.name), findsOneWidget);
      expect(
        t.getRect(headerRow(key('workout-expand-all'))).top -
            t.getRect(find.byType(PlanWeekdaySelector)).bottom,
        closeTo(workoutDetailsSectionGap, .01),
      );
      expect(screen.schedule!.customPlans!.activePlanId, isNull);
      expect(f.api.completionCalls, 0);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );
}

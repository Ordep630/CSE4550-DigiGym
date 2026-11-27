import 'package:digigym/models/workout_checklist.dart';
import 'package:digigym/models/workout_plan.dart';
import 'package:digigym/screens/custom_workouts_workspace.dart';
import 'package:digigym/screens/workout_exercises_screen.dart';
import 'package:digigym/screens/workouts_screen.dart';
import 'package:digigym/widgets/plan_weekday_selector.dart';
import 'package:digigym/widgets/workout_exercise_list.dart';
import 'package:digigym/widgets/workout_overview.dart';
import 'package:digigym/widgets/workout_week_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_3_integration_test.dart' as integration;
import 'duo_32_refinements_test.dart' show mount, key;
import 'duo_home_layout_test.dart' as native;
import 'fit_115_flows_test.dart' show visibleTap;
import 'local_workout_plans_test.dart' show sample;
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

Future<void> unfoldWithoutBackAnimation(
  WidgetTester t,
  ModalRoute<dynamic> route,
  Future<void> Function() changePosture,
) async {
  final statuses = <AnimationStatus>[];
  route.animation!.addStatusListener(statuses.add);
  // Check the first posture frame, before pumpAndSettle could hide a reverse
  // transition. Automatic removal must never start a Back animation.
  final firstFrame = t.binding.endOfFrame.then(
    (_) => (
      active: route.isActive,
      reversed: statuses.contains(AnimationStatus.reverse),
    ),
  );
  await changePosture();
  final initial = await firstFrame;
  expect(initial.active, isFalse);
  expect(initial.reversed, isFalse);
  expect(statuses, isNot(contains(AnimationStatus.reverse)));
}

Future<void> animatedBack(WidgetTester t, ModalRoute<dynamic> route) async {
  final animation = route.animation!;
  final statuses = <AnimationStatus>[];
  animation.addStatusListener(statuses.add);
  await t.tap(find.byType(BackButton));
  await t.pump();
  expect(statuses, contains(AnimationStatus.reverse));
  await t.pump(const Duration(milliseconds: 50));
  expect(animation.value, greaterThan(0));
  expect(animation.value, lessThan(1));
  await t.pumpAndSettle();
}

void main() {
  setUpAll(loadWorkoutVisualFonts);

  integration.IntegrationFixture fixture() {
    final f = integration.IntegrationFixture();
    f.api.workoutSchedules[f.api.restoredProfile!.accountId!] = [
      0,
      1,
      2,
      3,
      4,
      5,
      6,
    ];
    return f;
  }

  testWidgets(
    'folded View Plan hands off to the existing Workout columns and preserves exercises',
    (t) async {
      final f = fixture();
      await mount(t, f, native.outerPortraitRegions);
      await integration.destination(t, 1);
      final screen = t.widget<WorkoutsScreen>(find.byType(WorkoutsScreen));
      await visibleTap(t, key('workout-featured-exercises'));
      expect(find.byType(WorkoutExercisesScreen), findsOneWidget);
      final plan = t
          .widget<WorkoutExercisesScreen>(find.byType(WorkoutExercisesScreen))
          .plan;
      await visibleTap(t, key('checklist-expand-0'));
      await visibleTap(t, key('checklist-set-0-0'));
      await unfoldWithoutBackAnimation(
        t,
        ModalRoute.of(t.element(find.byType(WorkoutExercisesScreen)))!,
        () => mount(t, f, native.rightRegions),
      );
      expect(find.byType(WorkoutExercisesScreen), findsNothing);
      expect(key('duo-workout-my-plan'), findsOneWidget);
      expect(find.byType(WorkoutExerciseList), findsOneWidget);
      expect(find.byType(WorkoutOverview), findsOneWidget);
      expect(find.byType(WorkoutWeekView), findsOneWidget);
      final inline = t.widget<WorkoutExerciseList>(
        find.byType(WorkoutExerciseList),
      );
      expect(workoutChecklistPlanId(inline.plan), workoutChecklistPlanId(plan));
      expect(key('checklist-instructions-0'), findsOneWidget);
      expect(inline.checklist, same(screen.checklist));
      expect(inline.checklist!.isChecked(plan, 0, 0), isTrue);
      expect(
        t.widget<WorkoutsScreen>(find.byType(WorkoutsScreen)).schedule,
        same(screen.schedule),
      );
      expect(
        t.getRect(find.byType(WorkoutOverview)).right,
        lessThan(t.getRect(find.byType(WorkoutExerciseList)).left),
      );
      expect(
        Navigator.of(t.element(find.byType(WorkoutsScreen))).canPop(),
        isFalse,
      );

      await mount(t, f, native.outerPortraitRegions);
      expect(find.byType(WorkoutExercisesScreen), findsNothing);
      await visibleTap(t, key('workout-featured-exercises'));
      expect(find.byType(WorkoutExercisesScreen), findsOneWidget);
      expect(key('checklist-instructions-0'), findsOneWidget);
      await unfoldWithoutBackAnimation(
        t,
        ModalRoute.of(t.element(find.byType(WorkoutExercisesScreen)))!,
        () => mount(t, f, native.rightRegions),
      );
      expect(find.byType(WorkoutExercisesScreen), findsNothing);
      expect(key('duo-workout-my-plan'), findsOneWidget);
      expect(key('checklist-instructions-0'), findsOneWidget);
      await mount(t, f, native.outerPortraitRegions);
      await visibleTap(t, key('workout-featured-exercises'));
      await animatedBack(
        t,
        ModalRoute.of(t.element(find.byType(WorkoutExercisesScreen)))!,
      );
      expect(find.byType(WorkoutExercisesScreen), findsNothing);
      expect(
        Navigator.of(t.element(find.byType(WorkoutsScreen))).canPop(),
        isFalse,
      );
      expect(f.api.completionCalls, 0);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );

  for (final builtIn in [true, false]) {
    testWidgets(
      'folded selected plan restores My Plans, weekday and expansion builtIn=$builtIn',
      (t) async {
        final f = fixture();
        await mount(t, f, native.outerPortraitRegions, mode: ThemeMode.light);
        await integration.destination(t, 1);
        final screen = t.widget<WorkoutsScreen>(find.byType(WorkoutsScreen));
        final store = screen.schedule!.customPlans!;
        final custom = sample();
        await store.save(custom);
        if (builtIn) await store.usePlan(custom.id);
        final active = store.activePlanId;
        await visibleTap(t, find.widgetWithText(Tab, 'My Plans'));
        final selection = builtIn
            ? 'recommended-workout-plan'
            : 'custom-plan-${custom.id}';
        await visibleTap(t, key(selection));
        expect(find.text('Workout Plan'), findsOneWidget);
        expect(find.byType(CustomWorkoutsWorkspace), findsOneWidget);
        await visibleTap(t, key('custom-preview-day-2'));
        await visibleTap(t, key('workout-expand-all'));
        final prescription = t
            .widget<WorkoutExerciseList>(find.byType(WorkoutExerciseList))
            .plan;
        await unfoldWithoutBackAnimation(
          t,
          ModalRoute.of(t.element(find.byType(CustomWorkoutsWorkspace)))!,
          () => mount(t, f, native.rightRegions, mode: ThemeMode.light),
        );
        expect(find.text('Workout Plan'), findsNothing);
        expect(find.byType(CustomWorkoutsWorkspace), findsOneWidget);
        expect(key('create-custom-workout'), findsOneWidget);
        final detail = key('custom-plan-detail-${builtIn ? null : custom.id}');
        expect(detail, findsOneWidget);
        expect(
          t
              .widget<PlanWeekdaySelector>(find.byType(PlanWeekdaySelector))
              .selected,
          1,
        );
        expect(find.byType(WorkoutExerciseList), findsOneWidget);
        expect(find.text('Collapse All'), findsOneWidget);
        expect(
          workoutChecklistPlanId(
            t
                .widget<WorkoutExerciseList>(find.byType(WorkoutExerciseList))
                .plan,
          ),
          workoutChecklistPlanId(prescription),
        );
        expect(
          t.getRect(key(selection)).right,
          lessThan(t.getRect(detail).left),
        );
        expect(store.activePlanId, active);
        expect(store.plans.single.id, custom.id);
        expect(
          Navigator.of(t.element(find.byType(WorkoutsScreen))).canPop(),
          isFalse,
        );

        await mount(t, f, native.outerPortraitRegions, mode: ThemeMode.light);
        expect(find.text('Workout Plan'), findsNothing);
        await visibleTap(t, key(selection));
        expect(find.text('Workout Plan'), findsOneWidget);
        expect(
          t
              .widget<PlanWeekdaySelector>(find.byType(PlanWeekdaySelector))
              .selected,
          1,
        );
        expect(find.text('Collapse All'), findsOneWidget);
        await unfoldWithoutBackAnimation(
          t,
          ModalRoute.of(t.element(find.byType(CustomWorkoutsWorkspace)))!,
          () => mount(t, f, native.rightRegions, mode: ThemeMode.light),
        );
        expect(detail, findsOneWidget);
        expect(find.text('Workout Plan'), findsNothing);
        expect(find.text('Collapse All'), findsOneWidget);
        await mount(t, f, native.outerPortraitRegions, mode: ThemeMode.light);
        await visibleTap(t, key(selection));
        await animatedBack(
          t,
          ModalRoute.of(t.element(find.byType(CustomWorkoutsWorkspace)))!,
        );
        expect(find.text('Workout Plan'), findsNothing);
        expect(store.activePlanId, active);
        expect(
          Navigator.of(t.element(find.byType(WorkoutsScreen))).canPop(),
          isFalse,
        );
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );
  }

  for (final index in [0, 1, 2]) {
    testWidgets(
      'Recommended $index unfolds to its selected inline preview without Back',
      (t) async {
        final f = fixture();
        await mount(t, f, native.outerPortraitRegions);
        await integration.destination(t, 1);
        final screen = t.widget<WorkoutsScreen>(find.byType(WorkoutsScreen));
        final alternatives = WorkoutPlan.alternativesForUser(screen.user);
        final selected = alternatives[index];
        final activePlan = screen.schedule!.customPlans!.activePlanId;
        await visibleTap(t, find.widgetWithText(Tab, 'Recommended'));
        Future<void> openFolded() async {
          final button = key('workout-library-exercises-$index');
          await t.scrollUntilVisible(
            button,
            200,
            scrollable: find
                .descendant(
                  of: find.byType(WorkoutsScreen),
                  matching: find.byWidgetPredicate(
                    (w) =>
                        w is Scrollable &&
                        w.axisDirection == AxisDirection.down,
                  ),
                )
                .first,
          );
          await visibleTap(t, button);
          final details = t.widget<WorkoutExercisesScreen>(
            find.byType(WorkoutExercisesScreen),
          );
          expect(
            workoutChecklistPlanId(details.plan),
            workoutChecklistPlanId(selected),
          );
          expect(details.session, isNull);
          expect(details.checklist, isNull);
          expect(details.canRecord!(), isFalse);
        }

        await openFolded();
        await visibleTap(t, key('workout-expand-all'));
        await unfoldWithoutBackAnimation(
          t,
          ModalRoute.of(t.element(find.byType(WorkoutExercisesScreen)))!,
          () => mount(t, f, native.rightRegions),
        );
        expect(find.byType(WorkoutExercisesScreen), findsNothing);
        expect(key('duo-workout-discover'), findsOneWidget);
        expect(key('duo-workout-my-plan'), findsNothing);
        expect(key('discover-workout-detail-$index'), findsOneWidget);
        expect(find.byType(WorkoutExerciseList), findsOneWidget);
        final inline = t.widget<WorkoutExerciseList>(
          find.byType(WorkoutExerciseList),
        );
        expect(
          workoutChecklistPlanId(inline.plan),
          workoutChecklistPlanId(selected),
        );
        expect(
          inline.plan.exercises.map((e) => (e.name, e.sets, e.description)),
          selected.exercises.map((e) => (e.name, e.sets, e.description)),
        );
        expect(inline.checklist, isNull);
        expect(find.text('Collapse All'), findsOneWidget);
        final selectedCard = key('discover-workout-$index');
        expect(
          t
              .widget<ListTile>(
                find.descendant(
                  of: selectedCard,
                  matching: find.byType(ListTile),
                ),
              )
              .selected,
          isTrue,
        );
        expect(
          t.getRect(selectedCard).right,
          lessThan(t.getRect(find.byType(WorkoutExerciseList)).left),
        );
        final other = (index + 1) % alternatives.length;
        await visibleTap(t, key('discover-workout-$other'));
        expect(key('discover-workout-detail-$other'), findsOneWidget);
        expect(
          workoutChecklistPlanId(
            t
                .widget<WorkoutExerciseList>(find.byType(WorkoutExerciseList))
                .plan,
          ),
          workoutChecklistPlanId(alternatives[other]),
        );
        expect(
          Navigator.of(t.element(find.byType(WorkoutsScreen))).canPop(),
          isFalse,
        );
        await visibleTap(t, selectedCard);
        expect(find.text('Collapse All'), findsOneWidget);

        await mount(t, f, native.outerPortraitRegions);
        expect(find.byType(WorkoutExercisesScreen), findsNothing);
        await openFolded();
        expect(find.text('Collapse All'), findsOneWidget);
        await unfoldWithoutBackAnimation(
          t,
          ModalRoute.of(t.element(find.byType(WorkoutExercisesScreen)))!,
          () => mount(t, f, native.rightRegions),
        );
        expect(key('discover-workout-detail-$index'), findsOneWidget);
        expect(find.byType(WorkoutExerciseList), findsOneWidget);
        await mount(t, f, native.outerPortraitRegions);
        await openFolded();
        await animatedBack(
          t,
          ModalRoute.of(t.element(find.byType(WorkoutExercisesScreen)))!,
        );
        expect(find.byType(WorkoutExercisesScreen), findsNothing);
        expect(
          Navigator.of(t.element(find.byType(WorkoutsScreen))).canPop(),
          isFalse,
        );
        expect(screen.schedule!.customPlans!.activePlanId, activePlan);
        expect(f.api.completionCalls, 0);
        expect(f.api.history, isEmpty);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );
  }

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets(
      'ordinary phone resizing keeps fullscreen workout navigation $platform',
      (t) async {
        final f = fixture();
        await integration.mount(t, f, const Size(426, 952), platform: platform);
        await integration.destination(t, 1);
        await visibleTap(t, key('workout-featured-exercises'));
        await integration.mount(
          t,
          f,
          native.rightRegions.size,
          platform: platform,
        );
        expect(find.byType(WorkoutExercisesScreen), findsOneWidget);
        await visibleTap(t, find.byType(BackButton));
        await integration.mount(t, f, const Size(426, 952), platform: platform);
        await visibleTap(t, find.widgetWithText(Tab, 'My Plans'));
        final workspace = t.widget<CustomWorkoutsWorkspace>(
          find.byType(CustomWorkoutsWorkspace),
        );
        final custom = sample();
        await workspace.store.save(custom);
        await t.pumpAndSettle();
        await visibleTap(t, key('custom-plan-${custom.id}'));
        await integration.mount(
          t,
          f,
          native.rightRegions.size,
          platform: platform,
        );
        expect(find.text('Workout Plan'), findsOneWidget);
        await visibleTap(t, find.byType(BackButton));
        expect(
          Navigator.of(t.element(find.byType(WorkoutsScreen))).canPop(),
          isFalse,
        );
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );
  }
}

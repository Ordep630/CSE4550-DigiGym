import 'package:digigym/data/recommended_workout_routines.dart';
import 'package:digigym/models/workout_checklist.dart';
import 'package:digigym/screens/workout_exercises_screen.dart';
import 'package:digigym/screens/workouts_screen.dart';
import 'package:digigym/widgets/workout_exercise_list.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_3_integration_test.dart' as integration;
import 'duo_32_refinements_test.dart' show mount, key;
import 'duo_home_layout_test.dart' as native;
import 'duo_workout_posture_navigation_test.dart'
    show unfoldWithoutBackAnimation;
import 'local_workout_plans_test.dart' show sample;
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

Finder verticalIn(Finder container) => find
    .descendant(
      of: container,
      matching: find.byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
      ),
    )
    .first;

Future<void> revealAndTap(WidgetTester t, Finder target, Finder scroll) async {
  await t
      .state<ScrollableState>(scroll)
      .position
      .ensureVisible(t.renderObject(target));
  await t.pumpAndSettle();
  expect(target.hitTestable(), findsOneWidget);
  await t.tap(target);
  await t.pumpAndSettle();
}

void main() {
  setUpAll(loadWorkoutVisualFonts);
  testWidgets(
    'all seven Duo additions are explicit read-only selections in folded and unfolded Recommended',
    (t) async {
      final f = integration.IntegrationFixture();
      await mount(t, f, native.outerPortraitRegions);
      await integration.destination(t, 1);
      final screen = t.widget<WorkoutsScreen>(find.byType(WorkoutsScreen));
      final store = screen.schedule!.customPlans!;
      final saved = sample();
      await store.save(saved);
      await store.usePlan(saved.id);
      await t.pumpAndSettle();
      final selections = recommendedWorkoutSelections(screen.user);
      final before = {
        'plans': Map<String, String>.of(f.customWorkoutStore.values),
        'checklist': Map<String, String>.of(f.checklistStore.values),
        'session': Map<String, String>.of(f.sessionStore.values),
        'preference': Map<String, String>.of(f.preferenceStore.values),
      };
      final days = Set<int>.of(screen.schedule!.workoutDays!);
      void unchanged() {
        expect(store.activePlanId, saved.id);
        expect(store.plans.single.toJson(), saved.toJson());
        expect(screen.schedule!.workoutDays, days);
        expect(f.customWorkoutStore.values, before['plans']);
        expect(f.checklistStore.values, before['checklist']);
        expect(f.sessionStore.values, before['session']);
        expect(f.preferenceStore.values, before['preference']);
        expect(screen.session!.phase, isNull);
        expect(f.api.completionCalls, 0);
        expect(f.api.recordedDays, isEmpty);
        expect(f.api.history, isEmpty);
      }

      await t.tap(find.widgetWithText(Tab, 'Recommended'));
      await t.pumpAndSettle();
      for (var i = 0; i < 11; i++) {
        expect(key('workout-library-plan-$i'), findsOneWidget);
      }
      expect(key('workout-library-plan-11'), findsNothing);
      for (var i = 4; i < 11; i++) {
        await revealAndTap(
          t,
          key('workout-library-exercises-$i'),
          verticalIn(find.byType(WorkoutsScreen)),
        );
        final details = t.widget<WorkoutExercisesScreen>(
          find.byType(WorkoutExercisesScreen),
        );
        expect(
          workoutChecklistPlanId(details.plan),
          workoutChecklistPlanId(selections[i]),
        );
        expect(details.session, isNull);
        expect(details.checklist, isNull);
        expect(details.canRecord!(), isFalse);
        await revealAndTap(
          t,
          key('checklist-expand-0'),
          verticalIn(find.byType(WorkoutExercisesScreen)),
        );
        expect(
          find.text(details.plan.exercises.first.description),
          findsOneWidget,
        );
        unchanged();
        if (i < 10) {
          await t.tap(find.byType(BackButton));
          await t.pumpAndSettle();
        }
      }
      await unfoldWithoutBackAnimation(
        t,
        ModalRoute.of(t.element(find.byType(WorkoutExercisesScreen)))!,
        () => mount(t, f, native.rightRegions),
      );
      expect(find.byType(WorkoutExercisesScreen), findsNothing);
      expect(
        t
            .widget<WorkoutExerciseList>(find.byType(WorkoutExerciseList))
            .plan
            .title,
        selections.last.title,
      );
      for (var i = 0; i < 11; i++) {
        expect(key('discover-workout-$i'), findsOneWidget);
      }
      expect(key('discover-workout-11'), findsNothing);
      final listing = find.byKey(
        PageStorageKey((
          'duo-workout-plan',
          screen.user.accountId ?? screen.user.email,
          'discover-list',
        )),
      );
      for (var i = 4; i < 11; i++) {
        final tile = find.descendant(
          of: key('discover-workout-$i'),
          matching: find.byType(ListTile),
        );
        await revealAndTap(t, tile, verticalIn(listing));
        final preview = t.widget<WorkoutExerciseList>(
          find.byType(WorkoutExerciseList),
        );
        expect(
          workoutChecklistPlanId(preview.plan),
          workoutChecklistPlanId(selections[i]),
        );
        expect(preview.checklist, isNull);
        unchanged();
      }
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'Android exposes all eleven Recommended routines without assignment',
    (t) async {
      final f = integration.IntegrationFixture();
      await integration.mount(
        t,
        f,
        const Size(430, 900),
        platform: TargetPlatform.android,
      );
      await integration.destination(t, 1);
      await t.tap(find.widgetWithText(Tab, 'Recommended'));
      await t.pumpAndSettle();
      final screen = t.widget<WorkoutsScreen>(find.byType(WorkoutsScreen));
      final selections = recommendedWorkoutSelections(screen.user);
      expect(selections, hasLength(11));
      for (var i = 0; i < selections.length; i++) {
        expect(key('workout-library-plan-$i'), findsOneWidget);
      }
      expect(key('workout-library-plan-11'), findsNothing);
      expect(find.text('Push Day'), findsOneWidget);
      expect(screen.session!.phase, isNull);
      expect(f.api.recordedDays, isEmpty);
      expect(f.api.history, isEmpty);
      expect(f.api.completionCalls, 0);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );
}

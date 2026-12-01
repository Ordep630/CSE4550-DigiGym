import 'package:digigym/data/recommended_workout_routines.dart';
import 'package:digigym/models/custom_workout_plan.dart';
import 'package:digigym/models/workout_checklist.dart';
import 'package:digigym/screens/workout_exercises_screen.dart';
import 'package:digigym/screens/workouts_screen.dart';
import 'package:digigym/widgets/digigym_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_3_integration_test.dart' as integration;
import 'duo_32_refinements_test.dart' show mount, key;
import 'duo_home_layout_test.dart' as native;
import 'local_workout_plans_test.dart' show sample;
import 'recommended_workout_routines_widgets_test.dart'
    show verticalIn, revealAndTap;
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

void main() {
  setUpAll(loadWorkoutVisualFonts);
  for (final wide in [false, true]) {
    testWidgets(
      'Duo Recommended copies only the chosen day with confirmation and stale protection wide=$wide',
      (t) async {
        final f = integration.IntegrationFixture();
        await mount(
          t,
          f,
          wide ? native.rightRegions : native.outerPortraitRegions,
          mode: wide ? ThemeMode.dark : ThemeMode.light,
        );
        await integration.destination(t, 1);
        final screen = t.widget<WorkoutsScreen>(find.byType(WorkoutsScreen));
        final store = screen.schedule!.customPlans!;
        final plan = sample(name: 'Destination');
        final other = sample(name: 'Keep active');
        await store.save(plan);
        await store.save(other);
        await store.usePlan(other.id);
        await t.pumpAndSettle();
        final protected = [
          f.checklistStore,
          f.sessionStore,
          f.preferenceStore,
        ].map((s) => Map<String, String>.of(s.values)).toList();
        final days = Set<int>.of(screen.schedule!.workoutDays!);
        await t.tap(find.widgetWithText(Tab, 'Recommended'));
        await t.pumpAndSettle();
        if (wide) {
          await revealAndTap(
            t,
            find.descendant(
              of: key('discover-workout-4'),
              matching: find.byType(ListTile),
            ),
            verticalIn(
              find.byKey(
                PageStorageKey((
                  'duo-workout-plan',
                  screen.user.accountId!,
                  'discover-list',
                )),
              ),
            ),
          );
        } else {
          await revealAndTap(
            t,
            key('workout-library-exercises-4'),
            verticalIn(find.byType(WorkoutsScreen)),
          );
        }
        final routine = recommendedWorkoutSelections(screen.user)[4];
        final identity = workoutChecklistPlanId(routine);
        final details = wide
            ? find.byKey(
                PageStorageKey((
                  'duo-workout-plan',
                  screen.user.accountId!,
                  'discover-detail',
                )),
              )
            : find.byType(WorkoutExercisesScreen);
        Future<void> openAction() => revealAndTap(
          t,
          key('recommended-workout-add-to-plan'),
          verticalIn(details),
        );
        Future<void> selectPlan() async {
          await t.tap(find.byType(DropdownButtonFormField<String>));
          await t.pumpAndSettle();
          await t.tap(find.text('Destination').last);
          await t.pumpAndSettle();
        }

        Future<void> submit() async {
          await t.tap(key('recommended-workout-copy'));
          await t.pumpAndSettle();
        }

        await openAction();
        await selectPlan();
        await t.tap(key('recommended-workout-day-3'));
        await t.pumpAndSettle();
        await submit();
        expect(find.byType(DigiGymDialog), findsNothing);
        final copied = store.plans.first.days[2].toJson();
        expect(store.plans.first.days[2].workoutTitle, routine.title);
        expect(
          store.plans.first.days[2].exercises.first.exercise.name,
          'Dumbbell Bench Press',
        );
        expect(
          store.plans.first.days[2].exercises.first.exercise.restSeconds,
          routine.exercises.first.restSeconds,
        );
        for (var i = 0; i < 7; i++) {
          if (i != 2) {
            expect(store.plans.first.days[i].toJson(), plan.days[i].toJson());
          }
        }
        expect(store.activePlanId, other.id);
        expect(store.plans[1].toJson(), other.toJson());
        expect(workoutChecklistPlanId(routine), identity);
        final before = Map<String, String>.of(f.customWorkoutStore.values);
        await openAction();
        await selectPlan();
        await submit();
        expect(find.text('Replace exercises?'), findsOneWidget);
        expect(f.customWorkoutStore.values, before);
        await t.tap(find.widgetWithText(TextButton, 'Cancel'));
        await t.pumpAndSettle();
        expect(f.customWorkoutStore.values, before);
        await openAction();
        await selectPlan();
        await submit();
        final current = store.plans.first;
        final changed = [...current.days]..[0] = plan.days[1];
        await store.save(
          CustomWorkoutPlan(id: current.id, name: current.name, days: changed),
        );
        await t.pumpAndSettle();
        final changedStorage = Map<String, String>.of(
          f.customWorkoutStore.values,
        );
        await t.tap(key('recommended-workout-replace'));
        await t.pumpAndSettle();
        expect(key('recommended-workout-copy-error'), findsOneWidget);
        expect(f.customWorkoutStore.values, changedStorage);
        await submit();
        expect(find.text('Replace exercises?'), findsOneWidget);
        await t.tap(key('recommended-workout-replace'));
        await t.pumpAndSettle();
        expect(find.byType(DigiGymDialog), findsNothing);
        expect(
          store.plans.first.days[0].exercises.first.exercise.name,
          'Dumbbell Bench Press',
        );
        expect(store.plans.first.days[2].toJson(), copied);
        expect(store.activePlanId, other.id);
        expect(screen.schedule!.workoutDays, days);
        expect(
          [
            f.checklistStore,
            f.sessionStore,
            f.preferenceStore,
          ].map((s) => s.values).toList(),
          protected,
        );
        expect(screen.session!.phase, isNull);
        expect(f.api.completionCalls, 0);
        expect(f.api.recordedDays, isEmpty);
        expect(f.api.history, isEmpty);
        // Empty library explains the prerequisite, without creating/activating.
        await store.delete(plan.id);
        await store.delete(other.id);
        await t.pumpAndSettle();
        final empty = Map<String, String>.of(f.customWorkoutStore.values);
        await openAction();
        expect(
          find.text(
            'Create a custom workout plan in My Plans before adding a recommended workout.',
          ),
          findsOneWidget,
        );
        expect(key('recommended-workout-copy'), findsNothing);
        await t.tap(find.widgetWithText(TextButton, 'Close'));
        await t.pumpAndSettle();
        expect(f.customWorkoutStore.values, empty);
        expect(store.plans, isEmpty);
        expect(store.activePlanId, isNull);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );
  }
}

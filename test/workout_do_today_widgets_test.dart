import 'package:digigym/data/recommended_workout_routines.dart';
import 'package:digigym/models/workout_checklist.dart';
import 'package:digigym/screens/workout_exercises_screen.dart';
import 'package:digigym/screens/workouts_screen.dart';
import 'package:digigym/services/workout_session_controller.dart';
import 'package:digigym/widgets/daily_overview_card.dart';
import 'package:digigym/widgets/digigym_dialog.dart';
import 'package:digigym/widgets/home_live_metric.dart';
import 'package:digigym/widgets/workout_completion_controls.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_3_integration_test.dart' as integration;
import 'duo_32_refinements_test.dart' show mount, key;
import 'duo_home_layout_test.dart' as native;
import 'local_workout_plans_test.dart' show sample;
import 'recommended_workout_routines_widgets_test.dart'
    show verticalIn, revealAndTap;
import 'workout_streak_dialog_test.dart' show entry;
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

void main() {
  setUpAll(loadWorkoutVisualFonts);
  for (final wide in [false, true]) {
    testWidgets(
      'Duo Do Today confirms and shares only today with Home while custom plan stays active wide=$wide',
      (t) async {
        final f = integration.IntegrationFixture();
        final historical = entry(99, integration.today, title: 'Keep history');
        f.api.history.add(historical);
        await mount(
          t,
          f,
          wide ? native.rightRegions : native.outerPortraitRegions,
          mode: wide ? ThemeMode.dark : ThemeMode.light,
        );
        await integration.destination(t, 1);
        final screen = t.widget<WorkoutsScreen>(find.byType(WorkoutsScreen));
        final schedule = screen.schedule!;
        final source = schedule.todayWorkout!;
        final plans = schedule.customPlans!;
        final custom = sample();
        await plans.save(custom);
        await plans.usePlan(custom.id);
        await t.pumpAndSettle();
        final normal = schedule.week(
          user: screen.user,
          date: integration.today,
        );
        final before = Map<String, String>.of(f.customWorkoutStore.values);
        final marks = Map<String, String>.of(f.checklistStore.values);
        final sessionStorage = Map<String, String>.of(f.sessionStore.values);
        final weekdays = Set<int>.of(schedule.workoutDays!);
        // Ordinary custom workouts keep their local-only completion path.
        if (!wide) {
          await revealAndTap(
            t,
            key('workout-featured-exercises'),
            verticalIn(find.byType(WorkoutsScreen)),
          );
          await t.scrollUntilVisible(
            find.byType(LocalWorkoutCompletionControls),
            250,
            scrollable: verticalIn(find.byType(WorkoutExercisesScreen)),
          );
          await t.pumpAndSettle();
        }
        expect(find.byType(LocalWorkoutCompletionControls), findsOneWidget);
        expect(find.byType(WorkoutCompletionControls), findsNothing);
        if (!wide) {
          await t.tap(find.byType(BackButton));
          await t.pumpAndSettle();
        }
        await t.tap(find.widgetWithText(Tab, 'Recommended'));
        await t.pumpAndSettle();
        if (wide) {
          final list = find.byKey(
            PageStorageKey((
              'duo-workout-plan',
              screen.user.accountId!,
              'discover-list',
            )),
          );
          await revealAndTap(
            t,
            find.descendant(
              of: key('discover-workout-4'),
              matching: find.byType(ListTile),
            ),
            verticalIn(list),
          );
        } else {
          await revealAndTap(
            t,
            key('workout-library-exercises-4'),
            verticalIn(find.byType(WorkoutsScreen)),
          );
        }
        final detail = wide
            ? find.byKey(
                PageStorageKey((
                  'duo-workout-plan',
                  screen.user.accountId!,
                  'discover-detail',
                )),
              )
            : find.byType(WorkoutExercisesScreen);
        Future<void> openToday() => revealAndTap(
          t,
          key('recommended-workout-do-today'),
          verticalIn(detail),
        );
        await openToday();
        expect(find.text('Do Today?'), findsOneWidget);
        expect(source.plan, isNull);
        await t.tap(find.widgetWithText(TextButton, 'Cancel'));
        await t.pumpAndSettle();
        expect(f.customWorkoutStore.values, before);
        expect(f.checklistStore.values, marks);
        expect(f.sessionStore.values, sessionStorage);
        final addRect = t.getRect(key('recommended-workout-add-to-plan'));
        final todayRect = t.getRect(key('recommended-workout-do-today'));
        if ((addRect.top - todayRect.top).abs() < 1) {
          expect(addRect.width, closeTo(todayRect.width, .01));
        }
        await openToday();
        await t.tap(key('confirm-workout-today'));
        await t.pumpAndSettle();
        expect(find.byType(DigiGymDialog), findsNothing);
        final selected = recommendedWorkoutSelections(screen.user)[4];
        expect(
          workoutChecklistPlanId(source.plan!),
          workoutChecklistPlanId(selected),
        );
        expect(plans.activePlanId, custom.id);
        expect(plans.plans.single.toJson(), custom.toJson());
        expect(
          f.customWorkoutStore.values[plans.storageKey],
          before[plans.storageKey],
        );
        expect(
          f.customWorkoutStore.values.keys.toSet().difference(
            before.keys.toSet(),
          ),
          {source.storageKey},
        );
        expect(schedule.workoutDays, weekdays);
        expect(f.api.history, [historical]);
        expect(f.api.completionCalls, 0);
        expect(f.api.recordedDays, isEmpty);
        expect(screen.session!.phase, isNull);
        expect(f.checklistStore.values, marks);
        expect(f.sessionStore.values, sessionStorage);
        final effective = schedule.week(
          user: screen.user,
          date: integration.today,
        );
        for (var i = 0; i < 7; i++) {
          if (normal[i].date != source.today) {
            expect(
              effective[i].plan?.customPlanId,
              normal[i].plan?.customPlanId,
            );
            expect(effective[i].isWorkout, normal[i].isWorkout);
          }
        }
        // An active or paused session cannot be replaced, including after opening confirmation.
        await openToday();
        screen.session!.start(selected);
        await t.pumpAndSettle();
        expect(
          t.widget<FilledButton>(key('confirm-workout-today')).onPressed,
          isNull,
        );
        screen.session!.pause();
        await t.pumpAndSettle();
        expect(
          t.widget<FilledButton>(key('confirm-workout-today')).onPressed,
          isNull,
        );
        await t.tap(find.widgetWithText(TextButton, 'Cancel'));
        await t.pumpAndSettle();
        await screen.session!.discard();
        await t.pumpAndSettle();
        // Home resolves the same effective assignment and checklist identity.
        if (!wide) {
          await t.tap(find.byType(BackButton));
          await t.pumpAndSettle();
        }
        await integration.destination(t, 0);
        final overview = t.widget<DailyOverviewCard>(
          find.byType(DailyOverviewCard),
        );
        expect(
          overview.data.checklist!.planId,
          workoutChecklistPlanId(selected),
        );
        final metric = t
            .widgetList<HomeLiveMetric>(find.byType(HomeLiveMetric))
            .firstWhere((w) => !w.protein);
        expect(identical(metric.schedule, schedule), isTrue);
        expect(metric.schedule!.hasTodayOverride, isTrue);
        await integration.destination(t, 1);
        await t.tap(find.widgetWithText(Tab, 'Workout'));
        await t.pumpAndSettle();
        if (!wide) {
          await revealAndTap(
            t,
            key('workout-featured-exercises'),
            verticalIn(find.byType(WorkoutsScreen)),
          );
          final route = t.widget<WorkoutExercisesScreen>(
            find.byType(WorkoutExercisesScreen),
          );
          expect(route.session, isNotNull);
          expect(route.canRecord!(), isTrue);
          await t.scrollUntilVisible(
            find.byType(WorkoutCompletionControls),
            250,
            scrollable: verticalIn(find.byType(WorkoutExercisesScreen)),
          );
          await t.pumpAndSettle();
        }
        final controls = t.widget<WorkoutCompletionControls>(
          find.byType(WorkoutCompletionControls),
        );
        expect(
          workoutChecklistPlanId(controls.plan),
          workoutChecklistPlanId(selected),
        );
        expect(controls.canRecord(), isTrue);
        expect(find.byType(LocalWorkoutCompletionControls), findsNothing);
        expect(await screen.checklist!.toggle(selected, 0, 0), isTrue);
        await t.pumpAndSettle();
        expect(screen.checklist!.progressFor(selected).checked, 1);
        expect(f.api.history, [historical]);
        expect(f.api.completionCalls, 0);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );
  }

  testWidgets(
    'unresolved save blocks Do Today; Android assigns only today without changing active plans',
    (t) async {
      final f = integration.IntegrationFixture();
      await mount(t, f, native.rightRegions);
      await integration.destination(t, 1);
      final screen = t.widget<WorkoutsScreen>(find.byType(WorkoutsScreen));
      final selected = recommendedWorkoutSelections(screen.user)[4];
      final before = Map<String, String>.of(f.customWorkoutStore.values);
      f.api.saveError = StateError('Isolated save failure');
      await screen.session!.markCompleted(selected);
      await t.pumpAndSettle();
      expect(screen.session!.phase, WorkoutSessionPhase.unconfirmed);
      await t.tap(find.widgetWithText(Tab, 'Recommended'));
      await t.pumpAndSettle();
      final detail = find.byKey(
        PageStorageKey((
          'duo-workout-plan',
          screen.user.accountId!,
          'discover-detail',
        )),
      );
      await revealAndTap(
        t,
        key('recommended-workout-do-today'),
        verticalIn(detail),
      );
      expect(
        t.widget<FilledButton>(key('confirm-workout-today')).onPressed,
        isNull,
      );
      expect(f.customWorkoutStore.values, before);
      await t.tap(find.widgetWithText(TextButton, 'Cancel'));
      await t.pumpAndSettle();
      await t.pumpWidget(const SizedBox());
      final android = integration.IntegrationFixture();
      await integration.mount(
        t,
        android,
        const Size(430, 900),
        platform: TargetPlatform.android,
      );
      await integration.destination(t, 1);
      final androidScreen = t.widget<WorkoutsScreen>(
        find.byType(WorkoutsScreen),
      );
      final schedule = androidScreen.schedule!;
      final today = schedule.todayWorkout!;
      expect(today.plan, isNull);
      final plans = schedule.customPlans!;
      final custom = sample();
      await plans.save(custom);
      await plans.usePlan(custom.id);
      await t.pumpAndSettle();
      final beforePlan = android.customWorkoutStore.values[plans.storageKey];
      final beforeWeek = schedule.week(
        user: androidScreen.user,
        date: integration.today,
      );
      final weekdays = Set.of(schedule.workoutDays!);
      await t.tap(find.widgetWithText(Tab, 'Recommended'));
      await t.pumpAndSettle();
      await revealAndTap(
        t,
        key('workout-library-exercises-4'),
        verticalIn(find.byType(WorkoutsScreen)),
      );
      final details = find.byType(WorkoutExercisesScreen);
      await revealAndTap(
        t,
        key('recommended-workout-do-today'),
        verticalIn(details),
      );
      await t.tap(key('confirm-workout-today'));
      await t.pumpAndSettle();
      final androidSelected = recommendedWorkoutSelections(
        androidScreen.user,
      )[4];
      expect(
        workoutChecklistPlanId(today.plan!),
        workoutChecklistPlanId(androidSelected),
      );
      expect(plans.activePlanId, custom.id);
      expect(android.customWorkoutStore.values[plans.storageKey], beforePlan);
      expect(schedule.workoutDays, weekdays);
      final afterWeek = schedule.week(
        user: androidScreen.user,
        date: integration.today,
      );
      for (var i = 0; i < 7; i++) {
        if (beforeWeek[i].date != today.today) {
          expect(afterWeek[i].plan?.title, beforeWeek[i].plan?.title);
          expect(afterWeek[i].workoutTitle, beforeWeek[i].workoutTitle);
        }
      }
      expect(android.api.history, isEmpty);
      expect(android.api.completionCalls, 0);
      expect(androidScreen.session!.phase, isNull);
      expect(
        android.customWorkoutStore.values.containsKey(today.storageKey),
        isTrue,
      );
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );
}

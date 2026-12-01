import 'dart:async';
import 'dart:convert';

import 'package:digigym/data/recommended_workout_routines.dart';
import 'package:digigym/models/daily_overview.dart';
import 'package:digigym/models/workout_record_details.dart';
import 'package:digigym/screens/workout_exercises_screen.dart';
import 'package:digigym/screens/workouts_screen.dart';
import 'package:digigym/services/workout_session_controller.dart';
import 'package:digigym/widgets/daily_overview_card.dart';
import 'package:digigym/widgets/digigym_dialog.dart';
import 'package:digigym/widgets/workout_completion_controls.dart';
import 'package:digigym_backend_client/digigym_backend_client.dart'
    show CompletedWorkout, UuidValue;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_3_integration_test.dart' as integration;
import 'duo_32_refinements_test.dart' show mount, key;
import 'duo_38_completion_test.dart' show ConfirmApi;
import 'duo_home_layout_test.dart' as native;
import 'local_workout_plans_test.dart' show sample;
import 'recommended_workout_routines_widgets_test.dart'
    show verticalIn, revealAndTap;
import 'workout_streak_dialog_test.dart' show entry;
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

class RecoveryFixture extends integration.IntegrationFixture {
  final ConfirmApi _testApi = ConfirmApi();
  @override
  ConfirmApi get api => _testApi;
  RecoveryFixture() {
    api.workoutSchedules[api.restoredProfile!.accountId!] = [0, 1];
  }
}

Future<WorkoutsScreen> workout(
  WidgetTester t,
  RecoveryFixture f, {
  bool wide = true,
  bool dark = false,
}) async {
  await mount(
    t,
    f,
    wide ? native.rightRegions : native.outerPortraitRegions,
    mode: dark ? ThemeMode.dark : ThemeMode.light,
  );
  await integration.destination(t, 1);
  final screen = t.widget<WorkoutsScreen>(find.byType(WorkoutsScreen));
  if (!wide) {
    await revealAndTap(
      t,
      key('workout-featured-exercises'),
      verticalIn(find.byType(WorkoutsScreen)),
    );
    await t.scrollUntilVisible(
      find.byType(WorkoutCompletionControls),
      250,
      scrollable: verticalIn(find.byType(WorkoutExercisesScreen)),
    );
    await t.pumpAndSettle();
  }
  return screen;
}

void main() {
  setUpAll(loadWorkoutVisualFonts);
  for (final wide in [false, true]) {
    for (final dark in [false, true]) {
      testWidgets(
        'scheduled recovery completes once without sets, retaining gray and Home confirmation wide=$wide dark=$dark',
        (t) async {
          final f = RecoveryFixture();
          final previous = entry(
            42,
            integration.today.subtract(const Duration(days: 2)),
            title: 'Earlier workout',
          );
          f.api.history.add(previous);
          await mount(
            t,
            f,
            wide ? native.rightRegions : native.outerPortraitRegions,
            mode: dark ? ThemeMode.dark : ThemeMode.light,
          );
          final initial = t
              .widget<DailyOverviewCard>(find.byType(DailyOverviewCard))
              .data;
          expect(initial.workoutDay, OverviewWorkoutDay.recovery);
          expect(initial.workout, OverviewWorkoutStatus.none);
          expect(
            t
                .widget<CircularProgressIndicator>(
                  key('daily-overview-workout-ring'),
                )
                .value,
            0,
          );
          expect(f.api.recordedDays, isEmpty);
          await integration.destination(t, 1);
          final screen = t.widget<WorkoutsScreen>(find.byType(WorkoutsScreen));
          final assignment = screen.schedule!
              .week(user: screen.user, date: integration.today)
              .firstWhere((d) => d.date == screen.checklist!.today);
          expect(assignment.plan!.isRecovery, isTrue);
          expect(assignment.customPlanId, isNull);
          expect(
            t
                .widget<LinearProgressIndicator>(
                  key('workout-set-progress-bar'),
                )
                .value,
            0,
          );
          final checklistBefore = Map<String, String>.of(
            f.checklistStore.values,
          );
          final weekdays = Set<int>.of(screen.schedule!.workoutDays!);
          final plansBefore = Map<String, String>.of(
            f.customWorkoutStore.values,
          );
          if (!wide) {
            await revealAndTap(
              t,
              key('workout-featured-exercises'),
              verticalIn(find.byType(WorkoutsScreen)),
            );
            await t.scrollUntilVisible(
              key('complete-workout-button'),
              250,
              scrollable: verticalIn(find.byType(WorkoutExercisesScreen)),
            );
            await t.pumpAndSettle();
          }
          final controls = t.widget<WorkoutCompletionControls>(
            find.byType(WorkoutCompletionControls),
          );
          expect(controls.allowRecoveryCompletion, isTrue);
          final button = t.widget<FilledButton>(key('complete-workout-button'));
          expect(find.text('Mark Workout Complete'), findsOneWidget);
          final gray = dark ? const Color(0xFF9CA8B3) : const Color(0xFF5C6873);
          expect(button.style!.backgroundColor!.resolve({}), gray);
          expect(
            t.getSize(key('complete-workout-button')).height,
            greaterThanOrEqualTo(44),
          );
          expect(find.text('Completed'), findsNothing);
          final staleTap = button.onPressed!;
          final gate = Completer<void>();
          f.api.gate = gate;
          await revealAndTap(
            t,
            key('complete-workout-button'),
            verticalIn(
              wide
                  ? find.byKey(
                      PageStorageKey((
                        'duo-workout-plan',
                        screen.user.accountId!,
                        'exercises',
                      )),
                    )
                  : find.byType(WorkoutExercisesScreen),
            ),
          );
          staleTap();
          await t.pump();
          expect(f.api.attempts, 1);
          expect(
            find.byType(DigiGymDialog),
            findsNothing,
          ); // One explicit tap, no set confirmation.
          expect(find.text('Completed'), findsNothing);
          if (wide) {
            expect(
              t
                  .widget<LinearProgressIndicator>(
                    key('workout-set-progress-bar'),
                  )
                  .value,
              0,
            );
          }
          gate.complete();
          await t.pumpAndSettle();
          expect(f.api.completionCalls, 1);
          expect(f.api.recordedDays, hasLength(1));
          expect(f.api.history, hasLength(2));
          expect(f.api.history.first, same(previous));
          expect(find.text('Completed'), findsOneWidget);
          expect(key('complete-workout-button'), findsNothing);
          expect(key('retry-completion-checkmarks'), findsNothing);
          final completed = key('recommended-workout-completed');
          final icon = t.widget<Icon>(
            find.descendant(of: completed, matching: find.byType(Icon)),
          );
          expect(icon.color, gray);
          expect(screen.checklist!.progressFor(assignment.plan!).total, 0);
          expect(screen.checklist!.progressFor(assignment.plan!).checked, 0);
          expect(f.checklistStore.values, checklistBefore);
          expect(f.customWorkoutStore.values, plansBefore);
          expect(screen.schedule!.workoutDays, weekdays);
          final details = WorkoutRecordDetails.decode(
            f.api.history.last.details,
          );
          expect(details.activeTime, isNull);
          expect(details.caloriesBurned, 0);
          expect(
            details.exercises,
            WorkoutRecordDetails.snapshot(assignment.plan!),
          );
          staleTap();
          await t.pumpAndSettle();
          expect(f.api.attempts, 1);
          expect(f.api.recordedDays, hasLength(1));
          if (!wide) {
            await t.tap(find.byType(BackButton));
            await t.pumpAndSettle();
          }
          final progress = t.widget<LinearProgressIndicator>(
            key('workout-set-progress-bar'),
          );
          expect(progress.value, 1);
          expect(progress.color, gray);
          await integration.destination(t, 0);
          expect(
            t
                .widget<CircularProgressIndicator>(
                  key('daily-overview-workout-ring'),
                )
                .value,
            1,
          );
          final home = t.widget<DailyOverviewCard>(
            find.byType(DailyOverviewCard),
          );
          expect(home.data.workout, OverviewWorkoutStatus.completed);
          expect(home.data.workoutDay, OverviewWorkoutDay.recovery);
          expect(find.text('Workout completed'), findsWidgets);
          expect(
            t
                .widget<DailyOverviewRings>(find.byType(DailyOverviewRings))
                .workoutColor,
            gray,
          );
          expect(t.takeException(), isNull);
          await t.pumpWidget(const SizedBox());
        },
      );
    }
  }

  testWidgets(
    'history reconciliation prevents duplicate recovery records, including reopening',
    (t) async {
      final f = RecoveryFixture();
      final screen = await workout(t, f);
      final plan = screen.schedule!
          .week(user: screen.user, date: integration.today)
          .firstWhere((d) => d.date == screen.checklist!.today)
          .plan!;
      // Existing completion arrives after the screen's initial history snapshot.
      final saved = CompletedWorkout(
        id: 7,
        authUserId: UuidValue.fromString(screen.user.accountId!),
        workoutName: plan.title,
        durationMinutes: plan.durationMinutes,
        completedAt: integration.today.toUtc(),
        details: jsonEncode(
          WorkoutRecordDetails(
            sessionId: 'already-saved',
            plannedSeconds: plan.estimatedSeconds,
            caloriesBurned: 0,
            exercises: WorkoutRecordDetails.snapshot(plan),
          ).toJson(),
        ),
      );
      f.api.history.add(saved);
      final scroll = verticalIn(
        find.byKey(
          PageStorageKey((
            'duo-workout-plan',
            screen.user.accountId!,
            'exercises',
          )),
        ),
      );
      await revealAndTap(t, key('complete-workout-button'), scroll);
      expect(find.text('Completed'), findsOneWidget);
      expect(f.api.attempts, 0);
      expect(f.api.completionCalls, 0);
      expect(f.api.recordedDays, isEmpty);
      expect(f.api.history, [saved]);
      await integration.destination(t, 0);
      await integration.destination(t, 1);
      expect(find.text('Completed'), findsOneWidget);
      expect(key('complete-workout-button'), findsNothing);
      expect(f.api.history, [saved]);
      await t.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'history failures, lost replies and streak retries never replay recovery completion',
    (t) async {
      final f = RecoveryFixture();
      final screen = await workout(t, f);
      final scroll = verticalIn(
        find.byKey(
          PageStorageKey((
            'duo-workout-plan',
            screen.user.accountId!,
            'exercises',
          )),
        ),
      );
      f.api.historyError = StateError('History unavailable');
      await revealAndTap(t, key('complete-workout-button'), scroll);
      expect(key('recovery-completion-error'), findsOneWidget);
      expect(f.api.completionCalls, 0);
      expect(find.text('Completed'), findsNothing);
      f.api.historyError = null;
      f.api.loseReply = true;
      await revealAndTap(t, key('complete-workout-button'), scroll);
      expect(screen.session!.phase, WorkoutSessionPhase.unconfirmed);
      expect(find.text('Completed'), findsNothing);
      expect(f.api.completionCalls, 1);
      expect(f.api.history, hasLength(1));
      f.api.failStreakWrite = true;
      await revealAndTap(t, key('check-workout-save'), scroll);
      expect(screen.session!.phase, WorkoutSessionPhase.saved);
      expect(find.text('Completed'), findsOneWidget);
      expect(screen.session!.streakPending, isTrue);
      final before = f.api.streak;
      f.api.failStreakWrite = false;
      await revealAndTap(
        t,
        find.widgetWithText(TextButton, 'Retry streak update'),
        scroll,
      );
      expect(screen.session!.streakPending, isFalse);
      expect(f.api.streak, before + 1);
      await screen.session!.retryStreak();
      expect(f.api.streak, before + 1);
      expect(f.api.completionCalls, 1);
      expect(f.api.attempts, 1);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'rest and custom recovery remain non-recording; Android and Do Today recovery require explicit completion',
    (t) async {
      final f = RecoveryFixture();
      f.api.workoutSchedules[f.api.restoredProfile!.accountId!] = [];
      await mount(t, f, native.rightRegions);
      await integration.destination(t, 1);
      final screen = t.widget<WorkoutsScreen>(find.byType(WorkoutsScreen));
      expect(find.byType(WorkoutCompletionControls), findsNothing);
      expect(key('complete-workout-button'), findsNothing);
      final plans = screen.schedule!.customPlans!;
      final custom = sample();
      await plans.save(custom);
      await plans.usePlan(custom.id);
      final recovery = recommendedWorkoutSelections(screen.user)
          .firstWhere((p) => p.isRecovery);
      await plans.copyRecommendedToDay(
        planId: custom.id,
        weekday: 0,
        expectedDay: custom.days[0],
        exercises: recovery.exercises,
        replaceExisting: true,
        canSave: () => true,
      );
      await t.pumpAndSettle();
      expect(key('complete-workout-button'), findsNothing);
      final stored = f.customWorkoutStore.values[plans.storageKey];
      final source = screen.schedule!.todayWorkout!;
      await source.assign(
        routine: recovery,
        date: source.today,
        canAssign: () => screen.session!.canStart,
      );
      await t.pumpAndSettle();
      expect(key('complete-workout-button'), findsOneWidget);
      expect(
        t
            .widget<WorkoutCompletionControls>(
              find.byType(WorkoutCompletionControls),
            )
            .allowRecoveryCompletion,
        isTrue,
      );
      expect(plans.activePlanId, custom.id);
      expect(f.customWorkoutStore.values[plans.storageKey], stored);
      expect(f.api.completionCalls, 0);
      expect(f.api.recordedDays, isEmpty);
      await t.pumpWidget(const SizedBox());
      final android = RecoveryFixture();
      await integration.mount(
        t,
        android,
        const Size(430, 900),
        platform: TargetPlatform.android,
      );
      await integration.destination(t, 1);
      expect(key('complete-workout-button'), findsNothing);
      expect(android.api.completionCalls, 0);
      expect(
        t
            .widget<LinearProgressIndicator>(key('workout-set-progress-bar'))
            .value,
        0,
      );
      await revealAndTap(
        t,
        key('workout-featured-exercises'),
        verticalIn(find.byType(WorkoutsScreen)),
      );
      final details = find.byType(WorkoutExercisesScreen);
      await t.scrollUntilVisible(
        key('complete-workout-button'),
        200,
        scrollable: verticalIn(details),
      );
      await t.pumpAndSettle();
      expect(
        t
            .widget<WorkoutCompletionControls>(
              find.byType(WorkoutCompletionControls),
            )
            .allowRecoveryCompletion,
        isTrue,
      );
      expect(android.api.completionCalls, 0);
      await revealAndTap(
        t,
        key('complete-workout-button'),
        verticalIn(details),
      );
      expect(android.api.completionCalls, 1);
      expect(android.api.recordedDays, hasLength(1));
      expect(find.text('Completed'), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );
}

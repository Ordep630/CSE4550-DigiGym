import 'dart:convert';

import 'package:digigym/data/recommended_workout_routines.dart';
import 'package:digigym/models/daily_overview.dart';
import 'package:digigym/models/workout_record_details.dart';
import 'package:digigym/screens/workouts_screen.dart';
import 'package:digigym/services/workout_scheduling.dart';
import 'package:digigym/widgets/workout_overview.dart';
import 'package:digigym/widgets/workout_set_progress.dart';
import 'package:digigym_backend_client/digigym_backend_client.dart'
    show CompletedWorkout, UuidValue;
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

  test(
    'recovery uses exact confirmed receipts without borrowing other activity',
    () {
      final f = integration.IntegrationFixture();
      final user = f.api.restoredProfile!;
      final date = DateUtils.dateOnly(integration.today);
      final day = WorkoutScheduling.week(
        user: user,
        workoutDays: {0, 1},
        date: date,
      ).singleWhere((d) => d.date == date);
      final plan = day.plan!;
      expect(plan.isRecovery, isTrue);
      final receipt = CompletedWorkout(
        id: 7,
        authUserId: UuidValue.fromString(user.accountId!),
        workoutName: plan.title,
        durationMinutes: plan.durationMinutes,
        completedAt: date,
        details: jsonEncode(
          WorkoutRecordDetails(
            sessionId: 'confirmed-recovery',
            plannedSeconds: plan.estimatedSeconds,
            caloriesBurned: 0,
            exercises: WorkoutRecordDetails.snapshot(plan),
          ).toJson(),
        ),
      );
      DailyOverviewData data(
        List<CompletedWorkout> rows, {
        bool enabled = true,
      }) => DailyOverviewData.read(
        accountId: user.accountId,
        now: date,
        history: rows,
        historyStatus: OverviewHistoryStatus.ready,
        calories: 0,
        target: 2000,
        assignment: day,
        allowRecoveryCompletion: enabled,
      );
      expect(data([]).workoutIndicatorProgress, 0);
      expect(data([receipt]).workoutIndicatorProgress, 1);
      for (final other in [
        receipt.copyWith(id: 0),
        receipt.copyWith(
          authUserId: UuidValue.fromString(
            '00000000-0000-4000-8000-000000000999',
          ),
        ),
        receipt.copyWith(completedAt: date.subtract(const Duration(days: 1))),
        receipt.copyWith(workoutName: 'Another workout'),
        receipt.copyWith(details: '{}'),
        receipt.copyWith(
          details: jsonEncode(
            WorkoutRecordDetails(
              sessionId: 'other-prescription',
              plannedSeconds: plan.estimatedSeconds + 1,
              exercises: WorkoutRecordDetails.snapshot(plan),
            ).toJson(),
          ),
        ),
      ]) {
        expect(data([other]).workoutIndicatorProgress, 0);
        expect(data([other, receipt]).workoutIndicatorProgress, 1);
      }
      // Existing activity remains in history and the weekly consistency count.
      expect(
        data([receipt.copyWith(workoutName: 'Another workout')]).activeDays,
        1,
      );
      expect(data([], enabled: false).workoutIndicatorProgress, 1);
      final yesterday = date.subtract(const Duration(days: 1));
      expect(
        DailyOverviewData.recoveryReceipt(
          accountId: user.accountId,
          plan: plan,
          date: yesterday,
          history: [receipt.copyWith(completedAt: yesterday)],
        ),
        isNotNull,
      );
      final rest = WorkoutScheduling.week(
        user: user,
        workoutDays: {},
        date: date,
      ).singleWhere((d) => d.date == date);
      final restData = DailyOverviewData.read(
        accountId: user.accountId,
        now: date,
        history: const [],
        historyStatus: OverviewHistoryStatus.ready,
        calories: 0,
        target: 2000,
        assignment: rest,
        allowRecoveryCompletion: true,
      );
      expect(restData.workoutProgress, 0);
      expect(restData.workoutIndicatorProgress, 1);
    },
  );

  for (final wide in [false, true]) {
    testWidgets(
      'Duo assignment titles remain correct without source attribution wide=$wide',
      (t) async {
        final f = integration.IntegrationFixture();
        await mount(
          t,
          f,
          wide ? native.rightRegions : native.outerPortraitRegions,
        );
        await integration.destination(t, 1);
        final screen = t.widget<WorkoutsScreen>(find.byType(WorkoutsScreen));
        final schedule = screen.schedule!;
        final date = screen.checklist!.today;
        void presentation(String title, String source) {
          final card = key('workout-featured');
          expect(
            find.descendant(of: card, matching: find.text(title)),
            findsOneWidget,
          );
          expect(
            find.descendant(of: card, matching: find.text(source)),
            findsNothing,
          );
          final label = key('workout-set-progress-label');
          expect(t.widget<Text>(label).textAlign, TextAlign.right);
          expect(
            t.getRect(label).right,
            closeTo(t.getRect(key('workout-set-progress-bar')).right, .01),
          );
        }

        Future<void> select(int weekday) async {
          final day = schedule
              .week(user: screen.user, date: date)
              .singleWhere((d) => d.date.weekday == weekday);
          await revealAndTap(
            t,
            key('week-day-${day.date.toIso8601String().split('T').first}'),
            verticalIn(find.byType(WorkoutsScreen)),
          );
        }

        final defaultPlan = schedule
            .week(user: screen.user, date: date)
            .singleWhere((d) => d.date == date)
            .plan!;
        presentation(defaultPlan.title, 'DigiGym Plan');
        await select(DateTime.wednesday);
        final preview = schedule
            .week(user: screen.user, date: date)
            .singleWhere((d) => d.date.weekday == DateTime.wednesday)
            .plan!;
        presentation(preview.title, 'DigiGym Plan');
        await select(DateTime.monday);
        final plans = schedule.customPlans!;
        final custom = sample(name: 'My Strength Plan');
        await plans.save(custom);
        await plans.usePlan(custom.id);
        await t.pumpAndSettle();
        presentation('Custom Workout', custom.name);
        expect(
          t
              .widget<WorkoutOverview>(find.byType(WorkoutOverview).first)
              .plan
              .title,
          custom.name,
        );
        final routine = recommendedWorkoutSelections(screen.user)[4];
        await plans.copyRecommendedToDay(
          planId: custom.id,
          weekday: 0,
          expectedDay: custom.days[0],
          exercises: routine.exercises,
          workoutTitle: routine.title,
          replaceExisting: true,
          canSave: () => true,
        );
        await t.pumpAndSettle();
        presentation(routine.title, custom.name);
        final savedPlan = jsonEncode(plans.plans.single.toJson());
        final source = schedule.todayWorkout!;
        expect(
          await source.assign(
            routine: routine,
            date: date,
            canAssign: () => true,
          ),
          isTrue,
        );
        await t.pumpAndSettle();
        presentation(routine.title, 'Recommended');
        expect(plans.activePlanId, custom.id);
        expect(jsonEncode(plans.plans.single.toJson()), savedPlan);
        await select(DateTime.tuesday);
        presentation('Custom Workout', custom.name);
        await select(DateTime.monday);
        presentation(routine.title, 'Recommended');
        expect(f.api.completionCalls, 0);
        expect(f.api.recordedDays, isEmpty);
        expect(f.api.history, isEmpty);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );
  }

  testWidgets('Android retains plan titles and neutral recovery presentation', (
    t,
  ) async {
    final f = integration.IntegrationFixture();
    f.api.workoutSchedules[f.api.restoredProfile!.accountId!] = [0, 1];
    await integration.mount(
      t,
      f,
      const Size(430, 900),
      platform: TargetPlatform.android,
    );
    expect(
      t
          .widget<CircularProgressIndicator>(key('daily-overview-workout-ring'))
          .value,
      1,
    );
    await integration.destination(t, 1);
    expect(
      t.widget<LinearProgressIndicator>(key('workout-set-progress-bar')).value,
      1,
    );
    final screen = t.widget<WorkoutsScreen>(find.byType(WorkoutsScreen));
    final plans = screen.schedule!.customPlans!;
    final custom = sample(name: 'Android Plan');
    await plans.save(custom);
    await plans.usePlan(custom.id);
    await t.pumpAndSettle();
    final card = t.widget<WorkoutOverview>(find.byType(WorkoutOverview).first);
    expect(card.displayTitle, isNull);
    expect(
      find.descendant(
        of: key('workout-featured'),
        matching: find.text(custom.name),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(WorkoutSetProgress),
        matching: find.text(custom.name),
      ),
      findsNothing,
    );
    expect(t.getSize(key('workout-set-progress-bar')).height, 9);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });
}

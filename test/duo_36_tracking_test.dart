import 'dart:convert';

import 'package:digigym/models/custom_workout_plan.dart';
import 'package:digigym/models/daily_overview.dart';
import 'package:digigym/models/exercise.dart';
import 'package:digigym/models/workout_checklist.dart';
import 'package:digigym/models/workout_plan.dart';
import 'package:digigym/services/workout_checklist_controller.dart';
import 'package:digigym/services/workout_scheduling.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:digigym_backend_client/digigym_backend_client.dart'
    show WorkoutOutcome;

import 'daily_overview_test.dart' as saved;

import 'fit_115_flows_test.dart' as fit;
import 'local_workout_plans_test.dart' show sample;
import 'support/memory_schedule_storage.dart';
import 'workout_streak_dialog_test.dart' show entry;

void main() {
  final user = fit.account()
    ..fitnessLevel = 'Intermediate'
    ..fitnessGoal = 'Build Muscle'
    ..workoutTime = 30;
  final recommended = WorkoutPlan.forUser(user);
  var now = DateTime(2026, 11, 23, 12);
  late MemoryScheduleStorage memory;
  setUp(() {
    memory = MemoryScheduleStorage();
    now = DateTime(2026, 11, 23, 12);
  });
  AssignedWorkoutDay day(CustomWorkoutPlan plan, {DateTime? date}) =>
      WorkoutScheduling.customWeek(
        user: user,
        custom: plan,
        date: date ?? now,
      ).firstWhere(
        (d) =>
            d.date ==
            DateTime(
              (date ?? now).year,
              (date ?? now).month,
              (date ?? now).day,
            ),
      );
  WorkoutChecklistController controller({String owner = fit.accountId}) =>
      WorkoutChecklistController(
        accountId: owner,
        plans: [recommended],
        storage: memory,
        clock: () => now,
      );
  DailyOverviewData overview(
    WorkoutChecklistController c,
    AssignedWorkoutDay assigned,
  ) => DailyOverviewData.read(
    accountId: fit.accountId,
    now: now,
    history: [],
    historyStatus: OverviewHistoryStatus.ready,
    calories: 0,
    target: 2000,
    assignment: assigned,
    checklist: assigned.plan == null ? null : c.progressFor(assigned.plan!),
  );

  test('custom marks, undo and Home fraction survive a controlled controller restart', () async {
    final assigned = day(sample());
    final plan = assigned.plan!;
    var c = controller();
    c.registerCustomPlans(c.accountId, [plan]);
    await c.refreshDate();
    expect(c.progressFor(plan).fraction, 0);
    for (var i = 0; i < 3; i++) {
      expect(await c.toggle(plan, 0, i), true);
      expect(overview(c, assigned).workoutProgress, (i + 1) / 3);
    }
    expect(overview(c, assigned).workout, OverviewWorkoutStatus.marked);
    expect(overview(c, assigned).activeDays, 0);
    await c.toggle(plan, 0, 1);
    expect(c.progressFor(plan).checked, 2);
    c.dispose();
    c = controller();
    c.registerCustomPlans(c.accountId, [plan]);
    await c.refreshDate();
    expect(c.progressFor(plan).checked, 2);
    expect(c.isChecked(plan, 0, 1), false);
    expect(overview(c, assigned).workoutProgress, closeTo(2 / 3, .0001));
    c.dispose();
  });
  test(
    'custom plan, weekday, exercise ID, prescription, user and date isolation',
    () async {
      final custom = sample();
      final a = day(custom).plan!;
      final second = sample(name: custom.name);
      final b = day(second).plan!;
      final sameExercisesOtherDay = CustomWorkoutPlan(
        id: custom.id,
        name: custom.name,
        days: [custom.days[0], custom.days[0], ...custom.days.skip(2)],
      );
      final tuesday = day(
        sameExercisesOtherDay,
        date: DateTime(2026, 11, 24),
      ).plan!;
      final edited = CustomWorkoutPlan(
        id: custom.id,
        name: custom.name,
        days: [
          CustomWorkoutDay(
            rest: false,
            exercises: [
              CustomWorkoutExercise(
                id: custom.days[0].exercises[0].id,
                catalogId: custom.days[0].exercises[0].catalogId,
                exercise: Exercise(
                  name: 'Bodyweight Squats',
                  sets: '4 x 12',
                  description: 'Controlled squats.',
                ),
              ),
            ],
          ),
          ...custom.days.skip(1),
        ],
      );
      final e = day(edited).plan!;
      final c = controller();
      c.registerCustomPlans(c.accountId, [a]);
      await c.refreshDate();
      await c.toggle(a, 0, 0);
      c.registerCustomPlans(c.accountId, [b, tuesday, e]);
      for (final p in [b, tuesday, e, recommended]) {
        expect(c.progressFor(p).checked, 0);
        expect(workoutChecklistPlanId(p), isNot(workoutChecklistPlanId(a)));
      }
      expect(
        await c.toggle(a, 0, 1),
        false,
      ); // deleted/retired prescription cannot mutate.
      c.registerCustomPlans(c.accountId, [a]);
      expect(c.progressFor(a).checked, 1);
      final other = controller(owner: fit.secondAccountId);
      other.registerCustomPlans(other.accountId, [a]);
      await other.refreshDate();
      expect(other.progressFor(a).checked, 0);
      expect(
        () => c.registerCustomPlans(other.accountId, [a]),
        throwsArgumentError,
      );
      now = DateTime(2026, 11, 24, 12);
      await c.refreshDate();
      expect(c.progressFor(a).checked, 0);
      now = DateTime(2026, 11, 23, 12);
      await c.refreshDate();
      expect(c.progressFor(a).checked, 1);
      c.dispose();
      other.dispose();
    },
  );
  test(
    'malformed storage is preserved and failed writes do not publish progress',
    () async {
      final a = day(sample()).plan!;
      final c = controller();
      c.registerCustomPlans(c.accountId, [a]);
      await c.refreshDate();
      memory.writeError = StateError('unavailable');
      expect(await c.toggle(a, 0, 0), false);
      expect(c.progressFor(a).checked, 0);
      memory.writeError = null;
      await c.toggle(a, 0, 0);
      final key = memory.values.keys.single;
      final raw = jsonDecode(memory.values[key]!) as Map<String, dynamic>;
      raw['account'] = fit.secondAccountId;
      memory.values[key] = jsonEncode(raw);
      final invalid = memory.values[key];
      c.dispose();
      final reopened = controller();
      reopened.registerCustomPlans(reopened.accountId, [a]);
      await reopened.refreshDate();
      expect(reopened.ready, false);
      expect(await reopened.toggle(a, 0, 0), false);
      expect(memory.values[key], invalid);
      reopened.dispose();
    },
  );
  test(
    'rest/recovery and zero totals cannot manufacture completion or activity',
    () async {
      final c = controller();
      await c.refreshDate();
      final rest = day(sample(), date: DateTime(2026, 11, 25));
      now = DateTime(2026, 11, 25, 12);
      await c.refreshDate();
      expect(overview(c, rest).workoutDay, OverviewWorkoutDay.rest);
      expect(overview(c, rest).workoutProgress, 0);
      expect(overview(c, rest).activeDays, 0);
      final recovery = WorkoutPlan.alternativesForUser(user)
          .firstWhere((p) => p.isRecovery);
      final assignment = AssignedWorkoutDay(
        date: DateTime(2026, 11, 25),
        configured: true,
        isWorkout: true,
        plan: recovery,
      );
      expect(overview(c, assignment).workoutDay, OverviewWorkoutDay.recovery);
      expect(c.progressFor(recovery).fraction, 0);
      expect(await c.toggle(recovery, 0, 0), false);
      expect(
        WorkoutChecklistProgress(
          accountId: 'a',
          date: DateTime(2026),
          planId: 'empty',
          checked: 0,
          total: 0,
        ).fraction,
        0,
      );
      c.dispose();
    },
  );
  test('iOS current set display shares the local fraction while partial History remains intact', () async {
    final assigned = day(sample());
    final c = controller();
    c.registerCustomPlans(c.accountId, [assigned.plan!]);
    await c.refreshDate();
    final partial = saved.row(
      55,
      now,
      outcome: WorkoutOutcome.partiallyCompleted,
      progress: .5,
      prescribed: 6,
      fulfilled: 3,
    );
    DailyOverviewData read() => DailyOverviewData.read(
      accountId: fit.accountId,
      now: now,
      history: [partial],
      historyStatus: OverviewHistoryStatus.ready,
      calories: 0,
      target: 2000,
      assignment: assigned,
      checklist: c.progressFor(assigned.plan!),
      preferLocalSetProgress: true,
    );
    expect(read().workoutProgress, 0);
    await c.toggle(assigned.plan!, 0, 0);
    expect(read().workoutProgress, closeTo(1 / 3, .0001));
    expect(partial.recordedCompletion, .5);
    expect(partial.id, 55);
    expect(read().activeDays, 1);
    c.dispose();
  });
  test('authoritative recommended completion is retained when local custom marks exist', () async {
    final assigned = day(sample());
    final c = controller();
    c.registerCustomPlans(c.accountId, [assigned.plan!]);
    await c.refreshDate();
    await c.toggle(assigned.plan!, 0, 0);
    final data = DailyOverviewData.read(
      accountId: fit.accountId,
      now: now,
      history: [entry(12, now)],
      historyStatus: OverviewHistoryStatus.ready,
      calories: 0,
      target: 2000,
      assignment: assigned,
      checklist: c.progressFor(assigned.plan!),
    );
    expect(data.workout, OverviewWorkoutStatus.logged);
    expect(data.workoutProgress, 1);
    expect(data.activeDays, 1);
    c.dispose();
  });
}

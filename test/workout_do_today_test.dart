import 'dart:async';
import 'dart:convert';

import 'package:digigym/data/recommended_workout_routines.dart';
import 'package:digigym/models/workout_checklist.dart';
import 'package:digigym/models/workout_plan.dart';
import 'package:digigym/models/workout_record_details.dart';
import 'package:digigym/services/local_workout_plans.dart';
import 'package:digigym/services/local_workout_today.dart';
import 'package:digigym/services/workout_checklist_controller.dart';
import 'package:digigym/services/workout_schedule_controller.dart';
import 'package:digigym/services/workout_session_controller.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fit_115_flows_test.dart' as fit;
import 'local_workout_plans_test.dart' show sample;
import 'support/memory_schedule_storage.dart';
import 'workout_schedule_test.dart'
    show accountA, accountB, scheduleUser, authenticatedApi;

void main() {
  test('all 11 routines retain exact snapshot identity, prescriptions, rest, recovery and calorie estimates', () {
    for (final level in ['Beginner', 'Intermediate', 'Advanced']) {
      final u = scheduleUser(level: level);
      final routines = recommendedWorkoutSelections(u);
      expect(routines.length, 11);
      for (final plan in routines) {
        final copy = WorkoutPlan.fromDailySnapshot(
          jsonDecode(jsonEncode(plan.toDailySnapshot())),
        );
        expect(workoutChecklistPlanId(copy), workoutChecklistPlanId(plan));
        expect(copy.toDailySnapshot(), plan.toDailySnapshot());
        expect(copy.estimatedSeconds, plan.estimatedSeconds);
        expect(copy.caloriesBurned, plan.caloriesBurned);
        expect(copy.isRecovery, plan.isRecovery);
        expect(copy.customPlanId, isNull);
      }
    }
    final plan = recommendedWorkoutSelections(scheduleUser()).last;
    expect(
      () => WorkoutPlan.fromDailySnapshot({
        ...plan.toDailySnapshot(),
        'recovery': 'true',
      }),
      throwsFormatException,
    );
    expect(
      () => WorkoutPlan.fromDailySnapshot({
        ...plan.toDailySnapshot(),
        'weightKg': -1,
      }),
      throwsFormatException,
    );
  });

  test('override persists across reopening; overlays only today after custom scheduling and expires without writes', () async {
    var now = DateTime(2026, 11, 29, 12);
    final memory = MemoryScheduleStorage()..values['history'] = 'kept';
    final api = authenticatedApi(accountA)
      ..workoutSchedules[accountA] = [1, 3, 5];
    final u = scheduleUser();
    final plans = LocalWorkoutPlans(accountId: accountA, storage: memory);
    final schedule = WorkoutScheduleController(accountId: accountA, api: api);
    final source = LocalWorkoutToday(
      accountId: accountA,
      storage: memory,
      clock: () => now,
    );
    addTearDown(plans.dispose);
    addTearDown(schedule.dispose);
    addTearDown(source.dispose);
    await plans.initialize();
    await plans.save(sample());
    await plans.usePlan(plans.plans.single.id);
    await schedule.initialize();
    schedule.bindCustomPlans(plans);
    schedule.bindTodayWorkout(source);
    await source.initialize();
    final normal = schedule.week(user: u, date: now);
    final active = plans.activePlanId;
    final savedPlans = memory.values[plans.storageKey];
    final routine = recommendedWorkoutSelections(u)[4];
    expect(
      await source.assign(
        routine: routine,
        date: source.today,
        canAssign: () => true,
      ),
      isTrue,
    );
    final effective = schedule.week(user: u, date: now);
    for (var i = 0; i < 7; i++) {
      if (normal[i].date == source.today) {
        expect(effective[i].isTodayOverride, isTrue);
        expect(effective[i].customPlanId, isNull);
        expect(
          workoutChecklistPlanId(effective[i].plan!),
          workoutChecklistPlanId(routine),
        );
      } else {
        expect(
          workoutChecklistPlanIdOrNull(effective[i].plan),
          workoutChecklistPlanIdOrNull(normal[i].plan),
        );
        expect(effective[i].customPlanId, normal[i].customPlanId);
        expect(effective[i].isWorkout, normal[i].isWorkout);
      }
    }
    final reopen = LocalWorkoutToday(
      accountId: accountA,
      storage: memory,
      clock: () => now,
    );
    addTearDown(reopen.dispose);
    await reopen.initialize();
    schedule.bindTodayWorkout(reopen);
    expect(
      workoutChecklistPlanId(reopen.plan!),
      workoutChecklistPlanId(routine),
    );
    expect(plans.activePlanId, active);
    expect(memory.values[plans.storageKey], savedPlans);
    expect(api.workoutSchedules[accountA], [1, 3, 5]);
    final before = Map<String, String>.of(memory.values);
    final writes = memory.writes;
    now = DateTime(now.year, now.month, now.day + 1, 1);
    expect(reopen.plan, isNull);
    await reopen.refreshDate();
    expect(schedule.hasTodayOverride, isFalse);
    expect(
      schedule.week(user: u, date: now).any((d) => d.isTodayOverride),
      isFalse,
    );
    expect(memory.values, before);
    expect(memory.writes, writes);
  });

  test('queued authorization, stale dates, write failures, and account scope preserve existing data', () async {
    final now = DateTime(2026, 11, 29, 12);
    final memory = MemoryScheduleStorage();
    final a = LocalWorkoutToday(
      accountId: accountA,
      storage: memory,
      clock: () => now,
    );
    final b = LocalWorkoutToday(
      accountId: accountB,
      storage: memory,
      clock: () => now,
    );
    addTearDown(a.dispose);
    addTearDown(b.dispose);
    await a.initialize();
    await b.initialize();
    final routines = recommendedWorkoutSelections(scheduleUser());
    expect(
      await a.assign(
        routine: routines[4],
        date: a.today,
        canAssign: () => true,
      ),
      isTrue,
    );
    expect(b.plan, isNull);
    final gate = Completer<void>();
    memory.writeWait = gate.future;
    final first = a.assign(
      routine: routines[5],
      date: a.today,
      canAssign: () => true,
    );
    var authorized = true;
    final queued = a.assign(
      routine: routines[6],
      date: a.today,
      canAssign: () => authorized,
    );
    await Future<void>.delayed(Duration.zero);
    authorized = false;
    gate.complete();
    expect(await first, isTrue);
    expect(await queued, isFalse);
    final before = Map<String, String>.of(memory.values);
    expect(
      await a.assign(
        routine: routines[7],
        date: DateTime(2026, 11, 28),
        canAssign: () => true,
      ),
      isFalse,
    );
    memory.writeError = StateError('disk unavailable');
    expect(
      await a.assign(
        routine: routines[7],
        date: a.today,
        canAssign: () => true,
      ),
      isFalse,
    );
    expect(memory.values, before);
    expect(
      workoutChecklistPlanId(a.plan!),
      workoutChecklistPlanId(routines[5]),
    );
    memory.writeError = null;
    memory.values[b.storageKey] = memory.values[a.storageKey]!;
    await b.refreshDate(retry: true);
    expect(b.ready, isFalse);
    expect(b.plan, isNull);
    expect(
      await b.assign(
        routine: routines[7],
        date: b.today,
        canAssign: () => true,
      ),
      isFalse,
    );
    expect(memory.values[b.storageKey], before[a.storageKey]);
  });

  test('explicit recommendation completion keeps normal history, checklist and streak safeguards while custom plan stays active', () async {
    final api = fit.FitApi();
    final u = api.restoredProfile!;
    final now = fit.completionTime.toLocal();
    final memory = MemoryScheduleStorage();
    final source = LocalWorkoutToday(
      accountId: fit.accountId,
      storage: memory,
      clock: () => now,
    );
    final plans = LocalWorkoutPlans(accountId: fit.accountId, storage: memory);
    final schedule = WorkoutScheduleController(
      accountId: fit.accountId,
      api: api,
    );
    final session = WorkoutSessionController(
      accountId: fit.accountId,
      api: api,
      storage: MemoryScheduleStorage(),
    );
    final checklist = WorkoutChecklistController(
      accountId: fit.accountId,
      plans: [WorkoutPlan.forUser(u), ...WorkoutPlan.alternativesForUser(u)],
      storage: MemoryScheduleStorage(),
      clock: () => now,
    );
    addTearDown(source.dispose);
    addTearDown(plans.dispose);
    addTearDown(schedule.dispose);
    addTearDown(session.dispose);
    addTearDown(checklist.dispose);
    await source.initialize();
    await plans.initialize();
    await plans.save(sample());
    await plans.usePlan(plans.plans.single.id);
    await schedule.initialize();
    schedule.bindCustomPlans(plans);
    schedule.bindTodayWorkout(source);
    await session.initialize();
    await checklist.refreshDate();
    final original = memory.values[plans.storageKey];
    final selected = recommendedWorkoutSelections(u)[4];
    expect(
      await source.assign(
        routine: selected,
        date: source.today,
        canAssign: () => session.canStart,
      ),
      isTrue,
    );
    final assigned = schedule
        .week(user: u, date: now)
        .firstWhere((d) => d.date == source.today);
    checklist.registerTodayOverride(fit.accountId, assigned.plan);
    expect(await checklist.toggle(assigned.plan!, 0, 0), isTrue);
    expect(checklist.progressFor(assigned.plan!).checked, 1);
    expect(session.phase, isNull);
    expect(api.completionCalls, 0);
    expect(api.recordedDays, isEmpty);
    await session.markCompleted(assigned.plan!);
    expect(api.completionCalls, 1);
    expect(api.recordedDays, hasLength(1));
    final receipt = checklist.confirmedReceiptFor(
      assigned.plan!,
      session.history.value,
      date: source.today,
    );
    expect(receipt, isNotNull);
    expect(
      await checklist.confirmRecommended(
        assigned.plan!,
        date: source.today,
        receipt: receipt!,
        canComplete: () => true,
      ),
      isTrue,
    );
    expect(checklist.progressFor(assigned.plan!).fraction, 1);
    expect(
      WorkoutRecordDetails.decode(api.history.single.details).caloriesBurned,
      selected.caloriesBurned,
    );
    expect(memory.values[plans.storageKey], original);
    final recovery = recommendedWorkoutSelections(u)
        .firstWhere((p) => p.isRecovery);
    await source.assign(
      routine: recovery,
      date: source.today,
      canAssign: () => session.canStart,
    );
    expect(source.plan!.isRecovery, isTrue);
    await session.markCompleted(recovery);
    expect(api.completionCalls, 1); // Recovery completion remains unavailable.
    expect(api.recordedDays, hasLength(1));
    expect(api.history.single.id, receipt.id);
  });
}

String? workoutChecklistPlanIdOrNull(WorkoutPlan? plan) =>
    plan == null ? null : workoutChecklistPlanId(plan);

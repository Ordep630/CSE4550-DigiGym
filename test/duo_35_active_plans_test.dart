import 'dart:async';
import 'dart:convert';

import 'package:digigym/models/custom_workout_plan.dart';
import 'package:digigym/services/local_workout_plans.dart';
import 'package:digigym/services/local_meal_plan_preference.dart';
import 'package:digigym/services/nutrition_controller.dart';
import 'package:digigym/services/workout_schedule_controller.dart';
import 'package:flutter_test/flutter_test.dart';

import 'local_workout_plans_test.dart' show sample;
import 'fit_115_flows_test.dart' as fit;
import 'support/memory_schedule_storage.dart';
import 'support/memory_nutrition_source.dart';

void main() {
  test('old local documents retain plans; active selection survives reopen and edits', () async {
    final memory = MemoryScheduleStorage();
    var store = LocalWorkoutPlans(accountId: fit.accountId, storage: memory);
    final plan = sample();
    memory.values[store.storageKey] = jsonEncode({
      'version': 1,
      'plans': [plan.toJson()],
    });
    await store.initialize();
    expect(store.activePlan, isNull);
    expect(await store.usePlan(plan.id), isTrue);
    store.dispose();
    store = LocalWorkoutPlans(accountId: fit.accountId, storage: memory);
    await store.initialize();
    expect(store.activePlan!.id, plan.id);
    final edited = CustomWorkoutPlan(
      id: plan.id,
      name: 'Updated routine',
      days: plan.days,
    );
    expect(await store.save(edited), isTrue);
    expect(store.activePlan!.name, 'Updated routine');
    expect(
      store.activePlan!.days.first.exercises.first.id,
      plan.days.first.exercises.first.id,
    );
    expect(await store.usePlan(null), isTrue);
    expect(store.activePlan, isNull);
    expect(store.plans.single.id, plan.id);
    store.dispose();
  });
  test('selection and deletion share atomic storage and serialize repeated actions', () async {
    final memory = MemoryScheduleStorage();
    final store = LocalWorkoutPlans(accountId: fit.accountId, storage: memory);
    await store.initialize();
    final a = sample();
    final b = sample(name: 'Second');
    await store.save(a);
    await store.save(b);
    final gate = Completer<void>();
    memory.writeWait = gate.future;
    final first = store.usePlan(a.id);
    final second = store.usePlan(b.id);
    final deletion = store.delete(b.id);
    gate.complete();
    expect(await first, isTrue);
    expect(await second, isTrue);
    expect(await deletion, isTrue);
    expect(store.activePlan, isNull);
    final reopened = LocalWorkoutPlans(
      accountId: fit.accountId,
      storage: memory,
    );
    await reopened.initialize();
    expect(reopened.activePlan, isNull);
    expect(reopened.plans.single.id, a.id);
    reopened.dispose();
    store.dispose();
  });
  test('failed activation never publishes or overwrites selection; accounts stay isolated', () async {
    final memory = MemoryScheduleStorage();
    final a = LocalWorkoutPlans(accountId: fit.accountId, storage: memory);
    await a.initialize();
    final plan = sample();
    await a.save(plan);
    final before = memory.values[a.storageKey];
    memory.writeError = StateError('device full');
    expect(await a.usePlan(plan.id), isFalse);
    expect(a.activePlan, isNull);
    expect(memory.values[a.storageKey], before);
    memory.writeError = null;
    expect(await a.usePlan(plan.id), isTrue);
    final b = LocalWorkoutPlans(accountId: 'another-account', storage: memory);
    await b.initialize();
    expect(b.activePlan, isNull);
    expect(b.plans, isEmpty);
    a.dispose();
    b.dispose();
  });
  test('stale or malformed active identities fall back without erasing saved plans', () async {
    final memory = MemoryScheduleStorage();
    final plan = sample();
    for (final id in ['missing-id', 45, null]) {
      final store = LocalWorkoutPlans(
        accountId: fit.accountId,
        storage: memory,
      );
      final raw = jsonEncode({
        'version': 1,
        'activePlanId': id,
        'plans': [plan.toJson()],
      });
      memory.values[store.storageKey] = raw;
      await store.initialize();
      expect(store.ready, isTrue);
      expect(store.activePlan, isNull);
      expect(store.plans.single.id, plan.id);
      expect(memory.values[store.storageKey], raw);
      store.dispose();
    }
  });
  test('one schedule resolver maps custom Monday-first plans to Sunday-first weeks', () async {
    final api = fit.FitApi();
    final user = fit.account();
    final memory = MemoryScheduleStorage();
    final store = LocalWorkoutPlans(
      accountId: user.accountId!,
      storage: memory,
    );
    await store.initialize();
    final plan = sample();
    await store.save(plan);
    final schedule = WorkoutScheduleController(
      accountId: user.accountId,
      api: api,
    );
    await schedule.initialize();
    schedule.bindCustomPlans(store);
    final today = DateTime(2026, 11, 23);
    final recommended = schedule
        .week(user: user, date: today)
        .map((d) => (d.date, d.isWorkout, d.plan?.title))
        .toList();
    final savedDays = schedule.workoutDays;
    await store.usePlan(plan.id);
    final week = schedule.week(user: user, date: today);
    expect(week[0].isWorkout, isFalse); // Sunday is custom day 7.
    expect(week[1].plan!.exercises.single.name, 'Bodyweight Squats');
    expect(week[1].plan!.exercises.single.setCount, 3);
    expect(week[2].plan!.exercises.single.secondsPerSet, 45);
    expect(week[3].isWorkout, isFalse);
    expect(week[1].customPlanId, plan.id);
    final waitingSchedule = WorkoutScheduleController(
      accountId: user.accountId,
      api: api,
    );
    waitingSchedule.bindCustomPlans(store);
    expect(waitingSchedule.assignmentLoading, isFalse);
    expect(
      waitingSchedule.week(user: user, date: today)[1].customPlanId,
      plan.id,
    );
    final otherStore = LocalWorkoutPlans(
      accountId: 'other-account',
      storage: memory,
    );
    expect(
      () => waitingSchedule.bindCustomPlans(otherStore),
      throwsArgumentError,
    );
    waitingSchedule.dispose();
    otherStore.dispose();
    expect(
      schedule.canEdit,
      isFalse,
    ); // Custom editing uses the existing planner.
    expect(schedule.workoutDays, savedDays);
    expect(api.completionCalls, 0);
    expect(api.history, isEmpty);
    await store.delete(plan.id);
    expect(
      schedule
          .week(user: user, date: today)
          .map((d) => (d.date, d.isWorkout, d.plan?.title))
          .toList(),
      recommended,
    );
    schedule.dispose();
    store.dispose();
  });
  test(
    'meal preference reopens, switches accounts and reports storage failures',
    () async {
      final memory = MemoryScheduleStorage();
      var pref = LocalMealPlanPreference(
        accountId: fit.accountId,
        storage: memory,
      );
      await pref.initialize();
      expect(await pref.select(12), isTrue);
      pref.dispose();
      pref = LocalMealPlanPreference(accountId: fit.accountId, storage: memory);
      await pref.initialize();
      expect(pref.planId, 12);
      memory.writeError = StateError('full');
      expect(await pref.select(14), isFalse);
      expect(pref.planId, 12);
      final other = LocalMealPlanPreference(
        accountId: 'another-account',
        storage: memory,
      );
      await other.initialize();
      expect(other.planId, isNull);
      expect(pref.error, isNotNull);
      pref.dispose();
      other.dispose();
    },
  );
  test('meal activation references owned plans without changing food or planned meals', () async {
    final source = MemoryNutritionSource();
    final memory = MemoryScheduleStorage();
    final a = await source.createPlan('First');
    final b = await source.createPlan('Second');
    var c = NutritionController(
      source: source,
      accountId: source.ownerId!,
      mealPlanPreferenceStorage: memory,
    );
    await c.initialize();
    await c.mealPlanPreference.initialize();
    final initialRows = [...source.rows];
    final initialPlans = source.savedPlans.map((p) => p.id).toList();
    expect(await c.useMealPlan(a.id!), isTrue);
    expect(await c.useMealPlan(b.id!), isTrue);
    expect(await c.useMealPlan(999999), isFalse);
    expect(source.rows, initialRows);
    expect(source.savedPlans.map((p) => p.id), initialPlans);
    c.dispose();
    c = NutritionController(
      source: source,
      accountId: source.ownerId!,
      mealPlanPreferenceStorage: memory,
    );
    await c.initialize();
    await c.mealPlanPreference.initialize();
    expect(c.activeMealPlanId, b.id);
    await source.deletePlan(b.id!);
    await c.loadLibrary();
    expect(c.activeMealPlanId, isNull);
    expect(source.rows, initialRows);
    c.dispose();
  });
}

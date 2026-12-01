import 'dart:async';
import 'dart:convert';

import 'package:digigym/data/recommended_workout_routines.dart';
import 'package:digigym/models/custom_workout_plan.dart';
import 'package:digigym/models/exercise.dart';
import 'package:digigym/models/workout_checklist.dart';
import 'package:digigym/models/workout_plan.dart';
import 'package:digigym/services/local_workout_plans.dart';
import 'package:digigym/services/workout_scheduling.dart';
import 'package:flutter_test/flutter_test.dart';

import 'custom_workout_catalog_test.dart' show user;
import 'local_workout_plans_test.dart' show sample;
import 'support/memory_schedule_storage.dart';

void main() {
  test('legacy snapshots retain identities/defaults; optional timing is exact and validated', () {
    final old = sample();
    final raw = jsonDecode(jsonEncode(old.toJson())) as Map<String, dynamic>;
    final legacy = CustomWorkoutPlan.fromJson(raw);
    expect(legacy.toJson(), raw);
    expect(legacy.days.first.exercises.first.exercise.restSeconds, 60);
    final before = WorkoutPlan.custom(
      user: user(),
      name: legacy.name,
      exercises: legacy.days.first.exercises.map((e) => e.exercise).toList(),
      planId: legacy.id,
      weekday: 1,
      exerciseIds: legacy.days.first.exercises.map((e) => e.id).toList(),
    );
    final reloaded = CustomWorkoutPlan.fromJson(legacy.toJson());
    final after = WorkoutPlan.custom(
      user: user(),
      name: reloaded.name,
      exercises: reloaded.days.first.exercises.map((e) => e.exercise).toList(),
      planId: reloaded.id,
      weekday: 1,
      exerciseIds: reloaded.days.first.exercises.map((e) => e.id).toList(),
    );
    expect(workoutChecklistPlanId(after), workoutChecklistPlanId(before));
    final template = legacy.days.first.exercises.first;
    for (final prescription in [
      '3 x 12 each leg',
      '2 x 45 seconds',
      '5-7 minutes',
    ]) {
      final exercise = Exercise(
        name: template.exercise.name,
        description: 'Exact timing',
        sets: prescription,
        restSeconds: 45,
      );
      final row = CustomWorkoutExercise(
        id: template.id,
        catalogId: template.catalogId,
        exercise: exercise,
      );
      final copy = CustomWorkoutExercise.fromJson(row.toJson());
      expect(copy.exercise.sets, exercise.sets);
      expect(copy.exercise.estimatedSeconds, exercise.estimatedSeconds);
      expect(copy.exercise.restSeconds, 45);
      expect(copy.toJson(), row.toJson());
      expect(
        () => CustomWorkoutExercise.fromJson({
          ...row.toJson(),
          'restSeconds': -1,
        }),
        throwsFormatException,
      );
      expect(
        () => CustomWorkoutExercise.fromJson({
          ...row.toJson(),
          'prescription': '1 x 1',
        }),
        throwsFormatException,
      );
    }
  });

  test(
    'optional weekday titles preserve legacy JSON and checklist identities',
    () {
      final original = sample();
      final legacy = original.toJson();
      expect(CustomWorkoutPlan.fromJson(legacy).toJson(), legacy);
      expect(original.days.first.workoutTitle, isNull);
      final days = [...original.days];
      days[0] = CustomWorkoutDay(
        rest: days[0].rest,
        workoutTitle: '  Upper Push  ',
        exercises: days[0].exercises,
      );
      final renamed = CustomWorkoutPlan(
        id: original.id,
        name: original.name,
        days: days,
      );
      final reopened = CustomWorkoutPlan.fromJson(
        jsonDecode(jsonEncode(renamed.toJson())),
      );
      expect(reopened.days[0].workoutTitle, 'Upper Push');
      AssignedWorkoutDay assignment(CustomWorkoutPlan plan) =>
          WorkoutScheduling.customWeek(
            user: user(),
            custom: plan,
            date: DateTime(2026, 11, 23),
          ).singleWhere((d) => d.date.weekday == DateTime.monday);
      expect(assignment(reopened).workoutTitle, 'Upper Push');
      expect(assignment(reopened).plan!.title, original.name);
      expect(
        workoutChecklistPlanId(assignment(reopened).plan!),
        workoutChecklistPlanId(assignment(original).plan!),
      );
      final cleared = CustomWorkoutDay(
        rest: false,
        workoutTitle: ' ',
        exercises: reopened.days[0].exercises,
      );
      expect(cleared.workoutTitle, isNull);
      expect(cleared.toJson(), original.days[0].toJson());
      for (final invalid in [123, 'x' * 121]) {
        expect(
          () => CustomWorkoutDay.fromJson({
            ...original.days[0].toJson(),
            'workoutTitle': invalid,
          }),
          throwsFormatException,
        );
      }
    },
  );

  test('all 11 routines copy and reopen with exact snapshots, timing, and fresh row IDs', () async {
    final memory = MemoryScheduleStorage()..values['unrelated'] = 'kept';
    final store = LocalWorkoutPlans(accountId: 'a', storage: memory);
    addTearDown(store.dispose);
    await store.initialize();
    final original = sample();
    final other = sample(name: 'Other');
    await store.save(original);
    await store.save(other);
    await store.usePlan(other.id);
    final routines = recommendedWorkoutSelections(user());
    expect(routines, hasLength(11));
    final previousIds = <String>{
      ...original.days.expand((day) => day.exercises).map((e) => e.id),
    };
    for (final routine in routines) {
      final sourceIdentity = workoutChecklistPlanId(routine);
      final expected = store.plans.first.days[2];
      expect(
        await store.copyRecommendedToDay(
          planId: original.id,
          weekday: 2,
          expectedDay: expected,
          exercises: routine.exercises,
          workoutTitle: routine.title,
          replaceExisting: expected.exercises.isNotEmpty,
          canSave: () => true,
        ),
        WorkoutPlanCopyResult.saved,
      );
      final reopen = LocalWorkoutPlans(accountId: 'a', storage: memory);
      await reopen.initialize();
      final copied = reopen.plans.first;
      expect(copied.days[2].workoutTitle, routine.title);
      for (var i = 0; i < 7; i++) {
        if (i != 2) expect(copied.days[i].toJson(), original.days[i].toJson());
      }
      final rows = copied.days[2].exercises;
      expect(rows.length, routine.exercises.length);
      for (var i = 0; i < rows.length; i++) {
        final e = routine.exercises[i];
        expect(rows[i].catalogId, CustomWorkoutExercise.catalogKey(e));
        expect(previousIds.add(rows[i].id), isTrue);
        final copy = rows[i].exercise;
        expect(
          [
            copy.name,
            copy.description,
            copy.sets,
            copy.setCount,
            copy.repetitions,
            copy.secondsPerSet,
            copy.eachSide,
            copy.restSeconds,
            copy.estimatedSeconds,
          ],
          [
            e.name,
            e.description,
            e.sets,
            e.setCount,
            e.repetitions,
            e.secondsPerSet,
            e.eachSide,
            e.restSeconds,
            e.estimatedSeconds,
          ],
        );
      }
      expect(reopen.activePlanId, other.id);
      expect(reopen.plans[1].toJson(), other.toJson());
      expect(workoutChecklistPlanId(routine), sourceIdentity);
      reopen.dispose();
    }
    expect(memory.values['unrelated'], 'kept');
  });

  test('occupied days require permission; stale, deleted and unauthorized destinations never write', () async {
    final memory = MemoryScheduleStorage();
    final store = LocalWorkoutPlans(accountId: 'a', storage: memory);
    addTearDown(store.dispose);
    await store.initialize();
    final plan = sample();
    await store.save(plan);
    final routine = recommendedWorkoutSelections(user()).last;
    Future<WorkoutPlanCopyResult> copy({
      bool replace = true,
      bool authorized = true,
    }) => store.copyRecommendedToDay(
      planId: plan.id,
      weekday: 0,
      expectedDay: plan.days[0],
      exercises: routine.exercises,
      replaceExisting: replace,
      canSave: () => authorized,
    );
    final writes = memory.writes;
    expect(
      await copy(replace: false),
      WorkoutPlanCopyResult.destinationChanged,
    );
    expect(await copy(authorized: false), WorkoutPlanCopyResult.unavailable);
    expect(memory.writes, writes);
    final days = [...plan.days]..[0] = plan.days[1];
    await store.save(
      CustomWorkoutPlan(id: plan.id, name: plan.name, days: days),
    );
    final modified = memory.values[store.storageKey];
    expect(await copy(), WorkoutPlanCopyResult.destinationChanged);
    expect(memory.values[store.storageKey], modified);
    await store.delete(plan.id);
    final deleted = memory.values[store.storageKey];
    expect(await copy(), WorkoutPlanCopyResult.unavailable);
    expect(memory.values[store.storageKey], deleted);
  });

  test('queued copy rechecks the target but retains newer other-day edits, names and active selection', () async {
    final memory = MemoryScheduleStorage();
    final store = LocalWorkoutPlans(accountId: 'a', storage: memory);
    addTearDown(store.dispose);
    await store.initialize();
    final plan = sample();
    final other = sample(name: 'Other');
    await store.save(plan);
    await store.save(other);
    final gate = Completer<void>();
    memory.writeWait = gate.future;
    final days = [...plan.days]..[4] = plan.days[1];
    final edit = store.save(
      CustomWorkoutPlan(id: plan.id, name: 'Renamed', days: days),
    );
    final activate = store.usePlan(other.id);
    final copy = store.copyRecommendedToDay(
      planId: plan.id,
      weekday: 2,
      expectedDay: plan.days[2],
      exercises: recommendedWorkoutSelections(user()).last.exercises,
      replaceExisting: false,
      canSave: () => true,
    );
    gate.complete();
    expect(await edit, isTrue);
    expect(await activate, isTrue);
    expect(await copy, WorkoutPlanCopyResult.saved);
    expect(store.plans.first.name, 'Renamed');
    expect(store.plans.first.days[4].toJson(), days[4].toJson());
    expect(store.activePlanId, other.id);
    final stale = store.plans.first.days[3];
    final editTarget = store.save(
      CustomWorkoutPlan(
        id: plan.id,
        name: 'Renamed',
        days: [...store.plans.first.days]..[3] = plan.days[0],
      ),
    );
    final rejected = store.copyRecommendedToDay(
      planId: plan.id,
      weekday: 3,
      expectedDay: stale,
      exercises: recommendedWorkoutSelections(user()).last.exercises,
      replaceExisting: true,
      canSave: () => true,
    );
    await editTarget;
    final before = memory.values[store.storageKey];
    expect(await rejected, WorkoutPlanCopyResult.destinationChanged);
    expect(memory.values[store.storageKey], before);
  });

  test('failed copy preserves both accounts and all prior storage', () async {
    final memory = MemoryScheduleStorage()..values['history'] = 'kept';
    final a = LocalWorkoutPlans(accountId: 'a', storage: memory);
    final b = LocalWorkoutPlans(accountId: 'b', storage: memory);
    addTearDown(a.dispose);
    addTearDown(b.dispose);
    await a.initialize();
    await b.initialize();
    final plan = sample();
    await a.save(plan);
    await b.save(sample(name: 'B'));
    await a.usePlan(plan.id);
    final before = Map<String, String>.of(memory.values);
    memory.writeError = StateError('Disk unavailable');
    expect(
      await a.copyRecommendedToDay(
        planId: plan.id,
        weekday: 2,
        expectedDay: plan.days[2],
        exercises: recommendedWorkoutSelections(user()).last.exercises,
        replaceExisting: false,
        canSave: () => true,
      ),
      WorkoutPlanCopyResult.failed,
    );
    expect(memory.values, before);
    expect(a.plans.single.toJson(), plan.toJson());
    expect(a.activePlanId, plan.id);
  });
}

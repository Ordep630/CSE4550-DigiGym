import 'dart:convert';

import 'package:digigym/models/custom_workout_plan.dart';
import 'package:digigym/models/exercise.dart';
import 'package:digigym/services/local_workout_plans.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uuid/uuid.dart';

import 'support/memory_schedule_storage.dart';

CustomWorkoutPlan sample({String name = 'Local strength', String? id}) =>
    CustomWorkoutPlan(
      id: id ?? const Uuid().v4(),
      name: name,
      days: [
        CustomWorkoutDay(
          rest: false,
          exercises: [
            CustomWorkoutExercise(
              id: const Uuid().v4(),
              catalogId: const Uuid().v5(Namespace.url.value, 'squat'),
              exercise: Exercise(
                name: 'Bodyweight Squats',
                description: 'Controlled squats.',
                sets: '3 x 12',
              ),
            ),
          ],
        ),
        CustomWorkoutDay(
          rest: false,
          exercises: [
            CustomWorkoutExercise(
              id: const Uuid().v4(),
              catalogId: const Uuid().v5(Namespace.url.value, 'plank'),
              exercise: Exercise(
                name: 'Plank',
                description: 'Keep a neutral spine.',
                sets: '2 x 45 seconds',
              ),
            ),
          ],
        ),
        for (var i = 2; i < 7; i++) CustomWorkoutDay(),
      ],
    );
void main() {
  test(
    'save, reopen, edit and delete persist with stable identities',
    () async {
      final memory = MemoryScheduleStorage();
      var store = LocalWorkoutPlans(accountId: 'account-a', storage: memory);
      await store.initialize();
      final plan = sample();
      expect(await store.save(plan), isTrue);
      store.dispose();
      store = LocalWorkoutPlans(accountId: 'account-a', storage: memory);
      await store.initialize();
      expect(store.plans.single.id, plan.id);
      expect(
        store.plans.single.days.first.exercises.single.id,
        plan.days.first.exercises.single.id,
      );
      expect(
        store.plans.single.days[1].exercises.single.exercise.secondsPerSet,
        45,
      );
      expect(store.plans.single.days[2].rest, isTrue);
      expect(
        await store.save(
          CustomWorkoutPlan(id: plan.id, name: 'Updated', days: plan.days),
        ),
        isTrue,
      );
      expect(store.plans.single.name, 'Updated');
      expect(await store.delete(plan.id), isTrue);
      final reopen = LocalWorkoutPlans(accountId: 'account-a', storage: memory);
      await reopen.initialize();
      expect(reopen.plans, isEmpty);
      store.dispose();
      reopen.dispose();
    },
  );
  test(
    'multiple plans and accounts remain isolated; unrelated storage kept',
    () async {
      final memory = MemoryScheduleStorage()
        ..values['digigym.workout.checklist'] = 'kept';
      final a = LocalWorkoutPlans(accountId: 'a', storage: memory);
      final b = LocalWorkoutPlans(accountId: 'b', storage: memory);
      await a.initialize();
      await b.initialize();
      await a.save(sample());
      await a.save(sample());
      await b.save(sample(name: 'B plan'));
      expect(a.plans.length, 2);
      expect(b.plans.single.name, 'B plan');
      expect(a.storageKey, isNot(b.storageKey));
      expect(memory.values['digigym.workout.checklist'], 'kept');
      a.dispose();
      b.dispose();
    },
  );
  test(
    'failed writes preserve previous plans and never report success',
    () async {
      final memory = MemoryScheduleStorage();
      final store = LocalWorkoutPlans(accountId: 'a', storage: memory);
      await store.initialize();
      final p = sample();
      await store.save(p);
      final saved = memory.values[store.storageKey];
      memory.writeError = StateError('disk unavailable');
      expect(await store.save(sample()), isFalse);
      expect(await store.delete(p.id), isFalse);
      expect(store.plans.single.id, p.id);
      expect(memory.values[store.storageKey], saved);
      expect(store.error, isNotNull);
      store.dispose();
    },
  );
  test(
    'malformed saved data is retained and cannot be silently overwritten',
    () async {
      for (final raw in [
        'not-json',
        '[]',
        jsonEncode({'version': 99, 'plans': []}),
        jsonEncode({
          'version': 1,
          'plans': [
            {'id': 'broken'},
          ],
        }),
      ]) {
        final memory = MemoryScheduleStorage();
        final store = LocalWorkoutPlans(accountId: 'a', storage: memory);
        memory.values[store.storageKey] = raw;
        await store.initialize();
        expect(store.ready, isFalse);
        expect(await store.save(sample()), isFalse);
        expect(memory.values[store.storageKey], raw);
        store.dispose();
      }
    },
  );
  test(
    'validation rejects invalid names, days, sets and incompatible values',
    () async {
      final memory = MemoryScheduleStorage();
      final store = LocalWorkoutPlans(accountId: 'a', storage: memory);
      await store.initialize();
      final p = sample();
      expect(
        await store.save(CustomWorkoutPlan(id: p.id, name: '  ', days: p.days)),
        isFalse,
      );
      expect(
        await store.save(CustomWorkoutPlan(id: p.id, name: 'Valid', days: [])),
        isFalse,
      );
      for (final changes in [
        {'sets': 0},
        {'reps': 0},
        {'seconds': 30, 'reps': 10},
        {'sets': 21},
      ]) {
        final json = p.toJson();
        final days = json['days'] as List;
        final rows = (days[0] as Map)['exercises'] as List;
        (rows[0] as Map).addAll(changes);
        expect(() => CustomWorkoutPlan.fromJson(json), throwsFormatException);
      }
      expect(store.plans, isEmpty);
      expect(memory.values, isEmpty);
      store.dispose();
    },
  );
  test(
    'queued writes use latest saved list and recovery can retry reads',
    () async {
      final memory = MemoryScheduleStorage()..readError = StateError('locked');
      final store = LocalWorkoutPlans(accountId: 'a', storage: memory);
      await store.initialize();
      expect(store.ready, isFalse);
      memory.readError = null;
      await store.retry();
      expect(store.ready, isTrue);
      expect(await Future.wait([store.save(sample()), store.save(sample())]), [
        true,
        true,
      ]);
      expect(store.plans.length, 2);
      store.dispose();
    },
  );
}

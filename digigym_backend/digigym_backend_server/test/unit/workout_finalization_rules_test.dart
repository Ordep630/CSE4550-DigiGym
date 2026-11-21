import 'package:digigym_backend_server/src/generated/protocol.dart';
import 'package:digigym_backend_server/src/workout/workout_finalization_rules.dart';
import 'package:serverpod/serverpod.dart' show UuidValue;
import 'package:test/test.dart';

import '../support/workout_requests.dart';

void main() {
  test('8 uniquely completed prescribed sets of 12 yields two thirds', () {
    final a = WorkoutFinalizationRules.assess(
      strengthRequest(planned: 12, completed: 8),
    );
    expect(a.prescribed, 12);
    expect(a.completed, 8);
    expect(a.progress, closeTo(2 / 3, .000001));
    expect(a.outcome, WorkoutOutcome.partiallyCompleted);
    expect(a.activityEligible, isTrue);
    expect(a.planCompletionEligible, isFalse);
  });
  test(
    'full recorded strength prescription is eligible without time attestation',
    () {
      final r = strengthRequest().copyWith(activeMilliseconds: 0);
      final a = WorkoutFinalizationRules.assess(r);
      expect(a.progress, 1);
      expect(a.outcome, WorkoutOutcome.completedAsPlanned);
      expect(a.planCompletionEligible, isTrue);
    },
  );
  test('empty and warm-up-only sessions earn no eligibility', () {
    final r = strengthRequest();
    for (final sets in <List<WorkoutSetInput>>[
      [],
      [
        for (final s in r.sets)
          s.copyWith(setType: WorkoutSetType.warmUp, prescribedSlot: null),
      ],
    ]) {
      final a = WorkoutFinalizationRules.assess(r.copyWith(sets: sets));
      expect(a.outcome, WorkoutOutcome.endedWithoutActivity);
      expect(a.progress, 0);
      expect(a.activityEligible, isFalse);
      expect(a.planCompletionEligible, isFalse);
    }
  });
  test('extra and warm-up sets never inflate planned completion', () {
    final r = strengthRequest(planned: 3, completed: 1);
    final a = WorkoutFinalizationRules.assess(
      r.copyWith(
        sets: [
          ...r.sets,
          r.sets.single.copyWith(
            clientSetId: workoutUuid(),
            setOrder: 1,
            prescribedSlot: null,
          ),
          r.sets.single.copyWith(
            clientSetId: workoutUuid(),
            setOrder: 2,
            prescribedSlot: null,
            setType: WorkoutSetType.warmUp,
          ),
        ],
      ),
    );
    expect(a.completed, 1);
    expect(a.progress, closeTo(1 / 3, .000001));
  });
  test('timed/cardio work uses target metrics and caps excess work', () {
    for (final distance in [false, true]) {
      final partial = WorkoutFinalizationRules.assess(
        timedRequest(seconds: 180, distance: distance),
      );
      expect(partial.progress, .6);
      expect(partial.outcome, WorkoutOutcome.partiallyCompleted);
      final full = WorkoutFinalizationRules.assess(
        timedRequest(seconds: 600, distance: distance),
      );
      expect(full.progress, 1);
      expect(full.completed, 1);
    }
  });
  test('unstructured workouts have no invented completion percentage', () {
    final r = strengthRequest(planned: 1, completed: 1);
    final a = WorkoutFinalizationRules.assess(
      r.copyWith(
        exercises: [
          r.exercises.single.copyWith(
            plannedSetCount: null,
            targetRepetitions: null,
          ),
        ],
        sets: [r.sets.single.copyWith(prescribedSlot: null)],
      ),
    );
    expect(a.progress, isNull);
    expect(a.prescribed, isNull);
    expect(a.outcome, WorkoutOutcome.activityRecorded);
    expect(a.activityEligible, isTrue);
    expect(a.planCompletionEligible, isFalse);
  });
  test('shortened actual work cannot reduce the original denominator', () {
    final r = strengthRequest(planned: 12, completed: 1);
    final a = WorkoutFinalizationRules.assess(r);
    expect(a.prescribed, 12);
    expect(a.progress, closeTo(1 / 12, .000001));
    final underTarget = WorkoutFinalizationRules.assess(
      r.copyWith(sets: [r.sets.single.copyWith(repetitions: 5)]),
    );
    expect(underTarget.progress, 0);
    expect(underTarget.activityEligible, isTrue);
  });
  test('local completion day uses the captured offset at DST boundaries', () {
    for (final (end, offset, day) in [
      (DateTime.utc(2026, 3, 8, 7, 59), -480, '2026-03-07'),
      (DateTime.utc(2026, 3, 8, 10, 1), -420, '2026-03-08'),
      (DateTime.utc(2026, 11, 1, 8, 30), -420, '2026-11-01'),
      (DateTime.utc(2026, 11, 1, 9, 30), -480, '2026-11-01'),
      (DateTime.utc(2026, 11, 20, 12), 840, '2026-11-21'),
    ]) {
      final r = strengthRequest(completed: 0).copyWith(
        startedAt: end.subtract(const Duration(hours: 1)),
        endedAt: end,
        completionUtcOffsetMinutes: offset,
        completionLocalDay: day,
      );
      expect(
        WorkoutFinalizationRules.assess(r, now: DateTime.utc(2026, 12)).outcome,
        WorkoutOutcome.endedWithoutActivity,
      );
    }
  });
  final mutations =
      <String, WorkoutFinalizationRequest Function(WorkoutFinalizationRequest)>{
        'nil session identity': (r) => r.copyWith(
          clientSessionId: UuidValue.fromString(
            '00000000-0000-0000-0000-000000000000',
          ),
        ),
        'negative active time': (r) => r.copyWith(activeMilliseconds: -1),
        'active time exceeds interval': (r) =>
            r.copyWith(activeMilliseconds: 4000000),
        'invalid local day': (r) =>
            r.copyWith(completionLocalDay: '2026-02-30'),
        'invalid UTC offset': (r) =>
            r.copyWith(completionUtcOffsetMinutes: 900),
        'negative calories': (r) => r.copyWith(planCalorieEstimate: -1),
        'nonfinite calories': (r) =>
            r.copyWith(planCalorieEstimate: double.infinity),
        'duplicate exercise identity': (r) => r.copyWith(
          exercises: [
            ...r.exercises,
            r.exercises.single.copyWith(exerciseOrder: 1),
          ],
        ),
        'invalid exercise order': (r) => r.copyWith(
          exercises: [r.exercises.single.copyWith(exerciseOrder: 2)],
        ),
        'invalid planned count': (r) => r.copyWith(
          exercises: [r.exercises.single.copyWith(plannedSetCount: 0)],
        ),
        'additional exercise claiming original targets': (r) => r.copyWith(
          exercises: [r.exercises.single.copyWith(originalPrescription: false)],
        ),
        'duplicate set ID': (r) => r.copyWith(
          sets: [
            ...r.sets,
            r.sets.single.copyWith(setOrder: 2, prescribedSlot: null),
          ],
        ),
        'duplicate prescribed slot': (r) => r.copyWith(
          sets: [
            ...r.sets,
            r.sets.single.copyWith(clientSetId: workoutUuid(), setOrder: 2),
          ],
        ),
        'duplicate set order': (r) => r.copyWith(
          sets: [
            ...r.sets,
            r.sets.single.copyWith(
              clientSetId: workoutUuid(),
              prescribedSlot: null,
            ),
          ],
        ),
        'unknown exercise reference': (r) => r.copyWith(
          sets: [r.sets.single.copyWith(clientExerciseId: workoutUuid())],
        ),
        'negative reps': (r) =>
            r.copyWith(sets: [r.sets.single.copyWith(repetitions: -1)]),
        'zero complete reps': (r) =>
            r.copyWith(sets: [r.sets.single.copyWith(repetitions: 0)]),
        'excessive reps': (r) =>
            r.copyWith(sets: [r.sets.single.copyWith(repetitions: 10001)]),
        'nonfinite weight': (r) =>
            r.copyWith(sets: [r.sets.single.copyWith(weight: double.nan)]),
        'negative weight': (r) =>
            r.copyWith(sets: [r.sets.single.copyWith(weight: -1)]),
        'missing weight unit': (r) =>
            r.copyWith(sets: [r.sets.single.copyWith(weightUnit: null)]),
        'bodyweight with external load': (r) => r.copyWith(
          exercises: [
            r.exercises.single.copyWith(loadKind: WorkoutLoadKind.bodyweight),
          ],
        ),
        'excessive effort': (r) =>
            r.copyWith(sets: [r.sets.single.copyWith(effort: 11)]),
        'future set timestamp': (r) => r.copyWith(
          sets: [
            r.sets.single.copyWith(
              completedAt: r.endedAt.add(const Duration(seconds: 1)),
            ),
          ],
        ),
        'warmup claiming prescribed slot': (r) => r.copyWith(
          sets: [r.sets.single.copyWith(setType: WorkoutSetType.warmUp)],
        ),
        'invalid prescribed slot': (r) =>
            r.copyWith(sets: [r.sets.single.copyWith(prescribedSlot: 4)]),
        'missing actual reps': (r) =>
            r.copyWith(sets: [r.sets.single.copyWith(repetitions: null)]),
      };
  for (final (name, mutation) in mutations.entries.map(
    (e) => (e.key, e.value),
  )) {
    test('rejects $name', () {
      expect(
        () => WorkoutFinalizationRules.assess(
          mutation(strengthRequest(planned: 3, completed: 1)),
        ),
        throwsA(isA<WorkoutFinalizationException>()),
      );
    });
  }
  test('digest rejects nonfinite values and binds all immutable fields', () {
    final r = strengthRequest();
    expect(
      () => WorkoutFinalizationRules.digest(
        r.copyWith(planCalorieEstimate: double.nan),
      ),
      throwsA(isA<WorkoutFinalizationException>()),
    );
    final hash = WorkoutFinalizationRules.digest(r);
    expect(
      WorkoutFinalizationRules.digest(
        r.copyWith(sets: r.sets.reversed.toList()),
      ),
      hash,
    );
    expect(
      WorkoutFinalizationRules.digest(r.copyWith(workoutName: 'Changed')),
      isNot(hash),
    );
  });
  test('unknown weight units are rejected at protocol decoding', () {
    final json = strengthRequest().sets.first.toJson()..['weightUnit'] = 'oz';
    expect(() => WorkoutSetInput.fromJson(json), throwsArgumentError);
  });

  test('bodyweight sets and optional notes/effort remain valid', () {
    final r = strengthRequest(planned: 1, completed: 1);
    final a = WorkoutFinalizationRules.assess(
      r.copyWith(
        exercises: [
          r.exercises.single.copyWith(loadKind: WorkoutLoadKind.bodyweight),
        ],
        sets: [
          r.sets.single.copyWith(
            weight: null,
            weightUnit: null,
            notes: 'Stopped after this set',
            effort: 7.5,
          ),
        ],
      ),
    );
    expect(a.planCompletionEligible, isTrue);
  });
  test('added exercises cannot replace missing original work', () {
    final r = strengthRequest(planned: 3, completed: 1);
    final additional = r.exercises.single.copyWith(
      clientExerciseId: workoutUuid(),
      exerciseOrder: 1,
      originalPrescription: false,
      plannedSetCount: null,
      targetRepetitions: null,
    );
    final a = WorkoutFinalizationRules.assess(
      r.copyWith(
        exercises: [...r.exercises, additional],
        sets: [
          ...r.sets,
          r.sets.single.copyWith(
            clientSetId: workoutUuid(),
            clientExerciseId: additional.clientExerciseId,
            prescribedSlot: null,
          ),
        ],
      ),
    );
    expect(a.progress, closeTo(1 / 3, .000001));
    expect(a.completed, 1);
  });
  test('timed records reject missing, zero and incompatible metrics', () {
    final r = timedRequest();
    for (final bad in [
      r.sets.single.copyWith(durationSeconds: null),
      r.sets.single.copyWith(durationSeconds: 0),
      r.sets.single.copyWith(durationSeconds: 4000),
      r.sets.single.copyWith(repetitions: 10),
      r.sets.single.copyWith(distanceMeters: double.nan),
    ]) {
      expect(
        () => WorkoutFinalizationRules.assess(r.copyWith(sets: [bad])),
        throwsA(isA<WorkoutFinalizationException>()),
      );
    }
  });
  test(
    'future timestamps and oversized notes are invalid, not completion evidence',
    () {
      final r = strengthRequest();
      expect(
        () => WorkoutFinalizationRules.assess(
          r.copyWith(
            endedAt: DateTime.now().toUtc().add(const Duration(minutes: 6)),
          ),
        ),
        throwsA(isA<WorkoutFinalizationException>()),
      );
      expect(
        () => WorkoutFinalizationRules.assess(
          r.copyWith(sets: [r.sets.first.copyWith(notes: 'x' * 2001)]),
        ),
        throwsA(isA<WorkoutFinalizationException>()),
      );
    },
  );
  test('the client cannot supply an outcome or eligibility override', () {
    final data = strengthRequest(completed: 0).toJson()
      ..['outcome'] = 'completedAsPlanned'
      ..['activityEligible'] = true;
    final a = WorkoutFinalizationRules.assess(
      WorkoutFinalizationRequest.fromJson(data),
    );
    expect(a.outcome, WorkoutOutcome.endedWithoutActivity);
    expect(a.activityEligible, isFalse);
  });
  test('payload limit counts UTF-8 bytes, including multibyte text', () {
    final r = strengthRequest().copyWith(workoutName: '🔥' * 300000);
    expect(
      () => WorkoutFinalizationRules.digest(r),
      throwsA(isA<WorkoutFinalizationException>()),
    );
  });
}

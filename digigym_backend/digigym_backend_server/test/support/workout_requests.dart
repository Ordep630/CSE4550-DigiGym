import 'package:digigym_backend_server/src/generated/protocol.dart';
import 'package:serverpod/serverpod.dart';

var _next = 100;
UuidValue workoutUuid([int? index]) => UuidValue.fromString(
  '00000000-0000-4000-8000-${(index ?? _next++).toString().padLeft(12, '0')}',
);

WorkoutFinalizationRequest strengthRequest({
  int planned = 3,
  int completed = 3,
}) {
  final start = DateTime.now().toUtc().subtract(const Duration(hours: 1));
  final end = start.add(const Duration(minutes: 50));
  final exercise = workoutUuid();
  return WorkoutFinalizationRequest(
    clientSessionId: workoutUuid(),
    workoutName: 'Synthetic strength',
    startedAt: start,
    endedAt: end,
    activeMilliseconds: 30 * 60 * 1000,
    plannedSeconds: 3600,
    completionLocalDay: end.toIso8601String().substring(0, 10),
    completionUtcOffsetMinutes: 0,
    planCalorieEstimate: 250,
    exercises: [
      WorkoutExercisePlan(
        clientExerciseId: exercise,
        exerciseKey: 'squat.barbell.v1',
        name: 'Barbell squat',
        exerciseOrder: 0,
        kind: WorkoutExerciseKind.strength,
        originalPrescription: true,
        plannedSetCount: planned,
        targetRepetitions: 10,
        restSeconds: 60,
        loadKind: WorkoutLoadKind.externalLoad,
        equipment: 'barbell',
      ),
    ],
    sets: [
      for (var i = 0; i < completed; i++)
        WorkoutSetInput(
          clientExerciseId: exercise,
          clientSetId: workoutUuid(),
          setOrder: i,
          setType: WorkoutSetType.work,
          prescribedSlot: i + 1,
          repetitions: 10,
          weight: 40,
          weightUnit: WorkoutWeightUnit.kg,
          completedAt: start.add(Duration(seconds: 60 + i * 60)),
        ),
    ],
  );
}

WorkoutFinalizationRequest timedRequest({
  int seconds = 300,
  bool distance = false,
}) {
  final original = strengthRequest(planned: 1, completed: 1);
  return original.copyWith(
    exercises: [
      original.exercises.single.copyWith(
        kind: distance ? WorkoutExerciseKind.cardio : WorkoutExerciseKind.timed,
        targetRepetitions: null,
        targetDurationSeconds: 300,
        targetDistanceMeters: distance ? 1000 : null,
        loadKind: null,
      ),
    ],
    sets: [
      original.sets.single.copyWith(
        repetitions: null,
        durationSeconds: seconds,
        distanceMeters: distance ? 1000 : null,
        weight: null,
        weightUnit: null,
      ),
    ],
  );
}

import 'package:digigym_backend_client/digigym_backend_client.dart';
import 'package:digigym_workout/digigym_workout.dart' as policy;

policy.WorkoutFinalizationRequest workoutSubmission(
  WorkoutFinalizationRequest r,
) => (
  clientSessionId: r.clientSessionId.toString(),
  workoutName: r.workoutName,
  startedAt: r.startedAt,
  endedAt: r.endedAt,
  activeMilliseconds: r.activeMilliseconds,
  plannedSeconds: r.plannedSeconds,
  completionLocalDay: r.completionLocalDay,
  completionUtcOffsetMinutes: r.completionUtcOffsetMinutes,
  planCalorieEstimate: r.planCalorieEstimate,
  exercises: [
    for (final e in r.exercises)
      (
        clientExerciseId: e.clientExerciseId.toString(),
        exerciseKey: e.exerciseKey,
        name: e.name,
        exerciseOrder: e.exerciseOrder,
        kind: policy.WorkoutExerciseKind.values.byName(e.kind.name),
        originalPrescription: e.originalPrescription,
        plannedSetCount: e.plannedSetCount,
        targetRepetitions: e.targetRepetitions,
        targetDurationSeconds: e.targetDurationSeconds,
        targetDistanceMeters: e.targetDistanceMeters,
        restSeconds: e.restSeconds,
        loadKind: e.loadKind == null
            ? null
            : policy.WorkoutLoadKind.values.byName(e.loadKind!.name),
        equipment: e.equipment,
      ),
  ],
  sets: [
    for (final e in r.sets)
      (
        clientExerciseId: e.clientExerciseId.toString(),
        clientSetId: e.clientSetId.toString(),
        setOrder: e.setOrder,
        setType: policy.WorkoutSetType.values.byName(e.setType.name),
        prescribedSlot: e.prescribedSlot,
        repetitions: e.repetitions,
        durationSeconds: e.durationSeconds,
        distanceMeters: e.distanceMeters,
        weight: e.weight,
        weightUnit: e.weightUnit == null
            ? null
            : policy.WorkoutWeightUnit.values.byName(e.weightUnit!.name),
        completedAt: e.completedAt,
        notes: e.notes,
        effort: e.effort,
      ),
  ],
);

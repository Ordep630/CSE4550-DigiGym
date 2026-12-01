import 'dart:convert';
import 'package:digigym_workout/digigym_workout.dart' as policy;

import 'package:crypto/crypto.dart';

import '../generated/protocol.dart';

typedef WorkoutAssessment = ({
  WorkoutOutcome outcome,
  int? prescribed,
  int? completed,
  double? progress,
  bool activityEligible,
  bool planCompletionEligible,
});

/// Policy 1 measures a submitted prescription and self-reported activity.
/// It does not establish plan provenance or verify physical exercise.
abstract final class WorkoutFinalizationRules {
  static const policyVersion = policy.WorkoutFinalizationRules.policyVersion;
  static Never invalid(String message) =>
      throw WorkoutFinalizationException(code: 'invalid', message: message);

  static void uuid(String value) {
    try {
      policy.WorkoutFinalizationRules.uuid(value);
    } on ArgumentError catch (e) {
      invalid(e.message.toString());
    }
  }

  /// Stable across wire-object key ordering, list ordering, and UTC-equivalent
  /// timestamps. All supplied fields, including notes and estimates, are bound.
  static String digest(WorkoutFinalizationRequest request) {
    uuid(request.clientSessionId.toString());
    if (request.exercises.length > 100 || request.sets.length > 1000) {
      invalid('A session supports at most 100 exercises and 1000 set records.');
    }
    final exercises = [...request.exercises]
      ..sort(
        (a, b) => a.clientExerciseId.toString().compareTo(
          b.clientExerciseId.toString(),
        ),
      );
    final sets = [...request.sets]
      ..sort(
        (a, b) => a.clientSetId.toString().compareTo(b.clientSetId.toString()),
      );
    final body = request.toJson()
      ..['startedAt'] = request.startedAt.toUtc().toIso8601String()
      ..['endedAt'] = request.endedAt.toUtc().toIso8601String()
      ..['exercises'] = [for (final e in exercises) e.toJson()]
      ..['sets'] = [
        for (final s in sets)
          s.toJson()..['completedAt'] = s.completedAt.toUtc().toIso8601String(),
      ];
    Object? canonical(Object? value) => switch (value) {
      Map value => {
        for (final key in (value.keys.cast<String>().toList()..sort()))
          key: canonical(value[key]),
      },
      List value => value.map(canonical).toList(),
      _ => value,
    };
    try {
      final encoded = jsonEncode(canonical(body));
      final bytes = utf8.encode(encoded);
      if (bytes.length > 1000000) invalid('Workout payload is too large.');
      return sha256.convert(bytes).toString();
    } on JsonUnsupportedObjectError {
      invalid('All numeric values must be finite.');
    }
  }

  static WorkoutAssessment assess(
    WorkoutFinalizationRequest r, {
    DateTime? now,
  }) {
    try {
      final a = policy.WorkoutFinalizationRules.assess(
        workoutSubmission(r),
        now: now,
      );
      return (
        outcome: WorkoutOutcome.values.byName(a.outcome.name),
        prescribed: a.prescribed,
        completed: a.completed,
        progress: a.progress,
        activityEligible: a.activityEligible,
        planCompletionEligible: a.planCompletionEligible,
      );
    } on ArgumentError catch (e) {
      invalid(e.message.toString());
    }
  }
}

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

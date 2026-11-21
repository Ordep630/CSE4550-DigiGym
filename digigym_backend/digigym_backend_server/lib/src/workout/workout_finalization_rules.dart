import 'dart:convert';
import 'dart:math' as math;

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
  static const policyVersion = 1;
  static const maxSeconds = 7 * 24 * 60 * 60;

  static Never invalid(String message) => throw WorkoutFinalizationException(
    code: 'invalid',
    message: message,
  );

  static void text(
    String? value,
    String field, {
    int max = 200,
    bool required = false,
  }) {
    if (value == null) {
      if (required) invalid('$field is required.');
      return;
    }
    if (value.length > max || (required && value.trim().isEmpty)) {
      invalid('Invalid $field.');
    }
  }

  static void integer(int? value, String field, int max, {int min = 0}) {
    if (value != null && (value < min || value > max)) {
      invalid('Invalid $field.');
    }
  }

  static void number(
    double? value,
    String field,
    double max, {
    bool positive = false,
  }) {
    if (value != null &&
        (!value.isFinite ||
            value < 0 ||
            value > max ||
            (positive && value == 0))) {
      invalid('Invalid $field.');
    }
  }

  static void uuid(String value) {
    if (!RegExp(
      r'^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
    ).hasMatch(value)) {
      invalid('Use a non-nil RFC UUID for each client identity.');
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
    uuid(r.clientSessionId.toString());
    text(r.workoutName, 'workout name', required: true);
    integer(r.activeMilliseconds, 'active duration', maxSeconds * 1000);
    integer(r.plannedSeconds, 'planned duration', maxSeconds, min: 1);
    number(r.planCalorieEstimate, 'plan calorie estimate', 100000);
    integer(r.completionUtcOffsetMinutes, 'UTC offset', 840, min: -840);
    final start = r.startedAt.toUtc(), end = r.endedAt.toUtc();
    final span = end.difference(start);
    if (start.year < 2000 ||
        span.isNegative ||
        span.inMilliseconds > maxSeconds * 1000 ||
        r.activeMilliseconds > span.inMilliseconds + 1000 ||
        end.isAfter(
          (now ?? DateTime.now()).toUtc().add(const Duration(minutes: 5)),
        )) {
      invalid('Inconsistent session timestamps or active duration.');
    }
    final local = end.add(Duration(minutes: r.completionUtcOffsetMinutes));
    final day =
        '${local.year.toString().padLeft(4, '0')}-${local.month.toString().padLeft(2, '0')}-${local.day.toString().padLeft(2, '0')}';
    if (r.completionLocalDay != day) {
      invalid(
        'Completion day must match the end instant and captured UTC offset.',
      );
    }
    if (r.exercises.length > 100 || r.sets.length > 1000) {
      invalid('Too many activity records.');
    }
    final exercises = <String, WorkoutExercisePlan>{};
    final orders = <int>{};
    for (final e in r.exercises) {
      final id = e.clientExerciseId.toString();
      uuid(id);
      text(e.name, 'exercise name', required: true);
      text(e.exerciseKey, 'exercise key', max: 120);
      text(e.equipment, 'equipment', max: 120);
      integer(e.exerciseOrder, 'exercise order', 99);
      if (exercises.containsKey(id) || !orders.add(e.exerciseOrder)) {
        invalid('Duplicate exercise identity or order.');
      }
      exercises[id] = e;
      integer(e.plannedSetCount, 'planned set count', 100, min: 1);
      integer(e.targetRepetitions, 'target repetitions', 10000, min: 1);
      integer(e.targetDurationSeconds, 'target duration', maxSeconds, min: 1);
      number(
        e.targetDistanceMeters,
        'target distance',
        10000000,
        positive: true,
      );
      integer(e.restSeconds, 'rest interval', 86400);
      final hasTarget =
          e.targetRepetitions != null ||
          e.targetDurationSeconds != null ||
          e.targetDistanceMeters != null;
      if ((!e.originalPrescription ||
              e.plannedSetCount == null ||
              e.kind == WorkoutExerciseKind.unstructured) &&
          (e.plannedSetCount != null || hasTarget)) {
        invalid(
          'Additional/unstructured exercises cannot supply original prescribed slots.',
        );
      }
      if (e.kind == WorkoutExerciseKind.strength &&
          (e.targetDurationSeconds != null || e.targetDistanceMeters != null)) {
        invalid('Strength targets use repetitions.');
      }
      if (e.kind != WorkoutExerciseKind.strength &&
          e.kind != WorkoutExerciseKind.unstructured &&
          e.targetRepetitions != null) {
        invalid('Timed/cardio targets cannot prescribe repetitions.');
      }
      if (e.originalPrescription &&
          e.plannedSetCount != null &&
          e.kind != WorkoutExerciseKind.strength &&
          e.targetDurationSeconds == null &&
          e.targetDistanceMeters == null) {
        invalid(
          'Timed/cardio prescriptions need a duration or distance target.',
        );
      }
      if (e.kind == WorkoutExerciseKind.timed &&
          e.plannedSetCount != null &&
          e.targetDurationSeconds == null) {
        invalid('Timed prescriptions need duration targets.');
      }
    }
    for (var i = 0; i < exercises.length; i++) {
      if (!orders.contains(i)) {
        invalid('Exercise ordering must be contiguous from zero.');
      }
    }
    final setIds = <String>{}, setOrders = <String>{}, slots = <String>{};
    final credit = <String, double>{};
    var eligible = false;
    for (final s in r.sets) {
      uuid(s.clientSetId.toString());
      final e = exercises[s.clientExerciseId.toString()];
      if (e == null) invalid('Set references an unknown exercise.');
      if (!setIds.add(s.clientSetId.toString()) ||
          !setOrders.add('${s.clientExerciseId}:${s.setOrder}')) {
        invalid('Duplicate set identity or order.');
      }
      integer(s.setOrder, 'set order', 999);
      integer(s.repetitions, 'actual repetitions', 10000, min: 1);
      integer(s.durationSeconds, 'actual duration', maxSeconds, min: 1);
      number(s.distanceMeters, 'actual distance', 10000000, positive: true);
      number(
        s.weight,
        'weight',
        s.weightUnit == WorkoutWeightUnit.lb ? 4409.25 : 2000,
      );
      number(s.effort, 'effort', 10);
      text(s.notes, 'set notes', max: 2000);
      if ((s.weight == null) != (s.weightUnit == null)) {
        invalid('Weight and its unit must be supplied together.');
      }
      if (s.weight != null &&
          (e.loadKind == null || e.loadKind == WorkoutLoadKind.bodyweight)) {
        invalid('External/assisted loads require the appropriate load kind.');
      }
      if (s.completedAt.toUtc().isBefore(start) ||
          s.completedAt.toUtc().isAfter(end)) {
        invalid('Set completion must fall within the session.');
      }
      if (s.durationSeconds != null &&
          s.durationSeconds! * 1000 > span.inMilliseconds + 1000) {
        invalid('Set duration exceeds the session interval.');
      }
      switch (e.kind) {
        case WorkoutExerciseKind.strength:
          if (s.repetitions == null ||
              s.durationSeconds != null ||
              s.distanceMeters != null) {
            invalid('Strength sets require repetitions.');
          }
        case WorkoutExerciseKind.timed:
          if (s.durationSeconds == null ||
              s.repetitions != null ||
              s.distanceMeters != null) {
            invalid('Timed sets require duration.');
          }
        case WorkoutExerciseKind.cardio:
          if ((s.durationSeconds == null && s.distanceMeters == null) ||
              s.repetitions != null) {
            invalid('Cardio needs duration or distance.');
          }
        case WorkoutExerciseKind.unstructured:
          if (s.repetitions == null &&
              s.durationSeconds == null &&
              s.distanceMeters == null) {
            invalid('Activity needs a positive recorded metric.');
          }
      }
      final slot = s.prescribedSlot;
      if (slot != null) {
        if (s.setType != WorkoutSetType.work ||
            !e.originalPrescription ||
            e.plannedSetCount == null ||
            slot < 1 ||
            slot > e.plannedSetCount!) {
          invalid('Invalid prescribed slot.');
        }
        final key = '${s.clientExerciseId}:$slot';
        if (!slots.add(key)) invalid('Duplicate prescribed slot.');
        var fraction = 1.0;
        if (e.targetRepetitions != null &&
            s.repetitions! < e.targetRepetitions!) {
          fraction = 0;
        }
        if (e.targetDurationSeconds != null) {
          fraction = math.min(
            fraction,
            (s.durationSeconds ?? 0) / e.targetDurationSeconds!,
          );
        }
        if (e.targetDistanceMeters != null) {
          fraction = math.min(
            fraction,
            (s.distanceMeters ?? 0) / e.targetDistanceMeters!,
          );
        }
        credit[key] = fraction.clamp(0.0, 1.0);
      }
      if (s.setType == WorkoutSetType.work) eligible = true;
    }
    final originals = r.exercises.where((e) => e.originalPrescription).toList();
    final prescribed = originals.fold(
      0,
      (n, e) => n + (e.plannedSetCount ?? 0),
    );
    final structured =
        originals.isNotEmpty &&
        originals.every((e) => e.plannedSetCount != null);
    final progress = structured && prescribed > 0
        ? credit.values.fold(0.0, (a, b) => a + b) / prescribed
        : null;
    final complete = eligible && progress == 1.0;
    return (
      outcome: !eligible
          ? WorkoutOutcome.endedWithoutActivity
          : complete
          ? WorkoutOutcome.completedAsPlanned
          : progress == null
          ? WorkoutOutcome.activityRecorded
          : WorkoutOutcome.partiallyCompleted,
      prescribed: prescribed > 0 ? prescribed : null,
      completed: prescribed > 0
          ? credit.values.where((value) => value == 1).length
          : null,
      progress: progress,
      activityEligible: eligible,
      planCompletionEligible: complete,
    );
  }
}

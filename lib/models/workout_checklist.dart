import 'dart:convert';

import 'package:uuid/uuid.dart';

import 'exercise.dart';
import 'workout_plan.dart';

/// Device-local prescription identity, never a history or finalization ID.
/// Order and prescription are included so duplicate names and changed plans
/// cannot borrow each other's marks. Weight/calorie estimates are not work.
String workoutChecklistPlanId(WorkoutPlan plan) => const Uuid().v5(
  Namespace.url.value,
  jsonEncode([
    'digigym.checklist.v1',
    if (plan.customPlanId != null) ...[
      'custom',
      plan.customPlanId,
      plan.customWeekday,
      plan.customExerciseIds,
    ],
    plan.title,
    plan.fitnessLevel,
    plan.fitnessGoal,
    plan.workoutType.name,
    plan.isRecovery,
    for (final e in plan.exercises)
      [
        e.name,
        e.sets,
        e.setCount,
        e.repetitions,
        e.secondsPerSet,
        e.eachSide,
        e.restSeconds,
        e.description,
      ],
  ]),
);

String workoutChecklistSetId(String planId, int exercise, int set) =>
    const Uuid().v5(planId, 'exercise:$exercise/set:$set');

int checklistSetCount(WorkoutPlan plan, int exercise) {
  final e = plan.exercises[exercise];
  return !plan.isRecovery &&
          e.setCount > 0 &&
          e.setCount <= 100 &&
          ((e.repetitions ?? 0) > 0 || (e.secondsPerSet ?? 0) > 0)
      ? e.setCount
      : 0;
}

String checklistTarget(Exercise e) {
  if (e.secondsPerSet != null) {
    if (e.sets.endsWith(' minutes')) {
      return e.sets.replaceFirst(' minutes', ' min');
    }
    return '${e.secondsPerSet} sec';
  }
  final side = e.eachSide
      ? e.sets.endsWith('each leg')
            ? ' each leg'
            : ' each side'
      : '';
  return '${e.repetitions ?? '—'}$side';
}

class WorkoutChecklistProgress {
  final String accountId;
  final DateTime date;
  final String planId;
  final int checked;
  final int total;
  const WorkoutChecklistProgress({
    required this.accountId,
    required this.date,
    required this.planId,
    required this.checked,
    required this.total,
  });

  bool appliesTo(String? owner, DateTime today, {bool allowEmpty = false}) =>
      accountId == owner &&
      date ==
          DateTime(
            today.toLocal().year,
            today.toLocal().month,
            today.toLocal().day,
          ) &&
      planId.isNotEmpty &&
      total > 0 &&
      (allowEmpty ? checked >= 0 : checked > 0) &&
      checked <= total;
  double get fraction => total > 0 ? (checked / total).clamp(0.0, 1.0) : 0;
  String get label => '$checked / $total sets marked';
}

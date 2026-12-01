import '../theme/digigym_dashboard_theme.dart';

import 'package:flutter/material.dart';

import '../models/exercise.dart';
import '../models/workout_plan.dart';
import '../models/workout_checklist.dart';
import 'meal_nutrition_summary.dart';

/// Shared presentation of the existing exercise prescription.
class WorkoutMetricChips extends StatelessWidget {
  final Exercise exercise;
  const WorkoutMetricChips({super.key, required this.exercise});
  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 7,
    runSpacing: 6,
    children: [
      MealMacroChip(
        label: 'Sets',
        value: '${exercise.setCount}',
        valueWeight: FontWeight.w600,
      ),
      MealMacroChip(
        label: exercise.secondsPerSet == null ? 'Reps' : 'Duration',
        value: checklistTarget(exercise),
        valueWeight: FontWeight.w600,
      ),
    ],
  );
}

// Shared compact separation before the metrics row in folded detail views.
const workoutDetailsSectionGap = 8.0;

/// The existing Recommended duration/count chips, reused by folded details.
class WorkoutRoutineMetrics extends StatelessWidget {
  final WorkoutPlan plan;
  const WorkoutRoutineMetrics({super.key, required this.plan});
  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 7,
    runSpacing: 6,
    children: [
      for (final (number, unit) in [
        ('${plan.durationMinutes}', 'min'),
        (
          '${plan.exercises.length}',
          plan.exercises.length == 1 ? 'exercise' : 'exercises',
        ),
      ])
        MealMacroChip(
          label: number,
          value: unit,
          labelColor: DigiGymDashboardTheme.primaryTextOf(context),
          labelWeight: FontWeight.w600,
          valueWeight: FontWeight.w400,
        ),
    ],
  );
}

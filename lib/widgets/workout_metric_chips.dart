import 'package:flutter/material.dart';

import '../models/exercise.dart';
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

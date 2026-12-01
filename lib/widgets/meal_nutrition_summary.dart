import 'package:flutter/material.dart';

import 'package:digigym_nutrition/digigym_nutrition.dart';

import '../models/meal.dart';
import '../theme/digigym_dashboard_theme.dart';
import '../theme/meals_theme.dart';
import '../utils/calorie_format.dart';

/// Wrapping, readable macros; nutritional mass remains in grams.
class MealNutritionSummary extends StatelessWidget {
  final Meal meal;
  final bool chips;
  final bool workoutTypography;
  const MealNutritionSummary({
    super.key,
    required this.meal,
    this.chips = false,
    this.workoutTypography = false,
  });
  @override
  Widget build(BuildContext context) => chips
      ? MealMacroPills(
          protein: '${meal.proteinGrams} g',
          carbs: '${meal.carbohydrateGrams} g',
          fat: '${meal.fatGrams} g',
          workoutTypography: workoutTypography,
        )
      : Wrap(
          spacing: 16,
          runSpacing: 8,
          children: [
            for (final (label, value) in [
              ('Protein', meal.proteinGrams),
              ('Carbs', meal.carbohydrateGrams),
              ('Fat', meal.fatGrams),
            ])
              Text(
                '$label $value g',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
          ],
        );
}

/// Compact values for the native Duo portion and planned-day summaries.
/// Callers supply computed totals and preserve their unknown-nutrition state.
class MealNutritionValues extends StatelessWidget {
  const MealNutritionValues({
    super.key,
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fat,
    this.caloriesKey,
    this.additionalUnknownCalories = false,
  });

  final int? calories;
  final String protein, carbs, fat;
  final Key? caloriesKey;
  final bool additionalUnknownCalories;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final numberStyle = theme.textTheme.headlineSmall?.copyWith(
      fontFamily: DigiGymDashboardTheme.textFont,
      fontWeight: FontWeight.w600,
    );
    final unitStyle = theme.textTheme.titleMedium?.copyWith(
      fontFamily: DigiGymDashboardTheme.textFont,
      fontWeight: FontWeight.w600,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: calories == null
                    ? 'Calories unknown'
                    : CalorieFormat.format(
                        calories!,
                        grouped: true,
                      ).replaceFirst(' Cal', ''),
                style: numberStyle,
              ),
              if (calories != null) TextSpan(text: ' Cal', style: unitStyle),
            ],
          ),
          key: caloriesKey,
        ),
        if (additionalUnknownCalories)
          Text(
            '+ unknown calories',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        const SizedBox(height: 8),
        MealMacroPills(
          protein: protein,
          carbs: carbs,
          fat: fat,
          workoutTypography: true,
        ),
      ],
    );
  }
}

/// Shared presentation only: values come from the existing nutrition models.
class MealMacroPills extends StatelessWidget {
  const MealMacroPills({
    super.key,
    required this.protein,
    required this.carbs,
    required this.fat,
    this.workoutTypography = false,
  });
  final String protein, carbs, fat;
  final bool workoutTypography;

  static String amount(double? value) =>
      value == null ? 'Unknown' : '${NutritionMath.format(value)} g';

  @override
  Widget build(BuildContext context) {
    // WorkoutMetricChips uses bodySmall labels and semibold values. Keep the
    // existing chip geometry and leave non-card summaries on their old style.
    final textStyle = workoutTypography
        ? Theme.of(context).textTheme.bodySmall?.copyWith(
            fontFamily: DigiGymDashboardTheme.textFont,
            fontWeight: FontWeight.w400,
          )
        : null;
    return Wrap(
      spacing: 7,
      runSpacing: 8,
      children: [
        MealMacroChip(
          label: 'Protein',
          value: protein,
          labelWeight: workoutTypography ? FontWeight.w400 : null,
          valueWeight: workoutTypography ? FontWeight.w600 : FontWeight.w800,
          textStyle: textStyle,
        ),
        MealMacroChip(
          label: 'Carbs',
          value: carbs,
          labelWeight: workoutTypography ? FontWeight.w400 : null,
          valueWeight: workoutTypography ? FontWeight.w600 : FontWeight.w800,
          textStyle: textStyle,
        ),
        MealMacroChip(
          label: 'Fat',
          value: fat,
          labelWeight: workoutTypography ? FontWeight.w400 : null,
          valueWeight: workoutTypography ? FontWeight.w600 : FontWeight.w800,
          textStyle: textStyle,
        ),
      ],
    );
  }
}

/// FIT-117 macro chip, with the existing theme's text and surface colors.
class MealMacroChip extends StatelessWidget {
  const MealMacroChip({
    super.key,
    required this.label,
    required this.value,
    this.labelColor,
    this.labelWeight,
    this.valueWeight = FontWeight.w800,
    this.textStyle,
  });
  final String label;
  final String value;
  final Color? labelColor;
  final FontWeight? labelWeight;
  final FontWeight valueWeight;
  final TextStyle? textStyle;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: colors.onSurface.withValues(alpha: .045),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '$label ',
              style: TextStyle(
                color: labelColor ?? colors.onSurfaceVariant,
                fontWeight: labelWeight,
              ),
            ),
            TextSpan(
              text: value,
              style: TextStyle(
                color: MealsTheme.primaryTextColor(context),
                fontWeight: valueWeight,
              ),
            ),
          ],
        ),
        style: textStyle ?? Theme.of(context).textTheme.bodySmall,
      ),
    );
  }
}

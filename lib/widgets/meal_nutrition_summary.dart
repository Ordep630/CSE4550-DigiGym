import 'package:flutter/material.dart';

import '../models/meal.dart';

/// Wrapping, readable macros; nutritional mass remains in grams.
class MealNutritionSummary extends StatelessWidget {
  final Meal meal;
  final bool chips;
  const MealNutritionSummary({
    super.key,
    required this.meal,
    this.chips = false,
  });
  @override
  Widget build(BuildContext context) => Wrap(
    spacing: chips ? 7 : 16,
    runSpacing: 8,
    children: [
      for (final (label, value) in [
        ('Protein', meal.proteinGrams),
        ('Carbs', meal.carbohydrateGrams),
        ('Fat', meal.fatGrams),
      ])
        if (chips)
          MealMacroChip(label: label, value: '$value g')
        else
          Text(
            '$label $value g',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
    ],
  );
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
  });
  final String label;
  final String value;
  final Color? labelColor;
  final FontWeight? labelWeight;
  final FontWeight valueWeight;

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
                color: colors.onSurface,
                fontWeight: valueWeight,
              ),
            ),
          ],
        ),
        style: Theme.of(context).textTheme.bodySmall,
      ),
    );
  }
}

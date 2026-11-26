import 'package:flutter/material.dart';

import '../theme/home_activity_colors.dart';
import 'meal_nutrition_summary.dart';
import 'workout_glass_card.dart';

/// The same meal hierarchy for scheduled meals and confirmed food entries.
/// Callers retain all logging, scheduling and expansion behavior.
class MealInformationCard extends StatelessWidget {
  const MealInformationCard({
    super.key,
    required this.name,
    required this.serving,
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fat,
    this.trailing,
    this.footer,
    this.details,
    this.onTap,
    this.onTitleTap,
    this.servingKey,
    this.macrosKey,
  });

  final String name, serving, calories, protein, carbs, fat;
  final Widget? trailing, footer, details;
  final VoidCallback? onTap, onTitleTap;
  final Key? servingKey, macrosKey;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final split = serving.indexOf(' ');
    final heading = Row(
      children: [
        Expanded(
          child: Text(
            name,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
              height: 1.2,
            ),
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 8), trailing!],
      ],
    );
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (onTitleTap == null)
          heading
        else
          InkWell(onTap: onTitleTap, child: heading),
        const SizedBox(height: 8),
        Wrap(
          spacing: 5,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: split < 0 ? serving : serving.substring(0, split),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  if (split >= 0) TextSpan(text: serving.substring(split)),
                ],
              ),
              key: servingKey,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            Text('·', style: theme.textTheme.bodySmall),
            Text(
              calories,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
                color: HomeActivityColors.calories(theme.brightness),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        MealMacroPills(
          key: macrosKey,
          protein: protein,
          carbs: carbs,
          fat: fat,
        ),
        if (footer != null) ...[const SizedBox(height: 8), footer!],
        if (details != null) ...[const SizedBox(height: 12), details!],
      ],
    );
    return WorkoutGlassCard(
      child: onTap == null ? content : InkWell(onTap: onTap, child: content),
    );
  }
}

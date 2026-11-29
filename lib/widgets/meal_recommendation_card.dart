import 'package:flutter/material.dart';

import '../models/meal.dart';
import '../theme/digigym_dashboard_theme.dart';
import '../theme/home_activity_colors.dart';
import '../theme/meals_theme.dart';
import '../utils/calorie_format.dart';
import 'dashboard_card_action.dart';
import 'dashboard_glass_card.dart';
import 'meal_nutrition_summary.dart';

/// FIT-117's icon/name/calorie/chip composition on DigiGym's shared glass.
/// Selection and navigation remain owned by the existing Meals workspace.
class MealRecommendationCard extends StatelessWidget {
  const MealRecommendationCard({
    super.key,
    required this.meal,
    required this.iconIndex,
    required this.onTap,
    this.selected,
    this.refinedPresentation = false,
  });

  final Meal meal;
  final int iconIndex;
  final VoidCallback onTap;
  final bool? selected;
  final bool refinedPresentation;

  static const icons = [
    Icons.ramen_dining_rounded,
    Icons.soup_kitchen_rounded,
    Icons.restaurant_rounded,
    Icons.lunch_dining_rounded,
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final workoutTypography = MealsTheme.usesWorkoutCardTypography(context);
    final green = DigiGymSurfaces.of(context).accent;
    final neutralIcon = theme.colorScheme.onSurfaceVariant;
    return DashboardCardAction(
      selected: selected,
      label:
          '${meal.name}. Approximately ${CalorieFormat.format(meal.calories)}. '
          'Protein ${meal.proteinGrams} grams, carbohydrates ${meal.carbohydrateGrams} grams, '
          'fat ${meal.fatGrams} grams. ${meal.serving}. View meal details',
      onTap: onTap,
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          border: selected == true
              ? Border.all(color: green.withValues(alpha: .55))
              : null,
        ),
        child: DashboardGlassCard(
          cornerRadius: 22,
          padding: const EdgeInsets.all(17),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxWidth < 240;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: compact ? 40 : 52,
                        height: compact ? 40 : 52,
                        decoration: BoxDecoration(
                          color: refinedPresentation
                              ? theme.colorScheme.onSurface.withValues(
                                  alpha: .055,
                                )
                              : green.withValues(alpha: .10),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Icon(
                          icons[iconIndex % icons.length],
                          color: refinedPresentation ? neutralIcon : green,
                          size: compact ? 24 : 27,
                        ),
                      ),
                      SizedBox(width: compact ? 10 : 13),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              meal.name,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontFamily: workoutTypography
                                    ? DigiGymDashboardTheme.textFont
                                    : null,
                                fontWeight: workoutTypography
                                    ? FontWeight.w600
                                    : FontWeight.w800,
                                height: 1.2,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              CalorieFormat.format(meal.calories),
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontSize: 17,
                                fontWeight: refinedPresentation
                                    ? FontWeight.w600
                                    : FontWeight.w800,
                                color: refinedPresentation
                                    ? HomeActivityColors.calories(
                                        theme.brightness,
                                      )
                                    : green,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Icon(
                        Icons.arrow_forward_ios_rounded,
                        color: theme.colorScheme.onSurfaceVariant,
                        size: 16,
                      ),
                    ],
                  ),
                  const SizedBox(height: 15),
                  MealNutritionSummary(
                    meal: meal,
                    chips: true,
                    workoutTypography: workoutTypography,
                  ),
                  const SizedBox(height: 11),
                  Text(
                    meal.serving,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

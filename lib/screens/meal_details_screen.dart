import 'package:flutter/material.dart';

import '../widgets/duo_layout.dart';

import '../models/meal.dart';
import '../utils/calorie_format.dart';
import '../theme/digigym_screen_theme.dart';
import '../theme/meals_theme.dart';
import '../widgets/dashboard_glass_card.dart';
import '../widgets/dashboard_number.dart';
import '../widgets/digigym_atmospheric_background.dart';
import '../widgets/meal_nutrition_summary.dart';
import '../widgets/workout_app_bar.dart';

class MealDetailsScreen extends StatelessWidget {
  final Meal meal;
  final VoidCallback? onLog;
  final VoidCallback? onAddToPlan;
  final VoidCallback? onAddIngredients;
  const MealDetailsScreen({
    super.key,
    required this.meal,
    this.onLog,
    this.onAddToPlan,
    this.onAddIngredients,
  });
  @override
  Widget build(BuildContext context) {
    final routeTheme = DigiGymScreenTheme.route(context);
    final theme = onLog != null || onAddToPlan != null
        ? MealsTheme.apply(routeTheme)
        : routeTheme;
    return DuoSafeRoute(
      child: Theme(
        data: theme,
        child: DigiGymAtmosphericBackground(
          child: Scaffold(
            backgroundColor: Colors.transparent,
            appBar: workoutAppBar(
              context,
              title: 'Meal Details',
              showBack: true,
              theme: theme,
            ),
            body: SafeArea(
              top: false,
              child: MealDetailsContent(
                meal: meal,
                onLog: onLog,
                onAddToPlan: onAddToPlan,
                onAddIngredients: onAddIngredients,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Shares the same recipe and nutrition presentation between both layouts.
class MealDetailsContent extends StatelessWidget {
  final Meal meal;
  final bool embedded;
  final EdgeInsets padding;
  final VoidCallback? onLog;
  final VoidCallback? onAddToPlan;
  final VoidCallback? onAddIngredients;

  const MealDetailsContent({
    super.key,
    required this.meal,
    this.embedded = false,
    this.padding = const EdgeInsets.all(20),
    this.onLog,
    this.onAddToPlan,
    this.onAddIngredients,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final title = Text(
      meal.name,
      style:
          (embedded
                  ? theme.textTheme.titleMedium
                  : theme.textTheme.headlineSmall)
              ?.copyWith(fontWeight: FontWeight.w600),
    );
    final details = [
      const SizedBox(height: 12),
      Text(meal.description),
      const SizedBox(height: 12),
      DashboardGlassCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DashboardNumber(
              value: CalorieFormat.format(meal.calories),
              dotted: false,
              fontSize: 38,
              fitToWidth: true,
            ),
            const SizedBox(height: 10),
            MealNutritionSummary(
              meal: meal,
              chips: true,
              workoutTypography: MealsTheme.usesWorkoutCardTypography(context),
            ),
            const SizedBox(height: 12),
            Text('Serving: ${meal.serving}'),
            const SizedBox(height: 8),
            Text(
              'Approximate nutrition per serving.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
      if (onLog != null || onAddToPlan != null) ...[
        const SizedBox(height: 16),
        Wrap(
          spacing: 12,
          runSpacing: 8,
          children: [
            if (onLog != null)
              FilledButton.icon(
                key: const ValueKey('log-recommended-meal'),
                onPressed: onLog,
                icon: const Icon(Icons.add),
                label: const Text('Log Meal'),
              ),
            if (onAddToPlan != null)
              OutlinedButton.icon(
                key: const ValueKey('plan-recommended-meal'),
                onPressed: onAddToPlan,
                icon: const Icon(Icons.calendar_month_outlined),
                label: const Text('Add to Plan'),
              ),
          ],
        ),
      ],
      if (onAddIngredients != null) ...[
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            key: const ValueKey('recipe-add-groceries'),
            onPressed: onAddIngredients,
            icon: const Icon(Icons.shopping_basket_outlined),
            label: const Text('Add Ingredients to Groceries'),
          ),
        ),
      ],
      const SizedBox(height: 16),
      Text('Ingredients', style: theme.textTheme.titleLarge),
      const SizedBox(height: 12),
      DashboardGlassCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final item in meal.ingredients)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text('${item.quantity.label} · ${item.ingredient.name}'),
              ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      Text(
        'Ingredient quantities are based on one serving.',
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    ];
    if (!embedded) {
      return ListView(padding: padding, children: [title, ...details]);
    }
    return SingleChildScrollView(
      primary: false,
      padding: padding,
      child: Focus(
        debugLabel: 'Meal details',
        child: Builder(
          builder: (context) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                liveRegion: true,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: Focus.of(context).hasPrimaryFocus
                        ? Border(
                            bottom: BorderSide(
                              color: theme.colorScheme.primary,
                            ),
                          )
                        : null,
                  ),
                  child: title,
                ),
              ),
              ...details,
            ],
          ),
        ),
      ),
    );
  }
}

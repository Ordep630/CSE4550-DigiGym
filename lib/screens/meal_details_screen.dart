import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../widgets/duo_layout.dart';

import '../models/meal.dart';
import '../utils/calorie_format.dart';
import '../theme/digigym_screen_theme.dart';
import '../theme/meals_theme.dart';
import '../theme/digigym_dashboard_theme.dart';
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
  final bool? duoRecommended;
  const MealDetailsScreen({
    super.key,
    required this.meal,
    this.onLog,
    this.onAddToPlan,
    this.onAddIngredients,
    this.duoRecommended,
  });
  @override
  Widget build(BuildContext context) {
    final duo =
        duoRecommended == true && MealsTheme.usesWorkoutCardTypography(context);
    final media = MediaQuery.of(context);
    final bottomClearance = duo
        ? math.max(
            media.viewPadding.bottom,
            math.max(media.padding.bottom, media.systemGestureInsets.bottom),
          )
        : 0.0;
    final routeTheme = DigiGymScreenTheme.route(context);
    final theme = onLog != null || onAddToPlan != null
        ? MealsTheme.apply(routeTheme, sage: duo && !kIsWeb)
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
              bottom: !duo,
              child: MealDetailsContent(
                meal: meal,
                duoRecommended: duoRecommended,
                padding: duo
                    ? EdgeInsets.fromLTRB(20, 20, 20, 20 + bottomClearance)
                    : const EdgeInsets.all(20),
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
  final double? headingMinHeight;
  final bool? duoRecommended;
  final VoidCallback? onLog;
  final VoidCallback? onAddToPlan;
  final VoidCallback? onAddIngredients;

  const MealDetailsContent({
    super.key,
    required this.meal,
    this.embedded = false,
    this.padding = const EdgeInsets.all(20),
    this.headingMinHeight,
    this.duoRecommended,
    this.onLog,
    this.onAddToPlan,
    this.onAddIngredients,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final duo =
        duoRecommended == true && MealsTheme.usesWorkoutCardTypography(context);
    final titleStyle =
        (embedded
                ? duo
                      ? theme.textTheme.titleLarge
                      : theme.textTheme.titleMedium
                : theme.textTheme.headlineSmall)
            ?.copyWith(
              fontFamily: duo ? DigiGymDashboardTheme.textFont : null,
              fontWeight: FontWeight.w600,
            );
    final title = Text(meal.name, style: titleStyle);
    // Match the folded title-to-description gap after allowing for the
    // unfolded heading row's actual leading. Long titles grow naturally.
    final introGap = duo && embedded && headingMinHeight != null
        ? LayoutBuilder(
            builder: (context, constraints) {
              final text = TextPainter(
                text: TextSpan(text: meal.name, style: titleStyle),
                textDirection: Directionality.of(context),
                textScaler: MediaQuery.textScalerOf(context),
                locale: Localizations.maybeLocaleOf(context),
                textHeightBehavior: DefaultTextStyle.of(context)
                    .textHeightBehavior,
              )..layout(maxWidth: constraints.maxWidth);
              final leading = math.max(
                0.0,
                (headingMinHeight! - text.height) / 2,
              );
              text.dispose();
              return SizedBox(height: math.max(0, 12 - leading));
            },
          )
        : const SizedBox(height: 12);
    final actions = <Widget>[
      if (onLog != null)
        FilledButton.icon(
          key: const ValueKey('log-recommended-meal'),
          onPressed: onLog,
          icon: Icon(duo ? Icons.edit_note_rounded : Icons.add),
          label: Text('Log Meal', textAlign: duo ? TextAlign.center : null),
        ),
      if (onAddToPlan != null)
        OutlinedButton.icon(
          key: const ValueKey('plan-recommended-meal'),
          onPressed: onAddToPlan,
          icon: const Icon(Icons.calendar_month_outlined),
          label: Text('Add to Plan', textAlign: duo ? TextAlign.center : null),
        ),
    ];
    final groceryAction = onAddIngredients == null
        ? null
        : OutlinedButton.icon(
            key: const ValueKey('recipe-add-groceries'),
            onPressed: onAddIngredients,
            icon: const Icon(Icons.shopping_basket_outlined),
            label: Text(
              duo ? 'Add to Shopping List' : 'Add Ingredients to Groceries',
              textAlign: duo ? TextAlign.center : null,
            ),
          );
    Widget ingredientRow(String name, String amount) {
      final aligned = duo && !kIsWeb;
      return Padding(
        padding: EdgeInsets.symmetric(vertical: aligned ? 4 : 8),
        child: aligned
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: Text(name, style: theme.textTheme.bodySmall)),
                  const SizedBox(width: 12),
                  Text(
                    amount,
                    textAlign: TextAlign.end,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              )
            : Text('$amount · $name'),
      );
    }

    final details = [
      introGap,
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
      if (actions.isNotEmpty) ...[
        const SizedBox(height: 16),
        if (duo)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < actions.length; i++) ...[
                  if (i > 0) const SizedBox(width: 12),
                  Expanded(child: actions[i]),
                ],
              ],
            ),
          )
        else
          Wrap(spacing: 12, runSpacing: 8, children: actions),
      ],
      if (groceryAction != null) ...[
        const SizedBox(height: 12),
        if (duo)
          SizedBox(width: double.infinity, child: groceryAction)
        else
          Align(alignment: Alignment.centerLeft, child: groceryAction),
      ],
      const SizedBox(height: 16),
      Text('Ingredients', style: theme.textTheme.titleLarge),
      const SizedBox(height: 12),
      DashboardGlassCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (meal.sourceIngredients case final ingredients?)
              for (final item in ingredients)
                ingredientRow(item.name, item.amount.label)
            else
              for (final item in meal.ingredients)
                ingredientRow(item.ingredient.name, item.quantity.label),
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
                  child: headingMinHeight == null
                      ? title
                      : ConstrainedBox(
                          constraints: BoxConstraints(
                            minHeight: headingMinHeight!,
                          ),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: title,
                          ),
                        ),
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

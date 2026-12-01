import '../services/grocery_list_controller.dart';
import '../widgets/grocery_plan_actions.dart';

import 'package:flutter/material.dart';

import '../models/user_profile.dart';
import '../models/meal.dart';
import '../services/meal_recommendation_service.dart';
import '../services/nutrition_controller.dart';
import '../services/nutrition_goal_preferences.dart';
import '../theme/meals_theme.dart';
import '../utils/calorie_format.dart';
import '../widgets/dashboard_glass_card.dart';
import '../widgets/dashboard_number.dart';
import '../widgets/meal_recommendation_card.dart';
import '../widgets/soft_glow_icon.dart';
import '../widgets/workout_app_bar.dart';
import '../widgets/duo_layout.dart';
import 'meal_details_screen.dart';
import 'nutrition_workspace.dart';

class MealPage extends StatefulWidget {
  final UserProfile user;
  final int? calorieTarget;
  final NutritionGoalValues? nutritionGoals;
  final List<Meal>? recommendations;
  final NutritionController? nutrition;
  final GroceryListController? groceries;
  const MealPage({
    super.key,
    required this.user,
    this.calorieTarget,
    this.nutritionGoals,
    this.recommendations,
    this.nutrition,
    this.groceries,
  });

  List<Meal> getMeals() =>
      recommendations ?? const MealRecommendationService().recommend(user);

  @override
  State<MealPage> createState() => _MealPageState();
}

class _MealPageState extends State<MealPage> {
  static const _gutter = 20.0;
  static const _minPaneWidth = 320.0;
  static const _minPaneHeight = 240.0;
  String? _selectedMealId;

  @override
  void didUpdateWidget(MealPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    final previous = oldWidget.user;
    final current = widget.user;
    if ((previous.accountId ?? previous.email) !=
            (current.accountId ?? current.email) ||
        previous.isDemo != current.isDemo) {
      _selectedMealId = null;
    }
  }

  void _selectMeal(Meal meal, {required bool expanded}) {
    if (_selectedMealId != meal.id) {
      setState(() => _selectedMealId = meal.id);
    }
    if (!expanded) {
      Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => MealDetailsScreen(
            meal: meal,
            onAddIngredients: widget.groceries == null
                ? null
                : () => addRecipeGroceries(context, widget.groceries!, meal),
          ),
        ),
      );
    }
  }

  Widget _recommendationCard(Meal meal, {required bool expanded}) {
    return MealRecommendationCard(
      key: ValueKey('meal-${meal.id}'),
      meal: meal,
      iconIndex: widget.getMeals().indexWhere((item) => item.id == meal.id),
      selected: expanded ? meal.id == _selectedMealId : null,
      onTap: () => _selectMeal(meal, expanded: expanded),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.nutrition != null) {
      return MealsTheme(
        child: NutritionWorkspace(
          user: widget.user,
          calorieTarget: widget.calorieTarget,
          nutritionGoals: widget.nutritionGoals,
          controller: widget.nutrition!,
          recommendations: widget.getMeals(),
          groceries: widget.groceries,
        ),
      );
    }
    final user = widget.user;
    final meals = widget.getMeals();
    final selected = meals
        .where((meal) => meal.id == _selectedMealId)
        .firstOrNull;
    final theme = Theme.of(context);
    final duoLandscape = DuoLayout.hasSideNavigation(context);
    final bottomPadding = _gutter + MediaQuery.paddingOf(context).bottom;
    final target = DashboardGlassCard(
      key: const ValueKey('daily-nutrition'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final title = ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 24),
                child: Text(
                  'DAILY CALORIE TARGET',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    letterSpacing: 1.1,
                  ),
                ),
              );
              final target = DashboardNumber(
                key: const ValueKey('meal-calorie-target'),
                value: CalorieFormat.format(
                  user.estimatedCalories,
                  grouped: true,
                ),
                fontSize: 45,
                dotWeight: 860,
                unitFontSize: 18,
                fitToWidth: true,
              );
              // Retain the approved layout slot so only the artwork
              // shrinks and moves 7px nearer the card's top-right edges.
              final flame = Padding(
                padding: const EdgeInsets.only(top: 6, right: 14),
                child: SizedBox.square(
                  dimension: 68,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned(
                        top: -7,
                        right: -7,
                        child: SoftGlowIcon(
                          key: const ValueKey('meal-target-flame'),
                          icon: Icons.local_fire_department,
                          color: theme.brightness == Brightness.light
                              ? SoftGlowIcon.lightCalorieFlame
                              : SoftGlowIcon.warmAmber,
                          solid: theme.brightness == Brightness.light,
                          size: 61.2,
                          iconSize: 46.8,
                          glowIntensity: .74,
                        ),
                      ),
                    ],
                  ),
                ),
              );
              final stacked =
                  constraints.maxWidth < 300 ||
                  MediaQuery.textScalerOf(context).scale(12) > 15.6;
              if (stacked) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: title),
                        const SizedBox(width: 8),
                        flame,
                      ],
                    ),
                    const SizedBox(height: 12),
                    target,
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [title, const SizedBox(height: 12), target],
                    ),
                  ),
                  const SizedBox(width: 8),
                  flame,
                ],
              );
            },
          ),
          const SizedBox(height: 8),
          Text(
            '${user.fitnessGoal} · ${user.dietaryPreference}',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 10),
          Text(
            'Estimated daily target. Meal options below do not constitute a full-day plan.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
    final introduction = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Recommended for you',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Approximate nutrition per serving. Open a meal for ingredients.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
    Widget browser({required bool expanded}) {
      final horizontal = expanded ? 0.0 : _gutter;
      return ListView(
        key: PageStorageKey((expanded ? 'duo-meals' : 'meals', user.email)),
        primary: expanded ? false : null,
        padding: EdgeInsets.fromLTRB(
          horizontal,
          _gutter,
          horizontal,
          bottomPadding,
        ),
        children: [
          target,
          SizedBox(height: expanded ? 20 : 24),
          introduction,
          const SizedBox(height: 16),
          if (meals.isEmpty)
            const DashboardGlassCard(
              key: ValueKey('meals-empty'),
              child: Text(
                'No meals match your saved goal and dietary preference. You can review your preferences in Edit Profile.',
              ),
            ),
          for (final meal in meals) ...[
            _recommendationCard(meal, expanded: expanded),
            const SizedBox(height: 14),
          ],
        ],
      );
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: workoutAppBar(
        context,
        title: 'Meals',
        large: true,
        lowerOnExpandedDuo: true,
        centerTitle: duoLandscape || DuoLayout.usesCompactTitles(context)
            ? false
            : null,
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final expanded =
                duoLandscape &&
                constraints.maxWidth >=
                    2 * (_minPaneWidth + _gutter) + DuoLayout.columnGap &&
                constraints.maxHeight - bottomPadding >= _minPaneHeight;
            if (!expanded) return browser(expanded: false);
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: _gutter),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: DuoLayout.columnGap,
                children: [
                  Expanded(child: browser(expanded: true)),
                  Expanded(
                    child: selected == null
                        ? Center(
                            child: Text(
                              meals.isEmpty
                                  ? 'No meal details to display.'
                                  : 'Select a meal to view its details.',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          )
                        : MealDetailsContent(
                            key: ValueKey(selected.id),
                            meal: selected,
                            onAddIngredients: widget.groceries == null
                                ? null
                                : () => addRecipeGroceries(
                                    context,
                                    widget.groceries!,
                                    selected,
                                  ),
                            embedded: true,
                            padding: EdgeInsets.only(
                              top: _gutter,
                              bottom: bottomPadding,
                            ),
                          ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

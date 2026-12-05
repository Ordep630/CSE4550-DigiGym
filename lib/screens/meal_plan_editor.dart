import '../config/platform_features.dart';

import 'dart:math' as math;

import 'package:digigym_backend_client/digigym_backend_client.dart';
import 'package:digigym_nutrition/digigym_nutrition.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../widgets/duo_layout.dart';

import '../models/meal.dart';
import '../models/nutrition.dart';
import '../models/meal_recipe.dart';
import '../models/grocery_amount.dart';
import '../models/user_profile.dart';
import '../services/nutrition_controller.dart';
import '../theme/digigym_dashboard_theme.dart';
import '../theme/home_activity_colors.dart';
import '../theme/meals_theme.dart';
import '../widgets/plan_weekday_selector.dart';
import '../widgets/meal_information_card.dart';
import '../widgets/meal_nutrition_summary.dart';
import '../utils/calorie_format.dart';
import '../widgets/digigym_atmospheric_background.dart';
import '../widgets/digigym_dialog.dart';
import '../widgets/workout_app_bar.dart';
import 'meal_schedule_dialog.dart';
import 'food_entry_editor.dart';
import '../services/grocery_list_controller.dart';
import '../widgets/workout_glass_card.dart';

Future<bool> confirmNutritionDelete(BuildContext context, String title) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => DigiGymDialog(
        title: title,
        content: const Text(
          'This removes the saved item. Logged food history is kept when a plan is deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    ) ??
    false;

Future<String?> promptMealPlanName(
  BuildContext context, {
  String initial = '',
}) {
  var name = initial;
  var invalid = false;
  return showDialog<String>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, update) => DigiGymDialog(
        title: 'Meal plan name',
        content: TextFormField(
          key: const ValueKey('meal-plan-name'),
          initialValue: initial,
          maxLength: 200,
          autofocus: true,
          decoration: InputDecoration(
            labelText: 'Name',
            errorText: invalid ? 'Enter a plan name.' : null,
          ),
          onChanged: (value) => name = value,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const ValueKey('save-plan-name'),
            onPressed: () {
              if (name.trim().isEmpty) {
                update(() => invalid = true);
                return;
              }
              Navigator.pop(context, name.trim());
            },
            child: const Text('Save'),
          ),
        ],
      ),
    ),
  );
}

class MealPlanEditor extends StatefulWidget {
  final NutritionController controller;
  final MealPlan plan;
  final UserProfile user;
  final List<Meal> recommendations;
  final List<Meal> Function()? recommendationOptions;
  final bool embedded;
  final double scrollTopInset;
  final GroceryListController? groceries;
  final ValueChanged<bool>? onInteractionChanged;
  const MealPlanEditor({
    super.key,
    required this.controller,
    required this.plan,
    required this.user,
    required this.recommendations,
    this.recommendationOptions,
    this.embedded = false,
    this.scrollTopInset = 0,
    this.groceries,
    this.onInteractionChanged,
  });
  @override
  State<MealPlanEditor> createState() => _MealPlanEditorState();
}

class _MealPlanEditorState extends State<MealPlanEditor> {
  int get _day => widget.controller.viewedPlanDay(widget.plan.id!);
  bool _loading = true;
  String? _error;
  FoodEntryEditor? _customMealEditor;
  bool get _builtIn => widget.plan.id == 0;
  bool get _foldedRightSafeArea =>
      !kIsWeb &&
      !widget.embedded &&
      DigiGymFeatures.compactPresentation(context) &&
      MediaQuery.orientationOf(context) == Orientation.portrait;
  bool get _workoutPlanLayout =>
      widget.embedded &&
      Theme.of(context).platform == TargetPlatform.iOS &&
      DuoLayout.poseOf(context) == DuoPose.expandedLandscape &&
      DuoLayout.regionsOf(context)?.display == DuoDisplay.inner;
  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    if (_customMealEditor != null) widget.onInteractionChanged?.call(false);
    super.dispose();
  }

  Future<void> _load() async {
    try {
      await widget.controller.loadItems(widget.plan.id!);
    } catch (_) {
      _error = 'Could not load planned meals. Please retry.';
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  // A fullscreen plan stays mounted until its modal/editor workflow finishes.
  // Its callbacks can then finish safely before the plan moves inline.
  Future<T> _interaction<T>(Future<T> Function() action) async {
    widget.onInteractionChanged?.call(true);
    try {
      return await action();
    } finally {
      widget.onInteractionChanged?.call(false);
    }
  }

  MealPlan get _currentPlan =>
      widget.controller.availablePlans
          .where((plan) => plan.id == widget.plan.id)
          .firstOrNull ??
      widget.plan;

  Future<void> _renamePlan() => _interaction(() async {
    if (_builtIn) return;
    final name = await promptMealPlanName(context, initial: _currentPlan.name);
    if (name == null || !mounted) return;
    try {
      await widget.controller.mutate(
        () => widget.controller.source.renamePlan(widget.plan.id!, name),
      );
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not save the plan. Please retry.');
      }
    }
  });

  Future<void> _edit({MealPlanItem? item}) => _interaction(
    () => scheduleMeal(
      context,
      widget.controller,
      DigiGymFeatures.currentWorkflows(context)
          ? widget.recommendationOptions?.call() ?? widget.recommendations
          : widget.recommendations,
      planId: widget.plan.id!,
      day: _day,
      item: item,
      onCreateCustomMeal: !kIsWeb && _workoutPlanLayout
          ? _createCustomMeal
          : null,
    ),
  );

  Future<void> _createCustomMeal(int planId, int day, String category) async {
    if (!mounted || _customMealEditor != null) return;
    final controller = widget.controller;
    // The picker interaction ends before this inline form is saved or cancelled.
    // Keep the parent refresh guard held for the form's full lifetime.
    widget.onInteractionChanged?.call(true);
    setState(() {
      _customMealEditor = FoodEntryEditor(
        key: GlobalKey(),
        controller: controller,
        planId: planId,
        planDay: day,
        category: category,
        embedded: true,
        onFinished: (_) {
          if (!mounted || !identical(widget.controller, controller)) return;
          setState(() => _customMealEditor = null);
          widget.onInteractionChanged?.call(false);
        },
      );
    });
  }

  Future<void> _remove(MealPlanItem item) => _interaction(() async {
    if (!await confirmNutritionDelete(context, 'Remove planned meal?') ||
        !mounted) {
      return;
    }
    try {
      await widget.controller.mutate(
        () => widget.controller.source.deletePlanItem(item.id!),
        planId: widget.plan.id,
      );
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not remove the meal. Please retry.');
      }
    }
  });

  Future<void> _editIngredients(MealPlanItem item) async {
    await _interaction(
      () => Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => MealsTheme.inheritAccent(
            context,
            FoodEntryEditor(
              controller: widget.controller,
              planId: widget.plan.id,
              planItem: item,
            ),
          ),
        ),
      ),
    );
  }

  String _ingredientLabel(RecipeIngredient ingredient) {
    final amount = ingredient.amount;
    final number = amount.value < .001
        ? '<0.001'
        : amount.value < .1
        ? amount.number
        : amount.value.toStringAsFixed(1).replaceFirst(RegExp(r'\.?0+$'), '');
    final unit = amount.unit == GroceryUnit.cup && number == '1'
        ? 'cup'
        : amount.unit.label;
    return '$number $unit';
  }

  Widget _duoMeal(BuildContext context, MealPlanItem item) {
    final data = widget.controller;
    final theme = Theme.of(context);
    final expanded = data.expandedMealItems.contains(item.id);
    final green = MealsTheme.actionColor(context);
    void toggle() => setState(() {
      if (!data.expandedMealItems.remove(item.id)) {
        data.expandedMealItems.add(item.id!);
      }
    });
    final totals = portionTotals(item.portion);
    final ingredients = data.ingredientsForItem(item);
    final heading =
        item.portion.referenceQuantity == 1 &&
            item.portion.referenceUnit == 'serving'
        ? 'Ingredients · per serving'
        : 'Ingredients · reference amount';
    return MealInformationCard(
      key: ValueKey('planned-meal-${item.id}'),
      contentOnly: true,
      compactSpacing: true,
      name: item.name,
      titleColor: expanded ? green : MealsTheme.primaryTextColor(context),
      serving:
          '${NutritionMath.format(item.portion.quantity)} ${item.portion.unit}',
      calories: hasKnownMealCalories(item.portion)
          ? '${totals.calories} Cal'
          : 'Nutrition unknown',
      protein: MealMacroPills.amount(totals.protein),
      carbs: MealMacroPills.amount(totals.carbs),
      fat: MealMacroPills.amount(totals.fat),
      onTitleTap: toggle,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!_builtIn)
            IconButton(
              key: ValueKey('edit-planned-meal-${item.id}'),
              tooltip: 'Edit / Replace',
              onPressed: data.busy ? null : () => _edit(item: item),
              color: green,
              icon: const Icon(Icons.edit_outlined, size: 18),
            ),
          IconButton(
            key: ValueKey('expand-planned-meal-${item.id}'),
            tooltip: expanded ? 'Collapse meal' : 'Expand meal',
            onPressed: toggle,
            icon: Icon(
              expanded ? Icons.expand_less : Icons.expand_more,
              color: expanded ? green : theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
      details: !expanded
          ? null
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  heading,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                if (ingredients.isEmpty)
                  Text(
                    'Ingredient details unavailable.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                for (final ingredient in ingredients)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            ingredient.name,
                            style: theme.textTheme.bodySmall,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          _ingredientLabel(ingredient),
                          textAlign: TextAlign.end,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                if (!_builtIn) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      TextButton.icon(
                        key: ValueKey('edit-meal-ingredients-${item.id}'),
                        onPressed: data.busy
                            ? null
                            : () => _editIngredients(item),
                        icon: const Icon(Icons.restaurant_outlined),
                        label: const Text('Edit Ingredients'),
                      ),
                      TextButton.icon(
                        onPressed: data.busy ? null : () => _remove(item),
                        icon: const Icon(Icons.delete_outline),
                        label: const Text('Remove'),
                      ),
                    ],
                  ),
                ],
              ],
            ),
    );
  }

  Widget _duoCategory(
    BuildContext context,
    String category,
    List<MealPlanItem> items,
  ) {
    final theme = Theme.of(context);
    final totals = DailyNutrition.planned(items);
    final calories = totals.unknownCalories > 0 && totals.calories == 0
        ? 'Calories unknown'
        : '${CalorieFormat.format(totals.calories, grouped: true).replaceFirst(' Cal', '')} Cal planned${totals.unknownCalories > 0 ? ' + unknown' : ''}';
    Widget header() => Row(
      children: [
        Expanded(
          child: Text(
            category,
            style: theme.textTheme.titleMedium?.copyWith(
              fontFamily: DigiGymDashboardTheme.textFont,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Expanded(
          child: Text(
            calories,
            textAlign: TextAlign.end,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
    return WorkoutGlassCard(
      key: ValueKey('plan-category-$category'),
      padding: EdgeInsets.zero,
      margin: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: LayoutBuilder(
              builder: (context, constraints) {
                // Food Diary's existing header/divider balance, using the real
                // title bounds and the same 48-point action targets.
                var titleLeading = 0.0;
                if (items.isNotEmpty) {
                  var style = DefaultTextStyle.of(context).style.merge(
                    theme.textTheme.titleMedium?.copyWith(
                      fontFamily: DigiGymDashboardTheme.textFont,
                      fontWeight: FontWeight.w600,
                      height: 1.2,
                    ),
                  );
                  if (MediaQuery.boldTextOf(context)) {
                    style = style.copyWith(fontWeight: FontWeight.bold);
                  }
                  final title =
                      TextPainter(
                        text: TextSpan(text: items.first.name, style: style),
                        textDirection: Directionality.of(context),
                        textScaler: MediaQuery.textScalerOf(context),
                        locale: Localizations.maybeLocaleOf(context),
                        textHeightBehavior: DefaultTextStyle.of(context)
                            .textHeightBehavior,
                      )..layout(
                        maxWidth: math.max(
                          0,
                          constraints.maxWidth -
                              kMinInteractiveDimension * (_builtIn ? 1 : 2) -
                              8,
                        ),
                      );
                  titleLeading = math.max(
                    0,
                    (kMinInteractiveDimension - title.height) / 2,
                  );
                  title.dispose();
                }
                final dividerShift = (8 + titleLeading) / 2;
                const topInset = 4.0;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: topInset),
                      child: Transform.translate(
                        offset: Offset(0, (dividerShift - topInset) / 2),
                        child: header(),
                      ),
                    ),
                    Transform.translate(
                      offset: Offset(0, dividerShift),
                      transformHitTests: false,
                      child: Divider(
                        height: 1,
                        color: theme.colorScheme.outlineVariant,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          if (items.isEmpty && !_loading)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Text(
                'No meals planned.',
                style: theme.textTheme.bodySmall,
              ),
            ),
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Divider(
                  height: 1,
                  color: theme.colorScheme.outlineVariant,
                ),
              ),
            _duoMeal(context, items[i]),
          ],
        ],
      ),
    );
  }

  // Keep the shared meal card untouched on every other device and posture.
  Widget _planMealCard(
    BuildContext context,
    MealInformationCard card, {
    required bool workoutLayout,
    required bool expanded,
  }) {
    if (!workoutLayout) return card;
    final theme = Theme.of(context);
    final split = card.serving.indexOf(' ');
    return WorkoutGlassCard(
      key: card.key,
      // WorkoutExerciseList's card, title tap area and instruction padding.
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: card.onTitleTap,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Text(
                      card.name,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: expanded
                            ? MealsTheme.actionColor(context)
                            : MealsTheme.primaryTextColor(context),
                      ),
                    ),
                  ),
                ),
              ),
              if (card.trailing != null) card.trailing!,
            ],
          ),
          Wrap(
            spacing: 5,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: split < 0
                          ? card.serving
                          : card.serving.substring(0, split),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    if (split >= 0)
                      TextSpan(text: card.serving.substring(split)),
                  ],
                ),
                key: card.servingKey,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              Text('·', style: theme.textTheme.bodySmall),
              Text(
                card.calories,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: HomeActivityColors.calories(theme.brightness),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            key: card.macrosKey,
            // The same MealMacroChip and weights used by WorkoutMetricChips.
            spacing: 7,
            runSpacing: 6,
            children: [
              for (final (label, value) in [
                ('Protein', card.protein),
                ('Carbs', card.carbs),
                ('Fat', card.fat),
              ])
                MealMacroChip(
                  label: label,
                  value: value,
                  valueWeight: FontWeight.w600,
                ),
            ],
          ),
          if (card.details != null)
            Padding(
              padding: const EdgeInsets.only(top: 12, bottom: 4),
              child: card.details!,
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final content = Theme(
      data: MealsTheme.retainAccent(
        context,
        DigiGymDashboardTheme.content(Theme.of(context)),
      ),
      child: _PlanBackground(
        embedded: widget.embedded,
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: widget.embedded
              ? null
              : workoutAppBar(context, title: 'Meal Plan', showBack: true),
          body: AnimatedBuilder(
            animation: widget.controller,
            builder: (context, _) {
              final data = widget.controller;
              final workoutLayout = _workoutPlanLayout;
              final duoSummary =
                  !kIsWeb && MealsTheme.usesWorkoutCardTypography(context);
              final theme = Theme.of(context);
              final statusGreen = MealsTheme.activePlanColor(context);
              final rows = data
                  .itemsFor(widget.plan.id!)
                  .where((i) => i.dayOfWeek == _day)
                  .toList();
              final totals = DailyNutrition.planned(rows);
              final expanded = data.expandedMealItems;
              final allExpanded =
                  rows.isNotEmpty && rows.every((i) => expanded.contains(i.id));
              // Match CustomWorkoutsWorkspace's independently scrolling
              // detail pane: top 20, then one default WorkoutGlassCard.
              Widget planList({required List<Widget> children}) {
                final list = ListView(
                  primary: false,
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: EdgeInsets.fromLTRB(
                    widget.embedded ? 0 : 20,
                    (workoutLayout ? 20 : (widget.embedded ? 8 : 20)) +
                        widget.scrollTopInset,
                    widget.embedded ? 0 : 20,
                    24 + MediaQuery.paddingOf(context).bottom,
                  ),
                  children: workoutLayout
                      ? [
                          WorkoutGlassCard(
                            key: const ValueKey('duo-meal-plan-container'),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: children,
                            ),
                          ),
                        ]
                      : children,
                );
                // Match folded detail routes while consuming only the right
                // inset. The list keeps its existing margins and vertical space.
                return _foldedRightSafeArea
                    ? SafeArea(
                        top: false,
                        left: false,
                        bottom: false,
                        child: list,
                      )
                    : list;
              }

              Widget expandAll() => TextButton.icon(
                key: const ValueKey('meal-expand-all'),
                icon: workoutLayout
                    ? Icon(
                        allExpanded ? Icons.unfold_less : Icons.unfold_more,
                        size: 18,
                      )
                    : const Icon(Icons.unfold_more_rounded),
                style: workoutLayout
                    ? TextButton.styleFrom(
                        foregroundColor: MealsTheme.actionColor(context),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        visualDensity: VisualDensity.compact,
                      )
                    : null,
                label: Text(allExpanded ? 'Collapse All' : 'Expand All'),
                onPressed: () => setState(() {
                  for (final i in rows) {
                    if (allExpanded) {
                      expanded.remove(i.id);
                    } else {
                      expanded.add(i.id!);
                    }
                  }
                }),
              );
              return planList(
                children: [
                  LayoutBuilder(
                    builder: (context, box) {
                      final heading = Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            duoSummary ? _currentPlan.name : widget.plan.name,
                            key: const ValueKey('meal-plan-title'),
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Weekly Schedule',
                            style: TextStyle(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      );
                      final status = data.activeMealPlanId == widget.plan.id
                          ? Text(
                              'Active Plan',
                              key: const ValueKey('meal-plan-active-status'),
                              style: TextStyle(
                                color: statusGreen,
                                fontWeight: FontWeight.w600,
                              ),
                            )
                          : workoutLayout || (duoSummary && !_builtIn)
                          ? FilledButton(
                              key: const ValueKey('activate-meal-plan'),
                              style: FilledButton.styleFrom(
                                minimumSize: const Size(0, 34),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 6,
                                ),
                                tapTargetSize: MaterialTapTargetSize.padded,
                              ),
                              onPressed:
                                  data.mealPlanPreference.ready && !data.busy
                                  ? () => data.useMealPlan(widget.plan.id!)
                                  : null,
                              child: Text(
                                duoSummary && !_builtIn
                                    ? 'Use Plan'
                                    : 'Set as Active Plan',
                              ),
                            )
                          : TextButton(
                              key: const ValueKey('activate-meal-plan'),
                              onPressed:
                                  data.mealPlanPreference.ready && !data.busy
                                  ? () => data.useMealPlan(widget.plan.id!)
                                  : null,
                              child: const Text('Set as Active Plan'),
                            );
                      final controls = duoSummary && !_builtIn
                          ? Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                status,
                                IconButton(
                                  key: const ValueKey('edit-meal-plan'),
                                  tooltip: 'Edit Plan',
                                  iconSize: 20,
                                  color: MealsTheme.actionColor(context),
                                  onPressed: data.busy ? null : _renamePlan,
                                  icon: const Icon(Icons.edit_outlined),
                                ),
                              ],
                            )
                          : status;
                      if (box.maxWidth < (workoutLayout ? 400 : 340) ||
                          MediaQuery.textScalerOf(context).scale(14) > 20) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            heading,
                            const SizedBox(height: 8),
                            if (workoutLayout)
                              Wrap(
                                alignment: WrapAlignment.end,
                                spacing: 8,
                                children: [controls],
                              )
                            else
                              Align(
                                alignment: Alignment.centerRight,
                                child: controls,
                              ),
                          ],
                        );
                      }
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: heading),
                          const SizedBox(width: 8),
                          if (workoutLayout)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [controls],
                            )
                          else
                            controls,
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 12),
                  PlanWeekdaySelector(
                    keyPrefix: 'plan-day',
                    accentColor: MealsTheme.sageAccentOf(context),
                    selected: _day - 1,
                    onSelected: (i) =>
                        data.selectPlanDay(widget.plan.id!, i + 1),
                  ),
                  const SizedBox(height: 16),
                  WorkoutGlassCard(
                    key: const ValueKey('planned-nutrition-card'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (duoSummary) ...[
                          Text(
                            'Planned Nutrition',
                            style: theme.textTheme.labelLarge?.copyWith(
                              fontFamily: DigiGymDashboardTheme.textFont,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 8),
                          MealNutritionValues(
                            caloriesKey: const ValueKey('planned-calories'),
                            calories:
                                totals.unknownCalories > 0 &&
                                    totals.calories == 0
                                ? null
                                : totals.calories,
                            additionalUnknownCalories:
                                totals.unknownCalories > 0 &&
                                totals.calories > 0,
                            protein: totals.protein.label,
                            carbs: totals.carbs.label,
                            fat: totals.fat.label,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Scheduled for the selected day, not logged intake.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ] else ...[
                          Text(
                            totals.plannedCalorieLabel.replaceFirst(
                              '${totals.calories} planned Cal',
                              CalorieFormat.format(
                                totals.calories,
                                grouped: true,
                              ).replaceFirst(' Cal', ' planned Cal'),
                            ),
                            key: const ValueKey('planned-calories'),
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 10),
                          MealMacroPills(
                            protein: totals.protein.label,
                            carbs: totals.carbs.label,
                            fat: totals.fat.label,
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (!_builtIn) ...[
                    const SizedBox(height: 12),
                    if (duoSummary)
                      OutlinedButton.icon(
                        key: const ValueKey('add-planned-meal'),
                        onPressed: data.busy ? null : () => _edit(),
                        icon: const Icon(Icons.add),
                        label: const Text('Add Planned Meal'),
                      )
                    else
                      FilledButton.icon(
                        key: const ValueKey('add-planned-meal'),
                        onPressed: data.busy ? null : () => _edit(),
                        icon: const Icon(Icons.add),
                        label: const Text('Add Planned Meal'),
                      ),
                  ],
                  if (_loading) const LinearProgressIndicator(),
                  if (_error != null) ...[
                    Text(_error!),
                    TextButton(onPressed: _load, child: const Text('Retry')),
                  ],
                  if (rows.isNotEmpty && (duoSummary || !workoutLayout))
                    Align(alignment: Alignment.centerRight, child: expandAll()),
                  if (duoSummary)
                    for (final category in NutritionMath.categories) ...[
                      const SizedBox(height: 16),
                      _duoCategory(
                        context,
                        category,
                        rows
                            .where((item) => item.mealCategory == category)
                            .toList(),
                      ),
                    ]
                  else
                    for (final category in NutritionMath.categories) ...[
                      const SizedBox(height: 16),
                      if (workoutLayout && category == 'Breakfast')
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                category,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            if (rows.isNotEmpty) expandAll(),
                          ],
                        )
                      else
                        Text(
                          category,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      const SizedBox(height: 8),
                      if (!_loading &&
                          !rows.any((i) => i.mealCategory == category))
                        Text(
                          'No meals planned.',
                          style: theme.textTheme.bodySmall,
                        ),
                      for (final item in rows.where(
                        (i) => i.mealCategory == category,
                      ))
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: _planMealCard(
                            context,
                            MealInformationCard(
                              key: ValueKey('planned-meal-${item.id}'),
                              name: item.name,
                              serving:
                                  '${NutritionMath.format(item.portion.quantity)} ${item.portion.unit}',
                              calories: hasKnownMealCalories(item.portion)
                                  ? '${portionTotals(item.portion).calories} Cal'
                                  : 'Nutrition unknown',
                              protein: MealMacroPills.amount(
                                portionTotals(item.portion).protein,
                              ),
                              carbs: MealMacroPills.amount(
                                portionTotals(item.portion).carbs,
                              ),
                              fat: MealMacroPills.amount(
                                portionTotals(item.portion).fat,
                              ),
                              onTitleTap: () => setState(() {
                                if (!expanded.remove(item.id)) {
                                  expanded.add(item.id!);
                                }
                              }),
                              trailing: IconButton(
                                tooltip: expanded.contains(item.id)
                                    ? 'Collapse meal'
                                    : 'Expand meal',
                                onPressed: () => setState(() {
                                  if (!expanded.remove(item.id)) {
                                    expanded.add(item.id!);
                                  }
                                }),
                                icon: Icon(
                                  expanded.contains(item.id)
                                      ? Icons.expand_less
                                      : Icons.expand_more,
                                  color: workoutLayout
                                      ? expanded.contains(item.id)
                                            ? MealsTheme.actionColor(context)
                                            : theme.colorScheme.onSurfaceVariant
                                      : null,
                                ),
                              ),
                              details: !expanded.contains(item.id)
                                  ? null
                                  : Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        const Text(
                                          'Ingredients per reference serving',
                                        ),
                                        for (final i in data.ingredientsForItem(
                                          item,
                                        ))
                                          Text('${i.amount.label} · ${i.name}'),
                                        if (!_builtIn)
                                          Wrap(
                                            spacing: 8,
                                            children: [
                                              TextButton.icon(
                                                onPressed: data.busy
                                                    ? null
                                                    : () => _edit(item: item),
                                                icon: const Icon(
                                                  Icons.edit_outlined,
                                                ),
                                                label: const Text(
                                                  'Edit / Replace',
                                                ),
                                              ),
                                              TextButton.icon(
                                                key: ValueKey(
                                                  'edit-meal-ingredients-${item.id}',
                                                ),
                                                onPressed: data.busy
                                                    ? null
                                                    : () => _interaction(
                                                        () =>
                                                            Navigator.of(
                                                              context,
                                                            ).push<bool>(
                                                              MaterialPageRoute(
                                                                builder: (_) =>
                                                                    FoodEntryEditor(
                                                                      controller:
                                                                          data,
                                                                      planId: widget
                                                                          .plan
                                                                          .id,
                                                                      planItem:
                                                                          item,
                                                                    ),
                                                              ),
                                                            ),
                                                      ),
                                                icon: const Icon(
                                                  Icons.restaurant_outlined,
                                                ),
                                                label: const Text(
                                                  'Edit Ingredients',
                                                ),
                                              ),
                                              TextButton.icon(
                                                onPressed: data.busy
                                                    ? null
                                                    : () => _remove(item),
                                                icon: const Icon(
                                                  Icons.delete_outline,
                                                ),
                                                label: const Text('Remove'),
                                              ),
                                            ],
                                          ),
                                      ],
                                    ),
                            ),
                            workoutLayout: workoutLayout,
                            expanded: expanded.contains(item.id),
                          ),
                        ),
                    ],
                ],
              );
            },
          ),
        ),
      ),
    );
    if (!kIsWeb && _workoutPlanLayout) {
      // Keep the selected plan/day and its existing scroll position mounted
      // while the same editor occupies only this right-hand detail pane.
      return Stack(
        fit: StackFit.expand,
        children: [
          Offstage(offstage: _customMealEditor != null, child: content),
          ?_customMealEditor,
        ],
      );
    }
    return widget.embedded ? content : DuoSafeRoute(child: content);
  }
}

class _PlanBackground extends StatelessWidget {
  final bool embedded;
  final Widget child;
  const _PlanBackground({required this.embedded, required this.child});
  @override
  Widget build(BuildContext context) =>
      embedded ? child : DigiGymAtmosphericBackground(child: child);
}

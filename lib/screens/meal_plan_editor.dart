import 'package:digigym_backend_client/digigym_backend_client.dart';
import 'package:digigym_nutrition/digigym_nutrition.dart';
import 'package:flutter/material.dart';

import '../widgets/duo_layout.dart';

import '../models/meal.dart';
import '../models/nutrition.dart';
import '../models/user_profile.dart';
import '../services/nutrition_controller.dart';
import '../theme/meals_theme.dart';
import '../widgets/daily_calorie_progress_card.dart';
import '../theme/digigym_dashboard_theme.dart';
import '../widgets/dashboard_glass_card.dart';
import '../widgets/dashboard_number.dart';
import '../widgets/digigym_atmospheric_background.dart';
import '../widgets/digigym_dialog.dart';
import '../widgets/workout_app_bar.dart';
import 'food_entry_editor.dart';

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
  const MealPlanEditor({
    super.key,
    required this.controller,
    required this.plan,
    required this.user,
    required this.recommendations,
  });
  @override
  State<MealPlanEditor> createState() => _MealPlanEditorState();
}

class _MealPlanEditorState extends State<MealPlanEditor> {
  static const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  int _day = 1;
  bool _loading = true;
  String? _error;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      await widget.controller.loadItems(widget.plan.id!);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not load planned meals. Please retry.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _edit({MealPlanItem? item}) async {
    final template = item == null
        ? await chooseNutritionFood(
            context,
            widget.controller,
            widget.recommendations,
          )
        : null;
    if (!mounted || (item == null && template == null)) return;
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => MealsTheme(
          child: FoodEntryEditor(
            controller: widget.controller,
            template: template,
            planId: widget.plan.id!,
            planItem: item,
            planDay: _day,
          ),
        ),
      ),
    );
  }

  Future<void> _remove(MealPlanItem item) async {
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
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not remove the meal. Please retry.'),
          ),
        );
      }
    }
  }

  Future<void> _log(MealPlanItem item) async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => MealsTheme(
          child: FoodEntryEditor(
            controller: widget.controller,
            template: FoodTemplate(
              item.name,
              item.portion.copyWith(
                sourceType: 'plan',
                sourceId: item.id.toString(),
              ),
            ),
            category: item.mealCategory,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => DuoSafeRoute(
    child: Theme(
      data: DigiGymDashboardTheme.content(Theme.of(context)),
      child: DigiGymAtmosphericBackground(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: workoutAppBar(
            context,
            title: widget.plan.name,
            showBack: true,
          ),
          body: AnimatedBuilder(
            animation: widget.controller,
            builder: (context, _) {
              final rows = widget.controller
                  .itemsFor(widget.plan.id!)
                  .where((item) => item.dayOfWeek == _day)
                  .toList();
              final totals = DailyNutrition.planned(rows);
              return SafeArea(
                top: false,
                child: ListView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.all(20),
                  children: [
                    const Text(
                      'Plan your week. Planned meals count only after you log them.',
                    ),
                    const SizedBox(height: 14),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (var i = 1; i <= 7; i++)
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ChoiceChip(
                                key: ValueKey('plan-day-$i'),
                                label: Text(days[i - 1]),
                                selected: _day == i,
                                onSelected: (_) => setState(() => _day = i),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    DashboardGlassCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${days[_day - 1]} · planned nutrition',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 10),
                          DashboardNumber(
                            value: '${totals.calories} Cal',
                            fontSize: 36,
                            fitToWidth: true,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Daily target: ${widget.user.estimatedCalories} Cal · '
                            '${totals.calories <= widget.user.estimatedCalories ? '${widget.user.estimatedCalories - totals.calories} below target' : '${totals.calories - widget.user.estimatedCalories} over target'}',
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    DailyMacroSummary(totals: totals),
                    const SizedBox(height: 18),
                    FilledButton.icon(
                      key: const ValueKey('add-planned-meal'),
                      onPressed: widget.controller.busy ? null : () => _edit(),
                      icon: const Icon(Icons.add),
                      label: const Text('Add Planned Meal'),
                    ),
                    if (_loading) const LinearProgressIndicator(),
                    if (_error != null) ...[
                      Text(_error!),
                      TextButton(onPressed: _load, child: const Text('Retry')),
                    ],
                    if (widget.controller.libraryError != null) ...[
                      Text(widget.controller.libraryError!),
                      TextButton(
                        onPressed: _load,
                        child: const Text('Reload saved meals'),
                      ),
                    ],
                    for (final category in NutritionMath.categories) ...[
                      const SizedBox(height: 22),
                      Text(
                        category,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      if (!_loading &&
                          !rows.any((item) => item.mealCategory == category))
                        const Text('No meals planned.'),
                      for (final item in rows.where(
                        (item) => item.mealCategory == category,
                      ))
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: DashboardGlassCard(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        item.name,
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleSmall,
                                      ),
                                    ),
                                    PopupMenuButton<String>(
                                      enabled: !widget.controller.busy,
                                      onSelected: (action) => action == 'edit'
                                          ? _edit(item: item)
                                          : _remove(item),
                                      itemBuilder: (_) => const [
                                        PopupMenuItem(
                                          value: 'edit',
                                          child: Text('Edit'),
                                        ),
                                        PopupMenuItem(
                                          value: 'remove',
                                          child: Text('Remove'),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                                Text(
                                  '${NutritionMath.format(item.portion.quantity)} ${item.portion.unit} · ${portionTotals(item.portion).calories} Cal',
                                ),
                                const SizedBox(height: 8),
                                OutlinedButton.icon(
                                  key: ValueKey('log-plan-item-${item.id}'),
                                  onPressed:
                                      widget.controller.busy ||
                                          widget.controller.loggedToday(
                                            item.id!,
                                          )
                                      ? null
                                      : () => _log(item),
                                  icon: Icon(
                                    widget.controller.loggedToday(item.id!)
                                        ? Icons.check
                                        : Icons.add,
                                  ),
                                  label: Text(
                                    widget.controller.loggedToday(item.id!)
                                        ? 'Logged today'
                                        : 'Log This Meal',
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                    const SizedBox(height: 28),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    ),
  );
}

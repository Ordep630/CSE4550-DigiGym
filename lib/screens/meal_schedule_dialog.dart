import '../services/account_document_storage.dart';

import 'package:digigym_backend_client/digigym_backend_client.dart';
import 'package:digigym_nutrition/digigym_nutrition.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

import '../models/meal.dart';
import '../models/nutrition.dart';
import '../services/nutrition_controller.dart';
import '../services/planned_meal_options.dart';
import '../theme/meals_theme.dart';
import '../widgets/digigym_dialog.dart';
import 'food_entry_editor.dart';

Future<void> scheduleMeal(
  BuildContext context,
  NutritionController data,
  List<Meal> meals, {
  required int planId,
  int? day,
  MealPlanItem? item,
  FoodTemplate? template,
  Future<void> Function(int planId, int day, String category)?
  onCreateCustomMeal,
}) async {
  final custom = data.plans;
  if (!custom.any((p) => p.id == planId)) return;
  final initial = item == null
      ? template
      : FoodTemplate(item.name, item.portion);
  final reusableOnly = !kIsWeb && MealsTheme.usesWorkoutCardTypography(context);
  final List<FoodTemplate> choices;
  if (reusableOnly) {
    choices = reusablePlannedMealOptions(
      recommendations: meals,
      customRecipes: data.mealRecipes.recipes,
      initial: initial,
    );
  } else {
    // Keep Android and other layouts' existing sources and behavior unchanged.
    final indexed = <String, FoodTemplate>{};
    for (final food in [?initial, ...data.foods(meals, '')]) {
      indexed.putIfAbsent(
        '${food.portion.sourceType}:${food.portion.sourceId}:${food.name}:${food.portion.referenceCalories}',
        () => food,
      );
    }
    choices = indexed.values.toList();
  }
  var selected = 0;
  var target = planId;
  var selectedDay = item?.dayOfWeek ?? day ?? data.date.weekday;
  var category = item?.mealCategory ?? 'Lunch';
  final quantity = TextEditingController(
    text: NutritionMath.format(
      initial?.portion.quantity ??
          (reusableOnly && choices.isNotEmpty
              ? choices.first.portion.quantity
              : 1),
    ),
  );
  final sourceSnapshots = <String, FoodPortion>{};
  final requestId = nutritionRequestId();
  var saving = false;
  String? error;
  final createCustom = await showDialog<bool>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, update) => DigiGymDialog(
        title: item == null ? 'Add to Plan' : 'Edit Planned Meal',
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (item == null)
              DropdownButtonFormField<int>(
                key: const ValueKey('schedule-plan'),
                initialValue: target,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Plan'),
                items: [
                  for (final p in custom)
                    DropdownMenuItem(value: p.id!, child: Text(p.name)),
                ],
                onChanged: saving
                    ? null
                    : (value) => update(() => target = value!),
              ),
            const SizedBox(height: 10),
            DropdownButtonFormField<int>(
              key: const ValueKey('schedule-day'),
              initialValue: selectedDay,
              decoration: const InputDecoration(labelText: 'Day'),
              items: [
                for (var i = 1; i <= 7; i++)
                  DropdownMenuItem(
                    value: i,
                    child: Text(
                      [
                        'Monday',
                        'Tuesday',
                        'Wednesday',
                        'Thursday',
                        'Friday',
                        'Saturday',
                        'Sunday',
                      ][i - 1],
                    ),
                  ),
              ],
              onChanged: saving
                  ? null
                  : (value) => update(() => selectedDay = value!),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              key: const ValueKey('schedule-category'),
              initialValue: category,
              decoration: const InputDecoration(labelText: 'Meal category'),
              items: [
                for (final c in NutritionMath.categories)
                  DropdownMenuItem(value: c, child: Text(c)),
              ],
              onChanged: saving
                  ? null
                  : (value) => update(() => category = value!),
            ),
            const SizedBox(height: 10),
            if (choices.isNotEmpty)
              DropdownButtonFormField<int>(
                key: const ValueKey('schedule-meal'),
                initialValue: selected,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Meal'),
                items: [
                  for (final (i, food) in choices.indexed)
                    DropdownMenuItem(value: i, child: Text(food.name)),
                ],
                onChanged: saving
                    ? null
                    : (value) => update(() {
                        selected = value!;
                        quantity.text = NutritionMath.format(
                          choices[selected].portion.quantity,
                        );
                      }),
              ),
            const SizedBox(height: 10),
            TextField(
              key: const ValueKey('schedule-servings'),
              controller: quantity,
              enabled: !saving,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText:
                    choices.isEmpty ||
                        choices[selected].portion.unit == 'serving'
                    ? 'Servings planned'
                    : 'Quantity planned (${choices[selected].portion.unit})',
              ),
            ),
            if (error != null)
              Text(
                error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            TextButton.icon(
              key: const ValueKey('schedule-custom-meal'),
              onPressed: saving ? null : () => Navigator.pop(context, true),
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Create custom meal'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: saving ? null : () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const ValueKey('save-scheduled-meal'),
            onPressed: saving || choices.isEmpty
                ? null
                : () async {
                    final value = double.tryParse(quantity.text);
                    if (value == null ||
                        !value.isFinite ||
                        value <= 0 ||
                        value > 1000000) {
                      update(
                        () => error = 'Enter a positive planned quantity.',
                      );
                      return;
                    }
                    update(() {
                      saving = true;
                      error = null;
                    });
                    try {
                      final food = choices[selected];
                      var reference = food.portion;
                      if (data.hasSourceRecipe(reference)) {
                        final signature = reference.toJson().toString();
                        var frozen = sourceSnapshots[signature];
                        if (frozen == null) {
                          final snapshot = await data.mealRecipes.save(
                            food.name,
                            reference,
                            data.recipeIngredients(reference),
                          );
                          frozen = snapshot.portion;
                          sourceSnapshots[signature] = frozen;
                        }
                        reference = frozen;
                      }
                      final portion = reference.copyWith(quantity: value);
                      portionTotals(portion);
                      final result = await data.mutate(
                        () => data.savePlannedMeal(
                          id: item?.id,
                          planId: target,
                          day: selectedDay,
                          category: category,
                          name: food.name,
                          portion: portion,
                          requestId: requestId,
                        ),
                        planId: target,
                      );
                      if (result != null && context.mounted) {
                        Navigator.pop(context, false);
                      }
                    } catch (failure) {
                      if (context.mounted) {
                        update(
                          () => error = failure is AccountSyncConflict
                              ? failure.toString()
                              : 'Could not save the planned meal. Retry.',
                        );
                      }
                    } finally {
                      if (context.mounted) update(() => saving = false);
                    }
                  },
            child: Text(saving ? 'Saving…' : 'Save'),
          ),
        ],
      ),
    ),
  );
  Future<void>.delayed(const Duration(milliseconds: 400), quantity.dispose);
  if (createCustom == true && context.mounted) {
    if (onCreateCustomMeal != null) {
      await onCreateCustomMeal(target, selectedDay, category);
      return;
    }
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => MealsTheme.inheritAccent(
          context,
          FoodEntryEditor(
            controller: data,
            planId: target,
            planDay: selectedDay,
            category: category,
          ),
        ),
      ),
    );
  }
}

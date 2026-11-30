import 'package:digigym_backend_client/digigym_backend_client.dart';
import 'package:digigym_nutrition/digigym_nutrition.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

import '../models/nutrition.dart';
import '../services/nutrition_controller.dart';
import '../widgets/digigym_dialog.dart';
import '../widgets/meal_nutrition_summary.dart';
import '../theme/meals_theme.dart';

/// The dialog owns one request for its lifetime, including failed-write retries.
Future<bool> confirmLogMeal(
  BuildContext context,
  NutritionController data,
  FoodTemplate food, {
  String category = 'Lunch',
  MealPlanItem? scheduled,
  bool another = false,
}) async {
  final day = data.date;
  final quantity = TextEditingController(
    text: NutritionMath.format(food.portion.quantity),
  );
  final request = nutritionRequestId();
  var selectedCategory = category;
  var saving = false;
  String? error;
  final saved = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (context) => StatefulBuilder(
      builder: (context, update) {
        final duo = !kIsWeb && MealsTheme.usesWorkoutCardTypography(context);
        final value = double.tryParse(quantity.text);
        var valid =
            value != null &&
            value.isFinite &&
            value > 0 &&
            value <= NutritionMath.maximum;
        final portion = food.portion.copyWith(
          quantity: valid ? value : food.portion.quantity,
        );
        PortionTotals? totals;
        try {
          if (valid) totals = portionTotals(portion);
        } on ArgumentError {
          valid = false;
        }
        String macro(double? n) => n == null ? '?' : NutritionMath.format(n);
        return DigiGymDialog(
          title: another ? 'Log another serving?' : 'Log Meal',
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(food.name, style: Theme.of(context).textTheme.titleMedium),
              Text(MaterialLocalizations.of(context).formatMediumDate(day)),
              if (scheduled == null)
                DropdownButtonFormField<String>(
                  key: const ValueKey('quick-meal-category'),
                  initialValue: selectedCategory,
                  decoration: const InputDecoration(labelText: 'Meal category'),
                  items: [
                    for (final c in NutritionMath.categories)
                      DropdownMenuItem(value: c, child: Text(c)),
                  ],
                  onChanged: saving
                      ? null
                      : (c) => update(() => selectedCategory = c!),
                ),
              const SizedBox(height: 12),
              TextField(
                key: const ValueKey('quick-meal-servings'),
                controller: quantity,
                enabled: !saving,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: 'Quantity (${food.portion.unit})',
                ),
                onChanged: (_) => update(() {}),
              ),
              const SizedBox(height: 12),
              Text(
                totals == null
                    ? 'Enter a valid serving quantity.'
                    : '${totals.calories} Cal',
                key: const ValueKey('quick-meal-calories'),
              ),
              if (duo) ...[
                const SizedBox(height: 8),
                MealMacroPills(
                  protein: MealMacroPills.amount(totals?.protein),
                  carbs: MealMacroPills.amount(totals?.carbs),
                  fat: MealMacroPills.amount(totals?.fat),
                  workoutTypography: true,
                ),
              ] else
                Text(
                  'P ${macro(totals?.protein)} g · C ${macro(totals?.carbs)} g · F ${macro(totals?.fat)} g',
                ),
              if (error != null)
                Text(
                  error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              key: const ValueKey('confirm-log-meal'),
              onPressed: !valid || saving || data.busy
                  ? null
                  : () async {
                      update(() {
                        saving = true;
                        error = null;
                      });
                      try {
                        if (data.date != day) {
                          throw StateError(
                            'The diary date changed. Reopen Log Meal.',
                          );
                        }
                        final result = scheduled != null
                            ? await data.logScheduledMeal(
                                scheduled,
                                day,
                                value!,
                                another: another,
                                additionalRequestId: request,
                              )
                            : await data.mutate(
                                () => data.source.saveFood(
                                  name: food.name,
                                  portion: portion,
                                  consumedAt: DateTime(
                                    day.year,
                                    day.month,
                                    day.day,
                                    12,
                                  ),
                                  category: selectedCategory,
                                  requestId: request,
                                ),
                                food: true,
                              );
                        if (context.mounted && result != null) {
                          Navigator.pop(context, true);
                        }
                      } catch (_) {
                        if (context.mounted) {
                          update(
                            () => error = 'Could not log this meal. Keep this serving amount and retry.',
                          );
                        }
                      } finally {
                        if (context.mounted) update(() => saving = false);
                      }
                    },
              child: Text(saving ? 'Saving…' : 'Confirm'),
            ),
          ],
        );
      },
    ),
  );
  // Dispose after the route's reverse transition releases its TextField.
  Future<void>.delayed(const Duration(milliseconds: 400), quantity.dispose);
  return saved == true;
}

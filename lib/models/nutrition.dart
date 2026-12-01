import 'package:digigym_backend_client/digigym_backend_client.dart';
import 'package:digigym_nutrition/digigym_nutrition.dart';

import 'meal.dart';
import 'meal_recipe.dart';

PortionTotals portionTotals(FoodPortion portion) => NutritionMath.scale(
  quantity: portion.quantity,
  unit: portion.unit,
  referenceQuantity: portion.referenceQuantity,
  referenceUnit: portion.referenceUnit,
  referenceCalories: portion.referenceCalories,
  referenceProtein: portion.referenceProtein,
  referenceCarbs: portion.referenceCarbs,
  referenceFat: portion.referenceFat,
);

class FoodTemplate {
  final String name;
  final FoodPortion portion;
  const FoodTemplate(this.name, this.portion);

  factory FoodTemplate.meal(Meal meal) => FoodTemplate(
    meal.name,
    FoodPortion(
      quantity: 1,
      unit: 'serving',
      referenceQuantity: 1,
      referenceUnit: 'serving',
      referenceCalories:
          meal.providedNutrition?.calories ?? meal.calories.toDouble(),
      referenceProtein: meal.nutrition.proteinGrams,
      referenceCarbs: meal.nutrition.carbohydrateGrams,
      referenceFat: meal.nutrition.fatGrams,
      description: meal.serving,
      sourceType: 'recipe',
      sourceId: meal.id,
    ),
  );

  factory FoodTemplate.entry(FoodEntry entry) => FoodTemplate(
    entry.name,
    entry.portion ??
        FoodPortion(
          quantity: 1,
          unit: 'serving',
          referenceQuantity: 1,
          referenceUnit: 'serving',
          referenceCalories: entry.calories.toDouble(),
          referenceProtein: entry.proteinGrams,
          referenceCarbs: entry.carbohydrateGrams,
          referenceFat: entry.fatGrams,
          description: 'Previously logged portion; original serving size was not recorded.',
          sourceType: entry.fdcId == null ? 'custom' : 'USDA',
          sourceId: entry.fdcId?.toString(),
        ),
  );
}

class MacroTotal {
  final double known;
  final int unknownEntries;
  const MacroTotal(this.known, this.unknownEntries);
  String get label => unknownEntries == 0
      ? '${NutritionMath.format(known)} g'
      : known == 0
      ? 'Unknown'
      : '${NutritionMath.format(known)} g + unknown';
}

class DailyNutrition {
  final int calories;
  final int unknownCalories;
  String get plannedCalorieLabel => unknownCalories == 0
      ? '$calories planned Cal'
      : calories == 0
      ? 'Planned calories unknown'
      : '$calories planned Cal + unknown';
  final MacroTotal protein;
  final MacroTotal carbs;
  final MacroTotal fat;
  const DailyNutrition(
    this.calories,
    this.protein,
    this.carbs,
    this.fat, {
    this.unknownCalories = 0,
  });

  factory DailyNutrition.entries(Iterable<FoodEntry> entries) {
    final rows = entries.toList();
    MacroTotal sum(double? Function(FoodEntry) value) => MacroTotal(
      rows.fold(0, (total, entry) => total + (value(entry) ?? 0)),
      rows.where((entry) => value(entry) == null).length,
    );
    return DailyNutrition(
      rows.fold(0, (n, row) => n + row.calories),
      sum((row) => row.proteinGrams),
      sum((row) => row.carbohydrateGrams),
      sum((row) => row.fatGrams),
    );
  }

  factory DailyNutrition.planned(Iterable<MealPlanItem> items) {
    final rows = items.toList();
    final values = rows.map((item) => portionTotals(item.portion)).toList();
    MacroTotal sum(double? Function(PortionTotals) pick) => MacroTotal(
      values.fold(0, (n, item) => n + (pick(item) ?? 0)),
      values.where((item) => pick(item) == null).length,
    );
    return DailyNutrition(
      rows
          .where((i) => hasKnownMealCalories(i.portion))
          .fold(0, (n, item) => n + portionTotals(item.portion).calories),
      sum((v) => v.protein),
      sum((v) => v.carbs),
      sum((v) => v.fat),
      unknownCalories: rows
          .where((i) => !hasKnownMealCalories(i.portion))
          .length,
    );
  }
}

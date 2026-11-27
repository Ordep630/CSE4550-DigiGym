import 'dart:async';

import 'package:digigym_backend_client/digigym_backend_client.dart';
import 'package:digigym/models/nutrition.dart';
import 'package:digigym/services/nutrition_controller.dart';
import 'package:digigym/services/nutrition_workspace_data_source.dart';

/// Test-only injected repository. Production never selects this implementation.
class MemoryNutritionSource implements NutritionWorkspaceDataSource {
  @override
  String? ownerId = '00000000-0000-4000-8000-000000000120';
  final Map<String, List<FoodEntry>> _foods = {};
  final Map<String, List<MealPlan>> _plans = {};
  final Map<int, List<MealPlanItem>> _items = {};
  int _id = 1;
  int writes = 0;
  bool failWrites = false;
  bool failReads = false;
  Completer<void>? writeGate;
  Completer<List<FoodEntry>>? nextRead;
  List<FoodEntry> get rows => _foods.putIfAbsent(ownerId!, () => []);
  List<MealPlan> get savedPlans => _plans.putIfAbsent(ownerId!, () => []);
  @override
  Future<List<MealOption>> getMyMealOptions() async => [];
  @override
  Future<List<FoodEntry>> findFoodEntries(DateTime day) async {
    final delayed = nextRead;
    nextRead = null;
    if (delayed != null) return delayed.future;
    if (failReads) throw StateError('Test read failed');
    return rows
        .where(
          (row) =>
              nutritionLocalDate(row.consumedAt) == nutritionLocalDate(day),
        )
        .toList();
  }

  @override
  Future<List<FoodEntry>> recentFoods() async => List.of(rows);
  @override
  Future<List<FoodEntry>> foodHistory() async {
    if (failReads) throw StateError('Test read failed');
    return List.of(rows);
  }

  @override
  Future<FoodSearchResult> searchCatalog(String query) async =>
      FoodSearchResult(foods: [], status: 'unconfigured');
  @override
  Future<FoodEntry> saveFood({
    int? id,
    required String name,
    required FoodPortion portion,
    required DateTime consumedAt,
    required String category,
    required String requestId,
  }) async {
    writes++;
    await writeGate?.future;
    if (failWrites) throw StateError('Test save failed');
    final totals = portionTotals(portion);
    final row = FoodEntry(
      id: id ?? _id++,
      authUserId: UuidValue.fromString(ownerId!),
      name: name,
      calories: totals.calories,
      consumedAt: consumedAt,
      portion: portion,
      mealCategory: category,
      requestId: requestId,
      proteinGrams: totals.protein,
      carbohydrateGrams: totals.carbs,
      fatGrams: totals.fat,
    );
    rows.removeWhere((entry) => entry.id == id);
    rows.add(row);
    return row;
  }

  @override
  Future<FoodEntry> addFoodEntry(
    String name,
    int calories,
    DateTime consumedAt,
  ) async {
    final row = FoodEntry(
      id: _id++,
      authUserId: UuidValue.fromString(ownerId!),
      name: name,
      calories: calories,
      consumedAt: consumedAt,
    );
    rows.add(row);
    return row;
  }

  @override
  Future<FoodEntry?> updateFoodEntry(
    int id,
    String name,
    int calories,
    DateTime consumedAt,
  ) async {
    final old = rows.where((row) => row.id == id).firstOrNull;
    if (old == null) return null;
    final row = old.copyWith(
      name: name,
      calories: calories,
      consumedAt: consumedAt,
    );
    rows.remove(old);
    rows.add(row);
    return row;
  }

  @override
  Future<bool> deleteFoodEntry(int id) async {
    if (failWrites) throw StateError('Test delete failed');
    final count = rows.length;
    rows.removeWhere((row) => row.id == id);
    return count != rows.length;
  }

  @override
  Future<List<MealPlan>> listPlans() async => List.of(savedPlans);
  @override
  Future<MealPlan> createPlan(String name) async {
    final plan = MealPlan(
      id: _id++,
      authUserId: UuidValue.fromString(ownerId!),
      name: name,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );
    savedPlans.add(plan);
    return plan;
  }

  @override
  Future<MealPlan> renamePlan(int id, String name) async {
    final plan = savedPlans
        .singleWhere((plan) => plan.id == id)
        .copyWith(name: name);
    savedPlans.removeWhere((plan) => plan.id == id);
    savedPlans.add(plan);
    return plan;
  }

  @override
  Future<bool> deletePlan(int id) async {
    savedPlans.removeWhere((plan) => plan.id == id);
    _items.remove(id);
    return true;
  }

  @override
  Future<MealPlan> duplicatePlan(int id, String name) async {
    final plan = await createPlan(name);
    _items[plan.id!] = [
      for (final item in _items[id] ?? <MealPlanItem>[])
        item.copyWith(id: _id++, planId: plan.id),
    ];
    return plan;
  }

  @override
  Future<List<MealPlanItem>> planItems(int id) async =>
      List.of(_items[id] ?? []);
  @override
  Future<MealPlanItem> savePlanItem({
    int? id,
    required int planId,
    required int day,
    required String category,
    required String name,
    required FoodPortion portion,
  }) async {
    final item = MealPlanItem(
      id: id ?? _id++,
      planId: planId,
      dayOfWeek: day,
      mealCategory: category,
      name: name,
      portion: portion,
    );
    _items.putIfAbsent(planId, () => []).removeWhere((row) => row.id == id);
    _items[planId]!.add(item);
    return item;
  }

  @override
  Future<bool> deletePlanItem(int id) async {
    for (final rows in _items.values) {
      rows.removeWhere((row) => row.id == id);
    }
    return true;
  }
}

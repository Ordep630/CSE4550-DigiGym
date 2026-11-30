import 'package:digigym_backend_client/digigym_backend_client.dart';

import 'nutrition_data_source.dart';

/// Optional capability: other repositories retain snapshot-based food logging.
abstract interface class MealPlanItemLoggingDataSource {
  Future<FoodEntry> logPlanItem(
    int itemId,
    DateTime consumedAt,
    String requestId,
  );
}

/// Explicit production capability. No global client is accessed by the UI.
abstract interface class NutritionWorkspaceDataSource
    implements NutritionDataSource {
  String? get ownerId;
  Future<List<FoodEntry>> foodHistory();
  Future<FoodEntry> saveFood({
    int? id,
    required String name,
    required FoodPortion portion,
    required DateTime consumedAt,
    required String category,
    required String requestId,
  });
  Future<List<FoodEntry>> recentFoods();
  Future<FoodSearchResult> searchCatalog(String query);
  Future<List<MealPlan>> listPlans();
  Future<MealPlan> createPlan(String name);
  Future<MealPlan> renamePlan(int id, String name);
  Future<bool> deletePlan(int id);
  Future<MealPlan> duplicatePlan(int id, String name);
  Future<List<MealPlanItem>> planItems(int id);
  Future<MealPlanItem> savePlanItem({
    int? id,
    required int planId,
    required int day,
    required String category,
    required String name,
    required FoodPortion portion,
  });
  Future<bool> deletePlanItem(int id);
}

/// Optional persisted ingredient snapshots; older/offline sources remain valid.
abstract interface class MealPlanSnapshotDataSource {
  Future<MealPlan> createPlanOnce(String name, String requestId);
  Future<MealPlan> duplicatePlanOnce(int id, String name, String requestId);
  Future<MealPlanItem> savePlanItemSnapshot({
    int? id,
    required int planId,
    required int day,
    required String category,
    required String name,
    required FoodPortion portion,
    required String recipeSnapshot,
    String? requestId,
  });
}

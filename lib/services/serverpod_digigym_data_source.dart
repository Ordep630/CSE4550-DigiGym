import 'package:digigym_backend_client/digigym_backend_client.dart'
    show
        CompletedWorkout,
        WorkoutFinalizationRequest,
        WorkoutFinalizationReceipt,
        WorkoutActivityDetails,
        UuidValue,
        FoodEntry,
        MealOption,
        FoodPortion,
        MealPlan,
        MealPlanItem,
        FoodSearchResult;

import '../models/user_profile.dart';
import '../models/workout_record_details.dart';
import 'digigym_api.dart';
import 'digigym_data_source.dart';
import 'nutrition_workspace_data_source.dart';

/// Delegates to the existing authenticated API without changing its requests,
/// authorization, completion receipts, or server-managed streak semantics.
class ServerpodDigiGymDataSource
    implements
        DigiGymDataSource,
        NutritionWorkspaceDataSource,
        MealPlanItemLoggingDataSource,
        MealPlanSnapshotDataSource,
        DetailedWorkoutDataSource {
  final DigiGymApi api;

  /// Enable only against a backend with the Stage 1A migration deployed.
  final bool detailedWorkoutsEnabled;
  const ServerpodDigiGymDataSource({
    this.api = digiGymApi,
    this.detailedWorkoutsEnabled = false,
  });

  @override
  bool get supportsDetailedWorkouts => detailedWorkoutsEnabled;
  void _requireDetailedDeployment() {
    if (!detailedWorkoutsEnabled) {
      throw UnsupportedError(
        'Detailed workouts are not enabled for this backend.',
      );
    }
  }

  @override
  Future<WorkoutFinalizationReceipt> finalizeWorkout(
    WorkoutFinalizationRequest request,
  ) {
    _requireDetailedDeployment();
    return api.finalizeWorkout(request);
  }

  @override
  Future<WorkoutFinalizationReceipt?> getFinalizationReceipt(
    UuidValue clientSessionId,
  ) {
    _requireDetailedDeployment();
    return api.getFinalizationReceipt(clientSessionId);
  }

  @override
  Future<WorkoutActivityDetails?> getWorkoutActivity(int historyId) {
    _requireDetailedDeployment();
    return api.getWorkoutActivity(historyId);
  }

  @override
  Future<List<MealOption>> getMyMealOptions() => api.getMyMealOptions();
  @override
  Future<FoodEntry> addFoodEntry(
    String name,
    int calories,
    DateTime consumedAt,
  ) => api.addFoodEntry(name, calories, consumedAt);
  @override
  Future<List<FoodEntry>> findFoodEntries(DateTime day) =>
      api.findFoodEntries(day);
  @override
  Future<List<FoodEntry>> foodHistory() => api.foodHistory();
  @override
  Future<FoodEntry?> updateFoodEntry(
    int id,
    String name,
    int calories,
    DateTime consumedAt,
  ) => api.updateFoodEntry(id, name, calories, consumedAt);
  @override
  Future<bool> deleteFoodEntry(int id) => api.deleteFoodEntry(id);

  @override
  Future<FoodEntry> saveFood({
    int? id,
    required String name,
    required FoodPortion portion,
    required DateTime consumedAt,
    required String category,
    required String requestId,
  }) => api.saveFood(
    id: id,
    name: name,
    portion: portion,
    consumedAt: consumedAt,
    category: category,
    requestId: requestId,
  );
  @override
  Future<List<FoodEntry>> recentFoods() => api.recentFoods();
  @override
  Future<FoodSearchResult> searchCatalog(String query) =>
      api.searchCatalog(query);
  @override
  Future<List<MealPlan>> listPlans() => api.listPlans();
  @override
  Future<MealPlan> createPlan(String name) => api.createPlan(name);
  @override
  Future<MealPlan> renamePlan(int id, String name) => api.renamePlan(id, name);
  @override
  Future<bool> deletePlan(int id) => api.deletePlan(id);
  @override
  Future<MealPlan> duplicatePlan(int id, String name) =>
      api.duplicatePlan(id, name);
  @override
  Future<List<MealPlanItem>> planItems(int id) => api.planItems(id);
  @override
  Future<MealPlanItem> savePlanItem({
    int? id,
    required int planId,
    required int day,
    required String category,
    required String name,
    required FoodPortion portion,
  }) => api.savePlanItem(
    id: id,
    planId: planId,
    day: day,
    category: category,
    name: name,
    portion: portion,
  );
  @override
  Future<MealPlan> createPlanOnce(String name, String requestId) =>
      api.createPlan(name, requestId: requestId);
  @override
  Future<MealPlan> duplicatePlanOnce(int id, String name, String requestId) =>
      api.duplicatePlan(id, name, requestId: requestId);
  @override
  Future<MealPlanItem> savePlanItemSnapshot({
    int? id,
    required int planId,
    required int day,
    required String category,
    required String name,
    required FoodPortion portion,
    required String recipeSnapshot,
    String? requestId,
  }) => api.savePlanItem(
    id: id,
    planId: planId,
    day: day,
    category: category,
    name: name,
    portion: portion,
    recipeSnapshot: recipeSnapshot,
    requestId: requestId,
  );

  @override
  Future<bool> deletePlanItem(int id) => api.deletePlanItem(id);
  @override
  Future<FoodEntry> logPlanItem(
    int itemId,
    DateTime consumedAt,
    String requestId,
  ) => api.logPlanItem(itemId, consumedAt, requestId);

  @override
  String? get ownerId => api.authenticatedAccountId;

  @override
  bool ownsProfile(UserProfile profile) =>
      !profile.isDemo &&
      profile.accountId != null &&
      ownerId == profile.accountId;

  // Retain the existing schedule controller's signed-in gate. The endpoint
  // determines the authenticated owner, never a caller-supplied account ID.
  @override
  bool canManageSchedule(String accountId) => api.isAuthenticated;

  @override
  bool get historyDeletionAffectsStreak => false;

  @override
  bool get isSessionLocal => false;

  @override
  Future<UserProfile?> loadProfile() => api.restoreProfile();

  @override
  Future<List<int>?> getMyWorkoutSchedule() => api.getMyWorkoutSchedule();

  @override
  Future<List<int>> updateMyWorkoutSchedule(List<int> workoutDays) =>
      api.updateMyWorkoutSchedule(workoutDays);

  @override
  Future<CompletedWorkout> completeWorkout({
    required String workoutName,
    required int durationMinutes,
    required String details,
  }) => api.completeWorkout(
    workoutName: workoutName,
    durationMinutes: durationMinutes,
    details: details,
  );

  @override
  Future<List<CompletedWorkout>> getWorkoutHistory() => api.getWorkoutHistory();

  @override
  Future<WorkoutRecordDetails?> getWorkoutCompletionDetails(int id) async {
    for (final row in await getWorkoutHistory()) {
      if (row.id == id) return WorkoutRecordDetails.decode(row.details);
    }
    return null;
  }

  @override
  Future<int> deleteWorkoutHistory(List<int> workoutIds) =>
      api.deleteWorkoutHistory(workoutIds);

  @override
  Future<int> recordWorkoutCompletion(DateTime now) =>
      api.recordWorkoutCompletion(now);

  @override
  Future<int> getWorkoutStreak(DateTime now) => api.getWorkoutStreak(now);
}

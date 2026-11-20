import 'package:digigym_backend_client/digigym_backend_client.dart'
    show FoodEntry, MealOption;

/// Optional nutrition capability, explicitly injected into the deferred tracker.
/// FoodEntry remains the team's single consumption-history model.
/// findFoodEntries currently follows the server's UTC-day policy, not local day.
abstract interface class NutritionDataSource {
  Future<List<MealOption>> getMyMealOptions();
  Future<FoodEntry> addFoodEntry(
    String name,
    int calories,
    DateTime consumedAt,
  );
  Future<List<FoodEntry>> findFoodEntries(DateTime day);
  Future<FoodEntry?> updateFoodEntry(
    int id,
    String name,
    int calories,
    DateTime consumedAt,
  );
  Future<bool> deleteFoodEntry(int id);
}

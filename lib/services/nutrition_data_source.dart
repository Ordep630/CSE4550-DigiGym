import 'package:digigym_backend_client/digigym_backend_client.dart'
    show FoodEntry, MealOption;

/// Optional nutrition capability, explicitly injected into the deferred tracker.
/// FoodEntry remains the team's single consumption-history model.
/// Daily queries use the device's local calendar date, matching workouts.
abstract interface class NutritionDataSource {
  Future<List<MealOption>> getMyMealOptions();
  Future<FoodEntry> addFoodEntry(
    String name,
    int calories,
    DateTime consumedAt,
  );

  /// The local calendar date containing [day], inclusive of its start and
  /// exclusive of the next local day's start. DST days need not be 24 hours.
  Future<List<FoodEntry>> findFoodEntries(DateTime day);
  Future<FoodEntry?> updateFoodEntry(
    int id,
    String name,
    int calories,
    DateTime consumedAt,
  );
  Future<bool> deleteFoodEntry(int id);
}

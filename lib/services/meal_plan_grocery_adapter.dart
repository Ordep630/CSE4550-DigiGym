import 'package:digigym_backend_client/digigym_backend_client.dart';

import '../models/meal.dart';

/// Future opt-in bridge to the existing grocery aggregation/checklist.
/// A provider must return trusted ingredient snapshots scaled to the plan's
/// portion, or null when metadata is incomplete. Null must never become an
/// invented Pantry item, and generated items must not replace a user's list.
abstract interface class MealPlanGroceryAdapter {
  Future<List<MealIngredient>?> ingredientsFor(MealPlanItem item);
}

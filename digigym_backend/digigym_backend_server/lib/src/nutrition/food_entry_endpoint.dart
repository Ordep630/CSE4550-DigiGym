import 'package:serverpod/serverpod.dart';
import 'package:serverpod_auth_idp_server/core.dart';

import '../generated/protocol.dart';
import 'nutrition_rules.dart';

class FoodEntryEndpoint extends Endpoint {
  @override
  bool get requireLogin => true;

  Future<FoodEntry> addFoodEntry(
    // add a food entry to the database in user's session
    Session session,
    String name,
    int calories,
    DateTime consumedAt, {
    FoodPortion? portion,
    String? mealCategory,
    String? requestId,
  }) async {
    return NutritionRules.saveNew(
      session,
      NutritionRules.entry(
        session,
        name,
        calories,
        consumedAt,
        portion: portion,
        mealCategory: mealCategory,
        requestId: requestId,
      ),
    );
  }

  /// Fetch the authenticated user's entries in [day, endExclusive).
  /// The device resolves both local calendar boundaries to UTC, including DST.
  /// Omitting [endExclusive] preserves the UTC-day query for legacy clients.
  Future<List<FoodEntry>> findFoodEntries(
    Session session,
    DateTime day, {
    DateTime? endExclusive,
  }) async {
    final authUserId = session.authenticated?.authUserId;
    if (authUserId == null) {
      throw StateError('User is not authenticated');
    }

    final dayUtc = day.toUtc();
    final start = endExclusive == null
        ? DateTime.utc(dayUtc.year, dayUtc.month, dayUtc.day)
        : dayUtc;
    final end = endExclusive?.toUtc() ?? start.add(const Duration(days: 1));
    if (!end.isAfter(start)) {
      throw ArgumentError.value(
        endExclusive,
        'endExclusive',
        'Must be after the start of the requested day.',
      );
    }

    return FoodEntry.db.find(
      session,
      where: (t) =>
          t.authUserId.equals(authUserId) &
          (t.consumedAt >= start) &
          (t.consumedAt < end),
      orderBy: (t) => t.consumedAt.asc(),
    );
  }

  Future<FoodEntry?> updateFoodEntry(
    // update a food entry in the database in user's session
    Session session,
    int entryId,
    String name,
    int calories,
    DateTime consumedAt, {
    FoodPortion? portion,
    String? mealCategory,
  }) async {
    final authUserId = session.authenticated?.authUserId;
    if (authUserId == null) {
      throw StateError('User is not authenticated');
    }

    if (name.trim().isEmpty) {
      throw ArgumentError.value(name, 'name');
    }

    if (calories < 0) {
      throw ArgumentError.value(calories, 'calories');
    }

    final existingEntry = await FoodEntry.db.findFirstRow(
      session,
      where: (t) => t.id.equals(entryId) & t.authUserId.equals(authUserId),
    );

    if (existingEntry == null) {
      return null;
    }

    final previous = existingEntry.portion;
    if (portion != null &&
        previous != null &&
        ((previous.referenceProtein != null &&
                portion.referenceProtein == null) ||
            (previous.referenceCarbs != null &&
                portion.referenceCarbs == null) ||
            (previous.referenceFat != null && portion.referenceFat == null))) {
      throw ArgumentError(
        'Include existing reference nutrients when editing a portion.',
      );
    }

    // Omitted new fields preserve an existing snapshot for older app builds.
    // Changing calories alone on a portion-backed record is rejected, rather
    // than silently desynchronizing its macros and reference serving.
    final next = NutritionRules.entry(
      session,
      name,
      calories,
      consumedAt,
      portion: portion ?? existingEntry.portion,
      mealCategory: mealCategory ?? existingEntry.mealCategory,
    );
    return FoodEntry.db.updateRow(
      session,
      existingEntry.copyWith(
        name: next.name,
        calories: next.calories,
        consumedAt: next.consumedAt,
        portion: next.portion,
        mealCategory: next.mealCategory,
        proteinGrams: next.proteinGrams,
        carbohydrateGrams: next.carbohydrateGrams,
        fatGrams: next.fatGrams,
      ),
    );
  }

  Future<bool> deleteFoodEntry(
    // delete a user's food entry from the database from auth. session
    Session session,
    int entryId,
  ) async {
    final authUserId = session.authenticated?.authUserId;

    if (authUserId == null) {
      throw StateError('User is not authenticated.');
    }
    final deleted = await FoodEntry.db.deleteWhere(
      session,
      where: (t) => t.id.equals(entryId) & t.authUserId.equals(authUserId),
    );
    return deleted.isNotEmpty;
  }

  Future<List<FoodEntry>> recentFoods(Session session) async {
    final owner = session.authenticated?.authUserId;
    if (owner == null) throw StateError('Sign in to view recent foods.');
    return FoodEntry.db.find(
      session,
      where: (t) => t.authUserId.equals(owner),
      orderBy: (t) => t.consumedAt.desc(),
      limit: 100,
    );
  }
}

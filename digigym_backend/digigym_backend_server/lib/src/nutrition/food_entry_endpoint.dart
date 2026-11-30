import 'package:digigym_nutrition/digigym_nutrition.dart';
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
    int? fdcId,
    double? proteinGrams,
    double? carbohydrateGrams,
    double? fatGrams,
  }) async {
    return _saveNew(
      session,
      _entry(
        session,
        name,
        calories,
        consumedAt,
        portion: portion,
        mealCategory: mealCategory,
        requestId: requestId,
        fdcId: fdcId,
        proteinGrams: proteinGrams,
        carbohydrateGrams: carbohydrateGrams,
        fatGrams: fatGrams,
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
    int? fdcId,
    double? proteinGrams,
    double? carbohydrateGrams,
    double? fatGrams,
  }) async {
    final authUserId = session.authenticated?.authUserId;
    if (authUserId == null) {
      throw StateError('User is not authenticated');
    }

    NutritionMath.name(name);
    NutritionMath.amount(calories.toDouble());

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
    final nextPortion = portion ?? existingEntry.portion;
    final next = _entry(
      session,
      name,
      calories,
      consumedAt,
      portion: nextPortion,
      mealCategory: mealCategory ?? existingEntry.mealCategory,
      fdcId: fdcId ?? existingEntry.fdcId,
      // Null update arguments preserve known direct nutrients. With a portion,
      // supplied macros instead assert its already-scaled consumed totals.
      proteinGrams: nextPortion == null
          ? proteinGrams ?? existingEntry.proteinGrams
          : proteinGrams,
      carbohydrateGrams: nextPortion == null
          ? carbohydrateGrams ?? existingEntry.carbohydrateGrams
          : carbohydrateGrams,
      fatGrams: nextPortion == null
          ? fatGrams ?? existingEntry.fatGrams
          : fatGrams,
    );
    if ((existingEntry.proteinGrams != null && next.proteinGrams == null) ||
        (existingEntry.carbohydrateGrams != null &&
            next.carbohydrateGrams == null) ||
        (existingEntry.fatGrams != null && next.fatGrams == null)) {
      throw ArgumentError(
        'Include existing known nutrients when adding a portion snapshot.',
      );
    }
    return FoodEntry.db.updateRow(
      session,
      existingEntry.copyWith(
        fdcId: next.fdcId,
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

  /// Keep USDA identity explicit: custom, recipe and plan source IDs are never
  /// converted into fdcId or rewritten. If both USDA IDs are known, they agree.
  /// Portion snapshots remain authoritative; direct macros describe consumed
  /// grams, not reference-serving grams, and are never scaled a second time.
  FoodEntry _entry(
    Session session,
    String name,
    int calories,
    DateTime consumedAt, {
    FoodPortion? portion,
    String? mealCategory,
    String? requestId,
    int? fdcId,
    double? proteinGrams,
    double? carbohydrateGrams,
    double? fatGrams,
  }) {
    final row = NutritionRules.entry(
      session,
      name,
      calories,
      consumedAt,
      portion: portion,
      mealCategory: mealCategory,
      requestId: requestId,
    );
    final source = portion?.sourceType?.trim().toUpperCase();
    if (fdcId != null && source != null && source != 'USDA') {
      throw ArgumentError('Only USDA portions may have an FDC identity.');
    }
    if (source == 'USDA') {
      final sourceId = int.tryParse(portion?.sourceId?.trim() ?? '');
      if (sourceId == null || sourceId <= 0) {
        throw ArgumentError('Use a positive USDA portion source ID.');
      }
      fdcId ??= sourceId;
    }
    if (fdcId != null) {
      if (fdcId <= 0) {
        throw ArgumentError.value(fdcId, 'fdcId', 'Use a positive USDA ID.');
      }
      if (portion?.sourceType?.trim().toUpperCase() == 'USDA' &&
          portion?.sourceId != null) {
        final sourceId = int.tryParse(portion!.sourceId!.trim());
        if (sourceId != fdcId) {
          throw ArgumentError('fdcId must match the USDA portion source ID.');
        }
      }
    }
    row.fdcId = fdcId;
    row.proteinGrams = _macro(
      'proteinGrams',
      proteinGrams,
      row.proteinGrams,
      portion != null,
    );
    row.carbohydrateGrams = _macro(
      'carbohydrateGrams',
      carbohydrateGrams,
      row.carbohydrateGrams,
      portion != null,
    );
    row.fatGrams = _macro('fatGrams', fatGrams, row.fatGrams, portion != null);
    return row;
  }

  double? _macro(
    String field,
    double? supplied,
    double? scaled,
    bool hasPortion,
  ) {
    if (supplied != null) {
      NutritionMath.amount(supplied);
      // Allow only floating-point arithmetic noise, not a different serving.
      if (hasPortion &&
          (scaled == null || (supplied - scaled).abs() > .000001)) {
        throw ArgumentError.value(
          supplied,
          field,
          'Must match the portion consumed grams.',
        );
      }
    }
    return hasPortion ? scaled : supplied;
  }

  Future<FoodEntry> _saveNew(Session session, FoodEntry row) async {
    // Reuse the atomic owner/request insertion and snapshot checks used by
    // Meal Plans, then cover the additional team-facing snapshot fields too.
    final saved = await NutritionRules.saveNew(session, row);
    if (saved.fdcId != row.fdcId ||
        saved.proteinGrams != row.proteinGrams ||
        saved.carbohydrateGrams != row.carbohydrateGrams ||
        saved.fatGrams != row.fatGrams) {
      throw ArgumentError(
        'This request identifier was already used for another entry.',
      );
    }
    return saved;
  }
}

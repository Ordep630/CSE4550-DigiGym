import 'dart:convert';

import 'package:digigym_nutrition/digigym_nutrition.dart';
import 'package:serverpod/serverpod.dart';
import 'package:serverpod_auth_idp_server/core.dart';

import '../generated/protocol.dart';

abstract final class NutritionRules {
  static PortionTotals totals(FoodPortion p) {
    for (final text in [p.description, p.sourceId, p.sourceType]) {
      if (text != null && text.length > 500) {
        throw ArgumentError('Food description is too long.');
      }
    }
    return NutritionMath.scale(
      quantity: p.quantity,
      unit: p.unit,
      referenceQuantity: p.referenceQuantity,
      referenceUnit: p.referenceUnit,
      referenceCalories: p.referenceCalories,
      referenceProtein: p.referenceProtein,
      referenceCarbs: p.referenceCarbs,
      referenceFat: p.referenceFat,
    );
  }

  static FoodEntry entry(
    Session session,
    String name,
    int calories,
    DateTime consumedAt, {
    FoodPortion? portion,
    String? mealCategory,
    String? requestId,
  }) {
    final owner = session.authenticated?.authUserId;
    if (owner == null) throw StateError('Sign in to manage nutrition.');
    NutritionMath.name(name);
    NutritionMath.amount(calories.toDouble());
    NutritionMath.category(mealCategory);
    if (requestId != null &&
        !RegExp(r'^[A-Za-z0-9:_-]{1,100}$').hasMatch(requestId)) {
      throw ArgumentError('Invalid food request identifier.');
    }
    final values = portion == null ? null : totals(portion);
    if (values != null && values.calories != calories) {
      throw ArgumentError(
        'Calories must match the reference serving and portion.',
      );
    }
    return FoodEntry(
      authUserId: owner,
      name: name.trim(),
      calories: calories,
      consumedAt: consumedAt.toUtc(),
      portion: portion,
      mealCategory: mealCategory,
      requestId: requestId,
      fdcId: portion?.sourceType?.trim().toUpperCase() == 'USDA'
          ? int.tryParse(portion?.sourceId ?? '')
          : null,
      proteinGrams: values?.protein,
      carbohydrateGrams: values?.carbs,
      fatGrams: values?.fat,
    );
  }

  static Future<FoodEntry> saveNew(Session session, FoodEntry row) async {
    if (row.requestId == null) return FoodEntry.db.insertRow(session, row);
    // Atomic per-owner retry protection. A conflict does not update any part
    // of the original snapshot. Read it back using the authenticated owner.
    final inserted = await FoodEntry.db.insert(session, [
      row,
    ], ignoreConflicts: true);
    final saved = inserted.isNotEmpty
        ? inserted.single
        : await FoodEntry.db.findFirstRow(
            session,
            where: (t) =>
                t.authUserId.equals(row.authUserId) &
                t.requestId.equals(row.requestId),
          );
    if (saved == null) throw StateError('Food could not be saved.');
    if (saved.name != row.name ||
        saved.calories != row.calories ||
        saved.mealCategory != row.mealCategory ||
        saved.consumedAt != row.consumedAt ||
        jsonEncode(saved.portion?.toJson()) !=
            jsonEncode(row.portion?.toJson())) {
      throw ArgumentError(
        'This request identifier was already used for another entry.',
      );
    }
    return saved;
  }
}

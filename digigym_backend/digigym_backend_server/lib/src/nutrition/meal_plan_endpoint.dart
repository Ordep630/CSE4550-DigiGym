import 'package:digigym_nutrition/digigym_nutrition.dart';
import 'package:serverpod/serverpod.dart';
import 'package:serverpod_auth_idp_server/core.dart';

import '../generated/protocol.dart';
import 'nutrition_rules.dart';

class MealPlanEndpoint extends Endpoint {
  @override
  bool get requireLogin => true;

  Future<MealPlan> _owned(Session session, int id) async {
    final owner = session.authenticated?.authUserId;
    if (owner == null) throw StateError('Sign in to manage meal plans.');
    final plan = await MealPlan.db.findFirstRow(
      session,
      where: (t) => t.id.equals(id) & t.authUserId.equals(owner),
    );
    if (plan == null) throw StateError('Meal plan is unavailable.');
    return plan;
  }

  Future<List<MealPlan>> listPlans(Session session) async {
    final owner = session.authenticated?.authUserId;
    if (owner == null) throw StateError('Sign in to manage meal plans.');
    return MealPlan.db.find(
      session,
      where: (t) => t.authUserId.equals(owner),
      orderBy: (t) => t.updatedAt.desc(),
    );
  }

  Future<MealPlan> createPlan(Session session, String name) async {
    NutritionMath.name(name);
    final owner = session.authenticated?.authUserId;
    if (owner == null) throw StateError('Sign in to manage meal plans.');
    final now = DateTime.now().toUtc();
    return MealPlan.db.insertRow(
      session,
      MealPlan(
        authUserId: owner,
        name: name.trim(),
        createdAt: now,
        updatedAt: now,
      ),
    );
  }

  Future<MealPlan> renamePlan(Session session, int planId, String name) async {
    NutritionMath.name(name);
    final plan = await _owned(session, planId);
    return MealPlan.db.updateRow(
      session,
      plan.copyWith(name: name.trim(), updatedAt: DateTime.now().toUtc()),
    );
  }

  Future<bool> deletePlan(Session session, int planId) async {
    final plan = await _owned(session, planId);
    await MealPlan.db.deleteRow(session, plan);
    return true;
  }

  Future<List<MealPlanItem>> items(Session session, int planId) async {
    await _owned(session, planId);
    return MealPlanItem.db.find(
      session,
      where: (t) => t.planId.equals(planId),
      orderBy: (t) => t.id,
    );
  }

  Future<MealPlan> duplicatePlan(
    Session session,
    int planId,
    String name,
  ) async {
    final original = await _owned(session, planId);
    NutritionMath.name(name);
    return session.db.transaction((transaction) async {
      final now = DateTime.now().toUtc();
      final copy = await MealPlan.db.insertRow(
        session,
        MealPlan(
          authUserId: original.authUserId,
          name: name.trim(),
          createdAt: now,
          updatedAt: now,
        ),
        transaction: transaction,
      );
      final rows = await MealPlanItem.db.find(
        session,
        where: (t) => t.planId.equals(planId),
        transaction: transaction,
      );
      for (final row in rows) {
        await MealPlanItem.db.insertRow(
          session,
          MealPlanItem(
            planId: copy.id!,
            dayOfWeek: row.dayOfWeek,
            mealCategory: row.mealCategory,
            name: row.name,
            portion: row.portion,
          ),
          transaction: transaction,
        );
      }
      return copy;
    });
  }

  void _validate(String name, int day, String category, FoodPortion portion) {
    NutritionMath.name(name);
    NutritionMath.category(category);
    if (day < 1 || day > 7) {
      throw ArgumentError('Choose a day from Monday through Sunday.');
    }
    NutritionRules.totals(portion);
  }

  Future<MealPlanItem> addItem(
    Session session,
    int planId,
    int dayOfWeek,
    String mealCategory,
    String name,
    FoodPortion portion,
  ) async {
    await _owned(session, planId);
    _validate(name, dayOfWeek, mealCategory, portion);
    return MealPlanItem.db.insertRow(
      session,
      MealPlanItem(
        planId: planId,
        dayOfWeek: dayOfWeek,
        mealCategory: mealCategory,
        name: name.trim(),
        portion: portion,
      ),
    );
  }

  Future<MealPlanItem> _item(Session session, int id) async {
    final item = await MealPlanItem.db.findById(session, id);
    if (item == null) throw StateError('Planned meal is unavailable.');
    await _owned(session, item.planId);
    return item;
  }

  Future<MealPlanItem> updateItem(
    Session session,
    int itemId,
    int dayOfWeek,
    String mealCategory,
    String name,
    FoodPortion portion,
  ) async {
    final item = await _item(session, itemId);
    _validate(name, dayOfWeek, mealCategory, portion);
    return MealPlanItem.db.updateRow(
      session,
      item.copyWith(
        dayOfWeek: dayOfWeek,
        mealCategory: mealCategory,
        name: name.trim(),
        portion: portion,
      ),
    );
  }

  Future<bool> deleteItem(Session session, int itemId) async {
    await MealPlanItem.db.deleteRow(session, await _item(session, itemId));
    return true;
  }

  Future<FoodEntry> logItem(
    Session session,
    int itemId,
    DateTime consumedAt,
    String requestId,
  ) async {
    final item = await _item(session, itemId);
    final portion = item.portion.copyWith(
      sourceType: 'plan',
      sourceId: item.id.toString(),
    );
    final totals = NutritionRules.totals(portion);
    return NutritionRules.saveNew(
      session,
      NutritionRules.entry(
        session,
        item.name,
        totals.calories,
        consumedAt,
        portion: portion,
        mealCategory: item.mealCategory,
        requestId: requestId,
      ),
    );
  }
}

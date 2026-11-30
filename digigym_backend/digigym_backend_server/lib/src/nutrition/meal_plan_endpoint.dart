import 'package:crypto/crypto.dart';
import 'dart:convert';
import 'package:digigym_nutrition/digigym_nutrition.dart';
import 'package:serverpod/serverpod.dart';
import 'package:serverpod_auth_idp_server/core.dart';

import '../generated/protocol.dart';
import 'nutrition_rules.dart';
import 'recipe_snapshot_rules.dart';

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

  void _request(String? id) {
    if (id != null && !RegExp(r'^[A-Za-z0-9:_-]{1,100}$').hasMatch(id)) {
      throw ArgumentError('Invalid plan request identifier.');
    }
  }

  Future<(T, bool)> _once<T>(
    Session session,
    UuidValue owner,
    String namespace,
    String requestId,
    Map<String, Object?> payload,
    Future<T> Function(Transaction) create,
    Future<T?> Function(int, Transaction) load,
    int Function(T) identity, {
    Transaction? transaction,
  }) async {
    _request(requestId);
    final operation = UuidValue.fromString(
      const Uuid().v5(
        Namespace.url.value,
        jsonEncode(['digigym-meal-operation', namespace, requestId]),
      ),
    );
    final digest = sha256.convert(utf8.encode(jsonEncode(payload))).toString();
    Future<(T, bool)> save(Transaction tx) async {
      if (await AuthUser.db.findById(
            session,
            owner,
            transaction: tx,
            lockMode: LockMode.forUpdate,
          ) ==
          null) {
        throw StateError('Account unavailable.');
      }
      final prior = await AccountMutation.db.findFirstRow(
        session,
        where: (t) =>
            t.authUserId.equals(owner) & t.operationId.equals(operation),
        transaction: tx,
      );
      if (prior != null) {
        if (prior.namespace != namespace || prior.digest != digest) {
          throw ArgumentError(
            'Meal request identifier already used for different data.',
          );
        }
        final row = await load(prior.revision, tx);
        if (row == null) {
          throw StateError(
            'The result of this request was already removed. Reload before creating another.',
          );
        }
        return (row, false);
      }
      final row = await create(tx);
      // For meal-operation namespaces, revision stores the confirmed entity ID.
      // Receipts deliberately outlive deleted plans/items, preventing resurrection.
      await AccountMutation.db.insertRow(
        session,
        AccountMutation(
          authUserId: owner,
          namespace: namespace,
          operationId: operation,
          expectedRevision: 0,
          digest: digest,
          revision: identity(row),
        ),
        transaction: tx,
      );
      return (row, true);
    }

    return transaction == null
        ? session.db.transaction(save)
        : save(transaction);
  }

  Future<(MealPlan, bool)> _create(
    Session session,
    UuidValue owner,
    String name,
    String? requestId, {
    Transaction? transaction,
    int? sourcePlanId,
  }) async {
    final now = DateTime.now().toUtc();
    final row = MealPlan(
      authUserId: owner,
      name: name.trim(),
      createdAt: now,
      updatedAt: now,
      requestId: requestId,
    );
    if (requestId == null) {
      return (
        await MealPlan.db.insertRow(session, row, transaction: transaction),
        true,
      );
    }
    return _once<MealPlan>(
      session,
      owner,
      'meal-plan-create',
      requestId,
      {'name': name.trim(), 'sourcePlanId': sourcePlanId},
      (tx) => MealPlan.db.insertRow(session, row, transaction: tx),
      (id, tx) => MealPlan.db.findFirstRow(
        session,
        where: (t) => t.id.equals(id) & t.authUserId.equals(owner),
        transaction: tx,
      ),
      (saved) => saved.id!,
      transaction: transaction,
    );
  }

  Future<MealPlan> createPlan(
    Session session,
    String name, {
    String? requestId,
  }) async {
    NutritionMath.name(name);
    final owner = session.authenticated?.authUserId;
    if (owner == null) throw StateError('Sign in to manage meal plans.');
    return (await _create(session, owner, name, requestId)).$1;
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
    String name, {
    String? requestId,
  }) async {
    final original = await _owned(session, planId);
    NutritionMath.name(name);
    return session.db.transaction((transaction) async {
      final (copy, created) = await _create(
        session,
        original.authUserId,
        name,
        requestId,
        transaction: transaction,
        sourcePlanId: planId,
      );
      if (!created) return copy;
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
            recipeSnapshot: row.recipeSnapshot,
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
    FoodPortion portion, {
    String? recipeSnapshot,
    String? requestId,
  }) async {
    await _owned(session, planId);
    _validate(name, dayOfWeek, mealCategory, portion);
    RecipeSnapshotRules.validate(recipeSnapshot);
    _request(requestId);
    final row = MealPlanItem(
      planId: planId,
      dayOfWeek: dayOfWeek,
      mealCategory: mealCategory,
      name: name.trim(),
      portion: portion,
      recipeSnapshot: recipeSnapshot,
      requestId: requestId,
    );
    if (requestId == null) return MealPlanItem.db.insertRow(session, row);
    final owner = session.authenticated!.authUserId;
    return (await _once<MealPlanItem>(
      session,
      owner,
      'meal-item:$planId',
      requestId,
      {
        'day': dayOfWeek,
        'category': mealCategory,
        'name': name.trim(),
        'portion': portion.toJson(),
        'recipeSnapshot': recipeSnapshot,
      },
      (tx) => MealPlanItem.db.insertRow(session, row, transaction: tx),
      (id, tx) => MealPlanItem.db.findFirstRow(
        session,
        where: (t) => t.id.equals(id) & t.planId.equals(planId),
        transaction: tx,
      ),
      (saved) => saved.id!,
    )).$1;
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
    FoodPortion portion, {
    String? recipeSnapshot,
  }) async {
    final item = await _item(session, itemId);
    _validate(name, dayOfWeek, mealCategory, portion);
    RecipeSnapshotRules.validate(recipeSnapshot);
    return MealPlanItem.db.updateRow(
      session,
      item.copyWith(
        dayOfWeek: dayOfWeek,
        mealCategory: mealCategory,
        name: name.trim(),
        portion: portion,
        recipeSnapshot:
            recipeSnapshot ??
            (item.portion.sourceType == portion.sourceType &&
                    item.portion.sourceId == portion.sourceId
                ? item.recipeSnapshot
                : null),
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

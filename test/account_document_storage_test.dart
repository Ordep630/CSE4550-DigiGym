import 'dart:convert';

import 'package:digigym_backend_client/digigym_backend_client.dart'
    hide IngredientUnit;
import 'package:digigym/models/grocery_amount.dart';
import 'package:digigym/models/custom_workout_plan.dart';
import 'package:digigym/models/meal.dart';
import 'package:digigym/models/meal_recipe.dart';
import 'package:digigym/services/account_document_storage.dart';
import 'package:digigym/services/grocery_list_controller.dart';
import 'package:digigym/services/local_meal_recipes.dart';
import 'package:digigym/services/local_meal_plan_preference.dart';
import 'package:digigym/services/local_workout_plans.dart';
import 'package:digigym/services/nutrition_goal_preferences.dart';
import 'package:digigym/services/recommendation_preferences.dart';
import 'package:flutter_test/flutter_test.dart';

import 'local_workout_plans_test.dart' show sample;
import 'support/memory_schedule_storage.dart';

const owner = '3b655846-7333-4acc-b134-033c16f8fcb4';

class MemoryRemote implements AccountDocumentRemote {
  @override
  String? documentOwnerId = owner;
  final docs = <String, AccountDocument>{};
  final receipts = <String, AccountWriteResult>{};
  bool offline = false, loseReply = false;
  int writes = 0;
  @override
  Future<AccountDocument?> readAccountDocument(
    String account,
    String scope,
  ) async {
    if (offline) throw StateError('Offline');
    return docs['$account:$scope']?.copyWith();
  }

  @override
  Future<AccountWriteResult> writeAccountDocument(
    String account,
    String scope,
    String payload,
    int revision,
    String operation,
  ) async {
    if (offline) throw StateError('Offline');
    final key = '$account:$scope';
    final receipt = receipts['$account:$operation'];
    if (receipt != null) {
      return receipt.copyWith(replayed: true, document: docs[key]);
    }
    final current = docs[key];
    if ((current?.revision ?? 0) != revision) {
      return AccountWriteResult(
        accepted: false,
        replayed: false,
        document: current,
      );
    }
    writes++;
    final doc = AccountDocument(
      authUserId: UuidValue.fromString(account),
      namespace: scope,
      payload: payload,
      revision: revision + 1,
      updatedAt: DateTime.now().toUtc(),
    );
    docs[key] = doc;
    final result = AccountWriteResult(
      accepted: true,
      replayed: false,
      mutationRevision: doc.revision,
      document: doc,
    );
    receipts['$account:$operation'] = result;
    if (loseReply) {
      loseReply = false;
      throw StateError('Reply lost after commit');
    }
    return result;
  }
}

AccountDocumentStorage bridge(
  MemoryRemote remote, [
  MemoryScheduleStorage? cache,
]) => AccountDocumentStorage(
  accountId: owner,
  remote: remote,
  cache: cache ?? MemoryScheduleStorage(),
);

void main() {
  test('legacy workout adoption preserves stable rows, day title, active plan and fresh-device retrieval', () async {
    final cache = MemoryScheduleStorage(), remote = MemoryRemote();
    final old = LocalWorkoutPlans(accountId: owner, storage: cache);
    await old.initialize();
    final rawPlan = sample().toJson();
    ((rawPlan['days'] as List).first as Map)['workoutTitle'] =
        'Morning strength';
    (((rawPlan['days'] as List).first as Map)['exercises'] as List)
            .first['restSeconds'] =
        90;
    final plan = CustomWorkoutPlan.fromJson(rawPlan);
    expect(await old.save(plan), isTrue);
    expect(await old.usePlan(plan.id), isTrue);
    old.dispose();
    final adopted = LocalWorkoutPlans(
      accountId: owner,
      storage: bridge(remote, cache),
    );
    await adopted.initialize();
    expect(adopted.plans.single.toJson(), plan.toJson());
    expect(remote.writes, 1);
    adopted.dispose();
    final fresh = LocalWorkoutPlans(accountId: owner, storage: bridge(remote));
    await fresh.initialize();
    expect(fresh.activePlanId, plan.id);
    expect(fresh.plans.single.toJson(), plan.toJson());
    expect(await fresh.delete(plan.id), isTrue);
    fresh.dispose();
    final afterDelete = LocalWorkoutPlans(
      accountId: owner,
      storage: bridge(remote),
    );
    await afterDelete.initialize();
    expect(afterDelete.plans, isEmpty);
    afterDelete.dispose();
  });

  test('stale device cannot overwrite newer server plan; unconfirmed version remains in the outbox', () async {
    final remote = MemoryRemote(), cacheB = MemoryScheduleStorage();
    final a = LocalWorkoutPlans(accountId: owner, storage: bridge(remote));
    await a.initialize();
    final plan = sample();
    await a.save(plan);
    final b = LocalWorkoutPlans(
      accountId: owner,
      storage: bridge(remote, cacheB),
    );
    await b.initialize();
    await a.save(sample(id: plan.id, name: 'Newer server'));
    expect(await b.save(sample(id: plan.id, name: 'Stale device')), isFalse);
    expect(
      cacheB.values.entries
          .where((e) => e.key.contains('.pending.'))
          .single
          .value,
      contains('Stale device'),
    );
    final current =
        jsonDecode(remote.docs['$owner:workout-plans']!.payload) as Map;
    expect((current['plans'] as List).single['name'], 'Newer server');
    a.dispose();
    b.dispose();
  });

  test('lost response is retried with the same durable mutation identity exactly once', () async {
    final remote = MemoryRemote(), cache = MemoryScheduleStorage();
    final store = bridge(remote, cache);
    final key = LocalWorkoutPlans(accountId: owner, storage: cache).storageKey;
    await store.get(key);
    final raw = jsonEncode({'version': 1, 'activePlanId': null, 'plans': []});
    remote.loseReply = true;
    await expectLater(store.set(key, raw), throwsStateError);
    expect(remote.writes, 1);
    expect(await bridge(remote, cache).get(key), raw);
    expect(remote.writes, 1);
    expect(cache.values.keys.where((k) => k.contains('.pending.')), isEmpty);
  });

  test('offline writes survive reopening and synchronize without erasing the previous cache', () async {
    final remote = MemoryRemote(), cache = MemoryScheduleStorage();
    final store = bridge(remote, cache);
    final key = LocalMealPlanPreference(
      accountId: owner,
      storage: cache,
    ).storageKey;
    await store.get(key);
    await store.set(key, '0');
    remote.offline = true;
    await expectLater(store.set(key, '42'), throwsStateError);
    expect(cache.values[key], '0');
    expect(await bridge(remote, cache).get(key), '42');
    remote.offline = false;
    expect(await bridge(remote, cache).get(key), '42');
    expect(remote.docs['$owner:meal-active']!.payload, '42');
  });

  test('unexpected empty backend and account switch never clear persisted local records', () async {
    final remote = MemoryRemote(), cache = MemoryScheduleStorage();
    final store = bridge(remote, cache);
    final key = LocalMealPlanPreference(
      accountId: owner,
      storage: cache,
    ).storageKey;
    await store.get(key);
    await store.set(key, '0');
    remote.docs.clear();
    await expectLater(store.get(key), throwsA(isA<AccountSyncConflict>()));
    expect(cache.values[key], '0');
    remote.documentOwnerId = 'another-account';
    await expectLater(store.set(key, '23'), throwsStateError);
    expect(remote.docs, isEmpty);
  });

  test('different legacy copies are preserved instead of reviving deleted server records', () async {
    final remote = MemoryRemote(), cache = MemoryScheduleStorage();
    final serverDevice = LocalWorkoutPlans(
      accountId: owner,
      storage: bridge(remote),
    );
    await serverDevice.initialize();
    final plan = sample();
    await serverDevice.save(plan);
    await serverDevice.delete(plan.id);
    final legacy = LocalWorkoutPlans(accountId: owner, storage: cache);
    await legacy.initialize();
    await legacy.save(plan);
    legacy.dispose();
    final key = LocalWorkoutPlans(accountId: owner, storage: cache).storageKey;
    final original = cache.values[key];
    await expectLater(
      bridge(remote, cache).get(key),
      throwsA(isA<AccountSyncConflict>()),
    );
    expect(cache.values[key], original);
    expect(cache.values['$key.legacy.v1'], original);
    expect(
      (jsonDecode(remote.docs['$owner:workout-plans']!.payload)
          as Map)['plans'],
      isEmpty,
    );
    serverDevice.dispose();
  });

  test('custom recipe quantities and unknown macros round-trip on a second empty device', () async {
    final remote = MemoryRemote();
    final recipes = LocalMealRecipes(accountId: owner, storage: bridge(remote));
    await recipes.initialize();
    final portion = FoodPortion(
      quantity: 1,
      unit: 'serving',
      referenceQuantity: 1,
      referenceUnit: 'serving',
      referenceCalories: 420,
      referenceProtein: null,
    );
    final saved = await recipes.save('Original recipe', portion, [
      RecipeIngredient(
        name: 'Cooked rice',
        category: GroceryCategory.pantry,
        amount: GroceryAmount(80, GroceryUnit.gram),
        ingredientId: 'rice-cooked',
      ),
      RecipeIngredient(
        name: 'Sauce',
        category: GroceryCategory.pantry,
        amount: GroceryAmount(15, GroceryUnit.milliliter),
        ingredientId: 'sauce',
      ),
    ]);
    final fresh = LocalMealRecipes(accountId: owner, storage: bridge(remote));
    await fresh.initialize();
    expect(fresh.recipes.single.toJson(), saved.toJson());
    expect(fresh.recipes.single.portion.referenceProtein, isNull);
    expect(
      fresh.recipes.single.ingredients.last.amount.unit,
      GroceryUnit.milliliter,
    );
    await fresh.delete(saved.id);
    await recipes.retry();
    expect(
      recipes.recipes,
      isEmpty,
    ); // A confirmed remote deletion replaces cached rows.
    recipes.dispose();
    fresh.dispose();
  });

  test('nutrition targets and independent recommendation choices restore on a fresh device', () async {
    final remote = MemoryRemote();
    final goals = NutritionGoalPreferences(
      accountId: owner,
      storage: bridge(remote),
    );
    await goals.initialize();
    expect(
      await goals.save(
        const NutritionGoalValues(calories: 2300, proteinGrams: 140),
      ),
      isTrue,
    );
    final flags = RecommendationPreferences(
      accountId: owner,
      storage: bridge(remote),
    );
    await flags.initialize();
    expect(await flags.setShowMeals(false), isTrue);
    final freshGoals = NutritionGoalPreferences(
      accountId: owner,
      storage: bridge(remote),
    );
    final freshFlags = RecommendationPreferences(
      accountId: owner,
      storage: bridge(remote),
    );
    await freshGoals.initialize();
    await freshFlags.initialize();
    expect(freshGoals.values.calories, 2300);
    expect(freshGoals.values.fatGrams, isNull);
    expect(freshFlags.showMeals, isFalse);
    expect(freshFlags.showWorkouts, isTrue);
    goals.dispose();
    flags.dispose();
    freshGoals.dispose();
    freshFlags.dispose();
  });

  test('queued grocery edits are durable before the network queue and remain visible as conflicts after interruption', () async {
    final remote = MemoryRemote(), cache = MemoryScheduleStorage();
    final storage = bridge(remote, cache);
    final groceries = GroceryListController(
      accountKey: owner,
      storage: storage,
    );
    await groceries.initialize();
    remote.offline = true;
    final item = groceries.addCustom('Queued sauce');
    groceries.setPurchased(item.id, true);
    await storage.flushDrafts();
    groceries.dispose();
    storage.close();
    await groceries.flush();
    remote.offline = false;
    final key = groceries.storageKey;
    final draft = cache.values['$key.draft.v1.groceries'];
    expect(draft, isNotNull);
    final doc = jsonDecode(draft!) as Map;
    expect((doc['custom'] as List).single['purchased'], isTrue);
    await expectLater(
      bridge(remote, cache).get(key),
      throwsA(isA<AccountSyncConflict>()),
    );
    expect(cache.values['$key.draft.v1.groceries'], draft);
  });

  test('groceries, checks, saved lists and quantities load without the original device cache', () async {
    final remote = MemoryRemote();
    final a = GroceryListController(accountKey: owner, storage: bridge(remote));
    await a.initialize();
    expect(
      a.items,
      isEmpty,
    ); // Defaults are library items, never shopping contents.
    final item = a.addCustom(
      'Sauce',
      quantity: const IngredientQuantity(25, IngredientUnit.milliliter),
    );
    a.setPurchased(item.id, true);
    final list = a.saveCurrentList('For tomorrow');
    await a.flush();
    expect(a.error, isNull);
    final b = GroceryListController(accountKey: owner, storage: bridge(remote));
    await b.initialize();
    await b.flush();
    expect(b.items.single.purchased, isTrue);
    expect(b.items.single.amount!.unit, GroceryUnit.milliliter);
    expect(b.savedLists.single.id, list.id);
    b.deleteSavedList(list.id);
    await b.flush();
    await a.retryLoad();
    expect(
      a.savedLists,
      isEmpty,
    ); // Do not resurrect deleted lists on a cache refresh.
    expect(b.personalLibrary, isNotEmpty);
    a.dispose();
    b.dispose();
  });
}

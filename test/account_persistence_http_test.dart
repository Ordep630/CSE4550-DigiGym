import 'dart:convert';
import 'dart:io';

import 'package:digigym/models/meal.dart';
import 'package:digigym/models/custom_workout_plan.dart';
import 'package:digigym/models/meal_recipe.dart';
import 'package:digigym/models/grocery_amount.dart';
import 'package:digigym/models/user_profile.dart';
import 'package:digigym/services/account_document_storage.dart';
import 'package:digigym/services/digigym_api.dart';
import 'package:digigym/services/grocery_list_controller.dart';
import 'package:digigym/services/local_workout_plans.dart';
import 'package:digigym/services/local_workout_today.dart';
import 'package:digigym/services/nutrition_controller.dart';
import 'package:digigym/services/nutrition_goal_preferences.dart';
import 'package:digigym/services/recommendation_preferences.dart';
import 'package:digigym/services/serverpod_digigym_data_source.dart';
import 'package:digigym/data/recommended_workout_routines.dart';
import 'package:digigym_backend_client/digigym_backend_client.dart'
    hide IngredientUnit;
import 'package:flutter_test/flutter_test.dart';
import 'package:serverpod_auth_idp_client/serverpod_auth_idp_client.dart'
    show EmailAccountLoginException;
import 'package:serverpod_auth_idp_flutter/serverpod_auth_idp_flutter.dart'
    hide UserProfile;

import 'local_workout_plans_test.dart' show sample;
import 'support/memory_schedule_storage.dart';

class DisposablePersistenceBackend {
  final Directory root = Directory('/private/tmp')
      .createTempSync('digigym-persistence-');
  final String serverPath =
      '${Directory.current.path}/digigym_backend/digigym_backend_server';
  Process? process;
  String diagnostics = '';
  Map<String, dynamic> ready = {};
  DisposablePersistenceBackend() {
    File('${root.path}/DISPOSABLE_TEST_ONLY')
        .writeAsStringSync('synthetic data only');
    final target = Directory('${root.path}/baseline-migrations')..createSync();
    final source = Directory('$serverPath/migrations');
    const baseline = '20261128120000000-unified-schema';
    for (final item in source.listSync().whereType<Directory>()) {
      final name = item.uri.pathSegments.where((v) => v.isNotEmpty).last;
      if (name.compareTo(baseline) > 0) continue;
      final copy = Directory('${target.path}/$name')..createSync();
      for (final file in item.listSync().whereType<File>()) {
        file.copySync('${copy.path}/${file.uri.pathSegments.last}');
      }
    }
    final registry = File('${source.path}/migration_registry.txt')
        .readAsLinesSync();
    final stop = registry.indexOf(baseline);
    if (stop < 0) throw StateError('Canonical baseline is unavailable.');
    File('${target.path}/migration_registry.txt')
        .writeAsStringSync('${registry.take(stop + 1).join('\n')}\n');
  }
  Future<void> start({bool baseline = false}) async {
    final readiness = File('${root.path}/ready.json');
    if (readiness.existsSync()) readiness.deleteSync();
    process = await Process.start('dart', [
      'run',
      'test/support/persistence_http_server.dart',
      root.path,
      if (baseline) '--baseline',
    ], workingDirectory: serverPath);
    void record(String value) {
      diagnostics = (diagnostics + value);
      if (diagnostics.length > 12000) {
        diagnostics = diagnostics.substring(diagnostics.length - 12000);
      }
    }

    process!.stdout.transform(utf8.decoder).listen(record);
    process!.stderr.transform(utf8.decoder).listen(record);
    await _wait(readiness);
    ready = jsonDecode(readiness.readAsStringSync()) as Map<String, dynamic>;
  }

  Future<void> _wait(File file) async {
    final watch = Stopwatch()..start();
    while (!file.existsSync()) {
      if (watch.elapsed > const Duration(seconds: 55)) {
        throw StateError(
          'Disposable backend failed to become ready: $diagnostics',
        );
      }
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
  }

  Future<void> stop() async {
    final running = process;
    if (running == null) return;
    running.stdin.writeln('stop');
    await running.stdin.flush();
    final code = await running.exitCode.timeout(
      const Duration(seconds: 15),
      onTimeout: () async {
        running.kill(ProcessSignal.sigterm);
        return running.exitCode.timeout(const Duration(seconds: 10));
      },
    );
    process = null;
    if (code != 0) {
      throw StateError('Disposable backend exited $code: $diagnostics');
    }
  }

  Future<int> accountCount() async {
    final file = File('${root.path}/audit.json');
    if (file.existsSync()) file.deleteSync();
    process!.stdin.writeln('audit');
    await process!.stdin.flush();
    await _wait(file);
    return (jsonDecode(file.readAsStringSync()) as Map)['emailAccounts'] as int;
  }
}

Future<Client> persistenceClient(String url) async {
  final client = Client(url);
  client.authSessionManager = FlutterAuthSessionManager(
    storage: KeyValueClientAuthSuccessStorage(
      keyValueStorage: MemoryScheduleStorage(),
    ),
  );
  await client.auth.initialize();
  return client;
}

void main() {
  test('real API: canonical upgrade, account lifecycle, second-device retrieval and PostgreSQL restart', () async {
    final backend = DisposablePersistenceBackend();
    addTearDown(backend.stop);
    const email = 'synthetic-persistence@example.test',
        password = 'SyntheticPassword123!';
    await backend.start(baseline: true);
    expect(backend.ready['version'], '20261128120000000-unified-schema');
    final baselineTables = backend.ready['tableCount'];
    var client = await persistenceClient(backend.ready['url'] as String);
    var api = DigiGymApi(client: client);
    var source = ServerpodDigiGymDataSource(api: api);
    final request = await api.startRegistration(email);
    final code = File('${backend.root.path}/registration-$request')
        .readAsStringSync();
    await api.finishRegistration(
      requestId: request,
      verificationCode: code,
      password: password,
    );
    final account = api.authenticatedAccountId!;
    await api.updateProfile(
      UserProfile(
        accountId: account,
        name: 'Synthetic Test',
        email: email,
        fitnessGoal: 'Build Muscle',
      ),
    );
    final legacy = await client.foodEntry.addFoodEntry(
      'Legacy USDA food',
      123,
      DateTime.utc(2026, 11, 30),
      fdcId: 171688,
      proteinGrams: 4.5,
      carbohydrateGrams: null,
      fatGrams: 2,
    );
    backend.process!.stdin.writeln('seed-baseline:$account');
    await backend.process!.stdin.flush();
    final seededFile = File('${backend.root.path}/seeded.json');
    await backend._wait(seededFile);
    final seeded = jsonDecode(seededFile.readAsStringSync()) as Map;
    final oldPlanId = seeded['planId'] as int;
    final history = await api.completeWorkout(
      workoutName: 'Existing workout',
      durationMinutes: 20,
      details: '{}',
    );
    await api.signOut();
    client.close();
    final pgBefore = backend.ready['postgresStartedAt'];
    await backend.stop();
    await backend.start();
    expect(backend.ready['postgresStartedAt'], isNot(pgBefore));
    expect(backend.ready['tableCount'], (baselineTables as int) + 2);
    expect(backend.ready['version'], contains('plan-request-identities'));
    client = await persistenceClient(backend.ready['url'] as String);
    api = DigiGymApi(client: client);
    source = ServerpodDigiGymDataSource(api: api);
    final user = await api.login(email: email, password: password);
    expect(user.accountId, account);
    final preserved = (await api.foodHistory()).single;
    expect(preserved.id, legacy.id);
    expect(preserved.fdcId, 171688);
    expect(preserved.proteinGrams, 4.5);
    expect(preserved.carbohydrateGrams, isNull);
    expect((await api.listPlans()).single.id, oldPlanId);
    final oldItem = (await api.planItems(oldPlanId)).single;
    expect(oldItem.id, seeded['itemId']);
    expect(oldItem.recipeSnapshot, isNull);
    expect(oldItem.portion.referenceCalories, 200);
    expect(oldItem.portion.referenceProtein, 3);
    expect((await api.getWorkoutHistory()).single.id, history.id);
    final duplicateRequest = await api.startRegistration(email);
    expect(
      File('${backend.root.path}/registration-$duplicateRequest').existsSync(),
      isFalse,
    );
    expect(await backend.accountCount(), 1);

    final cache = MemoryScheduleStorage();
    final storage = AccountDocumentStorage(
      accountId: account,
      remote: api,
      cache: cache,
    );
    final goals = NutritionGoalPreferences(
      accountId: account,
      storage: storage,
    );
    await goals.initialize();
    expect(
      await goals.save(
        const NutritionGoalValues(calories: 2300, proteinGrams: 140),
      ),
      isTrue,
    );
    goals.dispose();
    final visibility = RecommendationPreferences(
      accountId: account,
      storage: storage,
    );
    await visibility.initialize();
    expect(await visibility.setShowMeals(false), isTrue);
    visibility.dispose();
    final nutrition = NutritionController(
      source: source,
      accountId: account,
      mealPlanPreferenceStorage: storage,
    );
    await nutrition.initialize();
    await nutrition.mealRecipes.initialize();
    final portion = FoodPortion(
      quantity: 1,
      unit: 'serving',
      referenceQuantity: 1,
      referenceUnit: 'serving',
      referenceCalories: 420,
      referenceProtein: null,
      referenceCarbs: 55,
      referenceFat: 12,
    );
    final recipe = await nutrition.mealRecipes.save('Exact recipe', portion, [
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
    final revision = await nutrition.mealRecipes.save(
      'Edited recipe',
      recipe.portion.copyWith(referenceCalories: 430),
      recipe.ingredients,
    );
    expect(revision.id, isNot(recipe.id));
    await nutrition.mealRecipes.delete(revision.id);
    final plan = await source.createPlan('Cross-device plan');
    final item = await nutrition.savePlannedMeal(
      planId: plan.id!,
      day: 1,
      category: 'Lunch',
      name: recipe.name,
      portion: recipe.portion,
    );
    expect(item.recipeSnapshot, contains('milliliter'));
    expect(await nutrition.mealPlanPreference.select(plan.id), isTrue);
    final logged = await source.logPlanItem(
      item.id!,
      DateTime(2026, 11, 30, 12),
      'http-plan-serving',
    );
    expect(
      (await source.logPlanItem(
        item.id!,
        DateTime(2026, 11, 30, 12),
        'http-plan-serving',
      )).id,
      logged.id,
    );
    final changed = await source.saveFood(
      id: logged.id,
      name: 'Edited serving',
      portion: logged.portion!.copyWith(quantity: 2),
      consumedAt: logged.consumedAt,
      category: 'Lunch',
      requestId: 'http-edit',
    );
    expect(changed.calories, 840);
    expect(changed.proteinGrams, isNull);
    expect(await source.deleteFoodEntry(changed.id!), isTrue);
    final workouts = LocalWorkoutPlans(accountId: account, storage: storage);
    await workouts.initialize();
    final workoutJson = sample(name: 'Persistent strength').toJson();
    ((workoutJson['days'] as List).first as Map)['workoutTitle'] =
        'Morning strength';
    (((workoutJson['days'] as List).first as Map)['exercises'] as List)
            .first['restSeconds'] =
        90;
    final workout = CustomWorkoutPlan.fromJson(workoutJson);
    expect(await workouts.save(workout), isTrue);
    expect(await workouts.usePlan(workout.id), isTrue);
    final routine = recommendedWorkoutSelections(user).last;
    final today = LocalWorkoutToday(
      accountId: account,
      storage: storage,
      clock: () => DateTime(2026, 11, 30, 12),
    );
    // Match the controller's local-date namespace in the injected storage clock.
    final datedStorage = AccountDocumentStorage(
      accountId: account,
      remote: api,
      cache: cache,
      clock: () => DateTime(2026, 11, 30, 12),
    );
    final assignment = LocalWorkoutToday(
      accountId: account,
      storage: datedStorage,
      clock: () => DateTime(2026, 11, 30, 12),
    );
    await assignment.initialize();
    expect(
      await assignment.assign(
        routine: routine,
        date: DateTime(2026, 11, 30),
        canAssign: () => true,
      ),
      isTrue,
    );
    final groceries = GroceryListController(
      accountKey: account,
      storage: storage,
    );
    await groceries.initialize();
    final grocery = groceries.addCustom(
      'Sauce',
      quantity: const IngredientQuantity(25, IngredientUnit.milliliter),
    );
    groceries.setPurchased(grocery.id, true);
    groceries.saveCurrentList('Reusable list');
    await groceries.flush();
    expect(groceries.error, isNull);
    nutrition.dispose();
    workouts.dispose();
    assignment.dispose();
    today.dispose();
    groceries.dispose();
    storage.close();
    datedStorage.close();
    await api.signOut();
    client.close();

    // A second completely fresh client and cache must retrieve server data.
    client = await persistenceClient(backend.ready['url'] as String);
    api = DigiGymApi(client: client);
    source = ServerpodDigiGymDataSource(api: api);
    await api.login(email: email, password: password);
    var freshStorage = AccountDocumentStorage(
      accountId: account,
      remote: api,
      cache: MemoryScheduleStorage(),
      clock: () => DateTime(2026, 11, 30, 12),
    );
    var freshNutrition = NutritionController(
      source: source,
      accountId: account,
      mealPlanPreferenceStorage: freshStorage,
    );
    await freshNutrition.initialize();
    await freshNutrition.mealRecipes.initialize();
    await freshNutrition.mealPlanPreference.initialize();
    final freshGoals = NutritionGoalPreferences(
      accountId: account,
      storage: freshStorage,
    );
    await freshGoals.initialize();
    expect(freshGoals.values.calories, 2300);
    freshGoals.dispose();
    final freshVisibility = RecommendationPreferences(
      accountId: account,
      storage: freshStorage,
    );
    await freshVisibility.initialize();
    expect(freshVisibility.showMeals, isFalse);
    expect(freshVisibility.showWorkouts, isTrue);
    freshVisibility.dispose();
    expect(freshNutrition.mealRecipes.recipes.single.id, recipe.id);
    expect(freshNutrition.mealPlanPreference.planId, plan.id);
    final reloaded = (await source.planItems(plan.id!)).single;
    expect(
      freshNutrition.ingredientsForItem(reloaded).last.amount.unit,
      GroceryUnit.milliliter,
    );
    final freshPlans = LocalWorkoutPlans(
      accountId: account,
      storage: freshStorage,
    );
    await freshPlans.initialize();
    expect(freshPlans.activePlanId, workout.id);
    expect(freshPlans.plans.single.toJson(), workout.toJson());
    expect(freshPlans.plans.single.days.first.workoutTitle, 'Morning strength');
    expect(
      freshPlans.plans.single.days.first.exercises.single.exercise.restSeconds,
      90,
    );
    freshPlans.dispose();
    final freshToday = LocalWorkoutToday(
      accountId: account,
      storage: freshStorage,
      clock: () => DateTime(2026, 11, 30, 12),
    );
    await freshToday.initialize();
    expect(freshToday.plan!.title, routine.title);
    freshToday.dispose();
    final freshGroceries = GroceryListController(
      accountKey: account,
      storage: freshStorage,
    );
    await freshGroceries.initialize();
    expect(freshGroceries.items.single.purchased, isTrue);
    expect(freshGroceries.savedLists.single.name, 'Reusable list');
    final savedListId = freshGroceries.savedLists.single.id;
    freshGroceries.renameSavedList(savedListId, 'Renamed list');
    await freshGroceries.flush();
    expect(
      (jsonDecode(
        (await api.readAccountDocument(account, 'groceries'))!.payload,
      ) as Map)['savedLists'].single['name'],
      'Renamed list',
    );
    freshGroceries.deleteSavedList(savedListId);
    await freshGroceries.flush();
    expect(
      (jsonDecode(
        (await api.readAccountDocument(account, 'groceries'))!.payload,
      ) as Map)['savedLists'],
      isEmpty,
    );
    freshGroceries.saveCurrentList('Reusable list');
    await freshGroceries.flush();
    freshGroceries.dispose();
    await freshNutrition.mealRecipes.delete(recipe.id);
    expect(
      freshNutrition.ingredientsForItem(reloaded),
      hasLength(2),
    ); // Stored plan ingredients survive recipe deletion.
    freshNutrition.dispose();
    freshStorage.close();
    await api.signOut();
    client.close();

    // Restart both disposable services using the same PGDATA, then retrieve again.
    final previousStart = backend.ready['postgresStartedAt'];
    await backend.stop();
    await backend.start();
    expect(backend.ready['postgresStartedAt'], isNot(previousStart));
    client = await persistenceClient(backend.ready['url'] as String);
    api = DigiGymApi(client: client);
    source = ServerpodDigiGymDataSource(api: api);
    await expectLater(
      api.login(email: email, password: 'IncorrectPassword!'),
      throwsA(isA<EmailAccountLoginException>()),
    );
    await api.login(email: email, password: password);
    expect(
      (await source.planItems(plan.id!)).single.recipeSnapshot,
      reloaded.recipeSnapshot,
    );
    freshStorage = AccountDocumentStorage(
      accountId: account,
      remote: api,
      cache: MemoryScheduleStorage(),
    );
    final afterRestart = LocalWorkoutPlans(
      accountId: account,
      storage: freshStorage,
    );
    await afterRestart.initialize();
    expect(afterRestart.plans.single.id, workout.id);
    final restartedGroceries = GroceryListController(
      accountKey: account,
      storage: freshStorage,
    );
    await restartedGroceries.initialize();
    expect(restartedGroceries.items.single.purchased, isTrue);
    expect(restartedGroceries.savedLists.single.name, 'Reusable list');
    restartedGroceries.dispose();
    expect(await afterRestart.delete(workout.id), isTrue);
    afterRestart.dispose();
    freshStorage.close();
    await api.signOut();
    client.close();

    // A separate account cannot retrieve or mutate the first account's records.
    client = await persistenceClient(backend.ready['url'] as String);
    api = DigiGymApi(client: client);
    source = ServerpodDigiGymDataSource(api: api);
    final requestB = await api.startRegistration(
      'synthetic-other@example.test',
    );
    final codeB = File('${backend.root.path}/registration-$requestB')
        .readAsStringSync();
    await api.finishRegistration(
      requestId: requestB,
      verificationCode: codeB,
      password: password,
    );
    final other = api.authenticatedAccountId!;
    expect(
      await client.accountData.read('groceries', UuidValue.fromString(other)),
      isNull,
    );
    await expectLater(
      client.accountData.read('groceries', UuidValue.fromString(account)),
      throwsA(isA<ServerpodClientException>()),
    );
    await expectLater(
      source.planItems(plan.id!),
      throwsA(isA<ServerpodClientException>()),
    );
    expect(await backend.accountCount(), 2);
    await api.signOut();
    client.close();
  }, timeout: const Timeout(Duration(minutes: 4)));
}

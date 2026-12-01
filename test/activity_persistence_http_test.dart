import 'dart:convert';
import 'dart:io';

import 'package:digigym/models/workout_plan.dart';
import 'package:digigym/models/user_profile.dart';
import 'package:digigym/models/workout_record_details.dart';
import 'package:digigym/models/grocery_amount.dart';
import 'package:digigym/models/meal.dart';
import 'package:digigym/services/account_document_storage.dart';
import 'package:digigym/services/activity_key_value_storage.dart';
import 'package:digigym/services/digigym_api.dart';
import 'package:digigym/services/grocery_list_controller.dart';
import 'package:digigym/services/serverpod_digigym_data_source.dart';
import 'package:digigym/services/workout_checklist_controller.dart';
import 'package:digigym/services/workout_schedule_controller.dart';
import 'package:digigym/services/workout_session_controller.dart';
import 'package:digigym_backend_client/digigym_backend_client.dart'
    hide IngredientUnit;
import 'package:flutter_test/flutter_test.dart';

import 'account_persistence_http_test.dart'
    show DisposablePersistenceBackend, persistenceClient;
import 'support/memory_schedule_storage.dart';
import 'workout_detailed_session_test.dart' as detailed;

class _Remote implements AccountDocumentRemote {
  final DigiGymApi api;
  bool offline = false, loseReply = false;
  _Remote(this.api);
  @override
  String? get documentOwnerId => api.authenticatedAccountId;
  @override
  Future<AccountDocument?> readAccountDocument(String owner, String scope) {
    if (offline) throw const SocketException('Synthetic offline');
    return api.readAccountDocument(owner, scope);
  }

  @override
  Future<AccountWriteResult> writeAccountDocument(
    String owner,
    String scope,
    String payload,
    int revision,
    String operation,
  ) async {
    if (offline) throw const SocketException('Synthetic offline');
    final result = await api.writeAccountDocument(
      owner,
      scope,
      payload,
      revision,
      operation,
    );
    if (loseReply) {
      loseReply = false;
      throw const SocketException('Synthetic lost reply after commit');
    }
    return result;
  }
}

void main() {
  test('real activity persistence: atomic schedule, durable drafts, sessions, histories, groceries and restart', () async {
    final backend = DisposablePersistenceBackend();
    addTearDown(backend.stop);
    await backend.start();
    var url = backend.ready['url'] as String;
    expect(Uri.parse(url).port, isNot(8180));
    final tables = backend.ready['tableCount'];
    final version = backend.ready['version'];
    const email = 'synthetic-activity@example.test',
        password = 'SyntheticActivity123!';
    Future<DigiGymApi> login() async {
      final client = await persistenceClient(url);
      final api = DigiGymApi(client: client);
      await api.login(email: email, password: password);
      addTearDown(client.close);
      return api;
    }

    final firstClient = await persistenceClient(url);
    addTearDown(firstClient.close);
    final a = DigiGymApi(client: firstClient);
    final request = await a.startRegistration(email);
    await a.finishRegistration(
      requestId: request,
      verificationCode: File('${backend.root.path}/registration-$request')
          .readAsStringSync(),
      password: password,
    );
    await a.updateProfile(
      UserProfile(
        accountId: a.authenticatedAccountId,
        name: 'Synthetic activity',
        email: email,
        fitnessGoal: 'Build Muscle',
        fitnessLevel: 'Intermediate',
      ),
    );
    final user = (await a.restoreProfile())!;
    final owner = a.authenticatedAccountId!;
    final b = await login();
    expect(b.authenticatedAccountId, owner);
    AccountDocumentStorage docs(
      DigiGymApi api, {
      MemoryScheduleStorage? cache,
      _Remote? remote,
    }) => AccountDocumentStorage(
      accountId: owner,
      remote: remote ?? api,
      cache: cache ?? MemoryScheduleStorage(),
    );
    ActivityKeyValueStorage activity(
      DigiGymApi api, {
      MemoryScheduleStorage? cache,
      _Remote? remote,
    }) => ActivityKeyValueStorage(docs(api, cache: cache, remote: remote));
    await a.updateMyWorkoutSchedule([1, 3, 5]);
    final cacheA = MemoryScheduleStorage(), cacheB = MemoryScheduleStorage();
    final sa = WorkoutScheduleController(
      accountId: owner,
      api: a,
      storage: activity(a, cache: cacheA),
    );
    final sb = WorkoutScheduleController(
      accountId: owner,
      api: b,
      storage: activity(b, cache: cacheB),
    );
    addTearDown(sa.dispose);
    addTearDown(sb.dispose);
    await sa.initialize();
    await sb.initialize();
    final concurrent = await Future.wait([
      sa.save({0, 2}),
      sb.save({6}),
    ]);
    expect(concurrent.where((v) => v), hasLength(1));
    expect(concurrent.where((v) => !v), hasLength(1));
    final winner = concurrent.first ? [0, 2] : [6];
    expect(await a.getMyWorkoutSchedule(), winner);
    final failedCache = concurrent.first ? cacheB : cacheA;
    expect(failedCache.values.keys.any((k) => k.contains('.pending.')), isTrue);
    final savedSchedule = await a.readAccountDocument(
      owner,
      'workout-schedule',
    );
    expect(savedSchedule!.revision, 2);
    expect(jsonDecode(savedSchedule.payload)['workoutDays'], winner);
    final fresh = await login();
    final remote = _Remote(fresh), offlineCache = MemoryScheduleStorage();
    var schedule = WorkoutScheduleController(
      accountId: owner,
      api: fresh,
      storage: activity(fresh, cache: offlineCache, remote: remote),
    );
    await schedule.initialize();
    remote.offline = true;
    expect(
      await schedule.save({1, 4}),
      isTrue,
    ); // durably queued, not server-confirmed
    expect(await schedule.save({2, 5}), isTrue);
    expect(await a.getMyWorkoutSchedule(), winner);
    schedule.dispose();
    remote.offline = false;
    schedule = WorkoutScheduleController(
      accountId: owner,
      api: fresh,
      storage: activity(fresh, cache: offlineCache, remote: remote),
    );
    await schedule.initialize();
    expect(schedule.workoutDays, {2, 5});
    expect(await a.getMyWorkoutSchedule(), [2, 5]);
    expect(
      offlineCache.values.keys.where(
        (k) => k.contains('.pending.') || k.contains('.draft.'),
      ),
      isEmpty,
    );
    remote.loseReply = true;
    expect(await schedule.save({0, 6}), isTrue);
    final afterLost = (await a.readAccountDocument(
      owner,
      'workout-schedule',
    ))!.revision;
    schedule.dispose();
    schedule = WorkoutScheduleController(
      accountId: owner,
      api: fresh,
      storage: activity(fresh, cache: offlineCache, remote: remote),
    );
    await schedule.initialize();
    expect(schedule.workoutDays, {0, 6});
    expect(
      (await a.readAccountDocument(owner, 'workout-schedule'))!.revision,
      afterLost,
    );
    schedule.dispose();
    // A legacy writer remains visible and invalidates versioned stale forms.
    final legacyGuard = WorkoutScheduleController(
      accountId: owner,
      api: fresh,
      storage: activity(fresh),
    );
    await legacyGuard.initialize();
    await b.updateMyWorkoutSchedule([1, 2]);
    expect(await legacyGuard.save({3}), isFalse);
    expect(await a.getMyWorkoutSchedule(), [1, 2]);
    legacyGuard.dispose();

    final plan = WorkoutPlan.forUser(user);
    var elapsed = Duration.zero;
    final session = WorkoutSessionController(
      accountId: owner,
      api: a,
      storage: activity(a),
      monotonicNow: () => elapsed,
    );
    await session.initialize();
    session.start(plan);
    elapsed = const Duration(seconds: 17);
    session.pause();
    await session.retryStorage();
    final rawSession = await a.readAccountDocument(owner, 'workout-session');
    final data = jsonDecode(rawSession!.payload)['data'];
    expect(data['localDate'], isNotNull);
    expect(data['prescription']['exercises'], isNotEmpty);
    final restored = WorkoutSessionController(
      accountId: owner,
      api: b,
      storage: activity(b),
      monotonicNow: () => Duration.zero,
    );
    await restored.initialize();
    expect(restored.phase, WorkoutSessionPhase.paused);
    expect(restored.elapsed, const Duration(seconds: 17));
    expect(restored.exercises, session.exercises);
    expect(await a.getWorkoutHistory(), isEmpty);
    expect(await a.getWorkoutStreak(DateTime.now()), 0);
    session.dispose();
    restored.dispose();
    final sessionCache = MemoryScheduleStorage(), sessionRemote = _Remote(a);
    var extraTime = Duration.zero;
    var offlineSession = WorkoutSessionController(
      accountId: owner,
      api: a,
      storage: activity(a, cache: sessionCache, remote: sessionRemote),
      monotonicNow: () => extraTime,
    );
    await offlineSession.initialize();
    sessionRemote.offline = true;
    offlineSession.resume();
    extraTime = const Duration(seconds: 3);
    offlineSession.pause();
    await offlineSession.retryStorage();
    expect(offlineSession.elapsed, const Duration(seconds: 20));
    offlineSession.dispose();
    sessionRemote.offline = false;
    offlineSession = WorkoutSessionController(
      accountId: owner,
      api: a,
      storage: activity(a, cache: sessionCache, remote: sessionRemote),
    );
    await offlineSession.initialize();
    expect(offlineSession.phase, WorkoutSessionPhase.paused);
    expect(offlineSession.elapsed, const Duration(seconds: 20));
    offlineSession.dispose();

    final now = DateTime.now();
    final check = WorkoutChecklistController(
      accountId: owner,
      plans: [plan],
      storage: activity(a),
      clock: () => now,
    );
    await check.refreshDate();
    await check.toggle(plan, 0, 0);
    check.dispose();
    final secondCheck = WorkoutChecklistController(
      accountId: owner,
      plans: [plan],
      storage: activity(b),
      clock: () => now,
    );
    await secondCheck.refreshDate();
    expect(secondCheck.isChecked(plan, 0, 0), isTrue);
    expect(secondCheck.progressFor(plan).checked, 1);
    expect(await a.getWorkoutHistory(), isEmpty);
    secondCheck.dispose();
    final checkCache = MemoryScheduleStorage(), checkRemote = _Remote(a);
    var offlineCheck = WorkoutChecklistController(
      accountId: owner,
      plans: [plan],
      storage: activity(a, cache: checkCache, remote: checkRemote),
      clock: () => now,
    );
    await offlineCheck.refreshDate();
    checkRemote.offline = true;
    expect(await offlineCheck.toggle(plan, 0, 1), isTrue);
    expect(offlineCheck.progressFor(plan).checked, 2);
    offlineCheck.dispose();
    checkRemote.offline = false;
    offlineCheck = WorkoutChecklistController(
      accountId: owner,
      plans: [plan],
      storage: activity(a, cache: checkCache, remote: checkRemote),
      clock: () => now,
    );
    await offlineCheck.refreshDate();
    expect(offlineCheck.isChecked(plan, 0, 0), isTrue);
    expect(offlineCheck.isChecked(plan, 0, 1), isTrue);
    offlineCheck.dispose();

    // Existing detailed fields are preserved; no new controls or invented metrics.
    final ds = ServerpodDigiGymDataSource(
      api: a,
      detailedWorkoutsEnabled: true,
    );
    var detailedClock = Duration.zero;
    var detailedWall = DateTime.now();
    final detailedSession = WorkoutSessionController(
      accountId: owner,
      monotonicNow: () => detailedClock,
      wallNow: () => detailedWall,
      dataSource: ds,
      storage: activity(a),
    );
    await detailedSession.initialize();
    await detailedSession.discard();
    expect(
      await detailedSession.startDetailedSession(
        workoutName: 'Synthetic strength',
        originalPlan: [detailed.strength(), detailed.timed()],
        plannedSeconds: 600,
      ),
      isTrue,
    );
    detailedClock = const Duration(minutes: 1);
    detailedWall = detailedWall.add(const Duration(minutes: 1));
    await detailedSession.recordSet(
      eventId: 'one-set',
      exerciseId: detailed.id(1),
      repetitions: 8,
      weight: 20,
      weightUnit: WorkoutWeightUnit.kg,
    );
    await detailedSession.recordSet(
      eventId: 'timed-set',
      exerciseId: detailed.id(2),
      durationSeconds: 45,
    );
    await detailedSession.pauseDetailed();
    final restoredDetailed = WorkoutSessionController(
      accountId: owner,
      dataSource: ServerpodDigiGymDataSource(
        api: b,
        detailedWorkoutsEnabled: true,
      ),
      storage: activity(b),
    );
    await restoredDetailed.initialize();
    expect(restoredDetailed.recordedSets.first.repetitions, 8);
    expect(restoredDetailed.recordedSets.first.weight, 20);
    expect(restoredDetailed.recordedSets.last.durationSeconds, 45);
    expect(restoredDetailed.exercisePrescriptions.first.restSeconds, 60);
    expect(await a.getWorkoutHistory(), isEmpty);
    detailedSession.dispose();
    restoredDetailed.dispose();

    final details = jsonEncode(
      WorkoutRecordDetails(
        sessionId: 'synthetic-session-once',
        plannedSeconds: plan.estimatedSeconds,
        exercises: WorkoutRecordDetails.snapshot(plan),
      ).toJson(),
    );
    final receipts = await Future.wait([
      a.completeWorkout(
        workoutName: plan.title,
        durationMinutes: 10,
        details: details,
      ),
      b.completeWorkout(
        workoutName: plan.title,
        durationMinutes: 10,
        details: details,
      ),
    ]);
    expect(receipts.first.id, receipts.last.id);
    expect(await a.getWorkoutHistory(), hasLength(1));
    await a.recordWorkoutCompletion(now);
    await b.recordWorkoutCompletion(now);
    expect(await a.getWorkoutStreak(DateTime.now()), 1);
    expect(await b.getWorkoutStreak(DateTime.now()), 1);
    await expectLater(
      a.completeWorkout(
        workoutName: 'Conflicting identity',
        durationMinutes: 10,
        details: details,
      ),
      throwsA(anything),
    );
    expect(await a.getWorkoutHistory(), hasLength(1));

    final consumed = DateTime(2026, 11, 29, 22, 45);
    final food = await a.saveFood(
      name: 'Synthetic food',
      portion: FoodPortion(
        quantity: 100,
        unit: 'g',
        referenceQuantity: 100,
        referenceUnit: 'g',
        referenceCalories: 52,
        referenceProtein: null,
        referenceCarbs: 14,
        referenceFat: .2,
        sourceType: 'USDA',
        sourceId: '171688',
      ),
      consumedAt: consumed,
      category: 'Lunch',
      requestId: 'activity-food-create',
    );
    expect((await b.foodHistory()).single.fdcId, 171688);
    expect((await b.foodHistory()).single.proteinGrams, isNull);
    final updated = await b.saveFood(
      id: food.id,
      name: food.name,
      portion: FoodPortion(
        quantity: 200,
        unit: 'g',
        referenceQuantity: 100,
        referenceUnit: 'g',
        referenceCalories: 52,
        referenceProtein: null,
        referenceCarbs: 14,
        referenceFat: .2,
        sourceType: 'USDA',
        sourceId: '171688',
      ),
      consumedAt: consumed,
      category: 'Lunch',
      requestId: 'activity-food-edit',
    );
    expect(updated.calories, 104);
    expect((await a.findFoodEntries(consumed)).single.calories, 104);
    expect(await b.deleteFoodEntry(food.id!), isTrue);
    expect(await a.foodHistory(), isEmpty);

    var groceries = GroceryListController(accountKey: owner, storage: docs(a));
    await groceries.initialize();
    final item = groceries.addCustom(
      'Synthetic sauce',
      quantity: IngredientQuantity(2, IngredientUnit.milliliter),
    );
    groceries.setPurchased(item.id, true);
    await groceries.flush();
    final saved = groceries.saveCurrentList('Synthetic saved list');
    await groceries.flush();
    groceries.renameSavedList(saved.id, 'Updated saved list');
    await groceries.flush();
    groceries.dispose();
    groceries = GroceryListController(accountKey: owner, storage: docs(b));
    await groceries.initialize();
    expect(groceries.items.single.purchased, isTrue);
    expect(
      groceries.items.single.quantities.single.unit,
      IngredientUnit.milliliter,
    );
    expect(groceries.savedLists.single.name, 'Updated saved list');
    groceries.edit(
      item.id,
      name: 'Edited sauce',
      amount: GroceryAmount.ingredient(
        IngredientQuantity(3, IngredientUnit.milliliter),
      ),
      category: groceries.items.single.category,
    );
    await groceries.flush();
    final editedGroceries = GroceryListController(
      accountKey: owner,
      storage: docs(a),
    );
    await editedGroceries.initialize();
    expect(editedGroceries.items.single.amount!.value, 3);
    editedGroceries.dispose();
    groceries.saveCurrentList('Updated saved list', overwriteId: saved.id);
    await groceries.flush();
    groceries.loadSavedList(saved.id, replace: true);
    await groceries.flush();
    expect(groceries.items.single.amount!.value, 3);
    expect(groceries.items.single.purchased, isFalse);
    groceries.deleteSavedList(saved.id);
    await groceries.flush();
    groceries.dispose();
    final finalGroceries = GroceryListController(
      accountKey: owner,
      storage: docs(a),
    );
    await finalGroceries.initialize();
    expect(finalGroceries.savedLists, isEmpty);
    expect(
      finalGroceries.items.single.quantities.single.unit,
      IngredientUnit.milliliter,
    );
    expect(
      finalGroceries.personalLibrary.any(
        (item) => item.name == 'Synthetic sauce',
      ),
      isTrue,
    );
    finalGroceries.dispose();
    final groceryRemote = _Remote(a), groceryCache = MemoryScheduleStorage();
    var offlineGroceries = GroceryListController(
      accountKey: owner,
      storage: docs(a, remote: groceryRemote, cache: groceryCache),
    );
    await offlineGroceries.initialize();
    groceryRemote.offline = true;
    offlineGroceries.setPurchased(offlineGroceries.items.single.id, true);
    await offlineGroceries.flush();
    expect(offlineGroceries.error, isNotNull);
    offlineGroceries.dispose();
    groceryRemote.offline = false;
    offlineGroceries = GroceryListController(
      accountKey: owner,
      storage: docs(a, remote: groceryRemote, cache: groceryCache),
    );
    await offlineGroceries.initialize();
    expect(offlineGroceries.items.single.purchased, isTrue);
    expect(offlineGroceries.ready, isTrue);
    offlineGroceries.dispose();

    final otherClient = await persistenceClient(url);
    addTearDown(otherClient.close);
    final other = DigiGymApi(client: otherClient);
    final otherRequest = await other.startRegistration(
      'synthetic-activity-other@example.test',
    );
    await other.finishRegistration(
      requestId: otherRequest,
      verificationCode: File('${backend.root.path}/registration-$otherRequest')
          .readAsStringSync(),
      password: password,
    );
    expect(await other.getMyWorkoutSchedule(), isNull);
    expect(await other.getWorkoutHistory(), isEmpty);
    await expectLater(
      otherClient.accountData.read(
        'workout-session',
        UuidValue.fromString(owner),
      ),
      throwsA(anything),
    );
    expect(
      await other.readAccountDocument(
        other.authenticatedAccountId!,
        'groceries',
      ),
      isNull,
    );

    await a.signOut(); // Synthetic account only.
    await backend.stop();
    await backend.start();
    url = backend.ready['url'] as String;
    expect(backend.ready['version'], version);
    expect(backend.ready['tableCount'], tables);
    final after = await login();
    expect(await after.getMyWorkoutSchedule(), [1, 2]);
    expect(await after.getWorkoutHistory(), hasLength(1));
    final checkAfterRestart = WorkoutChecklistController(
      accountId: owner,
      plans: [plan],
      storage: activity(after),
      clock: () => now,
    );
    await checkAfterRestart.refreshDate();
    expect(checkAfterRestart.isChecked(plan, 0, 0), isTrue);
    expect(checkAfterRestart.isChecked(plan, 0, 1), isTrue);
    checkAfterRestart.dispose();

    expect(await after.getWorkoutStreak(DateTime.now()), 1);
    expect(await after.foodHistory(), isEmpty);
    expect(
      jsonDecode(
        (await after.readAccountDocument(owner, 'workout-session'))!.payload,
      )['data']['activity']['sets'],
      isNotEmpty,
    );
    final restoredCache = MemoryScheduleStorage();
    final last = WorkoutSessionController(
      accountId: owner,
      dataSource: ServerpodDigiGymDataSource(
        api: after,
        detailedWorkoutsEnabled: true,
      ),
      storage: activity(after, cache: restoredCache),
    );
    await last.initialize();
    expect(last.recordedSets.first.weight, 20);
    expect(last.recordedSets.last.durationSeconds, 45);
    last.dispose();
    expect(await after.deleteWorkoutHistory([receipts.first.id!]), 1);
    await expectLater(
      after.completeWorkout(
        workoutName: plan.title,
        durationMinutes: 10,
        details: details,
      ),
      throwsA(anything),
    );
    expect(await after.getWorkoutHistory(), isEmpty);
  }, timeout: const Timeout(Duration(minutes: 4)));
}

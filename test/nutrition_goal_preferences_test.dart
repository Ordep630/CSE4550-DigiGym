import 'dart:async';
import 'dart:convert';

import 'package:digigym/services/nutrition_goal_preferences.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/memory_schedule_storage.dart';

const ownerA = '11111111-1111-4111-8111-111111111111';
const ownerB = '22222222-2222-4222-8222-222222222222';

void main() {
  test('custom goals reload and restore keeps suggestions dynamic', () async {
    final storage = MemoryScheduleStorage();
    final goals = NutritionGoalPreferences(accountId: ownerA, storage: storage);
    var changes = 0;
    goals.addListener(() => changes++);
    await goals.initialize();
    expect(goals.values.effectiveCalories(2075), 2075);
    expect(
      await goals.save(
        const NutritionGoalValues(
          calories: 2300,
          proteinGrams: 125.5,
          carbohydrateGrams: 260,
          fatGrams: 70,
        ),
      ),
      isTrue,
    );
    goals.dispose();
    final restored = NutritionGoalPreferences(
      accountId: ownerA,
      storage: storage,
    );
    await restored.initialize();
    expect(restored.values.calories, 2300);
    expect(restored.values.proteinGrams, 125.5);
    expect(restored.values.carbohydrateGrams, 260);
    expect(restored.values.fatGrams, 70);
    expect(await restored.restoreSuggestedGoals(), isTrue);
    restored.dispose();
    final defaults = NutritionGoalPreferences(
      accountId: ownerA,
      storage: storage,
    );
    await defaults.initialize();
    expect(defaults.values.calories, isNull);
    expect(defaults.values.effectiveCalories(2075), 2075);
    expect(defaults.values.effectiveCalories(2200), 2200);
    expect([
      defaults.values.proteinGrams,
      defaults.values.carbohydrateGrams,
      defaults.values.fatGrams,
    ], everyElement(isNull));
    expect(changes, greaterThan(1));
    defaults.dispose();
  });

  test(
    'optional macros persist independently as null rather than zero',
    () async {
      final storage = MemoryScheduleStorage();
      final goals = NutritionGoalPreferences(
        accountId: ownerA,
        storage: storage,
      );
      for (final value in [
        const NutritionGoalValues(proteinGrams: 80),
        const NutritionGoalValues(carbohydrateGrams: 120.25),
        const NutritionGoalValues(fatGrams: 45),
      ]) {
        expect(await goals.save(value), isTrue);
        final reloaded = NutritionGoalPreferences(
          accountId: ownerA,
          storage: storage,
        );
        await reloaded.initialize();
        expect(reloaded.values.toJson(), value.toJson());
        final json = jsonDecode(storage.values[goals.storageKey]!) as Map;
        expect(json['calories'], isNull);
        expect(
          [
            json['proteinGrams'],
            json['carbohydrateGrams'],
            json['fatGrams'],
          ].where((v) => v == null).length,
          2,
        );
        reloaded.dispose();
      }
      goals.dispose();
    },
  );

  test('invalid targets are rejected without touching saved values', () async {
    final storage = MemoryScheduleStorage();
    final goals = NutritionGoalPreferences(accountId: ownerA, storage: storage);
    await goals.save(const NutritionGoalValues(calories: 2100));
    final before = Map.of(storage.values);
    for (final value in [
      const NutritionGoalValues(calories: 0),
      const NutritionGoalValues(calories: -1),
      const NutritionGoalValues(calories: 9007199254740992),
      const NutritionGoalValues(proteinGrams: 0),
      const NutritionGoalValues(carbohydrateGrams: -10),
      const NutritionGoalValues(fatGrams: double.nan),
      const NutritionGoalValues(proteinGrams: double.infinity),
      const NutritionGoalValues(fatGrams: 1e30),
    ]) {
      await expectLater(goals.save(value), throwsArgumentError);
      expect(storage.values, before);
      expect(goals.values.calories, 2100);
    }
    goals.dispose();
  });

  test(
    'account UUIDs isolate saved goals across sign out and restart',
    () async {
      final storage = MemoryScheduleStorage();
      final a = NutritionGoalPreferences(accountId: ownerA, storage: storage);
      final b = NutritionGoalPreferences(accountId: ownerB, storage: storage);
      await a.save(const NutritionGoalValues(calories: 2200, fatGrams: 60));
      await b.initialize();
      expect(b.values.calories, isNull);
      expect(a.storageKey, isNot(b.storageKey));
      await b.save(const NutritionGoalValues(proteinGrams: 110));
      await b.restoreSuggestedGoals();
      a.dispose();
      b.dispose();
      final reloaded = NutritionGoalPreferences(
        accountId: ownerA,
        storage: storage,
      );
      await reloaded.initialize();
      expect(reloaded.values.calories, 2200);
      expect(reloaded.values.fatGrams, 60);
      expect(
        () => NutritionGoalPreferences(
          accountId: 'email@example.test',
          storage: storage,
        ),
        throwsArgumentError,
      );
      reloaded.dispose();
    },
  );

  test(
    'writes serialize and a restore cannot be overtaken by an older save',
    () async {
      final storage = MemoryScheduleStorage();
      final goals = NutritionGoalPreferences(
        accountId: ownerA,
        storage: storage,
      );
      await goals.initialize();
      final hold = Completer<void>();
      storage.writeWait = hold.future;
      final first = goals.save(const NutritionGoalValues(calories: 2500));
      final restore = goals.restoreSuggestedGoals();
      await Future<void>.delayed(Duration.zero);
      expect(storage.writes, 1);
      expect(goals.busy, isTrue);
      hold.complete();
      expect(await Future.wait([first, restore]), [true, true]);
      expect(goals.values.calories, isNull);
      expect(jsonDecode(storage.values[goals.storageKey]!)['calories'], isNull);
      goals.dispose();
    },
  );

  test(
    'failed reads, corrupt data and failed writes preserve saved preferences',
    () async {
      final storage = MemoryScheduleStorage();
      final goals = NutritionGoalPreferences(
        accountId: ownerA,
        storage: storage,
      );
      storage.values[goals.storageKey] = '{"version":1,"calories":-20}';
      await goals.initialize();
      expect(goals.ready, isFalse);
      expect(await goals.restoreSuggestedGoals(), isFalse);
      expect(storage.writes, 0);
      storage.values.remove(goals.storageKey);
      storage.readError = StateError('read');
      await goals.retryLoading();
      expect(goals.ready, isFalse);
      storage.readError = null;
      await goals.retryLoading();
      await goals.save(const NutritionGoalValues(calories: 2000));
      final before = Map.of(storage.values);
      storage.writeError = StateError('write');
      expect(await goals.restoreSuggestedGoals(), isFalse);
      expect(goals.values.calories, 2000);
      expect(storage.values, before);
      expect(goals.error, contains('unchanged'));
      storage.writeError = null;
      expect(await goals.restoreSuggestedGoals(), isTrue);
      goals.dispose();
    },
  );

  test(
    'disposed accounts ignore late loads, writes and queued operations',
    () async {
      final storage = MemoryScheduleStorage();
      final read = Completer<void>();
      storage.readWait = read.future;
      final a = NutritionGoalPreferences(accountId: ownerA, storage: storage);
      var notifications = 0;
      a.addListener(() => notifications++);
      final loading = a.initialize();
      a.dispose();
      read.complete();
      await loading;
      expect(notifications, 0);
      final b = NutritionGoalPreferences(accountId: ownerB, storage: storage);
      await b.initialize();
      final hold = Completer<void>();
      storage.writeWait = hold.future;
      final write = b.save(const NutritionGoalValues(calories: 1900));
      final queued = b.restoreSuggestedGoals();
      await Future<void>.delayed(Duration.zero);
      b.dispose();
      hold.complete();
      expect(await Future.wait([write, queued]), [false, false]);
      expect(b.values.calories, isNull);
      expect(storage.writes, 1);
      expect(storage.values.containsKey(a.storageKey), isFalse);
    },
  );
}

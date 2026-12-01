import 'dart:async';

import 'package:digigym/models/nutrition.dart';
import 'package:digigym/services/nutrition_controller.dart';
import 'package:digigym_backend_client/digigym_backend_client.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/memory_nutrition_source.dart';

FoodPortion testFood({double quantity = 1}) => FoodPortion(
  quantity: quantity,
  unit: 'serving',
  referenceQuantity: 1,
  referenceUnit: 'serving',
  referenceCalories: 201.33,
  referenceProtein: 10,
  referenceCarbs: 20,
  referenceFat: 5,
);

void main() {
  final now = DateTime(2026, 11, 20, 12);
  late MemoryNutritionSource source;
  late NutritionController controller;
  setUp(() {
    source = MemoryNutritionSource();
    controller = NutritionController(
      source: source,
      accountId: source.ownerId!,
      clock: () => now,
    );
  });
  tearDown(() => controller.dispose());
  Future<FoodEntry> save({DateTime? at}) => source.saveFood(
    name: 'Food',
    portion: testFood(),
    consumedAt: at ?? now,
    category: 'Lunch',
    requestId: 'test',
  );

  test(
    'unknown macro amounts stay distinguishable from confirmed zero',
    () async {
      await source.addFoodEntry('Legacy', 100, now);
      await save();
      await controller.initialize();
      expect(controller.totals!.calories, 301);
      expect(controller.totals!.protein.known, 10);
      expect(controller.totals!.protein.unknownEntries, 1);
      expect(controller.totals!.protein.label, '10 g + unknown');
      await controller.mutate(
        () => source.deleteFoodEntry(source.rows.first.id!),
        food: true,
      );
      expect(controller.totals!.calories, 201);
      expect(controller.totals!.protein.unknownEntries, 0);
    },
  );
  test('rapid date changes ignore an older response', () async {
    await save();
    final delayed = Completer<List<FoodEntry>>();
    source.nextRead = delayed;
    final first = controller.loadDay(DateTime(2026, 11, 19));
    await controller.loadDay(now);
    delayed.complete([]);
    await first;
    expect(controller.date, DateTime(2026, 11, 20));
    expect(controller.totals!.calories, 201);
  });
  test('mutation guard rejects duplicate taps and failed writes keep persisted totals', () async {
    await controller.initialize();
    source.writeGate = Completer<void>();
    final first = controller.mutate(() => save(), food: true);
    expect(await controller.mutate(() => save(), food: true), isNull);
    source.writeGate!.complete();
    await first;
    expect(source.writes, 1);
    expect(controller.totals!.calories, 201);
    source.failWrites = true;
    await expectLater(
      controller.mutate(() => save(), food: true),
      throwsStateError,
    );
    expect(controller.totals!.calories, 201);
    expect(controller.busy, isFalse);
  });
  test('historical diary changes do not replace Home today totals', () async {
    final previous = DateTime(2026, 11, 19, 12);
    await source.addFoodEntry('Yesterday', 100, previous);
    await save();
    await controller.initialize();
    await controller.loadDay(previous);
    expect(controller.totals!.calories, 100);
    expect(controller.todayTotals!.calories, 201);
    await controller.mutate(
      () => source.addFoodEntry('Today', 50, now),
      food: true,
    );
    expect(controller.totals!.calories, 100);
    expect(controller.todayTotals!.calories, 251);
  });
  test(
    'resume refreshes the selected calendar day and Home separately',
    () async {
      final previous = DateTime(2026, 11, 19, 12);
      await source.addFoodEntry('Yesterday', 100, previous);
      await save();
      await controller.initialize();
      await controller.loadDay(previous);
      await source.addFoodEntry('Another yesterday', 50, previous);
      await source.addFoodEntry('Another today', 25, now);
      await controller.refreshToday();
      expect(controller.date, DateTime(2026, 11, 19));
      expect(controller.totals!.calories, 150);
      expect(controller.todayTotals!.calories, 226);
    },
  );
  test(
    'account switching hides cached nutrition and ignores stale responses',
    () async {
      await save();
      await source.createPlan('Private');
      await controller.initialize();
      final pending = Completer<List<FoodEntry>>();
      source.nextRead = pending;
      final request = controller.loadDay(now);
      source.ownerId = '00000000-0000-4000-8000-000000000121';
      expect(controller.entries, isEmpty);
      expect(controller.plans, isEmpty);
      expect(controller.todayTotals, isNull);
      pending.complete([]);
      await request;
      final next = NutritionController(
        source: source,
        accountId: source.ownerId!,
        clock: () => now,
      );
      await next.initialize();
      expect(next.entries, isEmpty);
      expect(next.plans, isEmpty);
      next.dispose();
    },
  );
  test(
    'a read failure is unavailable nutrition rather than invented zero',
    () async {
      source.failReads = true;
      await controller.initialize();
      expect(controller.error, isNotNull);
      expect(controller.totals, isNull);
    },
  );
  test(
    'refresh after saving preserves list extent without showing stale totals',
    () async {
      await save();
      await controller.initialize();
      final before = controller.entries;
      final pending = Completer<List<FoodEntry>>();
      source.nextRead = pending;
      final saving = controller.mutate(() => save(), food: true);
      await Future<void>.delayed(Duration.zero);
      expect(controller.entries.length, before.length);
      expect(controller.totals, isNull);
      pending.complete(List.of(source.rows));
      await saving;
      expect(controller.entries, hasLength(2));
      expect(controller.totals!.calories, 402);
    },
  );
  test(
    'planned nutrition uses portions and never counts a plan as consumption',
    () async {
      final plan = await source.createPlan('Plan');
      await source.savePlanItem(
        planId: plan.id!,
        day: 1,
        category: 'Lunch',
        name: 'Food',
        portion: testFood(quantity: 1.5),
      );
      await controller.initialize();
      await controller.loadItems(plan.id!);
      expect(
        DailyNutrition.planned(controller.itemsFor(plan.id!)).calories,
        302,
      );
      expect(controller.totals!.calories, 0);
    },
  );
}

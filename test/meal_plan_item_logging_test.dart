import 'dart:async';
import 'dart:convert';

import 'package:digigym/client.dart' as app;
import 'package:digigym/services/nutrition_controller.dart';
import 'package:digigym/services/nutrition_workspace_data_source.dart';
import 'package:digigym/services/serverpod_digigym_data_source.dart';
import 'package:digigym_backend_client/digigym_backend_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:serverpod_auth_idp_client/serverpod_auth_idp_client.dart'
    show AuthSuccess, ClientAuthSuccessStorage;
import 'package:serverpod_auth_idp_flutter/serverpod_auth_idp_flutter.dart'
    show FlutterAuthSessionManager, FlutterAuthSessionManagerExtension;

import 'support/memory_nutrition_source.dart';

const account = '00000000-0000-4000-8000-000000000120';
const otherAccount = '00000000-0000-4000-8000-000000000121';

FoodPortion portion({double quantity = 1.5}) => FoodPortion(
  quantity: quantity,
  unit: 'serving',
  referenceQuantity: 1,
  referenceUnit: 'serving',
  referenceCalories: 200,
  referenceProtein: null,
  referenceCarbs: 0,
  referenceFat: 5,
  sourceType: 'recipe',
  sourceId: 'test-meal',
);

class _MemorySession implements ClientAuthSuccessStorage {
  AuthSuccess? value;
  @override
  Future<AuthSuccess?> get() async => value;
  @override
  Future<void> set(AuthSuccess? data) async => value = data;
}

/// Replaces only the generated client's transport; no sockets or services.
class _EndpointClient extends Client {
  final FoodEntry entry;
  final requests =
      <({String endpoint, String method, Map<String, dynamic> args})>[];
  bool fail = false;

  _EndpointClient(this.entry) : super('http://meal-log.invalid/');

  @override
  Future<T> callServerEndpoint<T>(
    String endpoint,
    String method,
    Map<String, dynamic> args, {
    bool authenticated = true,
  }) async {
    requests.add((endpoint: endpoint, method: method, args: args));
    if (fail) throw StateError('Synthetic endpoint failure.');
    return entry as T;
  }
}

/// Models the backend's per-owner request-ID uniqueness and payload check.
class _SnapshotSource extends MemoryNutritionSource {
  final receipts = <String, FoodEntry>{};
  final saveRequests = <String>[];

  Future<FoodEntry> persist({
    required String name,
    required FoodPortion portion,
    required DateTime consumedAt,
    required String category,
    required String requestId,
  }) async {
    final key = '$ownerId:$requestId';
    final previous = receipts[key];
    if (previous != null) {
      if (previous.name != name ||
          previous.consumedAt != consumedAt ||
          previous.mealCategory != category ||
          jsonEncode(previous.portion!.toJson()) !=
              jsonEncode(portion.toJson())) {
        throw ArgumentError('Request was used for another entry.');
      }
      return previous;
    }
    final entry = await super.saveFood(
      name: name,
      portion: portion,
      consumedAt: consumedAt,
      category: category,
      requestId: requestId,
    );
    receipts[key] = entry;
    return entry;
  }

  @override
  Future<FoodEntry> saveFood({
    int? id,
    required String name,
    required FoodPortion portion,
    required DateTime consumedAt,
    required String category,
    required String requestId,
  }) {
    expect(id, isNull);
    saveRequests.add(requestId);
    return persist(
      name: name,
      portion: portion,
      consumedAt: consumedAt,
      category: category,
      requestId: requestId,
    );
  }
}

class _PlanSource extends _SnapshotSource
    implements MealPlanItemLoggingDataSource {
  final logRequests = <({int id, DateTime at, String request})>[];
  bool loseResponse = false;
  Completer<void>? responseGate;
  Completer<void>? readGate;

  @override
  Future<List<MealPlanItem>> planItems(int id) async {
    await readGate?.future;
    return super.planItems(id);
  }

  @override
  Future<FoodEntry> logPlanItem(int id, DateTime at, String request) async {
    logRequests.add((id: id, at: at, request: request));
    final plans = await listPlans();
    MealPlanItem? item;
    for (final plan in plans) {
      item = (await super.planItems(plan.id!))
          .where((row) => row.id == id)
          .firstOrNull;
      if (item != null) break;
    }
    if (item == null) throw StateError('Planned meal unavailable.');
    final entry = await persist(
      name: item.name,
      portion: item.portion.copyWith(sourceType: 'plan', sourceId: '$id'),
      consumedAt: at,
      category: item.mealCategory,
      requestId: request,
    );
    await responseGate?.future;
    if (loseResponse) {
      loseResponse = false;
      throw StateError('Response lost after persistence.');
    }
    return entry;
  }
}

void main() {
  final now = DateTime(2026, 11, 25, 15);

  group('scheduled meal logging', () {
    late _PlanSource source;
    late NutritionController data;
    late MealPlanItem item;

    setUp(() async {
      source = _PlanSource();
      final plan = await source.createPlan('My plan');
      item = await source.savePlanItem(
        planId: plan.id!,
        day: now.weekday,
        category: 'Lunch',
        name: 'Planned lunch',
        portion: portion(),
      );
      data = NutritionController(
        source: source,
        accountId: account,
        clock: () => now,
      );
      await data.initialize();
      await data.loadItems(item.planId);
    });
    tearDown(() => data.dispose());

    test(
      'full saved portion uses only logItem and refreshes diary and Home',
      () async {
        await data.logScheduledMeal(item, data.date, 1.5);
        expect(source.logRequests, hasLength(1));
        expect(source.saveRequests, isEmpty);
        expect(source.rows, hasLength(1));
        final entry = source.rows.single;
        expect(entry.portion!.sourceType, 'plan');
        expect(entry.portion!.sourceId, '${item.id}');
        expect(entry.portion!.quantity, 1.5);
        expect(entry.proteinGrams, isNull);
        expect(entry.carbohydrateGrams, 0);
        expect(entry.fatGrams, 7.5);
        expect(entry.mealCategory, 'Lunch');
        expect(data.totals!.calories, 300);
        expect(data.todayTotals!.calories, 300);
        expect(data.loggedMeal(item)!.id, entry.id);
        await data.logScheduledMeal(item, data.date, 1.5);
        expect(source.logRequests, hasLength(1));
        expect(source.rows, hasLength(1));
      },
    );

    test(
      'historical local date is passed unchanged without altering Home intake',
      () async {
        final selected = DateTime(2026, 11, 18);
        await data.loadDay(selected);
        await data.logScheduledMeal(item, data.date, 1.5);
        expect(source.logRequests.single.at, DateTime(2026, 11, 18, 12));
        expect(nutritionLocalDate(source.rows.single.consumedAt), selected);
        expect(data.totals!.calories, 300);
        expect(data.todayTotals!.calories, 0);
      },
    );

    test(
      'built-in items and serving overrides use only snapshot saveFood',
      () async {
        final builtIn = item.copyWith(id: -1, planId: 0);
        await data.logScheduledMeal(builtIn, data.date, 1.5);
        await data.logScheduledMeal(item, data.date, 2);
        expect(source.logRequests, isEmpty);
        expect(source.saveRequests, hasLength(2));
        expect(source.rows.map((e) => e.calories), [300, 400]);
        expect(source.rows.last.portion!.sourceType, 'scheduled');
        expect(source.rows.last.portion!.sourceId, data.scheduledSource(item));
      },
    );

    test(
      'missing or unverified persisted IDs keep the snapshot path',
      () async {
        await data.logScheduledMeal(item.copyWith(id: 999), data.date, 1.5);
        await data.logScheduledMeal(item.copyWith(id: null), data.date, 1.5);
        expect(source.logRequests, isEmpty);
        expect(source.saveRequests, hasLength(2));
      },
    );

    test(
      'changed stored portion falls back before any endpoint write',
      () async {
        await source.savePlanItem(
          id: item.id,
          planId: item.planId,
          day: item.dayOfWeek,
          category: item.mealCategory,
          name: item.name,
          portion: portion(quantity: 2),
        );
        await data.logScheduledMeal(item, data.date, 1.5);
        expect(source.logRequests, isEmpty);
        expect(source.saveRequests, hasLength(1));
        expect(source.rows.single.calories, 300);
        expect(source.rows.single.portion!.quantity, 1.5);
      },
    );

    test('lost endpoint response retries same request without a fallback or duplicate', () async {
      source.loseResponse = true;
      await expectLater(
        data.logScheduledMeal(item, data.date, 1.5),
        throwsStateError,
      );
      expect(source.rows, hasLength(1));
      expect(data.totals!.calories, 0);
      expect(source.saveRequests, isEmpty);
      await data.logScheduledMeal(item, data.date, 1.5);
      expect(source.logRequests, hasLength(2));
      expect(source.logRequests.first.request, source.logRequests.last.request);
      expect(source.rows, hasLength(1));
      expect(source.writes, 1);
      expect(data.totals!.calories, 300);
    });

    test(
      'endpoint failure never falls back and leaves totals unchanged',
      () async {
        source.failWrites = true;
        await expectLater(
          data.logScheduledMeal(item, data.date, 1.5),
          throwsStateError,
        );
        expect(source.rows, isEmpty);
        expect(source.saveRequests, isEmpty);
        expect(data.totals!.calories, 0);
        expect(data.busy, isFalse);
        source.failWrites = false;
        await data.logScheduledMeal(item, data.date, 1.5);
        expect(
          source.logRequests.first.request,
          source.logRequests.last.request,
        );
        expect(source.rows, hasLength(1));
      },
    );

    test(
      'changed plan on an ambiguous retry refuses a second write path',
      () async {
        source.loseResponse = true;
        await expectLater(
          data.logScheduledMeal(item, data.date, 1.5),
          throwsStateError,
        );
        await source.savePlanItem(
          id: item.id,
          planId: item.planId,
          day: item.dayOfWeek,
          category: item.mealCategory,
          name: item.name,
          portion: portion(quantity: 2),
        );
        await expectLater(
          data.logScheduledMeal(item, data.date, 1.5),
          throwsStateError,
        );
        expect(source.logRequests, hasLength(1));
        expect(source.saveRequests, isEmpty);
        expect(source.rows, hasLength(1));
      },
    );

    test(
      'a failed serving override stays on its original write path',
      () async {
        source.failWrites = true;
        await expectLater(
          data.logScheduledMeal(item, data.date, 2),
          throwsStateError,
        );
        source.failWrites = false;
        final changed = await source.savePlanItem(
          id: item.id,
          planId: item.planId,
          day: item.dayOfWeek,
          category: item.mealCategory,
          name: item.name,
          portion: portion(quantity: 2),
        );
        await data.loadItems(item.planId);
        await data.logScheduledMeal(changed, data.date, 2);
        expect(source.logRequests, isEmpty);
        expect(source.saveRequests.toSet(), hasLength(1));
        expect(source.rows, hasLength(1));
        expect(source.rows.single.calories, 400);
      },
    );

    test('concurrent taps and explicit additional-serving retries remain idempotent', () async {
      source.writeGate = Completer<void>();
      final first = data.logScheduledMeal(item, data.date, 1.5);
      expect(await data.logScheduledMeal(item, data.date, 1.5), isNull);
      source.writeGate!.complete();
      await first;
      for (var n = 0; n < 2; n++) {
        await data.logScheduledMeal(
          item,
          data.date,
          1.5,
          another: true,
          additionalRequestId: 'additional-serving',
        );
      }
      expect(source.rows, hasLength(2));
      expect(source.writes, 2);
      expect(source.logRequests.map((r) => r.request).toSet(), hasLength(2));
      expect(source.saveRequests, isEmpty);
      expect(data.totals!.calories, 600);
    });

    test(
      'account change during verification prevents both write paths',
      () async {
        source.readGate = Completer<void>();
        final pending = data.logScheduledMeal(item, data.date, 1.5);
        final failure = expectLater(pending, throwsStateError);
        source.ownerId = otherAccount;
        source.readGate!.complete();
        await failure;
        expect(source.logRequests, isEmpty);
        expect(source.saveRequests, isEmpty);
        expect(source.receipts, isEmpty);
        expect(data.entries, isEmpty);
      },
    );

    test(
      'late response after account switch cannot populate another account',
      () async {
        source.responseGate = Completer<void>();
        final pending = data.logScheduledMeal(item, data.date, 1.5);
        final failure = expectLater(pending, throwsStateError);
        while (source.receipts.isEmpty) {
          await Future<void>.delayed(Duration.zero);
        }
        source.ownerId = otherAccount;
        source.responseGate!.complete();
        await failure;
        expect(source.rows, isEmpty);
        expect(source.receipts.values.single.authUserId.toString(), account);
        expect(data.entries, isEmpty);
        expect(data.totals, isNull);
        expect(source.saveRequests, isEmpty);
      },
    );

    test(
      'invalid quantities and stale dates never reach either write path',
      () async {
        for (final invalid in [
          -1.0,
          0.0,
          double.nan,
          double.infinity,
          1000001.0,
        ]) {
          await expectLater(
            data.logScheduledMeal(item, data.date, invalid),
            throwsArgumentError,
          );
        }
        final previous = data.date;
        await data.loadDay(previous.add(const Duration(days: 1)));
        await expectLater(
          data.logScheduledMeal(item, previous, 1.5),
          throwsStateError,
        );
        await expectLater(
          data.logScheduledMeal(item, data.date, 1.5),
          throwsStateError,
        );
        expect(source.logRequests, isEmpty);
        expect(source.saveRequests, isEmpty);
      },
    );
  });

  test(
    'a source without endpoint capability retains saved-plan logging',
    () async {
      final source = _SnapshotSource();
      final plan = await source.createPlan('Local adapter');
      final item = await source.savePlanItem(
        planId: plan.id!,
        day: now.weekday,
        category: 'Lunch',
        name: 'Lunch',
        portion: portion(),
      );
      final data = NutritionController(
        source: source,
        accountId: account,
        clock: () => now,
      );
      addTearDown(data.dispose);
      await data.initialize();
      await data.loadItems(plan.id!);
      await data.logScheduledMeal(item, data.date, 1.5);
      expect(source.saveRequests, hasLength(1));
      expect(source.rows, hasLength(1));
      expect(data.totals!.calories, 300);
    },
  );

  group('authenticated API adapter with mocked generated transport', () {
    const source = ServerpodDigiGymDataSource();
    final at = DateTime(2026, 11, 18, 12);
    final entry = FoodEntry(
      id: 23,
      authUserId: UuidValue.fromString(account),
      name: 'Lunch',
      calories: 300,
      consumedAt: at.toUtc(),
      mealCategory: 'Lunch',
      portion: portion().copyWith(sourceType: 'plan', sourceId: '7'),
      requestId: 'same-request',
      carbohydrateGrams: 0,
      fatGrams: 7.5,
    );
    late _EndpointClient transport;
    setUpAll(() {
      transport = _EndpointClient(entry);
      app.client = transport;
      app.client.authSessionManager = FlutterAuthSessionManager(
        storage: _MemorySession(),
      );
    });
    setUp(() async {
      await app.client.auth.updateSignedInUser(
        AuthSuccess(
          authStrategy: 'session',
          token: 'synthetic-meal-log-only',
          authUserId: UuidValue.fromString(account),
          scopeNames: {'user'},
        ),
      );
      transport.requests.clear();
      transport.fail = false;
    });
    tearDownAll(() => app.client.close());

    test(
      'forwards the exact generated logItem contract and preserves result',
      () async {
        final result = await source.logPlanItem(7, at, 'same-request');
        final request = transport.requests.single;
        expect(request.endpoint, 'mealPlan');
        expect(request.method, 'logItem');
        expect(request.args, {
          'itemId': 7,
          'consumedAt': at,
          'requestId': 'same-request',
        });
        expect(result, same(entry));
        expect(result.proteinGrams, isNull);
      },
    );

    test('signed-out logging sends no request', () async {
      await app.client.auth.updateSignedInUser(null);
      expect(() => source.logPlanItem(7, at, 'same-request'), throwsStateError);
      expect(transport.requests, isEmpty);
    });

    test('endpoint errors propagate without a foodEntry request', () async {
      transport.fail = true;
      await expectLater(
        source.logPlanItem(7, at, 'same-request'),
        throwsStateError,
      );
      expect(transport.requests, hasLength(1));
      expect(transport.requests.single.endpoint, 'mealPlan');
      expect(transport.requests.single.method, 'logItem');
    });
  });
}

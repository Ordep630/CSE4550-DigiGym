import 'dart:async';
import 'dart:convert';

import 'package:digigym/models/user_profile.dart';
import 'package:digigym/screens/nutrition_workspace.dart';
import 'package:digigym/services/local_meal_plan_preference.dart';
import 'package:digigym/services/meal_recommendation_service.dart';
import 'package:digigym/services/nutrition_controller.dart';
import 'package:digigym/widgets/duo_layout.dart';
import 'package:digigym_backend_client/digigym_backend_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'account_document_storage_test.dart' as documents;
import 'support/memory_nutrition_source.dart';
import 'support/memory_schedule_storage.dart';
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

class Source extends MemoryNutritionSource {
  int planReads = 0;
  bool failPlans = false;
  Completer<List<MealPlan>>? nextPlans;
  Completer<List<MealPlanItem>>? nextItems;
  bool failItems = false;
  @override
  Future<List<MealPlanItem>> planItems(int id) async {
    final gate = nextItems;
    nextItems = null;
    if (gate != null) return gate.future;
    if (failItems) throw StateError('Offline');
    return super.planItems(id);
  }

  @override
  Future<List<MealPlan>> listPlans() async {
    planReads++;
    final gate = nextPlans;
    nextPlans = null;
    if (gate != null) return gate.future;
    if (failPlans) throw StateError('Offline');
    return super.listPlans();
  }
}

class Fixture {
  final source = Source();
  final cache = MemoryScheduleStorage();
  late final data = NutritionController(
    source: source,
    accountId: source.ownerId!,
    mealPlanPreferenceStorage: cache,
  );
  Future<void> initialize() async {
    await source.createPlan('Keep this plan');
    await source.createPlan('Deleted elsewhere');
    await data.initialize();
  }

  void dispose() => data.dispose();
}

Finder key(String value) => find.byKey(ValueKey(value));
Future<void> tap(WidgetTester t, Finder target) async {
  await t.ensureVisible(target);
  await t.pumpAndSettle();
  await t.tap(target);
  await t.pumpAndSettle();
}

Future<void> mount(
  WidgetTester t,
  Fixture f, {
  TargetPlatform platform = TargetPlatform.android,
  DuoPose? pose,
}) async {
  t.view.devicePixelRatio = 1;
  final size = switch (pose) {
    DuoPose.expandedLandscape => const Size(1200, 800),
    DuoPose.expandedPortrait => const Size(900, 1200),
    _ => const Size(430, 930),
  };
  t.view.physicalSize = size;
  addTearDown(t.view.resetDevicePixelRatio);
  addTearDown(t.view.resetPhysicalSize);
  final user = UserProfile(
    accountId: f.source.ownerId,
    name: 'Test',
    email: 'test@example.test',
    fitnessGoal: 'Build Muscle',
  );
  await t.pumpWidget(
    MaterialApp(
      theme: ThemeData(platform: platform),
      builder: (context, child) => pose == null
          ? child!
          : DuoLayout(
              pose: pose,
              expandedLandscape: pose == DuoPose.expandedLandscape,
              sideNavigation: pose == DuoPose.expandedLandscape,
              navigationRegions: DuoNavigationRegions(
                size: size,
                safeArea: EdgeInsets.zero,
                edge: DuoNavigationEdge.right,
                display: pose == DuoPose.closedPortrait
                    ? DuoDisplay.outer
                    : DuoDisplay.inner,
                occlusions: const [],
              ),
              child: child!,
            ),
      home: NutritionWorkspace(
        user: user,
        controller: f.data,
        recommendations: const MealRecommendationService().recommend(user),
      ),
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  setUpAll(loadWorkoutVisualFonts);

  test('authoritative list removes remote deletion and adds new plan without recreating it', () async {
    final f = Fixture();
    addTearDown(f.dispose);
    await f.initialize();
    final deleted = f.source.savedPlans.last.id!;
    await f.data.loadItems(deleted);
    await f.source.deletePlan(deleted);
    final added = await f.source.createPlan('Created elsewhere');
    final cacheBefore = Map.of(f.cache.values);
    expect(await f.data.refreshMealPlans(), isTrue);
    expect(f.data.plans.map((p) => p.id), f.source.savedPlans.map((p) => p.id));
    expect(f.data.plans.any((p) => p.id == deleted), isFalse);
    expect(f.data.plans.any((p) => p.id == added.id), isTrue);
    expect(f.data.itemsFor(deleted), isEmpty);
    expect(f.cache.values, cacheBefore);
    expect(f.source.savedPlans.length, 2);
  });

  test('remote item edits refresh an already-cached meal schedule', () async {
    final f = Fixture();
    addTearDown(f.dispose);
    await f.initialize();
    final plan = f.source.savedPlans.first.id!;
    final portion = FoodPortion(
      quantity: 1,
      unit: 'serving',
      referenceQuantity: 1,
      referenceUnit: 'serving',
      referenceCalories: 100,
    );
    final original = await f.source.savePlanItem(
      planId: plan,
      day: 1,
      category: 'Lunch',
      name: 'Original meal',
      portion: portion,
    );
    await f.data.loadItems(plan);
    await f.source.savePlanItem(
      id: original.id,
      planId: plan,
      day: 1,
      category: 'Lunch',
      name: 'Updated remotely',
      portion: portion.copyWith(quantity: 2),
    );
    expect(await f.data.refreshMealPlans(), isTrue);
    expect(f.data.itemsFor(plan).single.name, 'Updated remotely');
    expect(f.data.itemsFor(plan).single.portion.quantity, 2);
    await f.source.deletePlanItem(original.id!);
    expect(await f.data.refreshMealPlans(), isTrue);
    expect(f.data.itemsFor(plan), isEmpty);
    await f.source.savePlanItem(
      planId: plan,
      day: 2,
      category: 'Dinner',
      name: 'Added remotely',
      portion: portion,
    );
    expect(await f.data.refreshMealPlans(), isTrue);
    expect(f.data.itemsFor(plan).single.name, 'Added remotely');
    final cached = f.data.itemsFor(plan);
    var changes = 0;
    f.data.addListener(() => changes++);
    expect(await f.data.refreshMealPlans(), isTrue);
    expect(f.data.itemsFor(plan), cached);
    expect(changes, 0);
  });

  test('failed or foreign schedule refresh preserves cached meals', () async {
    final f = Fixture();
    addTearDown(f.dispose);
    await f.initialize();
    final plan = f.source.savedPlans.first.id!;
    final item = await f.source.savePlanItem(
      planId: plan,
      day: 1,
      category: 'Lunch',
      name: 'Keep this meal',
      portion: FoodPortion(
        quantity: 1,
        unit: 'serving',
        referenceQuantity: 1,
        referenceUnit: 'serving',
        referenceCalories: 100,
      ),
    );
    await f.data.loadItems(plan);
    final cached = f.data.itemsFor(plan);
    f.source.failItems = true;
    expect(await f.data.refreshMealPlans(), isFalse);
    expect(f.data.itemsFor(plan), cached);
    f.source.failItems = false;
    f.source.nextItems = Completer<List<MealPlanItem>>()
      ..complete([item.copyWith(planId: plan + 100)]);
    expect(await f.data.refreshMealPlans(), isFalse);
    expect(f.data.itemsFor(plan), cached);
    expect(await f.data.refreshMealPlans(), isTrue);
    expect(f.data.libraryError, isNull);
  });

  test('late schedule response cannot undo a newer local meal save', () async {
    final f = Fixture();
    addTearDown(f.dispose);
    await f.initialize();
    final plan = f.source.savedPlans.first.id!;
    final portion = FoodPortion(
      quantity: 1,
      unit: 'serving',
      referenceQuantity: 1,
      referenceUnit: 'serving',
      referenceCalories: 100,
    );
    final item = await f.source.savePlanItem(
      planId: plan,
      day: 1,
      category: 'Lunch',
      name: 'Original meal',
      portion: portion,
    );
    await f.data.loadItems(plan);
    final old = List<MealPlanItem>.of(f.data.itemsFor(plan));
    final gate = Completer<List<MealPlanItem>>();
    f.source.nextItems = gate;
    final refresh = f.data.refreshMealPlans();
    await Future<void>.delayed(Duration.zero);
    expect(f.source.nextItems, isNull);
    await f.data.mutate(
      () => f.source.savePlanItem(
        id: item.id,
        planId: plan,
        day: 1,
        category: 'Lunch',
        name: 'New local meal',
        portion: portion,
      ),
      planId: plan,
    );
    gate.complete(old);
    expect(await refresh, isFalse);
    expect(f.data.itemsFor(plan).single.name, 'New local meal');
  });

  test(
    'local create rename and delete still refresh the authoritative list',
    () async {
      final f = Fixture();
      addTearDown(f.dispose);
      await f.initialize();
      final plan = await f.data.mutate(() => f.source.createPlan('Local plan'));
      expect(f.data.plans.any((p) => p.id == plan!.id), isTrue);
      await f.data.mutate(
        () => f.source.renamePlan(plan!.id!, 'Renamed locally'),
      );
      expect(
        f.data.plans.singleWhere((p) => p.id == plan!.id).name,
        'Renamed locally',
      );
      await f.data.mutate(() => f.source.deletePlan(plan!.id!));
      expect(f.data.plans.any((p) => p.id == plan!.id), isFalse);
    },
  );

  test(
    'unchanged plans retain list identity and do not notify/reset content',
    () async {
      final f = Fixture();
      addTearDown(f.dispose);
      await f.initialize();
      final before = f.data.plans;
      var changes = 0;
      f.data.addListener(() => changes++);
      expect(await f.data.refreshMealPlans(), isTrue);
      expect(identical(f.data.plans, before), isTrue);
      expect(changes, 0);
    },
  );

  test(
    'offline refresh retains last plans and recovers without local data loss',
    () async {
      final f = Fixture();
      addTearDown(f.dispose);
      await f.initialize();
      final before = f.data.plans;
      f.source.failPlans = true;
      expect(await f.data.refreshMealPlans(), isFalse);
      expect(identical(f.data.plans, before), isTrue);
      expect(f.data.libraryError, contains('kept'));
      f.source.failPlans = false;
      expect(await f.data.refreshMealPlans(), isTrue);
      expect(f.data.libraryError, isNull);
      f.data.libraryError = 'Saved-food history could not load';
      expect(await f.data.refreshMealPlans(), isTrue);
      expect(f.data.libraryError, 'Saved-food history could not load');
    },
  );

  test('overlapping requests coalesce and an older response cannot undo a local save', () async {
    final f = Fixture();
    addTearDown(f.dispose);
    await f.initialize();
    final old = List<MealPlan>.of(f.source.savedPlans);
    final gate = Completer<List<MealPlan>>();
    f.source.nextPlans = gate;
    final reads = f.source.planReads;
    final first = f.data.refreshMealPlans();
    final second = f.data.refreshMealPlans();
    expect(identical(first, second), isTrue);
    expect(f.source.planReads, reads + 1);
    final added = await f.data.mutate(() => f.source.createPlan('Local save'));
    gate.complete(old);
    expect(await first, isFalse);
    expect(f.data.plans.any((p) => p.id == added!.id), isTrue);
  });

  test('in-flight mutation is preserved and refresh does not start another request', () async {
    final f = Fixture();
    addTearDown(f.dispose);
    await f.initialize();
    final gate = Completer<void>();
    final mutation = f.data.mutate(() async {
      await gate.future;
      return true;
    });
    final reads = f.source.planReads;
    expect(await f.data.refreshMealPlans(), isFalse);
    expect(f.source.planReads, reads);
    expect(f.data.busy, isTrue);
    gate.complete();
    await mutation;
  });

  test('account switch and unexpected foreign rows cannot replace the account cache', () async {
    final f = Fixture();
    addTearDown(f.dispose);
    await f.initialize();
    final before = f.data.plans;
    final owner = f.source.ownerId;
    final gate = Completer<List<MealPlan>>();
    f.source.nextPlans = gate;
    final request = f.data.refreshMealPlans();
    f.source.ownerId = '22222222-2222-4222-8222-222222222222';
    gate.complete(before);
    expect(await request, isFalse);
    expect(f.data.plans, isEmpty);
    f.source.ownerId = owner;
    expect(identical(f.data.plans, before), isTrue);
    final foreign = before.first.copyWith(
      authUserId: UuidValue.fromString('22222222-2222-4222-8222-222222222222'),
    );
    f.source.nextPlans = Completer<List<MealPlan>>()..complete([foreign]);
    expect(await f.data.refreshMealPlans(), isFalse);
    expect(identical(f.data.plans, before), isTrue);
  });

  for (final conflict in [false, true]) {
    test(
      'active selection refresh respects account-document revisions and pending conflict=$conflict',
      () async {
        final source = Source()..ownerId = documents.owner;
        final plan = await source.createPlan('Server plan');
        final cache = MemoryScheduleStorage();
        final remote = documents.MemoryRemote();
        final storage = documents.bridge(remote, cache);
        final data = NutritionController(
          source: source,
          accountId: documents.owner,
          mealPlanPreferenceStorage: storage,
        );
        addTearDown(data.dispose);
        await data.initialize();
        final activeKey = LocalMealPlanPreference(
          accountId: documents.owner,
          storage: cache,
        ).storageKey;
        cache.values[activeKey] = '0';
        cache.values['$activeKey.server.v1.meal-active'] = '1';
        void server(int revision, String payload) =>
            remote.docs['${documents.owner}:meal-active'] = AccountDocument(
              authUserId: UuidValue.fromString(documents.owner),
              namespace: 'meal-active',
              payload: payload,
              revision: revision,
              updatedAt: DateTime.utc(2026, 12, 3),
            );
        server(1, '0');
        await data.mealPlanPreference.initialize();
        server(2, '${plan.id}');
        final pendingKey = '$activeKey.pending.v1.meal-active';
        final pending = jsonEncode({
          'account': documents.owner,
          'namespace': 'meal-active',
          'payload': '0',
          'revision': 1,
          'operation': 'original-operation',
        });
        if (conflict) cache.values[pendingKey] = pending;
        cache.values['unrelated-pending'] = 'Keep this';
        expect(await data.refreshMealPlans(), isTrue);
        expect(remote.writes, 0);
        expect(cache.values['unrelated-pending'], 'Keep this');
        if (conflict) {
          expect(cache.values[pendingKey], pending);
          expect(cache.values[activeKey], '0');
          expect(data.mealPlanPreference.ready, isFalse);
          expect(data.mealPlanPreference.error, contains('Both versions'));
        } else {
          expect(data.mealPlanPreference.planId, plan.id);
          expect(cache.values['$activeKey.server.v1.meal-active'], '2');
        }
      },
    );
  }

  testWidgets(
    'Android tab entry removes deleted plans; foreground discovers new plans without resetting list',
    (t) async {
      final f = Fixture();
      addTearDown(f.dispose);
      await f.initialize();
      await mount(t, f);
      final deleted = f.source.savedPlans.last.id!;
      await f.source.deletePlan(deleted);
      await tap(t, find.text('My Plans'));
      expect(f.data.plans.any((p) => p.id == deleted), isFalse);
      expect(key('meal-plan-select-$deleted'), findsNothing);
      final list = find.byKey(
        PageStorageKey('nutrition-plans-${f.data.accountId}'),
      );
      final element = list.evaluate().single;
      final added = await f.source.createPlan('Created elsewhere');
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pumpAndSettle();
      expect(f.data.plans.any((p) => p.id == added.id), isTrue);
      expect(list.evaluate().single, same(element));
      final reads = f.source.planReads;
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pumpAndSettle();
      expect(f.source.planReads, reads + 1);
      expect(list.evaluate().single, same(element));
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'foreground while editing defers refresh and keeps unsaved text until Cancel',
    (t) async {
      final f = Fixture();
      addTearDown(f.dispose);
      await f.initialize();
      await mount(t, f);
      await tap(t, find.text('My Plans'));
      await tap(t, key('create-meal-plan'));
      await t.enterText(key('meal-plan-name'), 'Unsaved local plan');
      final deleted = f.source.savedPlans.last.id!;
      await f.source.deletePlan(deleted);
      final reads = f.source.planReads;
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pumpAndSettle();
      expect(f.source.planReads, reads);
      expect(find.text('Unsaved local plan'), findsOneWidget);
      expect(f.data.plans.any((p) => p.id == deleted), isTrue);
      await tap(t, find.text('Cancel'));
      expect(f.data.plans.any((p) => p.id == deleted), isFalse);
      expect(
        f.source.savedPlans.any((p) => p.name == 'Unsaved local plan'),
        isFalse,
      );
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );

  for (final pose in [
    DuoPose.closedPortrait,
    DuoPose.expandedPortrait,
    DuoPose.expandedLandscape,
  ]) {
    testWidgets('Duo meal plans refresh on tab entry and foreground $pose', (
      t,
    ) async {
      final f = Fixture();
      addTearDown(f.dispose);
      await f.initialize();
      await mount(t, f, platform: TargetPlatform.iOS, pose: pose);
      final kept = f.source.savedPlans.first.id!;
      final deleted = f.source.savedPlans.last.id!;
      await f.source.renamePlan(kept, 'Renamed elsewhere');
      await f.source.deletePlan(deleted);
      await tap(t, find.text('My Plans'));
      expect(f.data.plans.any((p) => p.id == deleted), isFalse);
      expect(
        f.data.plans.singleWhere((p) => p.id == kept).name,
        'Renamed elsewhere',
      );
      expect(find.text('Renamed elsewhere'), findsWidgets);
      final added = await f.source.createPlan('Created elsewhere');
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pumpAndSettle();
      expect(f.data.plans.any((p) => p.id == added.id), isTrue);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('Duo refresh protects an unsaved plan until Cancel $pose', (
      t,
    ) async {
      final f = Fixture();
      addTearDown(f.dispose);
      await f.initialize();
      await mount(t, f, platform: TargetPlatform.iOS, pose: pose);
      await tap(t, find.text('My Plans'));
      await tap(t, key('create-meal-plan'));
      await t.enterText(key('meal-plan-name'), 'Unsaved local plan');
      final deleted = f.source.savedPlans.last.id!;
      await f.source.deletePlan(deleted);
      final reads = f.source.planReads;
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pumpAndSettle();
      expect(f.source.planReads, reads);
      expect(find.text('Unsaved local plan'), findsOneWidget);
      expect(f.data.plans.any((p) => p.id == deleted), isTrue);
      await tap(t, find.text('Cancel'));
      expect(f.data.plans.any((p) => p.id == deleted), isFalse);
      expect(
        f.source.savedPlans.any((p) => p.name == 'Unsaved local plan'),
        isFalse,
      );
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    });
  }

  for (final pose in [null, DuoPose.expandedLandscape]) {
    testWidgets(
      'an in-flight refresh cannot replace a newly opened draft $pose',
      (t) async {
        final f = Fixture();
        addTearDown(f.dispose);
        await f.initialize();
        await mount(
          t,
          f,
          platform: pose == null ? TargetPlatform.android : TargetPlatform.iOS,
          pose: pose,
        );
        await tap(t, find.text('My Plans'));
        final deleted = f.source.savedPlans.last.id!;
        await f.source.deletePlan(deleted);
        final gate = Completer<List<MealPlan>>();
        f.source.nextPlans = gate;
        t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
        t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await t.pump();
        expect(f.source.nextPlans, isNull);
        await tap(t, key('create-meal-plan'));
        await t.enterText(key('meal-plan-name'), 'Protected draft');
        gate.complete(List.of(f.source.savedPlans));
        await t.pumpAndSettle();
        expect(find.text('Protected draft'), findsOneWidget);
        expect(f.data.plans.any((p) => p.id == deleted), isTrue);
        final reads = f.source.planReads;
        await t.pump(const Duration(seconds: 2));
        expect(f.source.planReads, reads);
        await tap(t, find.text('Cancel'));
        expect(f.data.plans.any((p) => p.id == deleted), isFalse);
        expect(
          f.source.savedPlans.any((p) => p.name == 'Protected draft'),
          isFalse,
        );
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );
  }

  testWidgets(
    'Duo inline Plan Meal protects unsaved text until editor return',
    (t) async {
      final f = Fixture();
      addTearDown(f.dispose);
      await f.initialize();
      await mount(
        t,
        f,
        platform: TargetPlatform.iOS,
        pose: DuoPose.expandedLandscape,
      );
      await tap(t, find.text('My Plans'));
      final selected = f.source.savedPlans.first.id!;
      await tap(t, key('meal-plan-select-$selected'));
      await tap(t, key('add-planned-meal'));
      await tap(t, key('schedule-custom-meal'));
      await t.enterText(key('food-name'), 'Unsaved inline meal');
      await f.source.deletePlan(selected);
      final reads = f.source.planReads;
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pumpAndSettle();
      expect(f.source.planReads, reads);
      expect(find.text('Unsaved inline meal'), findsOneWidget);
      expect(f.data.plans.any((p) => p.id == selected), isTrue);
      await tap(t, find.widgetWithText(TextButton, 'Cancel'));
      expect(f.data.plans.any((p) => p.id == selected), isFalse);
      expect(f.data.mealRecipes.recipes, isEmpty);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'new automatic refresh triggers are isolated from existing iOS presentation',
    (t) async {
      final f = Fixture();
      addTearDown(f.dispose);
      await f.initialize();
      await mount(t, f, platform: TargetPlatform.iOS);
      final reads = f.source.planReads;
      await tap(t, find.text('My Plans'));
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pumpAndSettle();
      expect(f.source.planReads, reads);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );
}

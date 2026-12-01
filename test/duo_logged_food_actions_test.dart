import 'dart:async';
import 'dart:convert';

import 'package:digigym/screens/food_entry_editor.dart';
import 'package:digigym/screens/food_history_screen.dart';
import 'package:digigym/screens/nutrition_workspace.dart';
import 'package:digigym/widgets/home_live_metric.dart';
import 'package:digigym_backend_client/digigym_backend_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_diary_logged_card_layout_test.dart' as diary;
import 'recommended_workout_routines_widgets_test.dart'
    show revealAndTap, verticalIn;
import 'support/memory_nutrition_source.dart';
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

class LogSource extends MemoryNutritionSource {
  final deletedIds = <int>[];
  Completer<void>? deleteGate;

  @override
  Future<FoodEntry> saveFood({
    int? id,
    required String name,
    required FoodPortion portion,
    required DateTime consumedAt,
    required String category,
    required String requestId,
  }) {
    // The real backend's request uniqueness lives on the food record itself.
    final previous = rows
        .where((row) => row.requestId == requestId)
        .firstOrNull;
    if (id == null && previous != null) {
      if (jsonEncode(previous.portion!.toJson()) !=
          jsonEncode(portion.toJson())) {
        throw StateError('An idempotent retry cannot change its portion.');
      }
      return Future.value(previous);
    }
    return super.saveFood(
      id: id,
      name: name,
      portion: portion,
      consumedAt: consumedAt,
      category: category,
      requestId: requestId,
    );
  }

  @override
  Future<bool> deleteFoodEntry(int id) async {
    deletedIds.add(id);
    await deleteGate?.future;
    return super.deleteFoodEntry(id);
  }
}

class Fixture extends diary.DiaryFixture {
  final logs = LogSource();
  @override
  LogSource get source => logs;
}

Future<void> openMenu(WidgetTester t, Finder item, Finder menu) async {
  await revealAndTap(t, menu, diary.diaryScroll(t, item));
  expect(find.text('Edit Log'), findsOneWidget);
  expect(find.text('Log Another Serving'), findsOneWidget);
  expect(find.text('Remove Log'), findsOneWidget);
  expect(find.text('Remove from Plan'), findsNothing);
  expect(find.text('Delete'), findsNothing);
}

Future<void> remove(
  WidgetTester t,
  Finder item,
  Finder menu, {
  bool cancel = false,
}) async {
  await openMenu(t, item, menu);
  await t.tap(find.text('Remove Log'));
  await t.pumpAndSettle();
  expect(find.text('Remove log?'), findsOneWidget);
  expect(find.textContaining('Only this log will be removed.'), findsOneWidget);
  await t.tap(find.text(cancel ? 'Cancel' : 'Remove Log'));
  await t.pumpAndSettle();
}

void main() {
  setUpAll(loadWorkoutVisualFonts);

  test('removal targets one associated serving, preserves plans, and permits a fresh serving amount', () async {
    final f = Fixture();
    await f.initialize();
    addTearDown(f.data.dispose);
    final item = f.items.first;
    final plans = jsonEncode(
      f.source.savedPlans.map((p) => p.toJson()).toList(),
    );
    final first = (await f.data.logScheduledMeal(item, f.now, 1.5))!;
    final second = (await f.data.logScheduledMeal(
      item,
      f.now,
      2,
      another: true,
      additionalRequestId: 'second-serving',
    ))!;
    expect(f.data.totals!.calories, 1470);
    expect(f.data.todayTotals!.protein.known, 84);
    expect(await f.data.removeFoodLog(first), isTrue);
    expect(f.source.deletedIds, [first.id]);
    expect(f.source.rows.single.id, second.id);
    expect(f.data.loggedMeal(item)!.id, second.id);
    expect(f.data.totals!.calories, 840);
    expect(await f.data.removeFoodLog(second), isTrue);
    expect(f.data.loggedMeal(item), isNull);
    expect(f.data.todayTotals!.calories, 0);
    expect(f.data.todayTotals!.protein.known, 0);
    final again = (await f.data.logScheduledMeal(item, f.now, 1))!;
    expect(again.id, isNot(first.id));
    expect(again.requestId, first.requestId);
    expect(f.source.rows, hasLength(1));
    expect(f.data.totals!.calories, 420);
    expect((await f.data.foodHistory()).single.id, again.id);
    expect(
      jsonEncode(f.source.savedPlans.map((p) => p.toJson()).toList()),
      plans,
    );
    expect(
      (await f.source.planItems(f.plan.id!)).map((i) => i.id),
      f.items.map((i) => i.id),
    );
  });

  test('failed, repeated, foreign-account and busy removals cannot delete unrelated food', () async {
    final f = Fixture();
    await f.initialize();
    addTearDown(f.data.dispose);
    final entry = (await f.data.logScheduledMeal(f.items.first, f.now, 1))!;
    f.source.failWrites = true;
    await expectLater(f.data.removeFoodLog(entry), throwsStateError);
    expect(f.data.entries.single.id, entry.id);
    expect(f.data.todayTotals!.calories, 420);
    expect(f.data.busy, isFalse);
    f.source.failWrites = false;
    f.source.deleteGate = Completer<void>();
    final pending = f.data.removeFoodLog(entry);
    expect(await f.data.removeFoodLog(entry), isNull);
    expect(f.source.deletedIds, [entry.id, entry.id]);
    f.source.deleteGate!.complete();
    expect(await pending, isTrue);
    expect(f.data.entries, isEmpty);
    await expectLater(f.data.removeFoodLog(entry), throwsStateError);
    final count = f.source.deletedIds.length;
    final foreign = entry.copyWith(
      authUserId: UuidValue.fromString('00000000-0000-4000-8000-000000000121'),
    );
    expect(() => f.data.removeFoodLog(foreign), throwsStateError);
    expect(f.source.deletedIds, hasLength(count));
    f.source.ownerId = foreign.authUserId.toString();
    expect(() => f.data.removeFoodLog(entry), throwsStateError);
    expect(f.source.deletedIds, hasLength(count));
  });

  test('historical log removal refreshes the selected day without changing Home today totals', () async {
    final f = Fixture();
    await f.initialize();
    addTearDown(f.data.dispose);
    final today = (await f.data.logScheduledMeal(f.items.first, f.now, 1))!;
    final previousDay = f.now.subtract(const Duration(days: 1));
    final previous = await f.source.saveFood(
      name: 'Yesterday',
      portion: f.items.first.portion,
      consumedAt: previousDay,
      category: 'Lunch',
      requestId: 'yesterday',
    );
    await f.data.loadDay(previousDay);
    var updates = 0;
    f.data.addListener(() => updates++);
    expect(await f.data.removeFoodLog(previous), isTrue);
    expect(f.data.date, DateTime(2026, 11, 22));
    expect(f.data.totals!.calories, 0);
    expect(f.data.todayTotals!.calories, 420);
    expect(f.data.todayTotals!.protein.known, 24);
    expect((await f.data.foodHistory()).single.id, today.id);
    expect(updates, greaterThan(0));
  });

  for (final wide in [false, true]) {
    testWidgets(
      'Duo menus edit, repeat and remove individual planned/additional logs wide=$wide',
      (t) async {
        final f = Fixture();
        await f.initialize();
        addTearDown(f.data.dispose);
        await diary.host(t, f, wide: wide);
        final item = f.items.first;
        final plannedCard = diary.card(item);
        final originalSize = t.getSize(plannedCard);
        final actionRect = t
            .getRect(diary.key('log-scheduled-${item.id}'))
            .shift(-t.getTopLeft(plannedCard));
        final plannedLog = (await f.data.logScheduledMeal(item, f.now, 1))!;
        final additional = await f.source.saveFood(
          name: 'Salmon Brown Rice Plate',
          portion: item.portion.copyWith(
            referenceCalories: 520,
            referenceProtein: 38,
            referenceCarbs: 43,
            referenceFat: 21,
          ),
          consumedAt: f.now,
          category: 'Breakfast',
          requestId: 'additional-meal',
        );
        await f.data.loadDay(f.data.date);
        await t.pumpAndSettle();
        final primaryMenu = diary.key('logged-scheduled-options-${item.id}');
        expect(t.getSize(plannedCard), originalSize);
        expect(
          t.getRect(primaryMenu).shift(-t.getTopLeft(plannedCard)),
          actionRect,
        );
        await openMenu(t, plannedCard, primaryMenu);
        await t.tap(find.text('Edit Log'));
        await t.pumpAndSettle();
        expect(
          t.widget<FoodEntryEditor>(find.byType(FoodEntryEditor)).entry!.id,
          plannedLog.id,
        );
        await t.pageBack();
        await t.pumpAndSettle();
        await openMenu(t, plannedCard, primaryMenu);
        await t.tap(find.text('Log Another Serving'));
        await t.pumpAndSettle();
        await t.enterText(diary.key('quick-meal-servings'), '2');
        await t.pumpAndSettle();
        await t.tap(diary.key('confirm-log-meal'));
        await t.pumpAndSettle();
        final repeated = f.source.rows.singleWhere(
          (r) => r.id != plannedLog.id && r.id != additional.id,
        );
        expect(repeated.calories, 840);
        expect(f.data.totals!.calories, 1780);
        await remove(t, plannedCard, primaryMenu, cancel: true);
        expect(f.source.deletedIds, isEmpty);
        await remove(t, plannedCard, primaryMenu);
        expect(f.source.deletedIds, [plannedLog.id]);
        expect(f.data.loggedMeal(item)!.id, repeated.id);
        expect(
          f.source.rows.map((r) => r.id),
          containsAll([repeated.id, additional.id]),
        );
        expect(f.data.totals!.calories, 1360);
        await remove(t, plannedCard, primaryMenu);
        expect(f.source.deletedIds, [plannedLog.id, repeated.id]);
        expect(f.data.loggedMeal(item), isNull);
        expect(diary.key('log-scheduled-${item.id}'), findsOneWidget);
        expect(diary.status(plannedCard), findsNothing);
        expect(t.getSize(plannedCard), originalSize);
        expect(
          t
              .getRect(diary.key('log-scheduled-${item.id}'))
              .shift(-t.getTopLeft(plannedCard)),
          actionRect,
        );
        final extraCard = diary.key('diary-entry-${additional.id}');
        final extraMenu = diary.key('diary-entry-options-${additional.id}');
        await openMenu(t, extraCard, extraMenu);
        await t.tap(find.text('Edit Log'));
        await t.pumpAndSettle();
        expect(
          t.widget<FoodEntryEditor>(find.byType(FoodEntryEditor)).entry!.id,
          additional.id,
        );
        await t.pageBack();
        await t.pumpAndSettle();
        await openMenu(t, extraCard, extraMenu);
        await t.tap(find.text('Log Another Serving'));
        await t.pumpAndSettle();
        await t.enterText(diary.key('quick-meal-servings'), '2');
        await t.pumpAndSettle();
        await t.tap(diary.key('confirm-log-meal'));
        await t.pumpAndSettle();
        final extraRepeat = f.source.rows.singleWhere(
          (r) => r.id != additional.id,
        );
        expect(extraRepeat.calories, 1040);
        expect(extraRepeat.proteinGrams, 76);
        expect(extraRepeat.carbohydrateGrams, 86);
        expect(extraRepeat.fatGrams, 42);
        expect(extraRepeat.mealCategory, 'Breakfast');
        expect(extraRepeat.portion!.unit, additional.portion!.unit);
        await remove(t, extraCard, extraMenu);
        expect(f.source.deletedIds.last, additional.id);
        expect(f.source.rows.single.id, extraRepeat.id);
        expect(f.data.totals!.calories, 1040);
        expect(f.data.todayTotals!.protein.known, 76);
        final category = diary.key('diary-category-Breakfast');
        expect(
          find.descendant(of: category, matching: find.text('1040 Cal logged')),
          findsOneWidget,
        );
        expect(f.source.savedPlans.single.toJson(), f.plan.toJson());
        expect(
          (await f.source.planItems(f.plan.id!)).map((i) => i.id),
          f.items.map((i) => i.id),
        );
        if (!wide) {
          await t.pageBack();
          await t.pumpAndSettle();
        }
        await revealAndTap(
          t,
          diary.key('diary-date'),
          verticalIn(find.byType(NutritionWorkspace)),
        );
        expect(find.byType(FoodHistoryScreen), findsOneWidget);
        expect(
          diary.key('food-history-entry-${extraRepeat.id}'),
          findsOneWidget,
        );
        for (final removed in [plannedLog, repeated, additional]) {
          expect(diary.key('food-history-entry-${removed.id}'), findsNothing);
        }
        await t.pumpWidget(
          MaterialApp(
            home: HomeLiveMetric(
              protein: true,
              user: f.user,
              nutrition: f.data,
              clock: () => f.now,
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(
          find.byWidgetPredicate(
            (w) => w is Semantics && w.properties.label == '76 g',
          ),
          findsOneWidget,
        );
        expect(find.text('Protein'), findsOneWidget);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );
  }
}

import 'dart:async';

import 'package:digigym/screens/food_entry_editor.dart';
import 'package:digigym/screens/food_history_screen.dart';
import 'package:digigym/screens/nutrition_workspace.dart';
import 'package:digigym/services/nutrition_controller.dart';
import 'package:digigym/theme/digigym_workout_theme.dart';
import 'package:digigym/theme/digigym_screen_theme.dart';
import 'package:digigym/widgets/daily_calorie_progress_card.dart';
import 'package:digigym/widgets/duo_layout.dart';
import 'package:digigym/widgets/workout_glass_card.dart';
import 'package:digigym_backend_client/digigym_backend_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'calorie_goal_integration_test.dart' show mount, expectHome;
import 'duo_3_integration_test.dart' as integration;
import 'duo_home_layout_test.dart' as native;
import 'fit_115_flows_test.dart' as fit;
import 'duo_meals_posture_navigation_test.dart' show tap;
import 'duo_workout_posture_navigation_test.dart'
    show unfoldWithoutBackAnimation, animatedBack;
import 'support/memory_nutrition_source.dart';
import 'support/memory_schedule_storage.dart';
import 'support/mock_secure_storage.dart';
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

Finder key(String id) => find.byKey(ValueKey(id));

void expectInsideNativeWidth(
  WidgetTester t,
  Finder target,
  DuoNavigationRegions regions,
) {
  final rect = t.getRect(target);
  expect(rect.left, greaterThanOrEqualTo(regions.safeArea.left));
  expect(
    rect.right,
    lessThanOrEqualTo(regions.size.width - regions.safeArea.right),
  );
}

final today = integration.today;
final yesterday = DateTime(today.year, today.month, today.day - 1, 18, 45);

Future<FoodEntry> detailed(MemoryNutritionSource source) => source.saveFood(
  name: 'Detailed oats',
  portion: FoodPortion(
    quantity: 2,
    unit: 'serving',
    referenceQuantity: 1,
    referenceUnit: 'serving',
    referenceCalories: 120,
    referenceProtein: 8,
    referenceCarbs: 15,
    referenceFat: 3,
  ),
  consumedAt: yesterday,
  category: 'Dinner',
  requestId: 'history-test',
);

Future<void> calendar(WidgetTester t, String date) async {
  await tap(t, key('food-history-calendar'));
  await tap(t, find.byTooltip('Switch to input'));
  await t.enterText(
    find.descendant(
      of: find.byType(DatePickerDialog),
      matching: find.byType(TextField),
    ),
    date,
  );
  await tap(t, find.text('OK'));
}

class DelayedHistory extends MemoryNutritionSource {
  final pending = Completer<List<FoodEntry>>();
  @override
  Future<List<FoodEntry>> foodHistory() => pending.future;
}

class PartialDelete extends MemoryNutritionSource {
  int? failingId;
  @override
  Future<bool> deleteFoodEntry(int id) {
    if (id == failingId) throw StateError('Test delete failed');
    return super.deleteFoodEntry(id);
  }
}

void main() {
  setUpAll(loadWorkoutVisualFonts);
  setUp(mockSecureStorage);

  for (final wide in [false, true]) {
    for (final dark in [false, true]) {
      testWidgets(
        'date entry opens grouped Food History with Workout styling wide=$wide dark=$dark',
        (t) async {
          addTearDown(t.view.resetPhysicalSize);
          addTearDown(t.view.resetDevicePixelRatio);
          final f = integration.IntegrationFixture();
          final quick = await f.nutrition.addFoodEntry(
            'Quick snack',
            95,
            today,
          );
          final old = await detailed(f.nutrition);
          await f.nutrition.createPlan('Unlogged plan');
          await mount(t, f, MemoryScheduleStorage(), wide: wide, dark: dark);
          await integration.destination(t, 2);
          final data = t
              .widget<NutritionWorkspace>(find.byType(NutritionWorkspace))
              .controller;
          final dateRect = t.getRect(key('diary-date'));
          await t.tap(find.byTooltip('Previous day'));
          await t.pumpAndSettle();
          expect(
            data.date,
            DateTime(yesterday.year, yesterday.month, yesterday.day),
          );
          expect(data.totals!.calories, 240);
          await t.tap(find.byTooltip('Next day'));
          await t.pumpAndSettle();
          expect(data.date, DateTime(today.year, today.month, today.day));
          expect(t.getRect(key('diary-date')), dateRect);
          await tap(t, key('diary-date'));
          expect(find.byType(FoodHistoryScreen), findsOneWidget);
          expect(find.text('Food History'), findsOneWidget);
          expect(find.text('Unlogged plan'), findsNothing);
          final newest = key('food-history-entry-${quick.id}');
          final older = key('food-history-entry-${old.id}');
          final regions = wide
              ? native.rightRegions
              : native.outerPortraitRegions;
          for (final target in [
            find.byType(BackButton),
            find.text('Food History'),
            key('food-history-calendar'),
            key('food-history-selection'),
            find.byKey(const PageStorageKey('food-history-list')),
            newest,
            older,
            find.descendant(
              of: newest,
              matching: find.byIcon(Icons.chevron_right),
            ),
          ]) {
            expectInsideNativeWidth(t, target, regions);
          }
          final expectedRight =
              regions.size.width - regions.safeArea.right - 20;
          if (wide) {
            final pane = key('food-history-pane-${quick.id}');
            expectInsideNativeWidth(t, pane, regions);
            expect(t.getRect(pane).right, closeTo(expectedRight, .001));
            expect(t.getRect(newest).right, lessThan(t.getRect(pane).left));
          } else {
            expect(t.getRect(newest).right, closeTo(expectedRight, .001));
          }
          expect(t.getTopLeft(newest).dy, lessThan(t.getTopLeft(older).dy));
          for (final date in [today, yesterday]) {
            final local = DateTime(date.year, date.month, date.day);
            expect(
              find.text(
                MaterialLocalizations.of(t.element(newest))
                    .formatFullDate(local),
              ),
              findsOneWidget,
            );
            expectInsideNativeWidth(
              t,
              key('food-history-date-${local.toIso8601String()}'),
              regions,
            );
          }
          final card = t.widget<WorkoutGlassCard>(
            find.descendant(
              of: newest,
              matching: find.byType(WorkoutGlassCard),
            ),
          );
          expect(card.padding, const EdgeInsets.all(16));
          final expected = DigiGymWorkoutTheme.apply(
            DigiGymScreenTheme.route(t.element(find.byType(FoodHistoryScreen))),
          );
          expect(Theme.of(t.element(newest)).colorScheme, expected.colorScheme);
          await tap(t, key('food-history-selection'));
          await tap(t, newest);
          expectInsideNativeWidth(
            t,
            key('delete-selected-food-entries'),
            regions,
          );
          expect(
            key('delete-selected-food-entries').hitTestable(),
            findsOneWidget,
          );
          await tap(t, key('food-history-selection'));
          await tap(t, older);
          expect(key('food-history-detail-${old.id}'), findsOneWidget);
          expect(find.text('240 Cal'), findsOneWidget);
          expect(find.text('Protein: 16 g'), findsOneWidget);
          expect(find.text('Carbohydrates: 30 g'), findsOneWidget);
          expect(find.text('Fat: 6 g'), findsOneWidget);
          expect(find.text('Serving: 2 serving'), findsOneWidget);
          if (!wide) {
            expect(find.byType(BottomSheet), findsOneWidget);
            expectInsideNativeWidth(
              t,
              key('food-history-detail-${old.id}'),
              regions,
            );
            Navigator.of(t.element(key('food-history-detail-${old.id}'))).pop();
            await t.pumpAndSettle();
          }
          await tap(t, newest);
          expect(find.text('Protein: Unknown'), findsOneWidget);
          expect(find.text('Fat: Unknown'), findsOneWidget);
          expect(quick.proteinGrams, isNull);
          expect(data.totals!.calories, 95);
          expect(f.nutrition.rows, hasLength(2));
          expect(t.takeException(), isNull);
          await t.pumpWidget(const SizedBox());
          await t.pumpAndSettle();
        },
      );
    }
  }

  testWidgets(
    'calendar filtering and selected detail survive posture changes without automatic Back',
    (t) async {
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final f = integration.IntegrationFixture();
      final store = MemoryScheduleStorage();
      final old = await detailed(f.nutrition);
      await f.nutrition.addFoodEntry('Today snack', 90, today);
      await mount(t, f, store);
      await integration.destination(t, 2);
      final data = t
          .widget<NutritionWorkspace>(find.byType(NutritionWorkspace))
          .controller;
      await tap(t, key('diary-date'));
      final historyRoute = ModalRoute.of(
        t.element(find.byType(FoodHistoryScreen)),
      )!;
      await calendar(t, '11/20/2026');
      expect(find.text('No food recorded on this day.'), findsOneWidget);
      await calendar(t, '11/22/2026');
      expect(find.text('Today snack'), findsNothing);
      await tap(t, key('food-history-entry-${old.id}'));
      final sheet = ModalRoute.of(
        t.element(key('food-history-detail-${old.id}')),
      )!;
      await unfoldWithoutBackAnimation(
        t,
        sheet,
        () => mount(t, f, store, wide: true),
      );
      expect(
        ModalRoute.of(t.element(find.byType(FoodHistoryScreen))),
        same(historyRoute),
      );
      expect(key('food-history-workspace'), findsOneWidget);
      expect(key('food-history-detail-${old.id}'), findsOneWidget);
      final label = MaterialLocalizations.of(
        t.element(key('food-history-filter-summary')),
      ).formatShortDate(yesterday);
      expect(find.textContaining('Showing $label'), findsOneWidget);
      await mount(t, f, store);
      expect(find.byType(BottomSheet), findsOneWidget);
      expect(key('food-history-detail-${old.id}'), findsOneWidget);
      Navigator.of(t.element(key('food-history-detail-${old.id}'))).pop();
      await t.pumpAndSettle();
      await tap(t, key('clear-food-history-filter'));
      expect(find.text('Today snack'), findsOneWidget);
      await animatedBack(t, historyRoute);
      expect(data.date, DateTime(today.year, today.month, today.day));
      expect(find.byType(NutritionWorkspace), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'existing editor preserves unsaved input across postures and updates Diary and Home',
    (t) async {
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final f = integration.IntegrationFixture();
      final store = MemoryScheduleStorage();
      final row = await f.nutrition.addFoodEntry('Quick snack', 95, today);
      final old = await detailed(f.nutrition);
      await mount(t, f, store);
      await integration.destination(t, 2);
      final data = t
          .widget<NutritionWorkspace>(find.byType(NutritionWorkspace))
          .controller;
      await tap(t, key('diary-date'));
      await tap(t, key('food-history-entry-${row.id}'));
      await tap(t, key('edit-food-history-entry'));
      expect(find.byType(FoodEntryEditor), findsOneWidget);
      final editorState = t.state(find.byType(FoodEntryEditor));
      final name = t.widget<TextField>(key('food-name')).controller!;
      await t.enterText(key('food-name'), 'Edited snack');
      await tap(t, find.text('Reference serving & nutrition'));
      await t.scrollUntilVisible(
        key('food-reference-calories'),
        200,
        scrollable: find
            .descendant(
              of: find.byType(FoodEntryEditor),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      final calories = t
          .widget<TextField>(key('food-reference-calories'))
          .controller!;
      await t.enterText(key('food-reference-calories'), '150');
      await mount(t, f, store, wide: true);
      expect(t.state(find.byType(FoodEntryEditor)), same(editorState));
      expect(name.text, 'Edited snack');
      expect(calories.text, '150');
      await tap(t, key('save-food'));
      expect(find.text('Edited snack'), findsWidgets);
      expect(data.totals!.calories, 150);
      expect(data.todayTotals!.calories, 150);
      final saved = f.nutrition.rows.singleWhere((food) => food.id == row.id);
      expect(saved.consumedAt, row.consumedAt);
      expect(saved.proteinGrams, isNull);
      expect(
        f.nutrition.rows.singleWhere((food) => food.id == old.id).toJson(),
        old.toJson(),
      );
      await tap(t, key('delete-food-history-entry'));
      await tap(t, find.widgetWithText(FilledButton, 'Delete'));
      expect(find.text('Edited snack'), findsNothing);
      expect(data.totals!.calories, 0);
      expect(data.todayTotals!.calories, 0);
      expect(f.nutrition.rows.single.id, old.id);
      await t.pump(const Duration(seconds: 5));
      await t.pumpAndSettle();
      await tap(t, find.byType(BackButton));
      expect(
        t
            .widget<DailyCalorieProgressCard>(
              find.byType(DailyCalorieProgressCard),
            )
            .consumed,
        0,
      );
      await integration.destination(t, 0);
      expectHome(
        t,
        target: f.api.restoredProfile!.estimatedCalories,
        consumed: 0,
      );
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'selection deletes only chosen IDs and refreshes totals after a partial failure',
    (t) async {
      final source = PartialDelete();
      final first = await source.addFoodEntry('First', 100, today);
      final second = await source.addFoodEntry('Second', 200, today);
      final untouched = await source.addFoodEntry('Not selected', 50, today);
      source.failingId = second.id;
      final data = NutritionController(
        source: source,
        accountId: source.ownerId!,
        clock: () => today,
      );
      await data.initialize();
      await t.pumpWidget(
        MaterialApp(
          home: FoodHistoryScreen(controller: data, day: today),
        ),
      );
      await t.pumpAndSettle();
      await tap(t, key('food-history-selection'));
      await tap(t, key('food-history-entry-${first.id}'));
      await tap(t, key('food-history-entry-${second.id}'));
      expect(find.text('2 selected'), findsOneWidget);
      await tap(t, key('delete-selected-food-entries'));
      await tap(t, find.widgetWithText(FilledButton, 'Delete'));
      expect(source.rows.map((row) => row.id), [second.id, untouched.id]);
      expect(data.totals!.calories, 250);
      expect(find.text('1 selected'), findsOneWidget);
      expect(
        find.textContaining('Remaining entries could not be deleted'),
        findsOneWidget,
      );
      source.failingId = null;
      await tap(t, key('delete-selected-food-entries'));
      await tap(t, find.widgetWithText(FilledButton, 'Delete'));
      expect(source.rows.single.id, untouched.id);
      expect(data.totals!.calories, 50);
      expect(find.text('Food History'), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      data.dispose();
    },
  );

  for (final populated in [false, true]) {
    testWidgets(
      'retrieval errors stay errors and Retry recovers populated=$populated',
      (t) async {
        final source = MemoryNutritionSource();
        final row = populated
            ? await source.addFoodEntry('Already saved', 95, today)
            : null;
        final data = NutritionController(
          source: source,
          accountId: source.ownerId!,
          clock: () => today,
        );
        await data.initialize();
        final consumed = data.totals!.calories;
        source.failReads = true;
        await t.pumpWidget(
          MaterialApp(
            home: FoodHistoryScreen(controller: data, day: today),
          ),
        );
        await t.pumpAndSettle();
        expect(find.text('Could not load food history. Retry'), findsOneWidget);
        expect(find.text('No logged foods yet'), findsNothing);
        expect(find.text('Already saved'), findsNothing);
        source.failReads = false;
        await tap(t, find.text('Could not load food history. Retry'));
        expect(find.text('Could not load food history. Retry'), findsNothing);
        if (row != null) {
          expect(key('food-history-entry-${row.id}'), findsOneWidget);
        } else {
          expect(find.text('No logged foods yet'), findsOneWidget);
        }
        expect(data.totals!.calories, consumed);
        expect(source.writes, 0);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
        data.dispose();
      },
    );
  }

  testWidgets('account replacement closes history and its open detail sheet', (
    t,
  ) async {
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final f = integration.IntegrationFixture();
    final store = MemoryScheduleStorage();
    final row = await f.nutrition.addFoodEntry('Private entry', 100, today);
    await mount(t, f, store);
    await integration.destination(t, 2);
    await tap(t, key('diary-date'));
    await tap(t, key('food-history-entry-${row.id}'));
    final route = ModalRoute.of(t.element(find.byType(FoodHistoryScreen)))!;
    f.nutrition.ownerId = fit.secondAccountId;
    f.api.restoredProfile = fit.account(fit.secondAccountId);
    await mount(t, f, store);
    expect(route.isActive, isFalse);
    expect(find.byType(FoodHistoryScreen), findsNothing);
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('Private entry'), findsNothing);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });

  test('history discards delayed responses after an account change', () async {
    final source = DelayedHistory();
    final old = await source.addFoodEntry('Private entry', 100, today);
    final data = NutritionController(
      source: source,
      accountId: source.ownerId!,
      clock: () => today,
    );
    final request = data.foodHistory();
    final expectation = expectLater(request, throwsStateError);
    source.ownerId = '00000000-0000-4000-8000-000000000121';
    source.pending.complete([old]);
    await expectation;
    expect(data.entries, isEmpty);
    data.dispose();
  });

  test(
    'history includes more than Recent Foods and excludes another owner',
    () async {
      final source = MemoryNutritionSource();
      for (var i = 0; i < 110; i++) {
        await source.addFoodEntry(
          'Entry $i',
          i,
          today.subtract(Duration(days: i)),
        );
      }
      source.rows.add(
        FoodEntry(
          id: 999,
          authUserId: UuidValue.fromString(
            '00000000-0000-4000-8000-000000000121',
          ),
          name: 'Another account',
          calories: 100,
          consumedAt: today,
        ),
      );
      final data = NutritionController(
        source: source,
        accountId: source.ownerId!,
      );
      final rows = await data.foodHistory();
      expect(rows, hasLength(110));
      expect(rows.any((row) => row.name == 'Another account'), isFalse);
      data.dispose();
    },
  );
}

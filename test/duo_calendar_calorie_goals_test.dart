import 'dart:async';

import 'package:digigym/models/workout_schedule_day.dart';
import 'package:digigym/services/nutrition_controller.dart';
import 'package:digigym/theme/home_activity_colors.dart';
import 'package:digigym/widgets/monthly_activity_calendar.dart';
import 'package:digigym_backend_client/digigym_backend_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fit_115_flows_test.dart' as fit;
import 'support/memory_nutrition_source.dart';

final today = DateTime(2026, 11, 30, 12);
Finder dot(String date) => find.byKey(ValueKey('nutrition-goal-$date'));
Finder day(String date) => find.byKey(ValueKey('month-day-$date'));

FoodEntry food(String account, int id, int calories, DateTime date) =>
    FoodEntry(
      id: id,
      authUserId: UuidValue.fromString(account),
      name: 'Test food',
      calories: calories,
      consumedAt: date.toUtc(),
    );

class HistorySource extends MemoryNutritionSource {
  Completer<List<FoodEntry>>? delayed;
  int reads = 0;
  @override
  Future<List<FoodEntry>> foodHistory() {
    reads++;
    final next = delayed;
    delayed = null;
    return next?.future ?? super.foodHistory();
  }
}

void main() {
  for (final dark in [false, true]) {
    testWidgets(
      'logged calories, edits, removal and effective target update independent workout dots dark=$dark',
      (t) async {
        final source = HistorySource();
        final c = NutritionController(
          source: source,
          accountId: source.ownerId!,
          clock: () => today,
        );
        addTearDown(c.dispose);
        source.rows.addAll([
          food(c.accountId, 1, 600, DateTime(2026, 11, 30, 0, 5)),
          food(c.accountId, 2, 400, DateTime(2026, 11, 30, 23, 50)),
          food(c.accountId, 3, 1000, DateTime(2026, 11, 29)),
          food(c.accountId, 4, 900, DateTime(2026, 11, 28)),
          food(c.accountId, 5, 5000, DateTime(2026, 12, 1)),
          food(
            '00000000-0000-4000-8000-000000000999',
            6,
            10000,
            DateTime(2026, 11, 28),
          ),
        ]);
        await c.initialize();
        var target = 1000;
        Future<void> host() async {
          await t.pumpWidget(
            fit.app(
              Scaffold(
                body: MonthlyActivityCalendar(
                  clock: () => today,
                  nutrition: c,
                  calorieTarget: target,
                  days: [
                    WorkoutScheduleDay(
                      date: DateTime(2026, 11, 30),
                      isCompleted: true,
                    ),
                    WorkoutScheduleDay(
                      date: DateTime(2026, 11, 27),
                      isCompleted: true,
                    ),
                  ],
                ),
              ),
              mode: dark ? ThemeMode.dark : ThemeMode.light,
            ),
          );
          await t.pumpAndSettle();
        }

        await host();
        expect(dot('2026-11-30'), findsOneWidget);
        expect(dot('2026-11-29'), findsOneWidget);
        expect(dot('2026-11-28'), findsNothing);
        expect(dot('2026-11-27'), findsNothing);
        expect(dot('2026-12-01'), findsNothing);
        final both = find.descendant(
          of: day('2026-11-30'),
          matching: find.byIcon(Icons.circle),
        );
        expect(both, findsNWidgets(2));
        expect(t.getRect(both.first).overlaps(t.getRect(both.last)), isFalse);
        expect(
          t.widget<Icon>(dot('2026-11-30')).color,
          HomeActivityColors.calories(
            dark ? Brightness.dark : Brightness.light,
          ),
        );
        target = 1100;
        final reads = source.reads;
        await host();
        expect(dot('2026-11-30'), findsNothing);
        expect(source.reads, reads); // A target change reuses actual intake.
        await c.mutate(
          () => source.updateFoodEntry(
            2,
            'Edited',
            600,
            DateTime(2026, 11, 30, 23, 50),
          ),
          food: true,
        );
        await t.pumpAndSettle();
        expect(dot('2026-11-30'), findsOneWidget);
        await c.removeFoodLog(source.rows.singleWhere((i) => i.id == 2));
        await t.pumpAndSettle();
        expect(dot('2026-11-30'), findsNothing);
        expect(
          find.descendant(
            of: day('2026-11-30'),
            matching: find.byIcon(Icons.circle),
          ),
          findsOneWidget,
        );
        await c.mutate(
          () => source.addFoodEntry('New intake', 500, DateTime(2026, 11, 30)),
          food: true,
        );
        await t.pumpAndSettle();
        expect(dot('2026-11-30'), findsOneWidget);
        source.failReads = true;
        await c.refreshToday();
        await t.pumpAndSettle();
        expect(dot('2026-11-30'), findsNothing); // Unknown never invents a hit.
        expect(
          find.descendant(
            of: day('2026-11-30'),
            matching: find.byIcon(Icons.circle),
          ),
          findsOneWidget,
        );
        source.failReads = false;
        await c.refreshToday();
        await t.pumpAndSettle();
        expect(dot('2026-11-30'), findsOneWidget);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );
  }

  testWidgets(
    'food-only month navigation and stale account responses remain isolated',
    (t) async {
      final source = HistorySource();
      final old = NutritionController(
        source: source,
        accountId: source.ownerId!,
        clock: () => today,
      );
      addTearDown(old.dispose);
      final late = Completer<List<FoodEntry>>();
      source.delayed = late;
      Future<void> host(NutritionController c) async {
        await t.pumpWidget(
          fit.app(
            Scaffold(
              body: MonthlyActivityCalendar(
                clock: () => today,
                nutrition: c,
                calorieTarget: 1000,
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
      }

      await host(old);
      expect(dot('2026-11-30'), findsNothing);
      source.ownerId = '00000000-0000-4000-8000-000000000999';
      final current = NutritionController(
        source: source,
        accountId: source.ownerId!,
        clock: () => today,
      );
      addTearDown(current.dispose);
      source.rows.add(
        food(current.accountId, 2, 1000, DateTime(2026, 10, 31, 23, 30)),
      );
      await host(current);
      late.complete([food(old.accountId, 1, 9999, today)]);
      await t.pumpAndSettle();
      expect(dot('2026-11-30'), findsNothing);
      await t.tap(find.byTooltip('Previous activity month'));
      await t.pumpAndSettle();
      expect(dot('2026-10-31'), findsOneWidget);
      await t.tap(find.byTooltip('Next activity month'));
      await t.pumpAndSettle();
      expect(find.text('NOV'), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );
}

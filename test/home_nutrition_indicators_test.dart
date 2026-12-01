import 'package:digigym/models/workout_schedule_day.dart';
import 'package:digigym/theme/home_activity_colors.dart';
import 'package:digigym/widgets/monthly_activity_calendar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fit_115_flows_test.dart' as fit;

void main() {
  // Presentation facts only. No intake history, goal-achievement rule, backend
  // fixture, or application record is created to populate the actual calendar.
  for (final dark in [false, true]) {
    testWidgets(
      'verified calendar indicators preserve workouts and month navigation: dark=$dark',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        DateTime? opened;
        final today = DateTime(2026, 11, 21);
        Widget calendar(Set<DateTime> verified) => fit.app(
          Scaffold(
            body: MonthlyActivityCalendar(
              clock: () => today,
              integratedHeader: true,
              headingStyle: const TextStyle(fontSize: 15),
              onCompletedDate: (day) => opened = day,
              days: [
                WorkoutScheduleDay(
                  date: DateTime(2026, 10, 20),
                  isCompleted: true,
                ),
                WorkoutScheduleDay(
                  date: DateTime(2026, 11, 20),
                  isCompleted: true,
                ),
                WorkoutScheduleDay(date: today, isCompleted: true),
              ],
              verifiedCalorieGoalDays: verified,
            ),
          ),
          mode: dark ? ThemeMode.dark : ThemeMode.light,
        );
        Finder key(String value) => find.byKey(ValueKey(value));
        await tester.pumpWidget(calendar(const {}));
        await tester.pumpAndSettle();
        expect(key('activity-state-20'), findsOneWidget);
        expect(key('nutrition-goal-2026-11-20'), findsNothing);
        await tester.pumpWidget(
          calendar({
            DateTime(2026, 11, 19, 23, 59), today,
            DateTime(2026, 11, 22), // A future goal is not an achieved day.
          }),
        );
        await tester.pumpAndSettle();
        expect(
          key('nutrition-goal-2026-11-19'),
          findsOneWidget,
        ); // Orange only.
        expect(key('activity-state-19'), findsNothing);
        expect(key('activity-state-20'), findsOneWidget); // Green only.
        expect(key('nutrition-goal-2026-11-20'), findsNothing);
        expect(key('activity-state-21'), findsOneWidget); // Both.
        expect(key('nutrition-goal-2026-11-21'), findsOneWidget);
        expect(key('activity-state-18'), findsNothing); // Neither.
        expect(key('nutrition-goal-2026-11-18'), findsNothing);
        expect(key('nutrition-goal-2026-11-22'), findsNothing);
        final orange = tester.widget<Icon>(key('nutrition-goal-2026-11-21'));
        expect(
          orange.color,
          HomeActivityColors.calories(
            dark ? Brightness.dark : Brightness.light,
          ),
        );
        expect(orange.size, 4);
        final greenBounds = tester.getRect(key('activity-state-21'));
        final orangeBounds = tester.getRect(key('nutrition-goal-2026-11-21'));
        expect(orangeBounds.left - greenBounds.right, 2);
        expect(orangeBounds.center.dy, greenBounds.center.dy);
        expect(
          tester
              .widget<Semantics>(key('month-day-2026-11-21'))
              .properties
              .label,
          contains('Completed workout, Calorie goal achieved'),
        );
        await tester.tap(key('month-day-2026-11-20'));
        expect(opened, DateTime(2026, 11, 20));
        await tester.tap(find.byTooltip('Previous activity month'));
        await tester.pumpAndSettle();
        expect(find.text('OCT'), findsOneWidget);
        await tester.tap(find.byTooltip('Next activity month'));
        await tester.pumpAndSettle();
        expect(find.text('NOV'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }
}

import 'package:digigym/models/daily_overview.dart';
import 'package:digigym/screens/workouts_screen.dart';
import 'package:digigym/screens/workout_exercises_screen.dart';
import 'package:digigym/widgets/workout_exercise_list.dart';
import 'package:digigym/widgets/workout_overview.dart';
import 'package:digigym/widgets/workout_week_view.dart';
import 'package:digigym/widgets/weekly_workout_schedule.dart';
import 'package:digigym/widgets/daily_overview_card.dart';
import 'package:digigym/widgets/dashboard_glass_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_3_integration_test.dart' as integration;
import 'duo_32_refinements_test.dart' show mount, key;
import 'duo_home_layout_test.dart' as native;
import 'fit_115_flows_test.dart' show visibleTap;
import 'local_workout_plans_test.dart' show sample;
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

void main() {
  setUpAll(loadWorkoutVisualFonts);
  LinearProgressIndicator bar(WidgetTester t) =>
      t.widget<LinearProgressIndicator>(key('workout-set-progress-bar'));
  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets(
      'folded tabs match Meals, selected day buttons and neutral statuses ${mode.name}',
      (tester) async {
        final f = integration.IntegrationFixture();
        await f.seed();
        await mount(tester, f, native.outerPortraitRegions, mode: mode);
        await integration.destination(tester, 2);
        final mealBounds = tester.getRect(find.byType(TabBar));
        final mealsTabs = tester.widget<TabBar>(find.byType(TabBar));
        await integration.destination(tester, 1);
        final tabs = tester.widget<TabBar>(find.byType(TabBar));
        expect(tester.getRect(find.byType(TabBar)), mealBounds);
        expect(tabs.labelPadding, mealsTabs.labelPadding);
        expect(tabs.indicatorWeight, mealsTabs.indicatorWeight);
        expect(tabs.tabAlignment, mealsTabs.tabAlignment);
        expect(find.widgetWithText(Tab, 'Exercises'), findsNothing);
        expect(key('compact-my-workouts'), findsNothing);
        expect(key('switch-workout-plan'), findsNothing);
        expect(find.byType(WorkoutExerciseList), findsNothing);
        expect(find.text('Start Workout'), findsOneWidget);
        expect(bar(tester).value, 0);
        final week = tester.widget<WeeklyWorkoutSchedule>(
          find.byType(WeeklyWorkoutSchedule),
        );
        expect(week.integratedHeader, true);
        expect(week.actionLabel, 'Edit Schedule');
        final glass = tester.widget<DashboardGlassCard>(
          find.descendant(
            of: find.byType(WorkoutWeekView),
            matching: find.byType(DashboardGlassCard),
          ),
        );
        expect(glass.variant, DashboardGlassVariant.pearl);
        await visibleTap(tester, key('week-day-2026-11-25'));
        expect(find.text('View Plan'), findsOneWidget);
        expect(find.text('Start Workout'), findsNothing);
        expect(
          tester
              .widget<WorkoutOverview>(find.byType(WorkoutOverview))
              .assignmentLabel,
          contains('Wednesday'),
        );
        await visibleTap(tester, key('workout-featured-exercises'));
        expect(find.text('Guide'), findsNothing);
        expect(key('checklist-set-0-0'), findsNothing);
        expect(key('complete-workout-button'), findsNothing);
        Navigator.of(tester.element(find.byType(WorkoutExercisesScreen))).pop();
        await tester.pumpAndSettle();
        await visibleTap(tester, key('week-day-2026-11-24'));
        expect(find.text('Rest Day'), findsWidgets);
        expect(find.text('Start Workout'), findsNothing);
        expect(find.text('View Plan'), findsNothing);
        expect(bar(tester).value, 1);
        expect(
          bar(tester).color,
          mode == ThemeMode.light
              ? const Color(0xFF5C6873)
              : const Color(0xFF9CA8B3),
        );
        expect(f.api.completionCalls, 0);
        expect(f.api.history, isEmpty);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
    testWidgets(
      'custom tracking syncs card Home restart and unfolded clean panel ${mode.name}',
      (tester) async {
        final f = integration.IntegrationFixture();
        await f.seed();
        await mount(tester, f, native.outerPortraitRegions, mode: mode);
        await integration.destination(tester, 1);
        var screen = tester.widget<WorkoutsScreen>(find.byType(WorkoutsScreen));
        final store = screen.schedule!.customPlans!;
        final custom = sample();
        await store.save(custom);
        await store.usePlan(custom.id);
        await tester.pumpAndSettle();
        await visibleTap(tester, key('workout-featured-exercises'));
        await visibleTap(tester, key('checklist-set-0-0'));
        await visibleTap(tester, key('checklist-set-0-1'));
        expect(key('complete-workout-button'), findsNothing);
        Navigator.of(tester.element(find.byType(WorkoutExercisesScreen))).pop();
        await tester.pumpAndSettle();
        expect(bar(tester).value, closeTo(2 / 3, .0001));
        await integration.destination(tester, 0);
        final data = tester
            .widget<DailyOverviewCard>(find.byType(DailyOverviewCard))
            .data;
        expect(data.workoutProgress, closeTo(2 / 3, .0001));
        expect(data.workout, OverviewWorkoutStatus.marked);
        expect(data.activeDays, 0);
        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
        await mount(tester, f, native.rightRegions, mode: mode);
        await integration.destination(tester, 1);
        expect(bar(tester).value, closeTo(2 / 3, .0001));
        expect(key('workout-featured-exercises'), findsNothing);
        expect(find.text("Today's Workout"), findsOneWidget);
        expect(find.text(custom.name), findsOneWidget);
        expect(find.textContaining('Estimated'), findsNothing);
        expect(find.text('Guide'), findsNothing);
        await visibleTap(tester, key('checklist-set-0-0'));
        expect(bar(tester).value, closeTo(1 / 3, .0001));
        await visibleTap(tester, key('week-day-2026-11-24'));
        expect(key('checklist-set-0-0'), findsNothing);
        expect(find.textContaining('Preview only'), findsOneWidget);
        expect(bar(tester).value, 0);
        await visibleTap(tester, key('week-day-2026-11-23'));
        expect(bar(tester).value, closeTo(1 / 3, .0001));
        await mount(tester, f, native.innerPortraitRegions, mode: mode);
        expect(find.widgetWithText(Tab, 'Workout'), findsOneWidget);
        expect(find.text('Start Workout'), findsOneWidget);
        expect(find.byType(WorkoutExerciseList), findsNothing);
        expect(f.api.completionCalls, 0);
        expect(f.api.history, isEmpty);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }
  testWidgets(
    'recovery status full gray and list reaches final card above bottom safe area',
    (tester) async {
      final f = integration.IntegrationFixture();
      f.api.workoutSchedules[f.api.restoredProfile!.accountId!] = [1, 2];
      await f.seed();
      await mount(
        tester,
        f,
        native.outerPortraitRegions,
        mode: ThemeMode.light,
      );
      await integration.destination(tester, 1);
      await visibleTap(tester, key('week-day-2026-11-24'));
      expect(bar(tester).value, 1);
      expect(find.text('Recovery Day'), findsWidgets);
      expect(find.text('View Plan'), findsOneWidget);
      await visibleTap(tester, key('week-day-2026-11-23'));
      await visibleTap(tester, key('workout-featured-exercises'));
      expect(find.text('Guide'), findsNothing);
      final list = find.byType(ListView).last;
      final scroll = tester.state<ScrollableState>(
        find.descendant(of: list, matching: find.byType(Scrollable)).first,
      );
      scroll.position.jumpTo(scroll.position.maxScrollExtent);
      await tester.pumpAndSettle();
      final last = key('checklist-exercise-5');
      expect(
        tester.getRect(last).bottom,
        lessThanOrEqualTo(native.outerPortraitRegions.size.height - 34),
      );
      final safe = tester.widget<SafeArea>(
        find
            .descendant(
              of: find.byType(WorkoutExercisesScreen),
              matching: find.byType(SafeArea),
            )
            .last,
      );
      expect(safe.bottom, false);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
}

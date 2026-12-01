import 'package:digigym/screens/workout_history_screen.dart';
import 'package:digigym/widgets/workout_streak_dialog.dart';
import 'package:digigym/widgets/monthly_activity_calendar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_3_integration_test.dart' as integration;
import 'duo_32_refinements_test.dart' show mount, key;
import 'duo_home_layout_test.dart' as native;
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

Finder get tabs => find.byType(TabBar);
Finder get pages => key('workout-pages');
PageController pageController(WidgetTester t) =>
    t.widget<PageView>(pages).controller!;
TabController tabController(WidgetTester t) =>
    t.widget<TabBar>(tabs).controller!;

void main() {
  setUpAll(loadWorkoutVisualFonts);
  testWidgets('Android Home does not enable the new intake calendar behavior', (
    t,
  ) async {
    final f = integration.IntegrationFixture();
    await f.nutrition.addFoodEntry('Logged intake', 5000, integration.today);
    await integration.mount(
      t,
      f,
      const Size(466, 800),
      platform: TargetPlatform.android,
    );
    expect(
      t
          .widget<MonthlyActivityCalendar>(find.byType(MonthlyActivityCalendar))
          .nutrition,
      isNull,
    );
    expect(
      find.byKey(const ValueKey('nutrition-goal-2026-11-23')),
      findsNothing,
    );
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });
  for (final wide in [false, true]) {
    for (final dark in [false, true]) {
      testWidgets(
        'Duo centered streak hierarchy and history wide=$wide dark=$dark',
        (t) async {
          final f = integration.IntegrationFixture();
          f.api.streak = wide ? 2 : 1;
          await f.nutrition.addFoodEntry(
            'Logged intake',
            5000,
            integration.today,
          );
          await mount(
            t,
            f,
            wide ? native.rightRegions : native.outerPortraitRegions,
            mode: dark ? ThemeMode.dark : ThemeMode.light,
          );
          final calendar = t.widget<MonthlyActivityCalendar>(
            find.byType(MonthlyActivityCalendar),
          );
          expect(calendar.nutrition, isNotNull);
          expect(calendar.nutrition!.accountId, f.nutrition.ownerId);
          expect(key('nutrition-goal-2026-11-23'), findsOneWidget);
          final trigger = key('view-workout-streak');
          await t.ensureVisible(trigger);
          await t.tap(trigger);
          await t.pumpAndSettle();
          final modal = find.byType(WorkoutStreakDialog);
          expect(modal, findsOneWidget);
          expect(find.text('Workout Streak'), findsOneWidget);
          expect(
            find.text(wide ? 'Days Streak' : 'Day Streak'),
            findsOneWidget,
          );
          final count = key('streak-count');
          expect(t.widget<Text>(count).style!.fontSize, 80);
          expect(t.widget<Text>(count).style!.fontWeight, FontWeight.w700);
          final flame = find.descendant(
            of: modal,
            matching: find.byIcon(Icons.local_fire_department_rounded),
          );
          expect(flame, findsOneWidget);
          expect(t.widget<Icon>(flame).size, 96);
          expect(t.getCenter(flame).dx, closeTo(t.getCenter(count).dx, .1));
          expect(t.getRect(flame).bottom, lessThan(t.getRect(count).top));
          expect(
            find.text('Keep building your workout consistency!'),
            findsOneWidget,
          );
          expect(find.text('Your Last 7 Days'), findsNothing);
          expect(find.textContaining('Workout recorded'), findsNothing);
          expect(find.textContaining('Activity only'), findsNothing);
          expect(find.byTooltip('Close'), findsOneWidget);
          final history = key('streak-view-history');
          final button = t.widget<OutlinedButton>(history);
          expect(
            button.style!.backgroundColor!.resolve({}),
            t.widget<Icon>(flame).color!.withValues(alpha: .10),
          );
          expect(button.style!.minimumSize!.resolve({})!.height, 52);
          expect(t.getSize(history).width, greaterThan(300));
          await t.ensureVisible(history);
          await t.tap(history);
          await t.pumpAndSettle();
          expect(modal, findsNothing);
          expect(find.byType(WorkoutHistoryScreen), findsOneWidget);
          expect(t.takeException(), isNull);
          await t.pumpWidget(const SizedBox());
        },
      );
    }
    testWidgets(
      'Duo tabs animate continuously, swipe and retain tab selection wide=$wide',
      (t) async {
        final f = integration.IntegrationFixture();
        await mount(
          t,
          f,
          wide ? native.rightRegions : native.outerPortraitRegions,
        );
        await integration.destination(t, 1);
        expect(pageController(t).page, 0);
        await t.tap(find.widgetWithText(Tab, 'Recommended'));
        await t.pump();
        await t.pump(const Duration(milliseconds: 75));
        final intermediate = pageController(t).page!;
        expect(intermediate, greaterThan(0));
        expect(intermediate, lessThan(1));
        expect(tabController(t).animation!.value, closeTo(intermediate, .02));
        await t.pumpAndSettle();
        expect(pageController(t).page, closeTo(1, .001));
        expect(tabController(t).index, 1);
        // Horizontal drag uses the same tab/page progress, without a second route.
        final gesture = await t.startGesture(t.getCenter(pages));
        await gesture.moveBy(const Offset(-25, 0));
        await t.pump();
        await gesture.moveBy(Offset(-t.getSize(pages).width * .62, 0));
        await t.pump(const Duration(milliseconds: 50));
        final swiping = pageController(t).page!;
        expect(swiping, greaterThan(1));
        expect(swiping, lessThan(2));
        expect(tabController(t).animation!.value, closeTo(swiping, .02));
        await gesture.up();
        await t.pumpAndSettle();
        expect(pageController(t).page, closeTo(2, .001));
        expect(tabController(t).index, 2);
        await t.tap(find.widgetWithText(Tab, 'Workout'));
        await t.pumpAndSettle();
        expect(pageController(t).page, closeTo(0, .001));
        // Posture changes retain the current main tab.
        await t.tap(find.widgetWithText(Tab, 'Recommended'));
        await t.pumpAndSettle();
        await mount(
          t,
          f,
          wide ? native.outerPortraitRegions : native.rightRegions,
        );
        expect(pageController(t).page, closeTo(1, .001));
        expect(tabController(t).index, 1);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );
  }
}

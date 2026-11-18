import 'package:digigym/screens/dashboard_screen.dart';
import 'package:digigym/services/workout_session_controller.dart';
import 'package:digigym/widgets/dashboard_glass_card.dart';
import 'package:digigym/widgets/dashboard_number.dart';
import 'package:digigym/widgets/dashboard_progress_card.dart';
import 'package:digigym/widgets/floating_bottom_navigation_bar.dart';
import 'package:digigym/widgets/monthly_activity_calendar.dart';
import 'package:digigym/widgets/segmented_progress_ring.dart';
import 'package:digigym/widgets/stat_card.dart';
import 'package:digigym/widgets/weekly_workout_schedule.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_home_layout_test.dart' as home;
import 'fit_115_flows_test.dart' show visibleTap;
import 'live_workout_ui_test.dart' show startWorkout, tapWithCountdown;
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;
import 'support/memory_schedule_storage.dart';

final footer = find.byKey(const ValueKey('dashboard-portrait-workout-time'));
final statistics = find.byKey(const ValueKey('dashboard-portrait-statistics'));

void main() {
  setUpAll(loadWorkoutVisualFonts);
  setUp(() {
    final view =
        TestWidgetsFlutterBinding.instance.platformDispatcher.views.single;
    view.devicePixelRatio = 1;
    addTearDown(view.resetDevicePixelRatio);
    addTearDown(view.resetPhysicalSize);
    addTearDown(view.resetPadding);
    addTearDown(view.resetViewPadding);
  });

  for (final (pose, viewport, regions) in [
    ('closed', home.closed, home.outerPortraitRegions),
    ('unfolded', home.innerPortrait, home.innerPortraitRegions),
  ]) {
    for (final mode in [ThemeMode.dark, ThemeMode.light]) {
      testWidgets(
        '$pose ${mode.name} reuses compact unified portrait cards and scrolls clear of navigation',
        (tester) async {
          home.setViewport(tester, viewport);
          await home.pumpHome(
            tester,
            home.homeApi(includePreviousMonth: true),
            mode: mode,
            navigationRegions: regions,
          );
          final progress = tester.widget<DashboardProgressCard>(home.progress);
          expect(progress.footer, isNotNull);
          expect(
            find.descendant(of: home.progress, matching: footer),
            findsOneWidget,
          );
          expect(
            find.descendant(of: home.progress, matching: find.byType(Divider)),
            findsOneWidget,
          );
          expect(home.startFromHome, findsNothing);
          expect(home.stopFromHome, findsNothing);
          expect(
            find.byKey(const ValueKey('dashboard-statistics-panel')),
            findsNothing,
          );
          final cards = find.descendant(
            of: statistics,
            matching: find.byType(DashboardGlassCard),
          );
          expect(cards, findsNWidgets(3));
          expect(
            find.descendant(of: statistics, matching: find.byType(StatCard)),
            findsNWidgets(3),
          );
          final metricRects = [
            for (final element in cards.evaluate())
              tester.getRect(find.byWidget(element.widget)),
          ];
          for (var i = 1; i < metricRects.length; i++) {
            expect(
              metricRects[i].height,
              closeTo(metricRects.first.height, .01),
            );
            expect(
              metricRects[i].top - metricRects[i - 1].bottom,
              closeTo(10, .01),
            );
          }
          final progressRect = tester.getRect(home.progress);
          expect(metricRects.first.top, closeTo(progressRect.top, .01));
          expect(metricRects.last.bottom, closeTo(progressRect.bottom, .01));
          for (final card in tester.widgetList<StatCard>(
            find.descendant(of: statistics, matching: find.byType(StatCard)),
          )) {
            final finder = find.byWidget(card);
            final surface = find.ancestor(
              of: finder,
              matching: find.byType(DashboardGlassCard),
            );
            expect(
              tester.getCenter(finder).dy,
              closeTo(tester.getCenter(surface).dy, .01),
            );
          }
          for (final label in ["Today's Progress", 'Calorie Goal']) {
            final finder = find.text(label);
            final text = tester.widget<Text>(finder);
            final painter = TextPainter(
              text: TextSpan(text: label, style: text.style),
              textDirection: TextDirection.ltr,
            )..layout(maxWidth: tester.getSize(finder).width);
            expect(painter.computeLineMetrics(), hasLength(1), reason: label);
            painter.dispose();
          }
          final headingStyle = tester
              .widget<Text>(find.text("Today's Progress"))
              .style!;
          expect(headingStyle.fontSize, inInclusiveRange(16, 18));
          expect(headingStyle.fontWeight, FontWeight.w600);
          expect(find.text('Daily calorie target'), findsNothing);
          expect(progress.ringDiameter, pose == 'closed' ? 133 : 168);
          expect(
            metricRects.first.left,
            greaterThan(tester.getBottomRight(home.progress).dx),
          );
          final weekCard = find.descendant(
            of: home.schedule,
            matching: find.byType(DashboardGlassCard),
          );
          expect(
            find.descendant(of: weekCard, matching: find.text('Your Week')),
            findsOneWidget,
          );
          expect(
            tester
                .widget<WeeklyWorkoutSchedule>(home.schedule)
                .integratedHeader,
            isTrue,
          );
          expect(
            find.descendant(
              of: home.monthCard,
              matching: find.text('Monthly Activity'),
            ),
            findsOneWidget,
          );
          expect(
            tester
                .widget<MonthlyActivityCalendar>(home.calendar)
                .integratedHeader,
            isTrue,
          );
          expect(
            tester.widget<MonthlyActivityCalendar>(home.calendar).expandCard,
            isFalse,
          );
          expect(
            find.descendant(of: home.monthCard, matching: find.byType(Divider)),
            findsOneWidget,
          );
          expect(
            tester
                .widget<FloatingBottomNavigationBar>(home.navigation)
                .vertical,
            pose == 'closed',
          );
          for (final number in tester.widgetList<DashboardNumber>(
            find.byType(DashboardNumber),
          )) {
            expect(
              number.fontSize,
              greaterThanOrEqualTo(StatCard.compactFontSize),
            );
          }
          if (pose == 'closed') {
            final rail = tester.getRect(home.navigation);
            for (final card in [
              home.progress,
              statistics,
              home.schedule,
              home.calendar,
            ]) {
              expect(tester.getBottomRight(card).dx, lessThan(rail.left));
            }
          }
          final scroll = tester.state<ScrollableState>(
            find
                .descendant(
                  of: find.byType(DashboardPage),
                  matching: find.byType(Scrollable),
                )
                .first,
          );
          scroll.position.jumpTo(scroll.position.maxScrollExtent);
          await tester.pumpAndSettle();
          final calendarBottom = tester.getBottomRight(home.calendar).dy;
          expect(
            calendarBottom,
            lessThan(viewport.size.height - viewport.padding.bottom),
          );
          if (pose == 'unfolded') {
            expect(
              calendarBottom,
              lessThan(tester.getTopLeft(home.navigation).dy),
            );
          }
          expect(
            find.byTooltip('Previous activity month').hitTestable(),
            findsOneWidget,
          );
          if (pose == 'closed' && mode == ThemeMode.dark) {
            await expectLater(
              find.byType(MaterialApp),
              matchesGoldenFile('goldens/duo_home_closed_dark_monthly.png'),
            );
          }
          await visibleTap(tester, find.byTooltip('Previous activity month'));
          expect(
            tester
                .widget<Text>(find.byKey(const ValueKey('activity-month')))
                .data,
            'OCT',
          );
          await visibleTap(tester, find.byTooltip('Next activity month'));
          expect(
            tester
                .widget<Text>(find.byKey(const ValueKey('activity-month')))
                .data,
            'NOV',
          );
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets(
    'portrait live progress and elapsed readout retain the same session while unfolding',
    (tester) async {
      home.setViewport(tester, home.closed);
      final api = home.homeApi();
      final storage = MemoryScheduleStorage();
      var elapsed = Duration.zero;
      await home.pumpHome(
        tester,
        api,
        navigationRegions: home.outerPortraitRegions,
        workoutClock: () => elapsed,
        workoutSessionStorage: storage,
      );
      final session = tester
          .widget<DashboardPage>(find.byType(DashboardPage))
          .session!;
      await visibleTap(tester, home.tab('Workout'));
      await startWorkout(tester);
      elapsed = const Duration(minutes: 2, seconds: 15);
      await tester.pump(const Duration(seconds: 1));
      await tapWithCountdown(
        tester,
        find.byKey(const ValueKey('pause-resume-workout')),
      );
      await visibleTap(tester, home.tab('Home'));
      expect(tester.widget<StatCard>(footer).value, '02:15');
      final percent = tester
          .widget<SegmentedProgressRing>(find.byType(SegmentedProgressRing))
          .progress;
      expect(percent, greaterThan(0));
      home.setViewport(tester, home.innerPortrait);
      await home.pumpHome(
        tester,
        api,
        navigationRegions: home.innerPortraitRegions,
        workoutClock: () => elapsed,
        workoutSessionStorage: storage,
      );
      expect(
        tester.widget<DashboardPage>(find.byType(DashboardPage)).session,
        same(session),
      );
      expect(session.phase, WorkoutSessionPhase.paused);
      expect(tester.widget<StatCard>(footer).value, '02:15');
      expect(
        tester
            .widget<SegmentedProgressRing>(find.byType(SegmentedProgressRing))
            .progress,
        percent,
      );
      expect(home.startFromHome, findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Duo portrait large text reflows instead of clipping cards', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    for (final (viewport, regions) in [
      (home.closed, home.outerPortraitRegions),
      (home.innerPortrait, home.innerPortraitRegions),
    ]) {
      home.setViewport(tester, viewport);
      await home.pumpHome(tester, home.homeApi(), navigationRegions: regions);
      expect(
        tester.getTopLeft(statistics).dx,
        tester.getTopLeft(home.progress).dx,
      );
      expect(
        tester.getTopLeft(statistics).dy,
        greaterThan(tester.getBottomRight(home.progress).dy),
      );
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets(
    'portrait alignment grows with accessibility text and long readouts',
    (tester) async {
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      for (final scale in [1.25, 2.0, 3.0]) {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        for (final (viewport, regions) in [
          (home.closed, home.outerPortraitRegions),
          (home.innerPortrait, home.innerPortraitRegions),
        ]) {
          home.setViewport(tester, viewport);
          final api = home.homeApi();
          api.restoredProfile!
            ..weight = 180
            ..workoutTime = 120;
          await home.pumpHome(tester, api, navigationRegions: regions);
          if (scale == 1.25) {
            expect(
              tester.getTopLeft(statistics).dy,
              closeTo(tester.getTopLeft(home.progress).dy, .01),
            );
            expect(
              tester.getBottomRight(statistics).dy,
              closeTo(tester.getBottomRight(home.progress).dy, .01),
            );
          }
          expect(find.text('Calorie Goal'), findsOneWidget);
          expect(
            tester.takeException(),
            isNull,
            reason: '${viewport.size} at $scale',
          );
        }
      }
    },
  );
}

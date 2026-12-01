import 'package:digigym/models/daily_overview.dart';
import 'package:digigym/screens/workouts_screen.dart';
import 'package:digigym/widgets/daily_overview_card.dart';
import 'package:digigym/widgets/dashboard_glass_card.dart';
import 'package:digigym/widgets/dashboard_number.dart';
import 'package:digigym/widgets/dot_matrix_text.dart';
import 'package:digigym/widgets/duo_layout.dart';
import 'package:digigym/widgets/monthly_activity_calendar.dart';
import 'package:digigym/widgets/soft_glow_icon.dart';
import 'package:digigym/widgets/stat_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_3_integration_test.dart' as integration;
import 'duo_32_refinements_test.dart' show mount, key;
import 'duo_home_layout_test.dart' as native;
import 'fit_115_flows_test.dart' show visibleTap;
import 'workout_streak_dialog_test.dart' show entry;
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

Finder get calendarCard => find.descendant(
  of: find.byType(MonthlyActivityCalendar),
  matching: find.byType(DashboardGlassCard),
);

void main() {
  setUpAll(loadWorkoutVisualFonts);
  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets(
      'folded Home left-aligns content without changing card geometry ${mode.name}',
      (tester) async {
        final fixture = integration.IntegrationFixture();
        await fixture.seed();
        await mount(tester, fixture, native.outerPortraitRegions, mode: mode);
        final metrics = key('daily-overview-body-metrics');
        // Duo 3.3 baseline: identical 342 x 87 metric group, 165-wide cards.
        expect(tester.getRect(metrics), const Rect.fromLTRB(20, 356, 362, 443));
        final cards = find.descendant(
          of: metrics,
          matching: find.byType(DashboardGlassCard),
        );
        expect(cards, findsNWidgets(2));
        for (var i = 0; i < 2; i++) {
          final rect = tester.getRect(cards.at(i));
          expect(rect.size, const Size(165, 87));
          final stat = find.descendant(
            of: cards.at(i),
            matching: find.byType(StatCard),
          );
          final row = find
              .descendant(of: stat, matching: find.byType(Row))
              .first;
          final content = tester.getRect(row);
          expect(content.center.dx, closeTo(rect.center.dx, .5));
          expect(content.center.dy, closeTo(rect.center.dy, .5));
          expect(content.height, 51);
          expect(
            (content.center.dy - rect.center.dy).abs(),
            lessThanOrEqualTo(2),
          );
          final number = tester.widget<DashboardNumber>(
            find.descendant(of: stat, matching: find.byType(DashboardNumber)),
          );
          final glyph = find.descendant(
            of: stat,
            matching: find.byType(SoftGlowIcon),
          );
          final numberWidget = find.descendant(
            of: stat,
            matching: find.byType(DashboardNumber),
          );
          final subtitle = find.descendant(
            of: stat,
            matching: find.text(tester.widget<StatCard>(stat).title),
          );
          expect(tester.getRect(glyph).left, closeTo(rect.left + 12, .01));
          expect(
            tester.getRect(numberWidget).left - tester.getRect(glyph).right,
            closeTo(StatCard.iconGap, .01),
          );
          expect(
            tester.getRect(subtitle).left,
            closeTo(tester.getRect(numberWidget).left, .01),
          );
          final dots = find.descendant(
            of: numberWidget,
            matching: find.byType(DotMatrixText),
          );
          expect(
            tester.getRect(dots).left,
            closeTo(tester.getRect(subtitle).left, .01),
          );
          final unit = find.descendant(
            of: numberWidget,
            matching: find.text(i == 0 ? 'min' : 'g'),
          );
          expect(unit, findsOneWidget);
          expect(
            tester.getRect(unit).left,
            greaterThan(tester.getRect(dots).left),
          );
          expect(
            tester.getRect(unit).right,
            lessThanOrEqualTo(rect.right - 12),
          );
          expect(tester.widget<StatCard>(stat).centerContent, isFalse);
          expect(number.fontSize, StatCard.compactFontSize);
          expect(number.unitFontSize, StatCard.compactUnitFontSize);
          expect(
            tester
                .widget<SoftGlowIcon>(
                  find.descendant(
                    of: stat,
                    matching: find.byType(SoftGlowIcon),
                  ),
                )
                .size,
            StatCard.iconSize,
          );
        }
        final rings = tester.widget<DailyOverviewRings>(
          find.byType(DailyOverviewRings),
        );
        expect(
          rings.workoutColor,
          mode == ThemeMode.dark
              ? const Color(0xFF3CBF5F)
              : const Color(0xFF237C47),
        );
        expect(
          rings.consistencyColor,
          mode == ThemeMode.dark
              ? const Color(0xFF63B9EE)
              : const Color(0xFF2375A3),
        );
        expect(
          rings.calorieColor,
          mode == ThemeMode.dark
              ? const Color(0xFFFF8800)
              : const Color(0xFFC45412),
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
    testWidgets(
      'unfolded Home balances date grid rings legend and rail ${mode.name}',
      (tester) async {
        final f = integration.IntegrationFixture();
        f.api.workoutSchedules[f.api.restoredProfile!.accountId!] = [0];
        f.api.history.add(entry(99, DateTime(2026, 8, 2)));
        await f.seed();
        await mount(tester, f, native.rightRegions, mode: mode);
        final overview = tester.getRect(key('daily-overview-card'));
        final metrics = tester.getRect(key('daily-overview-body-metrics'));
        final calendar = tester.getRect(calendarCard);
        expect(
          calendar.height,
          215,
        ); // Duo 3.7 adds a further seven points only to date rows.
        expect(
          tester.getRect(key('month-day-2026-11-14')).top -
              tester.getRect(key('month-day-2026-11-07')).top,
          closeTo(22.8, .001),
        );
        expect(overview.height, inInclusiveRange(441.6, 455));
        expect(overview.bottom, metrics.bottom);
        expect(
          overview.width / (overview.width + metrics.width),
          closeTo(.4, .001),
        );
        expect(
          tester.getSize(find.byType(DailyOverviewRings)).width,
          inInclusiveRange(200.6, 220),
        );
        final regions = native.rightRegions;
        final rail = regions.pillFrame(
          MediaQueryData(
            size: regions.size,
            padding: regions.safeArea,
            viewPadding: regions.safeArea,
          ),
        )!;
        expect(rail.bottom - metrics.bottom, closeTo(6, .01));
        expect(
          tester.getRect(key('dashboard-consistency-action')).bottom,
          closeTo(overview.bottom - 14, .01),
        );
        // Approved header positions remain independent of the lower card group.
        expect(
          tester.getRect(key('dashboard-brand-logo')).top,
          inInclusiveRange(38, 40),
        );
        final scroll = tester.state<ScrollableState>(
          find.byType(Scrollable).first,
        );
        expect(scroll.position.maxScrollExtent, 0);
        final data = tester
            .widget<DailyOverviewCard>(find.byType(DailyOverviewCard))
            .data;
        expect(data.workoutDay, OverviewWorkoutDay.rest);
        expect(data.calories, 640);
        expect(data.target, 1968); // Existing in-memory profile target.
        final ring = tester.widget<DailyOverviewRings>(
          find.byType(DailyOverviewRings),
        );
        expect(ring.data, same(data));
        for (var i = 0; i < 3; i++) {
          await visibleTap(tester, find.byTooltip('Previous activity month'));
        }
        expect(tester.widget<Text>(key('activity-month')).data, 'AUG');
        expect(scroll.position.maxScrollExtent, 0); // includes a six-row month.
        expect(
          tester.getRect(key('daily-overview-body-metrics')).bottom,
          closeTo(rail.bottom - 6, .01),
        );
        expect(
          tester.getRect(key('daily-overview-card')).bottom,
          metrics.bottom,
        );
        await mount(tester, f, native.outerPortraitRegions, mode: mode);
        expect(tester.widget<Text>(key('activity-month')).data, 'AUG');
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
    testWidgets(
      'Home headings and secondary actions match in every Duo pose ${mode.name}',
      (tester) async {
        final f = integration.IntegrationFixture();
        for (final regions in [
          native.outerPortraitRegions,
          native.outerLandscapeRightRegions,
          native.rightRegions,
          native.innerPortraitRegions,
        ]) {
          await mount(tester, f, regions, mode: mode);
          final heading = tester.widget<Text>(find.text('Your Week')).style!;
          expect(heading.fontSize, 14);
          expect(heading.fontWeight, FontWeight.w500);
          expect(
            tester.widget<Text>(find.text('Monthly Activity')).style,
            heading,
          );
          if (find.text("Today's Progress").evaluate().isNotEmpty) {
            expect(
              tester.widget<Text>(find.text("Today's Progress")).style,
              heading,
            );
          }
          final week = tester.widget<TextButton>(key('dashboard-week-see-all'));
          final history = tester.widget<TextButton>(
            key('monthly-workout-history'),
          );
          expect(
            history.style!.textStyle!.resolve({}),
            week.style!.textStyle!.resolve({}),
          );
          expect(
            history.style!.foregroundColor!.resolve({}),
            week.style!.foregroundColor!.resolve({}),
          );
          expect(week.style!.textStyle!.resolve({})!.fontSize, 12);
          expect(history.style!.minimumSize!.resolve({}), const Size(48, 28));
          expect(week.onPressed, isNotNull);
          expect(history.onPressed, isNotNull);
          expect(tester.takeException(), isNull);
        }
        await tester.pumpWidget(const SizedBox());
      },
    );
  }
  testWidgets('Home actions retain schedule and history navigation', (
    tester,
  ) async {
    final f = integration.IntegrationFixture();
    await mount(tester, f, native.rightRegions);
    await visibleTap(tester, key('dashboard-week-see-all'));
    expect(find.byType(WorkoutsScreen), findsOneWidget);
    expect(find.text('Weekly Schedule'), findsOneWidget);
    await integration.destination(tester, 0);
    await visibleTap(tester, key('monthly-workout-history'));
    expect(find.text('Workout History'), findsOneWidget);
    expect(f.api.completionCalls, 0);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('large Home text retains accessible scrolling', (tester) async {
    final f = integration.IntegrationFixture();
    final regions = native.rightRegions;
    await integration.mount(
      tester,
      f,
      regions.size,
      platform: TargetPlatform.iOS,
      deviceProfile: DeviceLayoutProfile.iPhoneDuo,
      regions: regions,
      insets: regions.safeArea,
      textScale: 3,
    );
    expect(
      tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position
          .maxScrollExtent,
      greaterThan(0),
    );
    await tester.ensureVisible(key('monthly-workout-history'));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets(
    'standard Android Home reuses compact styling without landscape geometry',
    (tester) async {
      final f = integration.IntegrationFixture();
      await integration.mount(tester, f, const Size(426, 952));
      expect(tester.widget<Text>(find.text('Your Week')).style!.fontSize, 14);
      expect(
        tester.widget<Text>(find.text('Your Week')).style!.fontWeight,
        FontWeight.w500,
      );
      expect(
        tester
            .widget<MonthlyActivityCalendar>(
              find.byType(MonthlyActivityCalendar),
            )
            .dateRowScale,
        1,
      );
      expect(
        tester
            .widget<DailyOverviewCard>(find.byType(DailyOverviewCard))
            .alignLegendToBottom,
        isFalse,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
}

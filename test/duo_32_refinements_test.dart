import 'package:digigym/screens/workout_history_screen.dart';
import 'package:digigym/widgets/daily_overview_card.dart';
import 'package:digigym/widgets/duo_layout.dart';
import 'package:digigym/widgets/soft_glow_icon.dart';
import 'package:digigym/widgets/workout_streak_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_3_integration_test.dart' as integration;
import 'duo_home_layout_test.dart' as native;
import 'fit_115_flows_test.dart' show visibleTap;
import 'workout_streak_dialog_test.dart' show entry;
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

Finder key(String id) => find.byKey(ValueKey(id));
Future<void> mount(
  WidgetTester tester,
  integration.IntegrationFixture fixture,
  DuoNavigationRegions regions, {
  ThemeMode mode = ThemeMode.dark,
}) => integration.mount(
  tester,
  fixture,
  regions.size,
  mode: mode,
  platform: TargetPlatform.iOS,
  deviceProfile: DeviceLayoutProfile.iPhoneDuo,
  regions: regions,
  insets: regions.safeArea,
);

void main() {
  setUpAll(loadWorkoutVisualFonts);
  for (final mode in [ThemeMode.dark, ThemeMode.light]) {
    testWidgets(
      'Home fits landscape, aligns cards and retains compact values ${mode.name}',
      (tester) async {
        final fixture = integration.IntegrationFixture();
        fixture.api.workoutSchedules[fixture.api.restoredProfile!.accountId!] =
            [0];
        fixture.api.history.add(entry(99, DateTime(2026, 8, 2)));
        await fixture.seed();
        await mount(tester, fixture, native.rightRegions, mode: mode);
        final card = tester.getRect(key('daily-overview-card'));
        final metrics = tester.getRect(key('daily-overview-body-metrics'));
        expect(card.bottom, closeTo(metrics.bottom, 1));
        expect(
          tester.getSize(find.byType(DailyOverviewRings)).width,
          greaterThanOrEqualTo(168),
        );
        final scroll = tester.state<ScrollableState>(
          find.byType(Scrollable).first,
        );
        expect(scroll.position.maxScrollExtent, 0);
        expect(
          card.bottom,
          lessThanOrEqualTo(native.rightRegions.size.height - 34),
        );
        final data = tester
            .widget<DailyOverviewCard>(find.byType(DailyOverviewCard))
            .data;
        expect(data.calories, 640);
        final moon = find.descendant(
          of: key('dashboard-workout-action'),
          matching: find.byType(SoftGlowIcon),
        );
        expect(tester.widget<SoftGlowIcon>(moon).icon, Icons.bedtime_outlined);
        expect(
          tester.widget<SoftGlowIcon>(moon).color,
          mode == ThemeMode.dark
              ? const Color(0xFF9CA8B3)
              : const Color(0xFF5C6873),
        );
        for (var month = 0; month < 3; month++) {
          await visibleTap(tester, find.byTooltip('Previous activity month'));
        }
        expect(tester.widget<Text>(key('activity-month')).data, 'AUG');
        expect(scroll.position.maxScrollExtent, 0);
        expect(
          tester.getRect(key('daily-overview-card')).bottom,
          closeTo(tester.getRect(key('daily-overview-body-metrics')).bottom, 1),
        );
        await mount(tester, fixture, native.outerPortraitRegions, mode: mode);
        expect(tester.widget<Text>(key('activity-month')).data, 'AUG');
        final small = tester.getRect(key('daily-overview-body-metrics'));
        expect(small.height, inInclusiveRange(65, 90));
        expect(
          tester
              .widget<DailyOverviewCard>(find.byType(DailyOverviewCard))
              .data
              .calories,
          640,
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
    testWidgets('all streak content fits the three native poses ${mode.name}', (
      tester,
    ) async {
      final fixture = integration.IntegrationFixture();
      for (final regions in [
        native.outerPortraitRegions,
        native.rightRegions,
        native.innerPortraitRegions,
      ]) {
        await mount(tester, fixture, regions, mode: mode);
        await visibleTap(tester, key('view-workout-streak'));
        final modal = find.byType(WorkoutStreakDialog);
        final glass = find.descendant(
          of: modal,
          matching: key('streak-today-status'),
        );
        final dialogRect = tester.getRect(find.byType(Dialog));
        expect(
          tester.getRect(glass).bottom,
          lessThanOrEqualTo(dialogRect.bottom - 10),
        );
        final scrolling = find.descendant(
          of: modal,
          matching: find.byType(Scrollable),
        );
        expect(
          tester
              .state<ScrollableState>(scrolling.first)
              .position
              .maxScrollExtent,
          0,
          reason: '${regions.pose}',
        );
        final history = tester.widget<IconButton>(key('streak-view-history'));
        expect(
          tester.getSize(key('streak-view-history')).shortestSide,
          greaterThanOrEqualTo(44),
        );
        expect(history.style!.side!.resolve({}), BorderSide.none);
        expect(history.style!.backgroundColor!.resolve({}), Colors.transparent);
        await visibleTap(tester, find.byTooltip('Close'));
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }
  testWidgets(
    'History selects by session, filters honestly and survives folds',
    (tester) async {
      final fixture = integration.IntegrationFixture();
      fixture.api.history.addAll([
        entry(1, DateTime(2026, 11, 22, 15), title: 'Evening session'),
        entry(2, DateTime(2026, 11, 22, 9), title: 'Morning session'),
        entry(3, DateTime(2026, 11, 21, 10), title: 'Earlier session'),
        for (var day = 1; day <= 12; day++)
          entry(100 + day, DateTime(2026, 11, day, 10)),
      ]);
      await mount(tester, fixture, native.rightRegions);
      await visibleTap(tester, key('monthly-workout-history'));
      expect(find.text('Workout History'), findsOneWidget);
      expect(key('workout-history-workspace'), findsOneWidget);
      expect(key('workout-history-detail-1'), findsOneWidget);
      final list = tester.widget<ListView>(
        find.byKey(const PageStorageKey('workout-history-list')),
      );
      list.controller!.jumpTo(70);
      await tester.pumpAndSettle();
      final position = list.controller!.offset;
      expect(position, greaterThan(0));
      await tester.tap(key('workout-history-session-2'));
      await tester.pumpAndSettle();
      expect(list.controller!.offset, position);
      expect(key('workout-history-detail-2'), findsOneWidget);
      Future<void> filter(int day) async {
        await visibleTap(tester, key('workout-history-calendar'));
        final date = find.byWidgetPredicate(
          (widget) => widget is Text && widget.data == '$day',
        );
        await tester.tap(date.last);
        await tester.pumpAndSettle();
        await visibleTap(tester, find.text('OK'));
      }

      await filter(22);
      expect(key('workout-history-detail-2'), findsOneWidget);
      await filter(21);
      expect(key('workout-history-detail-3'), findsOneWidget);
      await filter(20);
      expect(find.text('No workouts recorded on this day.'), findsOneWidget);
      expect(key('workout-history-detail-3'), findsNothing);
      await visibleTap(tester, key('clear-workout-history-filter'));
      expect(key('workout-history-detail-1'), findsOneWidget);
      await visibleTap(tester, key('workout-history-session-2'));
      list.controller!.jumpTo(70);
      await tester.pumpAndSettle();
      await mount(tester, fixture, native.outerPortraitRegions);
      expect(key('workout-history-workspace'), findsNothing);
      expect(list.controller!.offset, 70);
      await visibleTap(tester, key('workout-history-session-2'));
      expect(find.byType(BottomSheet), findsOneWidget);
      expect(find.text('Morning session'), findsNWidgets(2));
      final foldedPosition = list.controller!.offset;
      await mount(tester, fixture, native.rightRegions);
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsNothing);
      expect(key('workout-history-detail-2'), findsOneWidget);
      expect(list.controller!.offset, foldedPosition);
      expect(fixture.api.history.length, 15);
      expect(fixture.api.completionCalls, 0);
      final safe = find.ancestor(
        of: find.byType(WorkoutHistoryScreen),
        matching: find.byType(SafeArea),
      );
      expect(safe, findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets('large text safely scrolls instead of clipping Home or Streak', (
    tester,
  ) async {
    final fixture = integration.IntegrationFixture();
    final regions = native.rightRegions;
    await integration.mount(
      tester,
      fixture,
      regions.size,
      platform: TargetPlatform.iOS,
      deviceProfile: DeviceLayoutProfile.iPhoneDuo,
      regions: regions,
      insets: regions.safeArea,
      textScale: 3,
    );
    await visibleTap(tester, key('view-workout-streak'));
    final scroll = find
        .descendant(
          of: find.byType(WorkoutStreakDialog),
          matching: find.byType(Scrollable),
        )
        .first;
    expect(
      tester.state<ScrollableState>(scroll).position.maxScrollExtent,
      greaterThan(0),
    );
    await tester.ensureVisible(key('streak-today-status'));
    await tester.pumpAndSettle();
    await visibleTap(tester, find.byTooltip('Close'));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('empty History has no fabricated detail or selection', (
    tester,
  ) async {
    final fixture = integration.IntegrationFixture();
    await mount(tester, fixture, native.rightRegions);
    await visibleTap(tester, key('monthly-workout-history'));
    expect(find.text('No completed workouts yet'), findsOneWidget);
    expect(key('workout-history-workspace'), findsNothing);
    await mount(tester, fixture, native.outerPortraitRegions);
    expect(find.text('No completed workouts yet'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}

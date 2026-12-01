import 'package:digigym/models/workout_schedule_day.dart';
import 'package:digigym/widgets/dashboard_glass_card.dart';
import 'package:digigym/widgets/monthly_activity_calendar.dart';
import 'package:digigym/widgets/duo_layout.dart';
import 'package:digigym_backend_client/digigym_backend_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fit_115_flows_test.dart' as fit;
import 'duo_3_integration_test.dart' as integration;
import 'duo_home_layout_test.dart' as native;
import 'support/mock_secure_storage.dart';
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

Finder k(String value) => find.byKey(ValueKey(value));
Finder get card => find.byType(DashboardGlassCard);
Finder get previous => find.byWidgetPredicate(
  (widget) =>
      widget is IconButton && widget.tooltip == 'Previous activity month',
);
Finder get next => find.byWidgetPredicate(
  (widget) => widget is IconButton && widget.tooltip == 'Next activity month',
);

void main() {
  setUpAll(loadWorkoutVisualFonts);
  setUp(mockSecureStorage);
  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    for (final (posture, width, platform) in [
      ('Android', 386.0, TargetPlatform.android),
      ('Duo folded', 342.0, TargetPlatform.iOS),
      ('Duo unfolded portrait', 629.0, TargetPlatform.iOS),
      ('Duo landscape column', 400.0, TargetPlatform.iOS),
    ]) {
      testWidgets(
        'compact activity header and month navigation $posture $mode',
        (t) async {
          t.view.devicePixelRatio = 1;
          t.view.physicalSize = Size(width + 40, 1000);
          addTearDown(t.view.resetDevicePixelRatio);
          addTearDown(t.view.resetPhysicalSize);
          var now = DateTime(2026, 12, 15, 12);
          var includeHistory = false;
          var historyOpened = 0;
          final selected = <DateTime>[];
          Future<void> mount() async {
            await t.pumpWidget(
              fit.app(
                Scaffold(
                  body: SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: Builder(
                      builder: (context) => MonthlyActivityCalendar(
                        clock: () => now,
                        integratedHeader: true,
                        refinedDateLabel: true,
                        compactSixWeekMonths: true,
                        dateRowScale: 1.14,
                        headingStyle: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              fontSize: 17.3,
                              fontWeight: FontWeight.w600,
                            ),
                        onViewHistory: () => historyOpened++,
                        onCompletedDate: selected.add,
                        days: includeHistory
                            ? [
                                WorkoutScheduleDay(
                                  date: DateTime(2026, 8, 31),
                                  isCompleted: true,
                                ),
                                WorkoutScheduleDay(
                                  date: DateTime(2026, 11, 30),
                                  isCompleted: true,
                                ),
                              ]
                            : const [],
                        verifiedCalorieGoalDays: {DateTime(2026, 11, 30)},
                      ),
                    ),
                  ),
                ),
                mode: mode,
                platform: platform,
              ),
            );
            await t.pumpAndSettle();
          }

          await mount();
          final compactHeight = t.getSize(card).height;
          final reference = {
            for (final target in [
              find.byType(Divider),
              k('activity-month'),
              k('activity-date'),
              k('month-weekday-0'),
            ])
              target: t.getRect(target),
          };
          expect(previous, findsNothing);
          includeHistory = true;
          await mount();
          expect(t.getSize(card).height, closeTo(compactHeight, .01));
          for (final entry in reference.entries) {
            expect(t.getRect(entry.key), entry.value);
          }
          final prevCenter = t.getCenter(previous);
          final nextCenter = t.getCenter(next);
          expect(
            prevCenter.dy,
            closeTo(t.getCenter(k('monthly-workout-history')).dy, .01),
          );
          expect(t.getSize(previous).height, lessThanOrEqualTo(28));
          expect(t.widget<IconButton>(next).onPressed, isNull);
          await t.tap(previous);
          await t.pumpAndSettle();
          expect(find.text('NOV'), findsOneWidget);
          expect(t.getSize(card).height, closeTo(compactHeight, .01));
          expect(t.getCenter(previous), prevCenter);
          expect(t.getCenter(next), nextCenter);
          expect(k('nutrition-goal-2026-11-30'), findsOneWidget);
          expect(k('activity-state-30'), findsOneWidget);
          final completed = k('month-day-2026-11-30');
          await t.tap(completed);
          expect(selected, [DateTime(2026, 11, 30)]);
          await t.tap(k('monthly-workout-history'));
          expect(historyOpened, 1);
          for (var i = 0; i < 3; i++) {
            await t.tap(previous);
            await t.pumpAndSettle();
          }
          expect(find.text('AUG'), findsOneWidget);
          expect(t.widget<IconButton>(previous).onPressed, isNull);
          expect(t.getCenter(previous), prevCenter);
          expect(t.getCenter(next), nextCenter);
          expect(t.getSize(card).height, greaterThan(compactHeight));
          expect(t.getSize(card).height, lessThan(compactHeight + 30));
          expect(
            t.getRect(k('month-day-2026-08-31')).bottom,
            lessThan(t.getRect(card).bottom),
          );
          for (var i = 0; i < 4; i++) {
            await t.tap(next);
            await t.pumpAndSettle();
          }
          expect(find.text('DEC'), findsOneWidget);
          expect(t.getSize(card).height, closeTo(compactHeight, .01));
          now = DateTime(2027, 1, 15, 12);
          await mount();
          expect(find.text('JAN'), findsOneWidget);
          await t.tap(previous);
          await t.pumpAndSettle();
          expect(find.text('DEC'), findsOneWidget);
          expect(k('month-day-2026-12-31'), findsOneWidget);
          await t.tap(next);
          await t.pumpAndSettle();
          expect(find.text('JAN'), findsOneWidget);
          expect(k('month-day-2027-01-01'), findsOneWidget);
          expect(t.takeException(), isNull);
          await t.pumpWidget(const SizedBox());
        },
      );
    }
    for (final regions in <DuoNavigationRegions?>[
      null,
      native.outerPortraitRegions,
      native.innerPortraitRegions,
      native.rightRegions,
    ]) {
      testWidgets(
        'Home calendar composition ${regions?.pose?.name ?? 'Android'} $mode',
        (t) async {
          final f = integration.IntegrationFixture();
          f.api.history.addAll([
            for (final (id, date) in [
              (1, DateTime(2026, 8, 31)),
              (2, DateTime(2026, 10, 31)),
            ])
              CompletedWorkout(
                id: id,
                authUserId: UuidValue.fromString(fit.accountId),
                workoutName: 'Full Body Strength',
                durationMinutes: 24,
                details: '[]',
                completedAt: date.toUtc(),
              ),
          ]);
          await integration.mount(
            t,
            f,
            regions?.size ?? const Size(1280 / 3, 952),
            mode: mode,
            platform: regions == null
                ? TargetPlatform.android
                : TargetPlatform.iOS,
            deviceProfile: regions == null
                ? DeviceLayoutProfile.standard
                : DeviceLayoutProfile.iPhoneDuo,
            regions: regions,
            insets:
                regions?.safeArea ?? const EdgeInsets.only(top: 24, bottom: 24),
          );
          final calendar = find.byType(MonthlyActivityCalendar);
          final glass = find.descendant(of: calendar, matching: card);
          final initial = t.getRect(glass);
          final wide = regions == native.rightRegions;
          Rect? metrics;
          if (wide) {
            metrics = t.getRect(k('daily-overview-body-metrics'));
            expect(metrics.top - initial.bottom, closeTo(12, .01));
            expect(initial.left, metrics.left);
            expect(initial.right, metrics.right);
            expect(
              metrics.bottom,
              lessThanOrEqualTo(regions!.size.height - regions.safeArea.bottom),
            );
          }
          await t.ensureVisible(previous);
          await t.pumpAndSettle();
          await t.tap(previous);
          await t.pumpAndSettle();
          expect(find.text('OCT'), findsOneWidget);
          final october = t.getRect(glass);
          expect(october.size, initial.size);
          if (wide) {
            expect(t.getRect(k('daily-overview-body-metrics')), metrics);
          }
          for (var i = 0; i < 2; i++) {
            await t.tap(previous);
            await t.pumpAndSettle();
          }
          expect(find.text('AUG'), findsOneWidget);
          expect(k('month-day-2026-08-31'), findsOneWidget);
          final august = t.getRect(glass);
          expect(august.width, initial.width);
          if (wide) {
            final lastMetrics = t.getRect(k('daily-overview-body-metrics'));
            expect(lastMetrics.top - august.bottom, closeTo(12, .01));
            expect(
              lastMetrics.bottom,
              lessThanOrEqualTo(regions!.size.height - regions.safeArea.bottom),
            );
          } else {
            await t.ensureVisible(k('month-day-2026-08-31'));
            await t.pumpAndSettle();
            expect(k('month-day-2026-08-31').hitTestable(), findsOneWidget);
          }
          expect(t.takeException(), isNull);
          await t.pumpWidget(const SizedBox());
        },
      );
    }
    testWidgets('compact navigation supports enlarged text $mode', (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(342, 640);
      addTearDown(t.view.resetDevicePixelRatio);
      addTearDown(t.view.resetPhysicalSize);
      for (final scale in [1.5, 2.0, 3.0]) {
        await t.pumpWidget(
          fit.app(
            MediaQuery(
              data: MediaQueryData(textScaler: TextScaler.linear(scale)),
              child: Scaffold(
                body: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: MonthlyActivityCalendar(
                    clock: () => DateTime(2026, 8, 31),
                    integratedHeader: true,
                    onViewHistory: () {},
                    onCompletedDate: (_) {},
                    days: [
                      WorkoutScheduleDay(
                        date: DateTime(2026, 7, 31),
                        isCompleted: true,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            mode: mode,
          ),
        );
        await t.pumpAndSettle();
        await t.ensureVisible(k('month-day-2026-08-31'));
        await t.pumpAndSettle();
        expect(k('month-day-2026-08-31').hitTestable(), findsOneWidget);
        expect(t.takeException(), isNull, reason: 'text scale $scale');
        await t.pumpWidget(const SizedBox());
      }
    });
  }
}

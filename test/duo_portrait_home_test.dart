import 'package:digigym/screens/dashboard_screen.dart';
import 'package:digigym/screens/home_screen.dart';
import 'package:digigym/screens/workouts_screen.dart';
import 'package:digigym_backend_client/digigym_backend_client.dart'
    show FoodPortion;
import 'package:digigym/widgets/duo_layout.dart';
import 'package:digigym/services/workout_session_controller.dart';
import 'package:digigym/widgets/dashboard_glass_card.dart';
import 'package:digigym/widgets/dashboard_number.dart';
import 'package:digigym/widgets/daily_overview_card.dart';
import 'package:digigym/models/daily_overview.dart';
import 'package:digigym/widgets/home_live_metric.dart';
import 'package:digigym/widgets/floating_bottom_navigation_bar.dart';
import 'package:digigym/widgets/monthly_activity_calendar.dart';
import 'package:digigym/widgets/stat_card.dart';
import 'package:digigym/widgets/weekly_workout_schedule.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_home_layout_test.dart' as home;
import 'fit_115_flows_test.dart' show FitApi, app, visibleTap;
import 'support/memory_nutrition_source.dart';
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;
import 'support/memory_schedule_storage.dart';

final overview = find.byType(DailyOverviewCard);
final workoutMetric = find.byWidgetPredicate(
  (w) => w is HomeLiveMetric && !w.protein,
);
Finder get workoutStat =>
    find.descendant(of: workoutMetric, matching: find.byType(StatCard));
final statistics = find.byKey(const ValueKey('daily-overview-body-metrics'));

class _HomeData {
  final local = MemoryScheduleStorage();
  final nutrition = MemoryNutritionSource();
}

final _fixtures = Expando<_HomeData>();

Future<void> pumpHome(
  WidgetTester tester,
  FitApi api, {
  ThemeMode mode = ThemeMode.dark,
  DuoNavigationRegions? navigationRegions,
  Duration Function()? workoutClock,
  MemoryScheduleStorage? workoutSessionStorage,
}) async {
  var data = _fixtures[api];
  if (data == null) {
    data = _HomeData();
    data.nutrition.ownerId = api.authenticatedAccountId;
    await data.nutrition.saveFood(
      name: 'Known test serving',
      portion: FoodPortion(
        quantity: 1,
        unit: 'serving',
        referenceQuantity: 1,
        referenceUnit: 'serving',
        referenceCalories: 640,
        referenceProtein: 27.6,
        referenceCarbs: 99.9,
        referenceFat: 18.9,
      ),
      consumedAt: home.today,
      category: 'Lunch',
      requestId: 'home-fixture',
    );
    _fixtures[api] = data;
  }
  await tester.pumpWidget(
    app(
      HomeScreen(
        user: api.restoredProfile!,
        api: api,
        nutritionDataSource: data.nutrition,
        deviceProfile: DeviceLayoutProfile.iPhoneDuo,
        navigationRegions: navigationRegions,
        observeNativeRegions: false,
        clock: () => home.today,
        onLogout: () async {},
        onUpdateProfile: (_) {},
        workoutSessionStorage: workoutSessionStorage ?? data.local,
        workoutPreferenceStorage: data.local,
        workoutChecklistStorage: data.local,
        customWorkoutStorage: data.local,
        mealPlanPreferenceStorage: data.local,
        groceryStorage: data.local,
        nutritionGoalStorage: data.local,
        recommendationPreferenceStorage: data.local,
        workoutMonotonicNow: workoutClock,
      ),
      mode: mode,
      platform: TargetPlatform.iOS,
    ),
  );
  await tester.pumpAndSettle();
}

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
          await pumpHome(
            tester,
            home.homeApi(includePreviousMonth: true),
            mode: mode,
            navigationRegions: regions,
          );
          final page = tester.widget<DashboardPage>(find.byType(DashboardPage));
          final progress = tester.widget<DailyOverviewCard>(overview);
          expect(progress.data.historyStatus, OverviewHistoryStatus.ready);
          expect(progress.data.workout, isNot(OverviewWorkoutStatus.completed));
          // Sunday starts a new week; prior-week history and streaks add no credit.
          expect(progress.data.activeDays, 0);
          expect(progress.data.calories, page.nutrition!.todayTotals!.calories);
          expect(progress.data.calories, 640);
          final protein = find.byWidgetPredicate(
            (w) => w is HomeLiveMetric && w.protein,
          );
          final proteinStat = tester.widget<StatCard>(
            find.descendant(of: protein, matching: find.byType(StatCard)),
          );
          expect(proteinStat.value, '27.6 g');
          expect(progress.data.target, greaterThan(0));
          expect(
            tester
                .widget<DailyOverviewRings>(find.byType(DailyOverviewRings))
                .data,
            same(progress.data),
          );
          expect(home.startFromHome, findsNothing);
          expect(home.stopFromHome, findsNothing);
          final cards = find.descendant(
            of: statistics,
            matching: find.byType(DashboardGlassCard),
          );
          expect(cards, findsNWidgets(2));
          expect(
            find.descendant(of: statistics, matching: find.byType(StatCard)),
            findsNWidgets(2),
          );
          final metricRects = [
            for (final e in cards.evaluate())
              tester.getRect(find.byWidget(e.widget)),
          ];
          expect(metricRects[0].top, metricRects[1].top);
          expect(metricRects[0].height, metricRects[1].height);
          expect(metricRects[1].left - metricRects[0].right, closeTo(12, .01));
          expect(metricRects[0].left, tester.getRect(overview).left);
          expect(metricRects[1].right, tester.getRect(overview).right);
          expect(
            metricRects[0].top,
            greaterThan(tester.getRect(overview).bottom),
          );
          final metric = tester.widget<StatCard>(workoutStat);
          expect(metric.value, isNot('—'));
          expect(metric.value, contains('min'));
          expect(find.text('Calories'), findsOneWidget);
          expect(find.text('Consistency'), findsOneWidget);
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
              overview,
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
          // Assert current geometry/data instead of comparing against a retired
          // dashboard golden. The old image is retained as a historical artifact.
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
    'portrait overview retains the paused session without inventing completion while unfolding',
    (tester) async {
      home.setViewport(tester, home.closed);
      final api = home.homeApi();
      api.workoutSchedules[api.authenticatedAccountId!] = [
        home.today.weekday % 7,
      ];
      final storage = MemoryScheduleStorage();
      var elapsed = Duration.zero;
      await pumpHome(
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
      final workout = tester.widget<WorkoutsScreen>(
        find.byType(WorkoutsScreen),
      );
      final assigned = workout.schedule!
          .week(user: workout.user, date: home.today)
          .firstWhere(
            (d) =>
                d.date ==
                DateTime(home.today.year, home.today.month, home.today.day),
          );
      expect(
        assigned.isWorkout,
        isTrue,
        reason: 'The fixture must schedule today.',
      );
      expect(
        assigned.plan?.isRecovery,
        isFalse,
        reason: 'The fixture needs a training prescription.',
      );
      expect(
        session.canStart,
        isTrue,
        reason: 'No unresolved fixture session may block starting.',
      );
      // Current checklist screens intentionally hide the retired timer UI.
      // Restore a retained session through its public controller instead.
      expect(find.byKey(const ValueKey('start-live-workout')), findsNothing);
      session.start(assigned.plan!);
      elapsed = const Duration(minutes: 2, seconds: 15);
      await tester.pump(const Duration(seconds: 1));
      session.pause();
      await tester.pumpAndSettle();
      await visibleTap(tester, home.tab('Home'));
      final prescribedTime = tester.widget<StatCard>(workoutStat).value;
      final data = tester.widget<DailyOverviewCard>(overview).data;
      expect(session.elapsed.inSeconds, 135);
      expect(data.workout, isNot(OverviewWorkoutStatus.completed));
      expect(data.activeDays, 0);
      home.setViewport(tester, home.innerPortrait);
      await pumpHome(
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
      expect(session.elapsed.inSeconds, 135);
      expect(tester.widget<StatCard>(workoutStat).value, prescribedTime);
      final unfolded = tester.widget<DailyOverviewCard>(overview).data;
      expect(unfolded.workout, data.workout);
      expect(unfolded.activeDays, data.activeDays);
      expect(unfolded.calories, data.calories);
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
      await pumpHome(tester, home.homeApi(), navigationRegions: regions);
      expect(tester.getTopLeft(statistics).dx, tester.getTopLeft(overview).dx);
      expect(
        tester.getTopLeft(statistics).dy,
        greaterThan(tester.getBottomRight(overview).dy),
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
          await pumpHome(tester, api, navigationRegions: regions);
          final main = tester.getRect(overview);
          final metrics = tester.getRect(statistics);
          expect(metrics.left, main.left);
          expect(metrics.top, greaterThan(main.bottom));
          expect(
            main.right,
            lessThanOrEqualTo(viewport.size.width - viewport.padding.right),
          );
          expect(
            metrics.right,
            lessThanOrEqualTo(viewport.size.width - viewport.padding.right),
          );
          final data = tester.widget<DailyOverviewCard>(overview).data;
          expect(data.target, greaterThan(0));
          expect(data.historyStatus, OverviewHistoryStatus.ready);
          expect(find.text('Calories'), findsOneWidget);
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

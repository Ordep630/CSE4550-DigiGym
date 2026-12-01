import 'package:digigym/models/daily_overview.dart';
import 'package:digigym/models/user_profile.dart';
import 'package:digigym/models/workout_plan.dart';
import 'package:digigym/screens/dashboard_screen.dart';
import 'package:digigym/screens/home_screen.dart';
import 'package:digigym/screens/meal_page.dart';
import 'package:digigym/utils/measurement_units.dart';
import 'package:digigym/widgets/daily_overview_card.dart';
import 'package:digigym/widgets/dashboard_glass_card.dart';
import 'package:digigym/widgets/soft_glow_icon.dart';
import 'package:digigym/widgets/floating_bottom_navigation_bar.dart';
import 'package:digigym/widgets/monthly_activity_calendar.dart';
import 'package:digigym/widgets/stat_card.dart';
import 'package:digigym_backend_client/digigym_backend_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fit_115_flows_test.dart' as fit;
import 'support/memory_nutrition_source.dart';
import 'support/memory_schedule_storage.dart';

final now = DateTime(2026, 11, 21, 12);
CompletedWorkout row(
  int id,
  DateTime date, {
  String owner = fit.accountId,
  WorkoutOutcome? outcome,
  bool? eligible,
  double? progress,
  int? prescribed,
  int? fulfilled,
  int policy = 1,
}) => CompletedWorkout(
  id: id,
  authUserId: UuidValue.fromString(owner),
  workoutName: 'Saved workout',
  durationMinutes: 30,
  details: '{}',
  completedAt: date.toUtc(),
  outcome: outcome,
  activityEligible: eligible ?? (progress == null ? null : true),
  clientSessionId: progress == null
      ? null
      : UuidValue.fromString(fit.accountId),
  completionPolicyVersion: progress == null ? null : policy,
  prescribedWorkUnits: prescribed,
  completedPrescribedWorkUnits: fulfilled,
  recordedCompletion: progress,
);

DailyOverviewData summary({
  List<CompletedWorkout> rows = const [],
  String? owner = fit.accountId,
  OverviewHistoryStatus status = OverviewHistoryStatus.ready,
  int? calories = 0,
  int target = 2000,
  DateTime? at,
}) => DailyOverviewData.read(
  accountId: owner,
  now: at ?? now,
  history: rows,
  historyStatus: status,
  calories: calories,
  target: target,
);

void main() {
  test('saved legacy logs fill the daily indicator without inventing detailed adherence', () {
    expect(summary().workoutProgress, 0);
    expect(summary().workoutLabel, 'No workout logged');
    final legacy = row(1, now)
      ..details =
          '{"version":1,"activeMilliseconds":99999999,"plannedSeconds":1}';
    expect(summary(rows: [legacy]).workoutLabel, 'Workout logged');
    expect(summary(rows: [legacy]).workoutProgress, 1);
    final partial = row(2, now, outcome: WorkoutOutcome.partiallyCompleted);
    expect(summary(rows: [partial]).workoutLabel, 'Partial workout recorded');
    expect(summary(rows: [partial]).workoutProgress, 0);
    final complete = row(3, now, outcome: WorkoutOutcome.completedAsPlanned);
    expect(summary(rows: [legacy, partial, complete]).workoutProgress, 1);
    expect(
      summary(rows: [row(4, now, outcome: WorkoutOutcome.endedWithoutActivity)])
          .activeDays,
      0,
    );
  });

  test('saved partial progress uses original plan credit, including fractional timed targets', () {
    final strength = row(
      1,
      now,
      outcome: WorkoutOutcome.partiallyCompleted,
      progress: 8 / 12,
      prescribed: 12,
      fulfilled: 8,
    );
    expect(summary(rows: [strength]).workoutProgress, closeTo(2 / 3, .000001));
    expect(summary(rows: [strength]).workoutLabel, '66.7% of plan recorded');
    final timed = row(
      2,
      now,
      outcome: WorkoutOutcome.partiallyCompleted,
      progress: .25,
      prescribed: 1,
      fulfilled: 0,
    );
    expect(summary(rows: [timed]).workoutProgress, .25);
    expect(summary(rows: [timed]).workoutLabel, '25% of plan recorded');
    final latest = row(
      3,
      DateTime(2026, 11, 21, 12, 1),
      outcome: WorkoutOutcome.partiallyCompleted,
      progress: .5,
      prescribed: 12,
      fulfilled: 6,
    );
    for (final rows in [
      [strength, latest],
      [latest, strength],
    ]) {
      expect(summary(rows: rows).workoutProgress, .5);
    }
    // Different sessions' fractions never add into a fabricated daily completion.
    expect(
      summary(rows: [strength, latest]).workout,
      OverviewWorkoutStatus.partial,
    );
  });

  test('missing or conflicting partial metadata cannot create proportional completion', () {
    final invalid = [
      for (final p in [double.nan, double.infinity, -.1, 1.0, 1.1])
        row(
          1,
          now,
          outcome: WorkoutOutcome.partiallyCompleted,
          progress: p,
          prescribed: 12,
          fulfilled: 0,
        ),
      row(
        1,
        now,
        outcome: WorkoutOutcome.partiallyCompleted,
        progress: .5,
        prescribed: 0,
        fulfilled: 0,
      ),
      row(
        1,
        now,
        outcome: WorkoutOutcome.partiallyCompleted,
        progress: .5,
        prescribed: 12,
        fulfilled: 13,
      ),
      row(
        1,
        now,
        outcome: WorkoutOutcome.partiallyCompleted,
        progress: .2,
        prescribed: 12,
        fulfilled: 8,
      ),
      row(
        1,
        now,
        outcome: WorkoutOutcome.partiallyCompleted,
        progress: .5,
        prescribed: 12,
        fulfilled: 6,
        policy: 99,
      ),
      row(
        1,
        now,
        outcome: WorkoutOutcome.partiallyCompleted,
        progress: .5,
        prescribed: 12,
        fulfilled: 6,
        eligible: false,
      ),
      row(
        1,
        now,
        outcome: WorkoutOutcome.partiallyCompleted,
        prescribed: 12,
        fulfilled: 8,
      ),
    ];
    for (final saved in invalid) {
      expect(summary(rows: [saved]).workoutProgress, 0);
      expect(summary(rows: [saved]).workoutLabel, 'Partial workout recorded');
    }
    final unknown = row(
      2,
      now,
      outcome: WorkoutOutcome.activityRecorded,
      prescribed: 12,
      fulfilled: 8,
    );
    expect(summary(rows: [unknown]).workoutProgress, 0);
    expect(summary(rows: [unknown]).workoutLabel, 'Workout logged');
    final noRoundingToFull = row(
      3,
      now,
      outcome: WorkoutOutcome.partiallyCompleted,
      progress: .99999,
      prescribed: 12,
      fulfilled: 11,
    );
    expect(
      summary(rows: [noRoundingToFull]).workoutLabel,
      '99.9% of plan recorded',
    );
  });

  test('weekly activity counts distinct local days, not sessions, schedules or other owners', () {
    final result = summary(
      rows: [
        row(1, DateTime(2026, 11, 15, 0, 1)),
        row(2, DateTime(2026, 11, 15, 23, 59)),
        row(
          3,
          DateTime(2026, 11, 21, 0, 1),
          outcome: WorkoutOutcome.partiallyCompleted,
        ),
        row(4, DateTime(2026, 11, 14, 23, 59)),
        row(5, DateTime(2026, 11, 22)),
        row(6, DateTime(2026, 11, 20), owner: fit.secondAccountId),
        row(
          7,
          DateTime(2026, 11, 19),
          outcome: WorkoutOutcome.endedWithoutActivity,
        ),
        row(8, DateTime(2026, 11, 18), eligible: false),
        row(0, DateTime(2026, 11, 17)), // Not a persisted history ID.
      ],
    );
    expect(result.activeDays, 2);
    expect(result.consistencyProgress, closeTo(2 / 7, .0001));
    expect(result.consistencyLabel, '2 active days this week');
    expect(
      summary(rows: [row(1, now, owner: fit.secondAccountId)]).workoutProgress,
      0,
    );
  });

  test('local midnight and the DST week use calendar boundaries', () {
    final result = summary(
      at: DateTime(2026, 11, 7, 12),
      rows: [
        row(1, DateTime(2026, 10, 31, 23, 59)),
        row(2, DateTime(2026, 11, 1, 0, 1)),
        row(3, DateTime(2026, 11, 1, 23, 59)),
        row(4, DateTime(2026, 11, 2, 0, 1)),
      ],
    );
    expect(result.activeDays, 2);
    expect(result.workoutProgress, 0);
  });

  test('zero, over-target, missing intake and invalid targets never invent calories', () {
    expect(summary().calorieProgress, 0);
    final over = summary(calories: 2500);
    expect(over.calorieProgress, 1);
    expect(over.calories, 2500);
    expect(summary(calories: 1000).calorieProgress, .5);
    expect(summary(calories: null).calorieProgress, isNull);
    expect(summary(calories: -1).calories, isNull);
    expect(summary(target: 0).calorieProgress, isNull);
    expect(summary(target: -1).calorieProgress, isNull);
  });

  test('loading, failed history, and missing ownership are unavailable rather than zero results', () {
    for (final status in [
      OverviewHistoryStatus.loading,
      OverviewHistoryStatus.unavailable,
    ]) {
      final result = summary(status: status, rows: [row(1, now)]);
      expect(result.workoutProgress, isNull);
      expect(result.consistencyProgress, isNull);
      expect(result.activeDays, isNull);
    }
    expect(summary(owner: null, rows: [row(1, now)]).workoutProgress, isNull);
  });

  setUpAll(() async {
    for (final font in ['Inter', 'Doto']) {
      await (FontLoader(
        'DigiGym$font',
      )..addFont(rootBundle.load('assets/fonts/$font-Variable.ttf'))).load();
    }
  });

  void viewport(WidgetTester tester, double width) {
    tester.view.physicalSize = Size(width, 952);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  DailyOverviewData visibleData(WidgetTester tester) =>
      tester.widget<DailyOverviewCard>(find.byType(DailyOverviewCard)).data;

  for (final dark in [false, true]) {
    for (final width in [320.0, 1280 / 3]) {
      testWidgets(
        'Android Home is compact with empty ring centers: dark=$dark width=$width',
        (tester) async {
          viewport(tester, width);
          final user = fit.account()
            ..weight = 75
            ..height = 175;
          await tester.pumpWidget(
            fit.app(
              DashboardPage(user: user, clock: () => now),
              mode: dark ? ThemeMode.dark : ThemeMode.light,
            ),
          );
          await tester.pumpAndSettle();
          final overview = find.byKey(const ValueKey('daily-overview-card'));
          expect(tester.getSize(overview).width, closeTo(width - 40, .01));
          expect(find.text('Daily Overview'), findsNothing);
          expect(find.text("Today's Progress"), findsNothing);
          final rings = find.byType(DailyOverviewRings);
          expect(
            find.descendant(of: rings, matching: find.byType(Text)),
            findsNothing,
          );
          expect(
            find.descendant(of: rings, matching: find.byType(Icon)),
            findsNothing,
          );
          final progress = find.descendant(
            of: rings,
            matching: find.byType(CircularProgressIndicator),
          );
          expect(progress, findsNWidgets(3));
          final expectedStroke = width > 400 ? 15.0 : 10.836;
          for (final indicator in tester.widgetList<CircularProgressIndicator>(
            progress,
          )) {
            expect(indicator.strokeWidth, closeTo(expectedStroke, .001));
            expect(
              indicator.backgroundColor,
              indicator.color!.withValues(alpha: dark ? .182 : .112),
            );
            expect(
              indicator.strokeAlign,
              CircularProgressIndicator.strokeAlignInside,
            );
            expect(indicator.strokeCap, StrokeCap.round);
          }
          expect(
            tester.widget<DailyOverviewRings>(rings).diameter,
            closeTo((width - 68) * .43, .01),
          );
          if (width > 400) {
            expect(tester.getSize(overview).height, lessThanOrEqualTo(197));
          }
          final outer = find.byKey(
            const ValueKey('daily-overview-workout-ring'),
          );
          final middle = find.byKey(
            const ValueKey('daily-overview-calories-ring'),
          );
          final inner = find.byKey(
            const ValueKey('daily-overview-consistency-ring'),
          );
          for (final (a, b) in [(outer, middle), (middle, inner)]) {
            expect(
              (tester.getCenter(a) - tester.getCenter(b)).distance,
              lessThan(.001),
            );
          }
          for (final (a, b) in [(outer, middle), (middle, inner)]) {
            final gap =
                (tester.getSize(a).width - tester.getSize(b).width) / 2 -
                expectedStroke;
            expect(gap, closeTo(3.5, .001));
          }
          expect(
            tester.getSize(outer).width,
            greaterThan(tester.getSize(middle).width),
          );
          expect(
            tester.getSize(middle).width,
            greaterThan(tester.getSize(inner).width),
          );
          expect(
            tester.getRect(rings).right,
            lessThan(tester.getRect(find.text('Workout')).left),
          );
          final stats = tester
              .widgetList<StatCard>(find.byType(StatCard))
              .toList();
          expect(stats.map((s) => s.title), ['Weight', 'BMI']);
          expect(stats[0].value, MeasurementUnits.formatWeight(user.weight));
          expect(stats[1].value, user.bmi.toStringAsFixed(1));
          final weight = tester.getRect(
            find.byKey(const ValueKey('dashboard-weight-action')),
          );
          final bmi = tester.getRect(
            find.byKey(const ValueKey('dashboard-bmi-action')),
          );
          expect(weight.left, lessThan(bmi.left));
          expect(weight.top, bmi.top);
          expect(weight.top, greaterThan(tester.getRect(overview).bottom));
          expect(find.text('Your Week'), findsOneWidget);
          expect(find.byType(MonthlyActivityCalendar), findsOneWidget);
          for (final title in ['Your Week', 'Monthly Activity']) {
            expect(
              find.ancestor(
                of: find.text(title),
                matching: find.byType(DashboardGlassCard),
              ),
              findsOneWidget,
            );
            expect(tester.widget<Text>(find.text(title)).style!.fontSize, 15);
          }
          final flame = tester.widget<SoftGlowIcon>(
            find.descendant(
              of: find.byKey(const ValueKey('dashboard-calories-action')),
              matching: find.byType(SoftGlowIcon),
            ),
          );
          expect(
            flame.color,
            tester.widget<DailyOverviewRings>(rings).calorieColor,
          );
          expect(
            tester
                .widget<MonthlyActivityCalendar>(
                  find.byType(MonthlyActivityCalendar),
                )
                .verifiedCalorieGoalDays,
            isEmpty,
          );
          final homeCards = tester.widgetList<DashboardGlassCard>(
            find.byType(DashboardGlassCard),
          );
          expect(homeCards, hasLength(5));
          expect(
            homeCards.every(
              (card) => card.variant == DashboardGlassVariant.pearl,
            ),
            isTrue,
          );
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox.shrink());
        },
      );
    }
  }

  testWidgets(
    'available and unavailable metric states preserve actual calorie numbers and empty tracks',
    (tester) async {
      viewport(tester, 320);
      for (final data in [
        summary(
          rows: [row(1, now, outcome: WorkoutOutcome.completedAsPlanned)],
          calories: 2500,
        ),
        summary(status: OverviewHistoryStatus.unavailable, calories: null),
        summary(target: 0, calories: 300),
      ]) {
        await tester.pumpWidget(
          fit.app(Scaffold(body: DailyOverviewCard(data: data))),
        );
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<CircularProgressIndicator>(
                find.byKey(const ValueKey('daily-overview-workout-ring')),
              )
              .value,
          data.workoutProgress ?? 0,
        );
        expect(
          tester
              .widget<CircularProgressIndicator>(
                find.byKey(const ValueKey('daily-overview-calories-ring')),
              )
              .value,
          data.calorieProgress ?? 0,
        );
        if (data.calories == 2500) {
          expect(find.text('2,500 / 2,000 Cal'), findsOneWidget);
        }
        if (data.calories == null) {
          expect(find.text('Calories unavailable'), findsOneWidget);
        }
        if (data.target == 0) {
          expect(find.text('300 Cal · no target'), findsOneWidget);
        }
        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'Home reads shared Meals totals on return, ignores running timer, and isolates changed accounts',
    (tester) async {
      viewport(tester, 1280 / 3);
      final api = fit.FitApi()..restoredProfile = fit.account();
      api.history.addAll([
        row(1, now, outcome: WorkoutOutcome.partiallyCompleted),
        row(2, DateTime(2026, 11, 20)),
      ]);
      final source = MemoryNutritionSource()..ownerId = fit.accountId;
      var elapsed = Duration.zero;
      Widget shell(UserProfile user, MemoryNutritionSource source) => fit.app(
        HomeScreen(
          user: user,
          api: api,
          nutritionDataSource: source,
          clock: () => now,
          workoutSessionStorage: MemoryScheduleStorage(),
          workoutPreferenceStorage: MemoryScheduleStorage(),
          workoutMonotonicNow: () => elapsed,
          onLogout: () async {},
          onUpdateProfile: (_) {},
        ),
      );
      await tester.pumpWidget(shell(api.restoredProfile!, source));
      await tester.pumpAndSettle();
      expect(visibleData(tester).activeDays, 2);
      expect(visibleData(tester).calories, 0);
      final page = tester.widget<DashboardPage>(find.byType(DashboardPage));
      final session = page.session!;
      session.start(WorkoutPlan.forUser(page.user));
      expect(session.timed, isTrue);
      elapsed = const Duration(hours: 3);
      await tester.pump(const Duration(seconds: 2));
      expect(visibleData(tester).workoutProgress, 0);
      expect(visibleData(tester).workout, OverviewWorkoutStatus.partial);
      await session.discard();

      Future<void> tab(String text) async {
        await tester.tap(
          find.descendant(
            of: find.byType(FloatingBottomNavigationBar),
            matching: find.text(text),
          ),
        );
        await tester.pumpAndSettle();
      }

      await tab('Workout');
      api.history.add(
        row(
          3,
          DateTime(2026, 11, 21, 12, 1),
          outcome: WorkoutOutcome.partiallyCompleted,
          progress: 8 / 12,
          prescribed: 12,
          fulfilled: 8,
        ),
      );
      await tab('Home');
      expect(visibleData(tester).workoutProgress, closeTo(8 / 12, .000001));
      expect(visibleData(tester).workoutLabel, '66.7% of plan recorded');
      await tab('Workout');
      api.history.add(
        row(
          4,
          DateTime(2026, 11, 21, 12, 2),
          outcome: WorkoutOutcome.completedAsPlanned,
        ),
      );
      await tab('Home');
      expect(visibleData(tester).workoutProgress, 1);
      expect(visibleData(tester).workoutLabel, 'Workout completed');
      await tab('Meals');
      expect(
        tester.widget<MealPage>(find.byType(MealPage)).nutrition,
        same(page.nutrition),
      );
      // Another local day remains selected in Meals. Home must still use today.
      await page.nutrition!.loadDay(DateTime(2026, 11, 20));
      await source.addFoodEntry('Saved food', 550, now);
      await tab('Home');
      expect(visibleData(tester).calories, 550);
      expect(
        visibleData(tester).calorieProgress,
        closeTo(550 / page.user.estimatedCalories, .00001),
      );

      api.historyError = StateError('Unavailable');
      source.failReads = true;
      await tab('Meals');
      await tab('Home');
      expect(visibleData(tester).workoutProgress, isNull);
      expect(visibleData(tester).activeDays, isNull);
      expect(visibleData(tester).calories, isNull);

      api.historyError = null;
      final other = fit.account(fit.secondAccountId);
      api.restoredProfile = other;
      final otherSource = MemoryNutritionSource()..ownerId = other.accountId;
      await tester.pumpWidget(shell(other, otherSource));
      await tester.pumpAndSettle();
      expect(visibleData(tester).calories, 0);
      expect(visibleData(tester).activeDays, 0);
      expect(visibleData(tester).workout, OverviewWorkoutStatus.none);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}

import 'package:digigym/models/custom_workout_plan.dart';
import 'package:digigym/models/daily_overview.dart';
import 'package:digigym/models/exercise.dart';
import 'package:digigym/models/workout_plan.dart';
import 'package:digigym/services/local_workout_plans.dart';
import 'package:digigym/services/workout_checklist_controller.dart';
import 'package:digigym/services/workout_schedule_controller.dart';
import 'package:digigym/theme/digigym_dashboard_theme.dart';
import 'package:digigym/widgets/daily_overview_card.dart';
import 'package:digigym/widgets/home_live_metric.dart';
import 'package:digigym/widgets/soft_glow_icon.dart';
import 'package:digigym/widgets/stat_card.dart';
import 'package:digigym/widgets/workout_exercise_list.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_3_integration_test.dart' as integration;
import 'duo_32_refinements_test.dart' show mount, key;
import 'duo_home_layout_test.dart' as native;
import 'fit_115_flows_test.dart' as fit;
import 'local_workout_plans_test.dart' show sample;
import 'support/memory_schedule_storage.dart';
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

void main() {
  setUpAll(loadWorkoutVisualFonts);
  StatCard stat(WidgetTester t) => t.widget<StatCard>(find.byType(StatCard));
  Future<WorkoutScheduleController> schedule(
    WidgetTester t,
    List<int> days, {
    CustomWorkoutPlan? custom,
  }) async {
    final api = fit.FitApi();
    api.restoredProfile = fit.account()
      ..fitnessLevel = 'Intermediate'
      ..fitnessGoal = 'Build Muscle'
      ..workoutTime = 30;
    api.workoutSchedules[fit.accountId] = days;
    final s = WorkoutScheduleController(accountId: fit.accountId, api: api);
    await s.initialize();
    final plans = LocalWorkoutPlans(
      accountId: fit.accountId,
      storage: MemoryScheduleStorage(),
    );
    await plans.initialize();
    s.bindCustomPlans(plans);
    if (custom != null) {
      await plans.save(custom);
      await plans.usePlan(custom.id);
    }
    addTearDown(() {
      s.dispose();
      plans.dispose();
    });
    return s;
  }

  final user = fit.account()
    ..fitnessLevel = 'Intermediate'
    ..fitnessGoal = 'Build Muscle'
    ..workoutTime = 30;
  Future<void> metric(
    WidgetTester t,
    WorkoutScheduleController s,
    DateTime date,
  ) async {
    await t.pumpWidget(
      MaterialApp(
        theme: ThemeData(platform: TargetPlatform.iOS),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 165,
              height: 87,
              child: HomeLiveMetric(
                protein: false,
                user: user,
                schedule: s,
                clock: () => date,
              ),
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  final recovery = WorkoutPlan.alternativesForUser(user)
      .firstWhere((p) => p.isRecovery);
  CustomWorkoutDay day(List<Exercise> exercises) => CustomWorkoutDay(
    rest: false,
    exercises: exercises.indexed
        .map(
          (e) => CustomWorkoutExercise(
            id: CustomWorkoutExercise.catalogKey(e.$2),
            catalogId: CustomWorkoutExercise.catalogKey(e.$2),
            exercise: e.$2,
          ),
        )
        .toList(),
  );
  CustomWorkoutPlan routine(Map<int, CustomWorkoutDay> days) =>
      CustomWorkoutPlan(
        id: sample().id,
        name: 'Scoped fixture',
        days: List.generate(7, (i) => days[i] ?? CustomWorkoutDay()),
      );

  for (final (days, date, label, value) in [
    ([1], DateTime(2026, 11, 23), 'Workout Time', '30 min'),
    ([1, 2], DateTime(2026, 11, 24), 'Recovery Time', '11 min'),
    ([1], DateTime(2026, 11, 28), 'Next Workout', '30 min'),
    ([1], DateTime(2026, 11, 29), 'Next Workout', '30 min'),
    (<int>[], DateTime(2026, 11, 24), 'Rest Day', '—'),
  ]) {
    testWidgets('Home $label resolves actual schedule at $date', (t) async {
      final s = await schedule(t, days);
      await metric(t, s, date);
      expect(stat(t).title, label);
      expect(stat(t).value, value);
      expect(stat(t).iconGlowOnly, true);
      await t.pumpWidget(const SizedBox());
    });
  }
  testWidgets(
    'custom weekly lookup skips recovery, wraps the week, excludes inactive plans and has an all-rest fallback',
    (t) async {
      final custom = routine({0: day(recovery.exercises), 1: sample().days[1]});
      final s = await schedule(t, [0], custom: custom);
      final date = DateTime(2026, 11, 29);
      await metric(t, s, date);
      final target = s
          .week(user: user, date: DateTime(2026, 12, 1))
          .firstWhere((d) => d.date.weekday == 2)
          .plan!;
      expect(stat(t).title, 'Next Workout');
      expect(stat(t).value, '${target.durationMinutes} min');
      expect(target.durationMinutes, isNot(30));
      await metric(t, s, DateTime(2026, 11, 30));
      expect(stat(t).title, 'Recovery Time');
      expect(stat(t).value, '11 min');
      final empty = routine({});
      await s.customPlans!.save(empty);
      await s.customPlans!.usePlan(empty.id);
      await t.pumpAndSettle();
      expect(stat(t).title, 'Rest Day');
      expect(stat(t).value, '—');
      await s.customPlans!.usePlan(null);
      await t.pumpAndSettle();
      expect(stat(t).title, 'Next Workout');
      expect(stat(t).value, '30 min');
      await t.pumpWidget(const SizedBox());
    },
  );
  test('custom recovery classification uses existing catalog even when the profile time budget is too short; empty plans have no invented duration', () {
    final short = fit.account()..workoutTime = 1;
    final p = WorkoutPlan.custom(
      user: short,
      name: 'Recovery',
      exercises: recovery.exercises,
    );
    expect(p.isRecovery, true);
    expect(p.durationMinutes, 11);
    final empty = WorkoutPlan.custom(user: user, name: 'Empty', exercises: []);
    expect(empty.durationMinutes, 0);
    expect(empty.isRecovery, false);
  });

  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets(
      'whole Home metric groups stay centered without changing cards or glow ${mode.name}',
      (t) async {
        final f = integration.IntegrationFixture();
        await f.seed();
        f.nutrition.rows.single.proteinGrams = 126.1;
        for (final regions in [
          native.outerPortraitRegions,
          native.rightRegions,
          native.innerPortraitRegions,
        ]) {
          await mount(t, f, regions, mode: mode);
          final group = key('daily-overview-body-metrics');
          if (regions == native.outerPortraitRegions) {
            expect(t.getSize(group), const Size(342, 87));
          }
          final metrics = find.descendant(
            of: group,
            matching: find.byType(HomeLiveMetric),
          );
          for (var i = 0; i < 2; i++) {
            final card = t.getRect(metrics.at(i));
            final content = find.descendant(
              of: metrics.at(i),
              matching: find.byType(StatCard),
            );
            final row = t.getRect(
              find.descendant(of: content, matching: find.byType(Row)).first,
            );
            if (regions == native.rightRegions) {
              expect(row.left, closeTo(card.left, .5));
              expect(row.width, closeTo(card.width, .5));
            } else {
              expect(row.center.dx, closeTo(card.center.dx, .5));
            }
            expect(row.center.dy, closeTo(card.center.dy, .5));
            final glow = t.widget<SoftGlowIcon>(
              find.descendant(of: content, matching: find.byType(SoftGlowIcon)),
            );
            expect(glow.size, StatCard.iconSize);
          }
          final protein = t.widget<StatCard>(
            find.descendant(of: metrics.last, matching: find.byType(StatCard)),
          );
          expect(protein.value, '126.1 g');
          final overview = t.widget<DailyOverviewCard>(
            find.byType(DailyOverviewCard),
          );
          expect(overview.ringSpace, regions == native.rightRegions ? 10 : 0);
          expect(t.takeException(), isNull);
        }
        await t.pumpWidget(const SizedBox());
      },
    );
    testWidgets(
      'ring space lowers divider ten points and preserves every legend rectangle ${mode.name}',
      (t) async {
        final data = DailyOverviewData.read(
          accountId: fit.accountId,
          now: integration.today,
          history: [],
          historyStatus: OverviewHistoryStatus.ready,
          calories: 1810,
          target: 2009,
        );
        Future<void> show(double extra) async {
          await t.pumpWidget(
            MaterialApp(
              theme: mode == ThemeMode.light
                  ? DigiGymDashboardTheme.light(ThemeData())
                  : DigiGymDashboardTheme.dark(ThemeData()),
              home: Scaffold(
                body: Center(
                  child: SizedBox(
                    width: 330,
                    height: 460,
                    child: DailyOverviewCard(
                      data: data,
                      stacked: true,
                      alignLegendToBottom: true,
                      ringSpace: extra,
                    ),
                  ),
                ),
              ),
            ),
          );
          await t.pumpAndSettle();
        }

        await show(0);
        final original = t.getSize(find.byType(DailyOverviewRings));
        final divider = t.getRect(find.byType(Divider));
        final legends = [
          for (final id in [
            'dashboard-workout-action',
            'dashboard-calories-action',
            'dashboard-consistency-action',
          ])
            t.getRect(key(id)),
        ];
        await show(10);
        expect(
          t.getSize(find.byType(DailyOverviewRings)).width,
          original.width + 10,
        );
        expect(t.getRect(find.byType(Divider)).top, divider.top + 10);
        for (final (i, id) in [
          'dashboard-workout-action',
          'dashboard-calories-action',
          'dashboard-consistency-action',
        ].indexed) {
          expect(t.getRect(key(id)), legends[i]);
        }
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );
    testWidgets(
      'unfolded pure rest message is centered, recovery keeps real expandable exercises ${mode.name}',
      (t) async {
        final f = integration.IntegrationFixture();
        await mount(t, f, native.rightRegions, mode: mode);
        await integration.destination(t, 1);
        await fit.visibleTap(t, key('week-day-2026-11-24'));
        expect(find.text('Even your muscles need a day off.'), findsOneWidget);
        expect(
          t.getRect(key('duo-rest-message')).center,
          t.getRect(key('duo-rest-message-area')).center,
        );
        expect(
          find.descendant(
            of: key('duo-rest-message'),
            matching: find.byType(SoftGlowIcon),
          ),
          findsOneWidget,
        );
        expect(key('complete-workout-button'), findsNothing);
        await mount(t, f, native.outerPortraitRegions, mode: mode);
        expect(key('duo-rest-message'), findsOneWidget);
        await t.pumpWidget(const SizedBox());
        final r = integration.IntegrationFixture();
        r.api.workoutSchedules[fit.accountId] = [1, 2];
        await mount(t, r, native.rightRegions, mode: mode);
        await integration.destination(t, 1);
        await fit.visibleTap(t, key('week-day-2026-11-24'));
        expect(key('duo-rest-message'), findsNothing);
        expect(find.text('Easy Walking'), findsOneWidget);
        expect(key('checklist-set-0-0'), findsNothing);
        await fit.visibleTap(t, key('checklist-expand-0').hitTestable().first);
        expect(key('checklist-instructions-0').hitTestable(), findsOneWidget);
        expect(r.api.completionCalls, 0);
        await t.pumpWidget(const SizedBox());
      },
    );
  }
  testWidgets(
    'individual and all expansion preserve marks and preview remains read-only with meaningful empty-description details',
    (t) async {
      final plan = WorkoutPlan.custom(
        user: user,
        name: 'Expansion fixture',
        exercises: [
          Exercise(
            name: 'Squat',
            sets: '2 x 12',
            description: 'Lower under control.',
          ),
          Exercise(name: 'Plank', sets: '2 x 45 seconds', description: ''),
        ],
        planId: sample().id,
        weekday: 1,
        exerciseIds: [sample().id, sample().id],
      );
      final c = WorkoutChecklistController(
        accountId: fit.accountId,
        plans: [WorkoutPlan.forUser(user)],
        storage: MemoryScheduleStorage(),
        clock: () => integration.today,
      )..registerCustomPlans(fit.accountId, [plan]);
      await c.refreshDate();
      await c.toggle(plan, 0, 0);
      Future<void> show(bool track) async {
        await t.pumpWidget(
          MaterialApp(
            theme: ThemeData(platform: TargetPlatform.iOS),
            home: Scaffold(
              body: SingleChildScrollView(
                child: WorkoutExerciseList(
                  plan: plan,
                  checklist: track ? c : null,
                  prescriptionChips: true,
                  concise: true,
                ),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
      }

      await show(true);
      await fit.visibleTap(t, key('checklist-expand-0').hitTestable().first);
      expect(key('checklist-instructions-0'), findsOneWidget);
      expect(key('checklist-instructions-1'), findsNothing);
      await fit.visibleTap(t, key('workout-expand-all'));
      expect(find.text('Collapse All'), findsOneWidget);
      expect(key('checklist-instructions-1'), findsOneWidget);
      expect(
        find.textContaining('Estimated work and set rests:'),
        findsNWidgets(2),
      );
      await fit.visibleTap(t, key('checklist-expand-0').hitTestable().first);
      expect(find.text('Expand All'), findsOneWidget);
      expect(c.progressFor(plan).checked, 1);
      await show(false);
      expect(key('checklist-set-0-0'), findsNothing);
      await fit.visibleTap(t, key('workout-expand-all'));
      expect(key('checklist-instructions-1'), findsOneWidget);
      expect(c.progressFor(plan).checked, 1);
      expect(c.isLocallyCompleted(plan), false);
      await t.pumpWidget(
        MaterialApp(
          theme: ThemeData(platform: TargetPlatform.iOS),
          home: Scaffold(
            body: WorkoutExerciseList(
              plan: WorkoutPlan.custom(
                user: user,
                name: 'Empty',
                exercises: [],
              ),
              prescriptionChips: true,
            ),
          ),
        ),
      );
      expect(key('workout-expand-all'), findsNothing);
      await t.pumpWidget(const SizedBox());
      c.dispose();
    },
  );
}

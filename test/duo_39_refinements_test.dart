import 'dart:math' as math;

import 'package:digigym/models/custom_workout_plan.dart';
import 'package:digigym/screens/custom_workouts_workspace.dart';
import 'package:digigym/screens/workouts_screen.dart';
import 'package:digigym/services/local_workout_plans.dart';
import 'package:digigym/theme/digigym_dashboard_theme.dart';
import 'package:digigym/widgets/daily_overview_card.dart';
import 'package:digigym/widgets/digigym_plan_wordmark.dart';
import 'package:digigym/widgets/home_live_metric.dart';
import 'package:digigym/widgets/plan_weekday_selector.dart';
import 'package:digigym/widgets/stat_card.dart';
import 'package:digigym/widgets/workout_exercise_list.dart';
import 'package:digigym/widgets/workout_glass_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_3_integration_test.dart' as integration;
import 'duo_32_refinements_test.dart' show mount;
import 'duo_home_layout_test.dart' as native;
import 'fit_115_flows_test.dart' as fit;
import 'local_workout_plans_test.dart' show sample;
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

Finder key(String s) => find.byKey(ValueKey(s));
Future<void> tap(WidgetTester t, Finder f) async {
  if (f.evaluate().isEmpty &&
      key('inline-workout-editor').evaluate().isNotEmpty) {
    await t.scrollUntilVisible(
      f,
      180,
      scrollable: find
          .ancestor(
            of: key('inline-workout-editor'),
            matching: find.byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
            ),
          )
          .first,
    );
  }
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  // Continuous editor cards extend beyond their viewport. Reveal the actual
  // control in the nearest vertical viewport after layout/keyboard settles.
  if (f.hitTestable().evaluate().isEmpty &&
      find
          .ancestor(of: f, matching: key('inline-workout-editor'))
          .evaluate()
          .isNotEmpty) {
    final scroll = find
        .ancestor(
          of: f,
          matching: find.byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          ),
        )
        .first;
    await t
        .state<ScrollableState>(scroll)
        .position
        .ensureVisible(t.renderObject(f), alignment: .5);
    await t.pumpAndSettle();
  }
  await t.tap(f);
  await t.pumpAndSettle();
}

Future<void> editName(WidgetTester t, String value) async {
  final scroll = find
      .ancestor(
        of: key('inline-workout-editor'),
        matching: find.byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        ),
      )
      .first;
  t.state<ScrollableState>(scroll).position.jumpTo(0);
  await t.pumpAndSettle();
  await t.enterText(key('custom-workout-name'), value);
}

class PlanFixture {
  final integration.IntegrationFixture app;
  final LocalWorkoutPlans store;
  final CustomWorkoutPlan alpha;
  final CustomWorkoutPlan beta;
  PlanFixture(this.app, this.store, this.alpha, this.beta);
}

Future<PlanFixture> plans(
  WidgetTester t, {
  ThemeMode mode = ThemeMode.dark,
  bool wide = true,
}) async {
  final f = integration.IntegrationFixture();
  await f.seed();
  await mount(
    t,
    f,
    wide ? native.rightRegions : native.outerPortraitRegions,
    mode: mode,
  );
  await integration.destination(t, 1);
  final work = t.widget<WorkoutsScreen>(find.byType(WorkoutsScreen));
  final store = work.schedule!.customPlans!;
  final a = sample(name: 'Alpha Routine'), b = sample(name: 'Beta Routine');
  await store.save(a);
  await store.save(b);
  await t.pumpAndSettle();
  await tap(t, find.widgetWithText(Tab, 'My Plans'));
  return PlanFixture(f, store, a, b);
}

void main() {
  setUpAll(loadWorkoutVisualFonts);
  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('plan weekdays remain readable in ${mode.name}', (t) async {
      final f = await plans(t, mode: mode);
      await tap(t, key('custom-plan-${f.alpha.id}'));
      final selector = find.byType(PlanWeekdaySelector);
      final chips = t
          .widgetList<ChoiceChip>(
            find.descendant(of: selector, matching: find.byType(ChoiceChip)),
          )
          .toList();
      expect(chips.length, 7);
      final inactive = chips[1];
      if (mode == ThemeMode.dark) {
        final background = inactive.backgroundColor!;
        final ink = Color.alphaBlend(inactive.labelStyle!.color!, background);
        final border = Color.alphaBlend(inactive.side!.color, background);
        double contrast(Color a, Color b) {
          final x = a.computeLuminance(), y = b.computeLuminance();
          return (math.max(x, y) + .05) / (math.min(x, y) + .05);
        }

        expect(contrast(ink, background), greaterThanOrEqualTo(4.5));
        expect(contrast(border, background), greaterThanOrEqualTo(2.5));
        expect(
          chips.first.side!.color,
          DigiGymActionColors.of(t.element(selector)),
        );
      } else {
        expect(inactive.backgroundColor, isNull);
        expect(inactive.side, isNull);
        expect(
          inactive.labelStyle!.color,
          Theme.of(t.element(selector)).colorScheme.onSurfaceVariant,
        );
      }
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    });
    testWidgets(
      'selected and active plans stay independent, switching cancels and confirms ${mode.name}',
      (t) async {
        final f = await plans(t, mode: mode);
        final green = DigiGymActionColors.of(
          t.element(find.byType(CustomWorkoutsWorkspace)),
        );
        expect(find.byType(DigiGymPlanWordmark), findsOneWidget);
        expect(
          t.widget<Image>(key('workout-plan-wordmark')).image,
          isA<AssetImage>(),
        );
        await tap(t, key('custom-plan-${f.alpha.id}'));
        expect(f.store.activePlanId, isNull);
        expect(find.text('Switch Workout Plan?'), findsNothing);
        expect(
          t
              .widget<WorkoutGlassCard>(key('custom-plan-card-${f.alpha.id}'))
              .selectionOutline,
          true,
        );
        final title = find.descendant(
          of: key('custom-plan-${f.alpha.id}'),
          matching: find.text(f.alpha.name),
        );
        expect(t.widget<Text>(title).style!.color, green);
        final other = find.descendant(
          of: key('custom-plan-${f.beta.id}'),
          matching: find.text(f.beta.name),
        );
        expect(
          t.widget<Text>(other).style!.color,
          Theme.of(t.element(other)).colorScheme.onSurface,
        );
        await tap(t, key('activate-custom-workout'));
        expect(
          find.text('Make "Alpha Routine" your active workout plan?'),
          findsOneWidget,
        );
        await tap(t, find.text('Cancel'));
        expect(f.store.activePlanId, isNull);
        await tap(t, key('activate-custom-workout'));
        await tap(t, key('confirm-workout-action'));
        expect(f.store.activePlanId, f.alpha.id);
        expect(key('activate-custom-workout'), findsNothing);
        expect(find.text('Active Plan'), findsNWidgets(2));
        await tap(t, key('custom-plan-${f.beta.id}'));
        expect(f.store.activePlanId, f.alpha.id);
        await tap(t, key('activate-custom-workout'));
        await tap(t, key('confirm-workout-action'));
        expect(f.store.activePlanId, f.beta.id);
        await tap(t, key('workout-plan-wordmark'));
        expect(f.store.activePlanId, f.beta.id);
        expect(find.text('Switch Workout Plan?'), findsNothing);
        await tap(t, key('activate-custom-workout'));
        await tap(t, key('confirm-workout-action'));
        expect(f.store.activePlanId, isNull);
        expect(f.app.api.completionCalls, 0);
        await t.pumpWidget(const SizedBox());
      },
    );
    testWidgets(
      'folded details are full-page, weekdays fit and ordinary inactive titles stay neutral ${mode.name}',
      (t) async {
        final f = await plans(t, mode: mode, wide: false);
        final title = find.descendant(
          of: key('custom-plan-${f.alpha.id}'),
          matching: find.text(f.alpha.name),
        );
        expect(
          t.widget<Text>(title).style!.color,
          Theme.of(t.element(title)).colorScheme.onSurface,
        );
        await tap(t, key('custom-plan-${f.alpha.id}'));
        expect(find.text('Workout Plan'), findsOneWidget);
        expect(key('custom-plan-detail-${f.alpha.id}'), findsOneWidget);
        expect(
          t.widget(key('custom-plan-detail-${f.alpha.id}')),
          isA<KeyedSubtree>(),
        );
        expect(find.text('Weekly Schedule'), findsOneWidget);
        expect(find.text('Mon exercises'), findsNothing);
        final days = find.descendant(
          of: find.byType(PlanWeekdaySelector),
          matching: find.byType(ChoiceChip),
        );
        expect(days, findsNWidgets(7));
        final bounds = t.getRect(find.byType(PlanWeekdaySelector));
        for (var i = 0; i < 7; i++) {
          expect(
            t.getRect(days.at(i)).right,
            lessThanOrEqualTo(bounds.right + 1),
          );
        }
        expect(find.byType(WorkoutExerciseList), findsOneWidget);
        expect(key('edit-custom-workout'), findsOneWidget);
        await tap(t, key('delete-custom-workout-detail'));
        expect(find.text('Delete workout plan?'), findsOneWidget);
        await tap(t, find.text('Cancel'));
        expect(f.store.plans.length, 2);
        await tap(t, key('edit-custom-workout'));
        expect(find.text('Edit Workout Plan'), findsOneWidget);
        expect(key('custom-workout-name'), findsOneWidget);
        expect(key('inline-workout-editor'), findsNothing);
        await t.pumpWidget(const SizedBox());
      },
    );
    testWidgets(
      'inline editor shares validation, cancel guard, stable IDs and storage failure handling ${mode.name}',
      (t) async {
        final f = await plans(t, mode: mode);
        await tap(t, key('custom-plan-${f.alpha.id}'));
        await tap(t, key('edit-custom-workout'));
        expect(key('inline-workout-editor'), findsOneWidget);
        expect(key('custom-plan-${f.beta.id}').hitTestable(), findsOneWidget);
        expect(find.widgetWithText(Tab, 'My Plans'), findsOneWidget);
        await editName(t, '');
        await tap(t, key('save-custom-workout'));
        expect(find.text('Enter a plan name.'), findsOneWidget);
        await editName(t, 'Unsaved');
        await tap(t, key('cancel-custom-workout'));
        expect(find.text('Discard unsaved changes?'), findsOneWidget);
        await tap(t, find.text('Keep Editing'));
        expect(key('inline-workout-editor'), findsOneWidget);
        await tap(t, key('cancel-custom-workout'));
        await tap(t, find.text('Discard'));
        expect(key('inline-workout-editor'), findsNothing);
        expect(f.store.plans.first.name, f.alpha.name);
        await tap(t, key('edit-custom-workout'));
        await editName(t, 'Saved Name');
        f.app.customWorkoutStore.writeError = StateError('locked');
        await tap(t, key('save-custom-workout'));
        expect(key('custom-save-error'), findsOneWidget);
        expect(f.store.plans.first.name, f.alpha.name);
        f.app.customWorkoutStore.writeError = null;
        await tap(t, key('save-custom-workout'));
        expect(key('inline-workout-editor'), findsNothing);
        expect(f.store.plans.first.id, f.alpha.id);
        expect(f.store.plans.first.name, 'Saved Name');
        expect(
          f.store.plans.first.days.first.exercises.first.id,
          f.alpha.days.first.exercises.first.id,
        );
        await t.pumpWidget(const SizedBox());
      },
    );
    testWidgets(
      'Home stroke and metric alignment refinements apply only to landscape ${mode.name}',
      (t) async {
        final f = integration.IntegrationFixture();
        await f.seed();
        for (final regions in [
          native.outerPortraitRegions,
          native.rightRegions,
          native.innerPortraitRegions,
        ]) {
          await mount(t, f, regions, mode: mode);
          final metrics = find.descendant(
            of: key('daily-overview-body-metrics'),
            matching: find.byType(HomeLiveMetric),
          );
          for (var i = 0; i < 2; i++) {
            final bounds = t.getRect(metrics.at(i));
            final card = find.descendant(
              of: metrics.at(i),
              matching: find.byType(StatCard),
            );
            final row = t.getRect(
              find.descendant(of: card, matching: find.byType(Row)).first,
            );
            if (regions == native.rightRegions) {
              expect(row.left, closeTo(bounds.left, .5));
              expect(row.width, closeTo(bounds.width, .5));
            } else {
              expect(row.center.dx, closeTo(bounds.center.dx, .5));
            }
            expect(row.center.dy, closeTo(bounds.center.dy, .5));
          }
          final ring = t.widget<CircularProgressIndicator>(
            key('daily-overview-workout-ring'),
          );
          expect(
            ring.strokeWidth,
            regions == native.rightRegions
                ? 16.5
                : math.min(
                    15,
                    t.getSize(key('daily-overview-rings')).width * .1,
                  ),
          );
          expect(
            t
                .widget<DailyOverviewCard>(find.byType(DailyOverviewCard))
                .ringSpace,
            regions == native.rightRegions ? 10 : 0,
          );
          expect(t.takeException(), isNull);
        }
        await t.pumpWidget(const SizedBox());
      },
    );
    testWidgets(
      'folded genuine rest has the approved message, recovery remains exercises ${mode.name}',
      (t) async {
        final f = integration.IntegrationFixture();
        await mount(t, f, native.outerPortraitRegions, mode: mode);
        await integration.destination(t, 1);
        await tap(t, key('week-day-2026-11-24'));
        expect(key('duo-rest-message'), findsOneWidget);
        expect(find.text('Even your muscles need a day off.'), findsOneWidget);
        expect(
          t.getRect(key('duo-rest-message')).bottom,
          lessThan(t.getRect(key('week-day-2026-11-24')).top),
        );
        await tap(t, find.widgetWithText(Tab, 'Recommended'));
        expect(key('duo-rest-message').hitTestable(), findsNothing);
        await t.pumpWidget(const SizedBox());
        final recovery = integration.IntegrationFixture();
        recovery.api.workoutSchedules[fit.accountId] = [1, 2];
        await mount(t, recovery, native.outerPortraitRegions, mode: mode);
        await integration.destination(t, 1);
        await tap(t, key('week-day-2026-11-24'));
        expect(key('duo-rest-message'), findsNothing);
        await t.pumpWidget(const SizedBox());
      },
    );
  }
  testWidgets(
    'inline editing protects plan selection, tab swipes and app navigation from silent loss',
    (t) async {
      final f = await plans(t);
      await tap(t, key('custom-plan-${f.alpha.id}'));
      await tap(t, key('edit-custom-workout'));
      await editName(t, 'Unsaved Draft');
      await tap(t, key('custom-plan-${f.beta.id}'));
      expect(find.text('Discard unsaved changes?'), findsOneWidget);
      await tap(t, find.text('Keep Editing'));
      expect(key('inline-workout-editor'), findsOneWidget);
      await tap(t, find.widgetWithText(Tab, 'Recommended'));
      expect(find.text('Discard unsaved changes?'), findsOneWidget);
      await tap(t, find.text('Keep Editing'));
      await t.tap(
        find
            .ancestor(
              of: key('navigation-icon-0'),
              matching: find.byType(InkWell),
            )
            .first,
      );
      await t.pumpAndSettle();
      expect(find.text('Discard unsaved changes?'), findsOneWidget);
      await tap(t, find.text('Keep Editing'));
      expect(key('inline-workout-editor'), findsOneWidget);
      await t.drag(key('workout-pages'), const Offset(650, 0));
      await t.pumpAndSettle();
      expect(find.text('Discard unsaved changes?'), findsOneWidget);
      await tap(t, find.text('Discard'));
      expect(key('duo-workout-discover'), findsOneWidget);
      expect(f.store.plans.first.name, f.alpha.name);
      await t.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'Workout and Meals Recommended tabs swipe and stay synchronized in all native poses',
    (t) async {
      final f = integration.IntegrationFixture();
      await f.seed();
      for (final regions in [
        native.outerPortraitRegions,
        native.rightRegions,
        native.innerPortraitRegions,
      ]) {
        await mount(t, f, regions);
        await integration.destination(t, 1);
        expect(find.widgetWithText(Tab, 'Recommended'), findsOneWidget);
        expect(find.widgetWithText(Tab, 'Discover'), findsNothing);
        await tap(t, find.widgetWithText(Tab, 'Workout'));
        await t.drag(key('workout-pages'), const Offset(-500, 0));
        await t.pumpAndSettle();
        final tabs = t.widget<TabBar>(find.byType(TabBar));
        expect(tabs.controller!.index, 1);
        final swipeWidth = t.getSize(key('workout-pages')).width * .65;
        await t.timedDrag(
          key('workout-pages'),
          Offset(swipeWidth, 0),
          const Duration(milliseconds: 650),
        );
        await t.pumpAndSettle();
        expect(t.widget<TabBar>(find.byType(TabBar)).controller!.index, 0);
        await tap(t, find.widgetWithText(Tab, 'My Plans'));
        await t.timedDrag(
          key('workout-pages'),
          Offset(swipeWidth, 0),
          const Duration(milliseconds: 650),
        );
        await t.pumpAndSettle();
        expect(t.widget<TabBar>(find.byType(TabBar)).controller!.index, 1);
        await integration.destination(t, 2);
        expect(find.widgetWithText(Tab, 'Recommended'), findsOneWidget);
        await tap(t, find.widgetWithText(Tab, 'Recommended'));
        expect(t.widget<TabBar>(find.byType(TabBar)).controller!.index, 1);
        await t.drag(find.byType(TabBarView), const Offset(500, 0));
        await t.pumpAndSettle();
        expect(t.widget<TabBar>(find.byType(TabBar)).controller!.index, 0);
      }
      await t.pumpWidget(const SizedBox());
    },
  );
}

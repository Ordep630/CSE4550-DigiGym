import 'package:digigym/models/custom_workout_plan.dart';
import 'package:digigym/screens/custom_workouts_workspace.dart';
import 'package:digigym/screens/profile_details_screen.dart';
import 'package:digigym/widgets/dashboard_glass_card.dart';
import 'package:digigym/widgets/duo_layout.dart';
import 'package:digigym/widgets/home_live_metric.dart';
import 'package:digigym/widgets/profile_components.dart';
import 'package:digigym/widgets/soft_glow_icon.dart';
import 'package:digigym/widgets/stat_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uuid/uuid.dart';

import 'duo_3_integration_test.dart' as integration;
import 'duo_32_refinements_test.dart' show mount;
import 'duo_39_refinements_test.dart' as prior;
import 'duo_home_layout_test.dart' as native;
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

Finder key(String s) => find.byKey(ValueKey(s));
Future<void> tap(WidgetTester t, Finder f) => prior.tap(t, f);
Finder vertical(Finder parent) => find
    .descendant(
      of: parent,
      matching: find.byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
      ),
    )
    .first;

void main() {
  setUpAll(loadWorkoutVisualFonts);
  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    final green = mode == ThemeMode.dark
        ? const Color(0xFF3CBF5F)
        : const Color(0xFF237C47);
    testWidgets(
      'Home metrics follow native posture alignment and retain landscape insets ${mode.name}',
      (t) async {
        final f = integration.IntegrationFixture();
        await f.seed();
        for (final pose in [
          native.rightRegions,
          native.outerPortraitRegions,
          native.leftRegions,
          native.outerLandscapeRightRegions,
          native.innerPortraitRegions,
        ]) {
          await mount(t, f, pose, mode: mode);
          final metrics = find.descendant(
            of: key('daily-overview-body-metrics'),
            matching: find.byType(HomeLiveMetric),
          );
          for (var i = 0; i < 2; i++) {
            final metric = metrics.at(i);
            final stat = find.descendant(
              of: metric,
              matching: find.byType(StatCard),
            );
            final surface = find
                .ancestor(of: metric, matching: find.byType(DashboardGlassCard))
                .first;
            final glyph = find.descendant(
              of: stat,
              matching: find.byType(SoftGlowIcon),
            );
            final row = find
                .descendant(of: stat, matching: find.byType(Row))
                .first;
            final wide = pose == native.rightRegions;
            final folded = pose.display == DuoDisplay.outer;
            expect(t.widget<StatCard>(stat).centerContent, !wide && !folded);
            if (wide) {
              expect(
                t.getRect(glyph).left - t.getRect(surface).left,
                closeTo(22, .1),
              );
              expect(
                t.getSize(row).width,
                closeTo(t.getSize(surface).width - 44, .1),
              );
            } else if (folded) {
              expect(
                t.getRect(glyph).left - t.getRect(surface).left,
                closeTo(12, .1),
              );
              expect(
                t.getSize(row).width,
                closeTo(t.getSize(surface).width - 24, .1),
              );
            } else {
              expect(
                t.getRect(row).center.dx,
                closeTo(t.getRect(metric).center.dx, .1),
              );
            }
            expect(
              t.getRect(row).center.dy,
              closeTo(t.getRect(metric).center.dy, .5),
            );
          }
          final values = t
              .widgetList<StatCard>(
                find.descendant(
                  of: key('daily-overview-body-metrics'),
                  matching: find.byType(StatCard),
                ),
              )
              .map((c) => c.value);
          expect(values, contains('27.6 g'));
          expect(t.takeException(), isNull);
          await t.pumpWidget(const SizedBox());
        }
      },
    );
    testWidgets(
      'folded plan actions and neutral menus preserve confirmation and editing ${mode.name}',
      (t) async {
        final f = await prior.plans(t, mode: mode, wide: false);
        await f.store.usePlan(f.alpha.id);
        await t.pumpAndSettle();
        for (final p in [f.alpha, f.beta]) {
          final menu = find.descendant(
            of: key('custom-plan-${p.id}'),
            matching: find.byType(PopupMenuButton<String>),
          );
          expect(
            (t.widget<PopupMenuButton<String>>(menu).icon as Icon).color,
            mode == ThemeMode.dark ? Colors.white : Colors.black,
          );
        }
        await tap(t, key('custom-plan-${f.alpha.id}'));
        final trash = key('delete-custom-workout-detail'),
            pencil = key('edit-custom-workout');
        expect(
          t.getRect(trash).right,
          lessThanOrEqualTo(t.getRect(pencil).left),
        );
        expect(t.getSize(trash).shortestSide, greaterThanOrEqualTo(48));
        expect(t.getSize(pencil).shortestSide, greaterThanOrEqualTo(48));
        expect(t.widget<IconButton>(trash).color, green);
        expect(t.widget<IconButton>(pencil).color, green);
        expect(find.widgetWithText(OutlinedButton, 'Edit Plan'), findsNothing);
        expect(find.widgetWithText(TextButton, 'Delete Plan'), findsNothing);
        await tap(t, trash);
        expect(find.text('Delete workout plan?'), findsOneWidget);
        await tap(t, find.text('Cancel'));
        expect(f.store.plans.length, 2);
        await tap(t, pencil);
        expect(
          t
              .widget<CustomWorkoutPlanEditor>(
                find.byType(CustomWorkoutPlanEditor),
              )
              .embedded,
          false,
        );
        final remove = find.byWidgetPredicate(
          (w) => w is IconButton && w.tooltip == 'Remove Bodyweight Squats',
        );
        expect(t.widget<IconButton>(remove).color, green);
        await tap(t, key('cancel-custom-workout'));
        await tap(t, trash);
        await tap(t, find.widgetWithText(FilledButton, 'Delete'));
        expect(f.store.plans.map((p) => p.id), isNot(contains(f.alpha.id)));
        expect(f.store.activePlanId, isNull);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );
    testWidgets(
      'folded rest message is inside a taller neutral card ${mode.name}',
      (t) async {
        final f = integration.IntegrationFixture();
        await mount(t, f, native.outerPortraitRegions, mode: mode);
        await integration.destination(t, 1);
        await tap(t, key('week-day-2026-11-24'));
        final card = key('workout-assignment-message');
        expect(
          find.descendant(of: card, matching: key('duo-rest-message')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: card, matching: find.text('Rest Day')),
          findsOneWidget,
        );
        expect(t.getSize(card).height, inInclusiveRange(270, 305));
        expect(
          t.getRect(card).bottom,
          lessThan(t.getRect(key('week-day-2026-11-24')).top),
        );
        expect(
          t
              .widget<LinearProgressIndicator>(key('workout-set-progress-bar'))
              .value,
          1,
        );
        expect(key('workout-set-progress-label'), findsNothing);
        expect(f.api.completionCalls, 0);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );
    testWidgets(
      'inline editor scrolls independently to Save and Cancel ${mode.name}',
      (t) async {
        final f = await prior.plans(t, mode: mode);
        final rows = CustomWorkoutExercise.catalog(f.app.api.restoredProfile!)
            .take(8)
            .map(
              (e) => CustomWorkoutExercise(
                id: const Uuid().v4(),
                catalogId: CustomWorkoutExercise.catalogKey(e),
                exercise: e,
              ),
            )
            .toList();
        final plan = CustomWorkoutPlan(
          id: f.alpha.id,
          name: f.alpha.name,
          days: [
            CustomWorkoutDay(rest: false, exercises: rows),
            ...f.alpha.days.skip(1),
          ],
        );
        await f.store.save(plan);
        await t.pumpAndSettle();
        await tap(t, key('custom-plan-${plan.id}'));
        final use = key('activate-custom-workout');
        expect(t.getSize(use).height, greaterThanOrEqualTo(48));
        expect(
          t.widget<FilledButton>(use).style!.minimumSize!.resolve({})!.height,
          34,
        );
        await tap(t, use);
        expect(find.text('Switch Workout Plan?'), findsOneWidget);
        await tap(t, find.text('Cancel'));
        final left = t.getRect(key('custom-plan-${plan.id}'));
        await tap(t, key('edit-custom-workout'));
        final panel = key('inline-workout-editor');
        expect(
          t.getRect(panel).bottom,
          greaterThan(t.getRect(key('workout-pages')).bottom),
        );
        final remove = find.byWidgetPredicate(
          (w) => w is IconButton && (w.tooltip?.startsWith('Remove ') ?? false),
        );
        expect(t.widget<IconButton>(remove.first).color, green);
        final scroll = find
            .ancestor(
              of: panel,
              matching: find.byWidgetPredicate(
                (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
              ),
            )
            .first;
        await t.scrollUntilVisible(
          key('cancel-custom-workout'),
          220,
          scrollable: scroll,
        );
        await t.pumpAndSettle();
        expect(key('save-custom-workout').hitTestable(), findsOneWidget);
        expect(key('cancel-custom-workout').hitTestable(), findsOneWidget);
        expect(t.getRect(key('custom-plan-${plan.id}')), left);
        await tap(t, key('save-custom-workout'));
        expect(panel, findsNothing);
        expect(
          f.store.plans.first.days.first.exercises.map((e) => e.id),
          rows.map((e) => e.id),
        );
        expect(f.store.activePlanId, isNull);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );
    testWidgets(
      'Profile retains eight rows, a compact identity and full safe scrolling ${mode.name}',
      (t) async {
        final f = integration.IntegrationFixture();
        await mount(t, f, native.outerPortraitRegions, mode: mode);
        await integration.destination(t, 4);
        await tap(t, key('profile-user-card'));
        final details = find.byType(ProfileDetailsScreen);
        expect(
          find.descendant(of: details, matching: find.byType(ProfileAvatar)),
          findsNothing,
        );
        expect(key('profile-details-name'), findsOneWidget);
        expect(key('profile-details-email'), findsOneWidget);
        for (final id in [
          'height',
          'weight',
          'body-type',
          'bmi',
          'goal',
          'level',
          'time',
          'diet',
        ]) {
          expect(key('profile-stat-$id'), findsOneWidget);
        }
        final scroll = vertical(details);
        t
            .state<ScrollableState>(scroll)
            .position
            .jumpTo(t.state<ScrollableState>(scroll).position.maxScrollExtent);
        await t.pumpAndSettle();
        final bottom = t.getRect(key('profile-stat-diet')).bottom;
        expect(bottom, lessThanOrEqualTo(t.getRect(scroll).bottom - 24));
        expect(key('profile-stat-diet').hitTestable(), findsOneWidget);
        expect(
          t.getRect(scroll).bottom,
          closeTo(native.outerPortraitRegions.size.height, .5),
        );
        await tap(t, key('profile-stat-bmi'));
        expect(find.text('What is BMI?'), findsOneWidget);
        await t.pumpWidget(const SizedBox());
        await mount(t, f, native.rightRegions, mode: mode);
        await integration.destination(t, 4);
        expect(key('duo-profile-detail-heading'), findsNothing);
        expect(find.text('Body Stats'), findsOneWidget);
        expect(find.text('Fitness Profile'), findsOneWidget);
        expect(key('profile-user-card'), findsOneWidget);
        expect(key('profile-settings-menu'), findsOneWidget);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );
  }
}

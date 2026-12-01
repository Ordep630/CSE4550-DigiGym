import 'package:digigym/theme/digigym_dashboard_theme.dart';
import 'package:digigym/screens/custom_workouts_workspace.dart';
import 'package:digigym/services/workout_schedule_controller.dart';
import 'package:digigym/services/nutrition_controller.dart';
import 'package:digigym/screens/nutrition_workspace.dart';
import 'package:digigym/screens/profile_details_screen.dart';
import 'package:digigym/screens/workout_exercises_screen.dart';
import 'package:digigym/screens/workouts_screen.dart';
import 'package:digigym/theme/nutrition_macro_colors.dart';
import 'package:digigym/widgets/daily_overview_card.dart';
import 'package:digigym/widgets/dashboard_number.dart';
import 'package:digigym/widgets/digigym_brand_logo.dart';
import 'package:digigym/widgets/home_live_metric.dart';
import 'package:digigym/widgets/plan_weekday_selector.dart';
import 'package:digigym/widgets/profile_fitness_dashboard.dart';
import 'package:digigym/widgets/soft_glow_icon.dart';
import 'package:digigym/widgets/stat_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_3_integration_test.dart' as integration;
import 'duo_32_refinements_test.dart' show mount, key;
import 'duo_home_layout_test.dart' as native;
import 'fit_115_flows_test.dart' show visibleTap, account, secondAccountId;
import 'local_workout_plans_test.dart' show sample;
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

Finder stat(String label) => find.descendant(
  of: find.byWidgetPredicate(
    (w) => w is HomeLiveMetric && w.protein == (label == 'Protein'),
  ),
  matching: find.byType(StatCard),
);
StatCard metric(WidgetTester t, String label) =>
    t.widget<StatCard>(stat(label));
TabBar tabs(WidgetTester t) => t.widget<TabBar>(find.byType(TabBar));

void main() {
  setUpAll(loadWorkoutVisualFonts);
  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets(
      'Home consumes shared diary and actual active prescription; original geometry and glow ${mode.name}',
      (t) async {
        final f = integration.IntegrationFixture();
        await f.seed();
        await mount(t, f, native.outerPortraitRegions, mode: mode);
        expect(metric(t, 'Protein').value, '27.6 g');
        expect(metric(t, 'Workout Time').value, '30 min');
        expect(
          t.getSize(key('daily-overview-body-metrics')),
          const Size(342, 87),
        );
        for (final label in ['Protein', 'Workout Time']) {
          final card = metric(t, label);
          expect(card.iconGlowOnly, true);
          expect(card.statisticTypography, true);
          final number = t.widget<DashboardNumber>(
            find.descendant(
              of: stat(label),
              matching: find.byType(DashboardNumber),
            ),
          );
          expect(number.dotted, true);
          expect(number.unitFontSize, StatCard.compactUnitFontSize);
          expect(
            find.descendant(
              of: stat(label),
              matching: find.byType(SoftGlowIcon),
            ),
            findsOneWidget,
          );
        }
        expect(
          metric(t, 'Protein').iconColor,
          NutritionMacroColors.of(t.element(stat('Protein'))).protein,
        );
        expect(
          t
              .widget<DigiGymBrandLogo>(find.byType(DigiGymBrandLogo))
              .lightContrast,
          false,
        );
        await integration.destination(t, 1);
        final work = t.widget<WorkoutsScreen>(find.byType(WorkoutsScreen));
        final custom = sample();
        await work.schedule!.customPlans!.save(custom);
        await work.schedule!.customPlans!.usePlan(custom.id);
        await t.pumpAndSettle();
        final actual = work.schedule!
            .week(user: work.user, date: integration.today)
            .firstWhere((d) => d.date.weekday == 1)
            .plan!;
        expect(actual.durationMinutes, isNot(work.user.workoutTime));
        await integration.destination(t, 0);
        expect(
          metric(t, 'Workout Time').value,
          '${actual.durationMinutes} min',
        );
        await integration.destination(t, 2);
        final nutrition = t
            .widget<NutritionWorkspace>(find.byType(NutritionWorkspace))
            .controller;
        f.nutrition.rows.single.proteinGrams = 126.1;
        await nutrition.refreshToday();
        await t.pumpAndSettle();
        // Planning creates no consumption, and yesterday's entries are excluded.
        final planned = await f.nutrition.createPlan('Planned only');
        await f.nutrition.savePlanItem(
          planId: planned.id!,
          day: 0,
          category: 'Lunch',
          name: 'Planned protein',
          portion: f.nutrition.rows.single.portion!,
        );
        f.nutrition.rows.add(
          f.nutrition.rows.single.copyWith(
            id: 999,
            consumedAt: DateTime(2026, 11, 22),
            proteinGrams: 500,
          ),
        );
        await nutrition.refreshToday();
        await integration.destination(t, 0);
        expect(metric(t, 'Protein').value, '126.1 g');
        expect(
          t.getSize(key('daily-overview-body-metrics')),
          const Size(342, 87),
        );
        f.nutrition.rows.clear();
        await nutrition.refreshToday();
        await t.pumpAndSettle();
        expect(metric(t, 'Protein').value, '0 g');
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );

    testWidgets(
      'Profile shows grouped details by default, BMI explanation, edit available and photo actions hidden ${mode.name}',
      (t) async {
        final f = integration.IntegrationFixture();
        await mount(t, f, native.rightRegions, mode: mode);
        await integration.destination(t, 4);
        expect(find.text('Profile Details'), findsNothing);
        expect(find.byType(ProfileGroupedList), findsNWidgets(3));
        expect(key('profile-details-name'), findsNothing);
        expect(key('profile-details-avatar'), findsNothing);
        expect(key('profile-photo-camera'), findsNothing);
        expect(key('edit-profile-picture'), findsNothing);
        expect(find.byType(ProfileDashboardTile), findsNothing);
        expect(
          find.descendant(
            of: find.byType(ProfileGroupedList),
            matching: find.byType(DashboardNumber),
          ),
          findsNothing,
        );
        await visibleTap(t, key('profile-stat-bmi'));
        expect(find.text('What is BMI?'), findsOneWidget);
        await visibleTap(t, find.text('Got It'));
        await visibleTap(t, key('profile-menu-edit'));
        expect(find.byType(TextField), findsWidgets);
        await mount(t, f, native.outerPortraitRegions, mode: mode);
        // Folding keeps the selected editor as the compact destination.
        expect(find.text('Edit Profile'), findsOneWidget);
        await visibleTap(t, find.byType(BackButton).first);
        await visibleTap(t, key('profile-user-card'));
        expect(find.byType(ProfileDetailsScreen), findsOneWidget);
        expect(find.byType(ProfileGroupedList), findsNWidgets(3));
        expect(key('profile-details-avatar'), findsNothing);
        expect(key('edit-profile-picture'), findsNothing);
        await visibleTap(t, key('profile-stat-bmi'));
        expect(find.text('What is BMI?'), findsOneWidget);
        await visibleTap(t, find.text('Got It'));
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );

    testWidgets(
      'folded plans are a clean list, separate seven-day detail and local explicit completion ${mode.name}',
      (t) async {
        final f = integration.IntegrationFixture();
        await mount(t, f, native.outerPortraitRegions, mode: mode);
        await integration.destination(t, 1);
        final work = t.widget<WorkoutsScreen>(find.byType(WorkoutsScreen));
        final custom = sample();
        await work.schedule!.customPlans!.save(custom);
        await t.pumpAndSettle();
        await visibleTap(t, find.widgetWithText(Tab, 'My Plans'));
        expect(find.text('My Workout Plans'), findsOneWidget);
        expect(
          find.text('Create and manage your workout routines.'),
          findsOneWidget,
        );
        expect(find.byType(PlanWeekdaySelector), findsNothing);
        await visibleTap(t, find.text(custom.name));
        expect(find.text('Workout Plan'), findsOneWidget);
        final chips = find.descendant(
          of: find.byType(PlanWeekdaySelector),
          matching: find.byType(ChoiceChip),
        );
        expect(chips, findsNWidgets(7));
        final rect = t.getRect(chips.first);
        for (var i = 0; i < 7; i++) {
          expect(t.getRect(chips.at(i)).top, rect.top);
          expect(
            t.getRect(chips.at(i)).right,
            lessThanOrEqualTo(native.outerPortraitRegions.size.width - 84),
          );
        }
        await visibleTap(t, key('activate-custom-workout'));
        await visibleTap(t, key('confirm-workout-action'));
        expect(work.schedule!.customPlans!.activePlanId, custom.id);
        final active = t.widget<Text>(find.text('Active Plan').last);
        expect(
          active.style!.color,
          DigiGymActionColors.of(t.element(find.text('Active Plan').last)),
        );
        expect(key('delete-custom-workout-detail'), findsOneWidget);
        await visibleTap(t, find.byTooltip('Back'));
        expect(find.byType(PlanWeekdaySelector), findsNothing);
        await visibleTap(t, find.widgetWithText(Tab, 'Workout'));
        final bar = t.widget<LinearProgressIndicator>(
          key('workout-set-progress-bar'),
        );
        expect(bar.minHeight, 12);
        expect(bar.value, 0);
        await visibleTap(t, key('workout-featured-exercises'));
        await visibleTap(t, key('checklist-set-0-0'));
        await visibleTap(t, key('complete-custom-workout-button'));
        await visibleTap(t, key('confirm-workout-action'));
        expect(key('custom-workout-completed'), findsOneWidget);
        expect(key('complete-custom-workout-button'), findsNothing);
        Navigator.of(t.element(find.byType(WorkoutExercisesScreen))).pop();
        await t.pumpAndSettle();
        expect(
          t
              .widget<LinearProgressIndicator>(key('workout-set-progress-bar'))
              .value,
          1,
        );
        await integration.destination(t, 0);
        expect(
          t
              .widget<DailyOverviewCard>(find.byType(DailyOverviewCard))
              .data
              .workoutProgress,
          1,
        );
        expect(f.api.completionCalls, 0);
        expect(f.api.history, isEmpty);
        await t.pumpWidget(const SizedBox());
        await t.pumpAndSettle();
        await mount(t, f, native.rightRegions, mode: mode);
        await integration.destination(t, 1);
        expect(key('custom-workout-completed'), findsOneWidget);
        await visibleTap(t, find.widgetWithText(Tab, 'My Plans'));
        expect(find.byType(CustomWorkoutsWorkspace), findsOneWidget);
        expect(find.byType(PlanWeekdaySelector), findsOneWidget);
        expect(find.text('Workout Plan'), findsNothing);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );
  }

  testWidgets(
    'horizontal swipes and taps stay synchronized across native poses; vertical reveal cannot select another tab',
    (t) async {
      final f = integration.IntegrationFixture();
      for (final regions in [
        native.outerPortraitRegions,
        native.rightRegions,
        native.innerPortraitRegions,
      ]) {
        await mount(t, f, regions);
        await integration.destination(t, 1);
        await visibleTap(t, find.widgetWithText(Tab, 'Workout'));
        await t.fling(
          key('workout-pages'),
          Offset(-regions.size.width * .8, 0),
          1500,
        );
        await t.pumpAndSettle();
        expect(tabs(t).controller!.index, 1);
        await t.fling(
          key('workout-pages'),
          Offset(-regions.size.width * .8, 0),
          1500,
        );
        await t.pumpAndSettle();
        expect(tabs(t).controller!.index, 2);
        expect(find.text('My Workout Plans'), findsOneWidget);
        await t.fling(
          key('workout-pages'),
          Offset(regions.size.width * .8, 0),
          1500,
        );
        await t.pumpAndSettle();
        expect(tabs(t).controller!.index, 1);
        await visibleTap(t, find.widgetWithText(Tab, 'Workout'));
        if (regions == native.rightRegions) {
          await t.ensureVisible(key('checklist-set-0-0'));
          await t.pumpAndSettle();
          expect(tabs(t).controller!.index, 0);
        }
        await visibleTap(t, find.widgetWithText(Tab, 'My Plans'));
        expect(tabs(t).controller!.index, 2);
        expect(t.takeException(), isNull);
      }
      await integration.destination(t, 2);
      await visibleTap(t, find.widgetWithText(Tab, 'My Plans'));
      expect(find.text('My Meal Plans'), findsOneWidget);
      expect(find.widgetWithText(Tab, 'My Plans'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'Home rest recovery missing schedule and wrong account never invent values',
    (t) async {
      final f = integration.IntegrationFixture();
      final user = f.api.restoredProfile!;
      f.api.workoutSchedules[user.accountId!] = [1, 2];
      final schedule = WorkoutScheduleController(
        accountId: user.accountId,
        api: f.api,
      );
      await schedule.initialize();
      for (final (date, expected) in [
        (DateTime(2026, 11, 24), '11 min'),
        (DateTime(2026, 11, 25), '30 min'),
      ]) {
        await t.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: HomeLiveMetric(
                protein: false,
                user: user,
                schedule: schedule,
                clock: () => date,
              ),
            ),
          ),
        );
        expect(metric(t, 'Workout Time').value, expected);
        expect(metric(t, 'Workout Time').dotted, true);
      }
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(body: HomeLiveMetric(protein: false, user: user)),
        ),
      );
      expect(metric(t, 'Workout Time').value, '—');
      await f.seed();
      final nutrition = NutritionController(
        source: f.nutrition,
        accountId: user.accountId!,
        mealPlanPreferenceStorage: f.mealPlanPreferenceStore,
        clock: () => integration.today,
      );
      await nutrition.initialize();
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HomeLiveMetric(
              protein: true,
              user: account(secondAccountId),
              nutrition: nutrition,
            ),
          ),
        ),
      );
      expect(metric(t, 'Protein').value, '—');
      await t.pumpWidget(const SizedBox());
      schedule.dispose();
      nutrition.dispose();
    },
  );
}

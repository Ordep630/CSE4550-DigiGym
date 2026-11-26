import 'dart:convert';

import 'workout_streak_dialog_test.dart' show entry;

import 'package:digigym/screens/custom_workouts_workspace.dart';
import 'package:digigym/screens/meal_plan_editor.dart';
import 'package:digigym/screens/workouts_screen.dart';
import 'package:digigym/services/local_workout_plans.dart';
import 'package:digigym/widgets/daily_overview_card.dart';
import 'package:digigym/widgets/digigym_brand_logo.dart';
import 'package:digigym/widgets/duo_layout.dart';
import 'package:digigym/widgets/workout_exercise_list.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_3_integration_test.dart' as integration;
import 'duo_home_layout_test.dart' as native;
import 'duo_32_refinements_test.dart' as previous;
import 'fit_115_flows_test.dart' show visibleTap, account;
import 'support/memory_schedule_storage.dart';
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

Finder key(String k) => find.byKey(ValueKey(k));
void main() {
  setUpAll(loadWorkoutVisualFonts);
  for (final mode in [ThemeMode.dark, ThemeMode.light]) {
    testWidgets(
      'native header, narrower aligned Home, Workout tabs and Grocery filters ${mode.name}',
      (tester) async {
        final f = integration.IntegrationFixture();
        await f.seed();
        await previous.mount(tester, f, native.rightRegions, mode: mode);
        expect(key('duo-landscape-header-inset'), findsOneWidget);
        final overview = tester.getRect(key('daily-overview-card'));
        final right = tester.getRect(key('daily-overview-body-metrics'));
        expect(
          overview.width / (overview.width + right.width),
          closeTo(.4, .02),
        );
        expect(overview.bottom, closeTo(right.bottom, 1));
        expect(
          tester
              .state<ScrollableState>(find.byType(Scrollable).first)
              .position
              .maxScrollExtent,
          0,
        );
        expect(
          tester.getSize(find.byType(DailyOverviewRings)).width,
          greaterThanOrEqualTo(168),
        );
        expect(
          tester
              .widget<DigiGymBrandLogo>(key('dashboard-brand-logo'))
              .lightContrast,
          isFalse,
        );
        await integration.destination(tester, 1);
        expect(find.widgetWithText(Tab, 'Recommended'), findsOneWidget);
        expect(find.widgetWithText(Tab, 'My Plans'), findsOneWidget);
        expect(key('duo-workout-my-plan'), findsOneWidget);
        expect(find.byType(WorkoutExerciseList), findsOneWidget);
        final screen = tester.widget<WorkoutsScreen>(
          find.byType(WorkoutsScreen),
        );
        final marks = screen.checklist!;
        await visibleTap(tester, find.widgetWithText(Tab, 'Recommended'));
        expect(key('duo-workout-discover'), findsOneWidget);
        await visibleTap(tester, key('discover-workout-1'));
        expect(key('discover-workout-detail-1'), findsOneWidget);
        expect(identical(screen.checklist, marks), isTrue);
        expect(f.api.completionCalls, 0);
        await integration.destination(tester, 3);
        await visibleTap(tester, key('grocery-generate'));
        await visibleTap(tester, key('grocery-confirm-update'));
        expect(key('grocery-category-menu'), findsNothing);
        await visibleTap(tester, key('grocery-sidebar-produce'));
        await visibleTap(tester, key('grocery-filter-toBuy'));
        expect(
          find.text('Protein'),
          findsOneWidget,
        ); // persistent sidebar, not a second item group
        await previous.mount(
          tester,
          f,
          native.outerPortraitRegions,
          mode: mode,
        );
        expect(key('duo-landscape-header-inset'), findsNothing);
        expect(key('grocery-category-menu'), findsOneWidget);
        expect(key('grocery-filter-toBuy'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }
  testWidgets(
    'Meals uses outlined Add Food and an embedded saved plan editor',
    (tester) async {
      final f = integration.IntegrationFixture();
      await f.seed();
      final p = await f.nutrition.createPlan('Existing plan');
      await previous.mount(tester, f, native.rightRegions);
      await integration.destination(tester, 2);
      expect(tester.widget(key('add-food')), isA<OutlinedButton>());
      await visibleTap(tester, find.widgetWithText(Tab, 'My Plans'));
      expect(key('duo-meal-plans'), findsOneWidget);
      expect(key('recommended-meal-plan'), findsOneWidget);
      await visibleTap(tester, key('meal-plan-select-${p.id}'));
      expect(
        tester.widget<MealPlanEditor>(find.byType(MealPlanEditor)).embedded,
        isTrue,
      );
      expect(key('embedded-meal-plan-${p.id}'), findsOneWidget);
      await visibleTap(tester, key('plan-day-3'));
      await previous.mount(tester, f, native.innerPortraitRegions);
      expect(key('duo-meal-plans'), findsNothing);
      expect(f.nutrition.rows.length, 1);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'planner validates, persists, reopens, edits and confirms deletion',
    (tester) async {
      final memory = MemoryScheduleStorage();
      final store = LocalWorkoutPlans(
        accountId: account().accountId!,
        storage: memory,
      );
      await store.initialize();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CustomWorkoutsWorkspace(store: store, user: account()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await visibleTap(tester, key('create-custom-workout'));
      await visibleTap(tester, key('save-custom-workout'));
      expect(find.text('Enter a plan name.'), findsOneWidget);
      await tester.enterText(key('custom-workout-name'), 'My local routine');
      await visibleTap(tester, key('add-custom-exercise'));
      await tester.enterText(key('custom-exercise-sets'), '0');
      await visibleTap(tester, key('confirm-custom-exercise'));
      expect(find.text('Enter a whole number from 1 to 20.'), findsOneWidget);
      await tester.enterText(key('custom-exercise-sets'), '2');
      await visibleTap(tester, key('confirm-custom-exercise'));
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      memory.writeError = StateError('device locked');
      await visibleTap(tester, key('save-custom-workout'));
      expect(store.plans, isEmpty);
      expect(key('custom-save-error'), findsOneWidget);
      expect(
        tester
            .widget<TextFormField>(key('custom-workout-name'))
            .controller!
            .text,
        'My local routine',
      );
      memory.writeError = null;
      await visibleTap(tester, key('save-custom-workout'));
      expect(store.plans.single.name, 'My local routine');
      expect(store.plans.single.days[0].exercises.single.exercise.setCount, 2);
      expect(store.plans.single.days[1].rest, isTrue);
      final id = store.plans.single.id;
      final reopened = LocalWorkoutPlans(
        accountId: store.accountId,
        storage: memory,
      );
      await reopened.initialize();
      expect(reopened.plans.single.id, id);
      await visibleTap(tester, find.text('My local routine'));
      await visibleTap(tester, key('edit-custom-workout'));
      await tester.enterText(key('custom-workout-name'), 'Edited routine');
      await visibleTap(tester, key('save-custom-workout'));
      expect(store.plans.single.name, 'Edited routine');
      await visibleTap(tester, find.byTooltip('Back'));
      final menu = find.descendant(
        of: key('custom-plan-$id'),
        matching: find.byType(PopupMenuButton<String>),
      );
      await visibleTap(tester, menu);
      await visibleTap(tester, find.text('Delete'));
      await visibleTap(tester, find.text('Cancel'));
      expect(store.plans.length, 1);
      await visibleTap(tester, menu);
      await visibleTap(tester, find.text('Delete'));
      await visibleTap(tester, find.widgetWithText(FilledButton, 'Delete'));
      expect(store.plans, isEmpty);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      store.dispose();
      reopened.dispose();
    },
  );
  testWidgets(
    'folded History sheet scrolls its final instruction above bottom clearance',
    (tester) async {
      final fixture = integration.IntegrationFixture();
      final row = entry(80, integration.today);
      row.details = jsonEncode([
        for (var i = 0; i < 12; i++)
          {
            'name': 'Saved exercise $i',
            'sets': '3 x 12',
            'description': 'Saved instruction $i',
          },
      ]);
      fixture.api.history.add(row);
      await previous.mount(tester, fixture, native.outerPortraitRegions);
      await visibleTap(tester, key('monthly-workout-history'));
      await visibleTap(tester, key('workout-history-session-80'));
      final sheet = find.byType(BottomSheet);
      final scroll = find
          .descendant(of: sheet, matching: find.byType(Scrollable))
          .first;
      final position = tester.state<ScrollableState>(scroll).position;
      position.jumpTo(position.maxScrollExtent);
      await tester.pumpAndSettle();
      final last = tester.getRect(find.text('Saved instruction 11'));
      expect(last.bottom, lessThan(tester.getRect(sheet).bottom - 30));
      expect(fixture.api.history.length, 1);
      expect(fixture.api.completionCalls, 0);
      Navigator.of(tester.element(sheet)).pop();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'large-text unfolded Workout and meal-plan access keep safe fallbacks',
    (tester) async {
      final fixture = integration.IntegrationFixture();
      await fixture.nutrition.createPlan('Accessible plan');
      await integration.mount(
        tester,
        fixture,
        native.rightRegions.size,
        platform: TargetPlatform.iOS,
        deviceProfile: DeviceLayoutProfile.iPhoneDuo,
        regions: native.rightRegions,
        insets: native.rightRegions.safeArea,
        textScale: 3,
      );
      await integration.destination(tester, 1);
      expect(find.widgetWithText(Tab, 'My Plans'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await integration.destination(tester, 2);
      await visibleTap(tester, find.widgetWithText(Tab, 'My Plans'));
      await tester.scrollUntilVisible(
        find.text('Accessible plan'),
        250,
        scrollable: find
            .byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
            )
            .last,
      );
      await visibleTap(tester, find.text('Accessible plan'));
      expect(
        tester.widget<MealPlanEditor>(find.byType(MealPlanEditor)).embedded,
        isFalse,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
}

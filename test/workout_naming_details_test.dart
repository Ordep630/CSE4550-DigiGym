import 'package:digigym/data/recommended_workout_routines.dart';
import 'package:digigym/models/custom_workout_plan.dart';
import 'package:digigym/models/workout_plan.dart';
import 'package:digigym/screens/custom_workouts_workspace.dart';
import 'package:digigym/screens/workout_exercises_screen.dart';
import 'package:digigym/services/local_workout_plans.dart';
import 'package:digigym/widgets/duo_layout.dart';
import 'package:digigym/widgets/meal_nutrition_summary.dart';
import 'package:digigym/widgets/workout_assignment_heading.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'custom_workout_catalog_test.dart' show user;
import 'duo_custom_exercise_picker_test.dart' as editor;
import 'duo_home_layout_test.dart' as native;
import 'local_workout_plans_test.dart' show sample;
import 'support/memory_schedule_storage.dart';
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

Finder key(String name) => find.byKey(ValueKey(name));
Finder dayTitle(int day) => find.byKey(ValueKey(('custom-workout-title', day)));

Future<void> reveal(WidgetTester t, Finder target) async {
  final scroll = editor.verticalIn(find.byType(CustomWorkoutPlanEditor));
  if (target.evaluate().isEmpty) {
    await t.scrollUntilVisible(target, 180, scrollable: scroll);
  }
  await t
      .state<ScrollableState>(scroll)
      .position
      .ensureVisible(t.renderObject(target));
  await t.pumpAndSettle();
}

void main() {
  setUpAll(loadWorkoutVisualFonts);
  for (final wide in [false, true]) {
    testWidgets(
      'Duo editor keeps separate weekday titles and saves snapshots wide=$wide',
      (t) async {
        final fixture = await editor.host(t, wide: wide, editSaved: true);
        final before = fixture.store.plans.single;
        final active = fixture.store.activePlanId;
        await reveal(t, dayTitle(0));
        await t.enterText(dayTitle(0), 'Upper Push');
        await editor.tap(t, key('custom-day-1'));
        await reveal(t, dayTitle(1));
        await t.enterText(dayTitle(1), 'Core Practice');
        await editor.tap(t, key('custom-day-0'));
        await reveal(t, dayTitle(0));
        expect(
          t
              .widget<EditableText>(
                find.descendant(
                  of: dayTitle(0),
                  matching: find.byType(EditableText),
                ),
              )
              .controller
              .text,
          'Upper Push',
        );
        if (wide) await t.enterText(dayTitle(0), '');
        await reveal(t, key('save-custom-workout'));
        await t.tap(key('save-custom-workout'));
        await t.pumpAndSettle();
        expect(fixture.store.error, isNull);
        final saved = fixture.store.plans.single;
        expect(saved.id, before.id);
        expect(saved.name, before.name);
        expect(fixture.store.activePlanId, active);
        expect(saved.days[0].workoutTitle, wide ? isNull : 'Upper Push');
        expect(saved.days[1].workoutTitle, 'Core Practice');
        for (var i = 0; i < 7; i++) {
          expect(saved.days[i].rest, before.days[i].rest);
          expect(
            saved.days[i].exercises.map((e) => e.toJson()).toList(),
            before.days[i].exercises.map((e) => e.toJson()).toList(),
          );
        }
        final reopened = LocalWorkoutPlans(
          accountId: 'chooser-account',
          storage: fixture.storage,
        );
        addTearDown(reopened.dispose);
        await reopened.initialize();
        expect(reopened.plans.single.toJson(), saved.toJson());
        expect(t.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'Android editor preserves stored weekday titles without a new field',
    (t) async {
      final storage = MemoryScheduleStorage();
      final store = LocalWorkoutPlans(
        accountId: 'android-title',
        storage: storage,
      );
      addTearDown(store.dispose);
      await store.initialize();
      final old = sample();
      final named = CustomWorkoutPlan(
        id: old.id,
        name: old.name,
        days: [
          CustomWorkoutDay(
            rest: false,
            workoutTitle: 'Upper Push',
            exercises: old.days[0].exercises,
          ),
          ...old.days.skip(1),
        ],
      );
      await store.save(named);
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(430, 900);
      addTearDown(t.view.resetDevicePixelRatio);
      addTearDown(t.view.resetPhysicalSize);
      await t.pumpWidget(
        MaterialApp(
          theme: ThemeData(platform: TargetPlatform.android),
          home: CustomWorkoutPlanEditor(
            store: store,
            user: user(),
            plan: named,
            onSaved: (_) {},
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(dayTitle(0), findsNothing);
      await t.enterText(key('custom-workout-name'), 'Renamed Android plan');
      await reveal(t, key('save-custom-workout'));
      await t.tap(key('save-custom-workout'));
      await t.pumpAndSettle();
      expect(store.plans.single.name, 'Renamed Android plan');
      expect(
        store.plans.single.days.map((d) => d.toJson()).toList(),
        named.days.map((d) => d.toJson()).toList(),
      );
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );

  for (final posture in ['folded', 'foldedLandscape', 'unfolded', 'android']) {
    testWidgets(
      'Exercise Details keeps its plan heading and isolates the metrics row $posture',
      (t) async {
        final folded = posture.startsWith('folded');
        final android = posture == 'android';
        final regions = posture == 'foldedLandscape'
            ? native.outerLandscapeRightRegions
            : folded
            ? native.outerPortraitRegions
            : native.rightRegions;
        final routine = recommendedWorkoutSelections(user())[4];
        final plan = WorkoutPlan.custom(
          user: user(),
          name: 'Existing Plan',
          exercises: routine.exercises,
        );
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = android ? const Size(430, 900) : regions.size;
        addTearDown(t.view.resetDevicePixelRatio);
        addTearDown(t.view.resetPhysicalSize);
        await t.pumpWidget(
          MaterialApp(
            theme: ThemeData(
              platform: android ? TargetPlatform.android : TargetPlatform.iOS,
            ),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(padding: android ? EdgeInsets.zero : regions.safeArea),
              child: DuoLayout(
                pose: android ? null : regions.pose,
                navigationRegions: android ? null : regions,
                expandedLandscape: !folded && !android,
                sideNavigation: !folded && !android,
                child: child!,
              ),
            ),
            home: WorkoutExercisesScreen(
              plan: plan,
              prescriptionChips: true,
              assignmentLabel: 'Monday',
              canRecord: () => false,
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(find.text('Existing Plan'), findsOneWidget);
        final heading = t.widget<WorkoutAssignmentHeading>(
          find.byType(WorkoutAssignmentHeading),
        );
        expect(heading.label, 'Monday');
        expect(heading.previewOnly, isTrue);
        final metrics = find.byWidgetPredicate(
          (w) =>
              w is MealMacroChip &&
              (w.value == 'min' ||
                  w.value == 'exercise' ||
                  w.value == 'exercises'),
        );
        final estimate = find.text(
          'Estimated ${plan.durationMinutes} min • ${plan.exercises.length} exercises',
        );
        if (folded) {
          expect(estimate, findsNothing);
          expect(metrics, findsNWidgets(2));
          final expand = key('workout-expand-all');
          for (final chip in metrics.evaluate()) {
            final bounds = t.getRect(find.byWidget(chip.widget));
            expect(bounds.right, lessThan(t.getRect(expand).left));
          }
          expect(
            t.getCenter(metrics.first).dy,
            closeTo(t.getCenter(metrics.last).dy, .01),
          );
          expect(
            t.getRect(key('checklist-exercise-0')).top -
                t.getRect(expand).bottom,
            closeTo(4, .01),
          );
          await t.tap(expand);
          await t.pumpAndSettle();
          expect(find.text(plan.exercises.first.description), findsOneWidget);
          await t.tap(expand);
          await t.pumpAndSettle();
          expect(find.text(plan.exercises.first.description), findsNothing);
          final scroll = find
              .byWidgetPredicate(
                (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
              )
              .first;
          final last = key('checklist-exercise-${plan.exercises.length - 1}');
          await t
              .state<ScrollableState>(scroll)
              .position
              .ensureVisible(t.renderObject(last));
          await t.pumpAndSettle();
          expect(
            t.getRect(last).right,
            lessThanOrEqualTo(
              regions.size.width - regions.safeArea.right - 20 + .01,
            ),
          );
          expect(
            t.getRect(last).bottom,
            lessThanOrEqualTo(t.getRect(scroll).bottom + .01),
          );
        } else {
          expect(estimate, findsOneWidget);
          expect(metrics, findsNothing);
        }
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );
  }
}

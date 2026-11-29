import 'package:digigym/data/recommended_workout_routines.dart';
import 'package:digigym/screens/workout_exercises_screen.dart';
import 'package:digigym/screens/workouts_screen.dart';
import 'package:digigym/widgets/meal_nutrition_summary.dart';
import 'package:digigym/widgets/workout_exercise_list.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_3_integration_test.dart' as integration;
import 'duo_32_refinements_test.dart' show mount, key;
import 'duo_home_layout_test.dart' as native;
import 'recommended_workout_routines_widgets_test.dart'
    show verticalIn, revealAndTap;
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

Object chipStyle(WidgetTester t, Finder chip) {
  final widget = t.widget<MealMacroChip>(chip);
  final surface = t.widget<Container>(
    find.descendant(of: chip, matching: find.byType(Container)).first,
  );
  final text = t.widget<Text>(
    find.descendant(of: chip, matching: find.byType(Text)),
  );
  return (
    widget.labelColor,
    widget.labelWeight,
    widget.valueWeight,
    text.style,
    surface.padding,
    surface.decoration,
    t.getSize(chip),
  );
}

void main() {
  setUpAll(loadWorkoutVisualFonts);
  for (final dark in [false, true]) {
    testWidgets(
      'unfolded Recommended metrics reuse folded chips beside Expand All dark=$dark',
      (t) async {
        final f = integration.IntegrationFixture();
        final mode = dark ? ThemeMode.dark : ThemeMode.light;
        await mount(t, f, native.outerPortraitRegions, mode: mode);
        await integration.destination(t, 1);
        await t.tap(find.widgetWithText(Tab, 'Recommended'));
        await t.pumpAndSettle();
        final foldedChips = find.descendant(
          of: key('workout-library-plan-0'),
          matching: find.byType(MealMacroChip),
        );
        final durationStyle = chipStyle(t, foldedChips.at(0));
        final countStyle = chipStyle(t, foldedChips.at(1));
        await mount(t, f, native.rightRegions, mode: mode);
        final screen = t.widget<WorkoutsScreen>(find.byType(WorkoutsScreen));
        final detail = key('discover-workout-detail-0');
        final list = t.widget<WorkoutExerciseList>(
          find.descendant(
            of: detail,
            matching: find.byType(WorkoutExerciseList),
          ),
        );
        expect(list.headerLeading, isNotNull);
        final metrics = key('recommended-workout-metrics');
        final chips = find.descendant(
          of: metrics,
          matching: find.byType(MealMacroChip),
        );
        expect(chips, findsNWidgets(2));
        expect(chipStyle(t, chips.at(0)), durationStyle);
        expect(chipStyle(t, chips.at(1)), countStyle);
        expect(
          t.widget<MealMacroChip>(chips.at(0)).label,
          '${list.plan.durationMinutes}',
        );
        expect(
          t.widget<MealMacroChip>(chips.at(1)).label,
          '${list.plan.exercises.length}',
        );
        final row = find
            .ancestor(of: metrics, matching: find.byType(Row))
            .first;
        final expand = find.descendant(
          of: row,
          matching: key('workout-expand-all'),
        );
        expect(expand, findsOneWidget);
        expect(t.getRect(chips.first).left, closeTo(t.getRect(row).left, .01));
        expect(t.getRect(expand).right, closeTo(t.getRect(row).right, .01));
        expect(t.getCenter(metrics).dy, closeTo(t.getCenter(expand).dy, .01));
        expect(
          t.getRect(chips.at(1)).left - t.getRect(chips.at(0)).right,
          closeTo(7, .01),
        );
        final title = find.descendant(
          of: detail,
          matching: find.text(list.plan.title),
        );
        final description = find.descendant(
          of: detail,
          matching: find.text(list.plan.description),
        );
        final titleBefore = t.getRect(title),
            descriptionBefore = t.getRect(description);
        await t.tap(expand);
        await t.pumpAndSettle();
        expect(
          find.descendant(of: detail, matching: find.text('Collapse All')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: detail, matching: find.text('How to perform')),
          findsNWidgets(list.plan.exercises.length),
        );
        expect(t.getRect(title), titleBefore);
        expect(t.getRect(description), descriptionBefore);
        await t.tap(expand);
        await t.pumpAndSettle();
        expect(
          find.descendant(of: detail, matching: find.text('How to perform')),
          findsNothing,
        );
        final listing = find.byKey(
          PageStorageKey((
            'duo-workout-plan',
            screen.user.accountId!,
            'discover-list',
          )),
        );
        await revealAndTap(
          t,
          find.descendant(
            of: key('discover-workout-4'),
            matching: find.byType(ListTile),
          ),
          verticalIn(listing),
        );
        final chosen = recommendedWorkoutSelections(screen.user)[4];
        expect(
          t.widget<MealMacroChip>(chips.at(0)).label,
          '${chosen.durationMinutes}',
        );
        expect(
          t.widget<MealMacroChip>(chips.at(1)).label,
          '${chosen.exercises.length}',
        );
        expect(f.api.completionCalls, 0);
        expect(f.api.recordedDays, isEmpty);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );
  }

  testWidgets(
    'folded and Android details retain their existing summary and accordion header',
    (t) async {
      for (final android in [false, true]) {
        final f = integration.IntegrationFixture();
        if (android) {
          await integration.mount(
            t,
            f,
            const Size(430, 900),
            platform: TargetPlatform.android,
          );
        } else {
          await mount(t, f, native.outerPortraitRegions);
        }
        await integration.destination(t, 1);
        await t.tap(
          find.widgetWithText(Tab, android ? 'Discover' : 'Recommended'),
        );
        await t.pumpAndSettle();
        await revealAndTap(
          t,
          key('workout-library-exercises-0'),
          verticalIn(find.byType(WorkoutsScreen)),
        );
        final screen = t.widget<WorkoutExercisesScreen>(
          find.byType(WorkoutExercisesScreen),
        );
        final exercises = t.widget<WorkoutExerciseList>(
          find.byType(WorkoutExerciseList),
        );
        expect(exercises.headerLeading, isNull);
        expect(key('recommended-workout-metrics'), findsNothing);
        final p = screen.plan;
        expect(
          find.text(
            'Estimated ${p.durationMinutes} min • ${p.exercises.length} ${p.exercises.length == 1 ? 'exercise' : 'exercises'}',
          ),
          findsOneWidget,
        );
        expect(f.api.completionCalls, 0);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      }
    },
  );
}

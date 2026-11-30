import 'dart:math' as math;

import 'package:digigym/screens/workouts_screen.dart';
import 'package:digigym/widgets/workout_exercise_list.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_3_integration_test.dart' as integration;
import 'duo_32_refinements_test.dart' show mount, key;
import 'duo_home_layout_test.dart' as native;
import 'recommended_workout_routines_widgets_test.dart' show verticalIn;
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

double baseline(WidgetTester t, Finder text) {
  final render = t.renderObject<RenderBox>(text);
  return t.getTopLeft(text).dy +
      render.getDryBaseline(
        BoxConstraints.tight(render.size),
        TextBaseline.alphabetic,
      )!;
}

Object typography(TextStyle style) => (
  style.fontFamily,
  style.fontSize,
  style.fontWeight,
  style.color,
  style.height,
  style.letterSpacing,
);

void main() {
  setUpAll(loadWorkoutVisualFonts);
  for (final dark in [false, true]) {
    testWidgets(
      'Duo landscape matches My Plans baseline and Meals heading treatment dark=$dark',
      (t) async {
        final f = integration.IntegrationFixture();
        await mount(
          t,
          f,
          native.rightRegions,
          mode: dark ? ThemeMode.dark : ThemeMode.light,
        );
        await integration.destination(t, 2);
        await t.tap(find.widgetWithText(Tab, 'Recommended'));
        await t.pumpAndSettle();
        final mealTitle = t
            .widget<Text>(key('recommended-meals-heading'))
            .style!;
        final mealSubtitle = t
            .widget<Text>(key('recommended-meals-subtitle'))
            .style!;
        await integration.destination(t, 1);
        final screen = t.widget<WorkoutsScreen>(find.byType(WorkoutsScreen));
        final account = screen.user.accountId!;
        await t.tap(find.widgetWithText(Tab, 'My Plans'));
        await t.pumpAndSettle();
        final referenceTop = t.getTopLeft(find.text('My Workout Plans')).dy;
        final referenceBaseline = baseline(t, find.text('My Workout Plans'));
        await t.tap(find.widgetWithText(Tab, 'Workout'));
        await t.pumpAndSettle();
        expect(
          t.getTopLeft(key('workout-featured')).dy,
          closeTo(referenceTop, .01),
        );
        final cardBefore = t.getRect(key('workout-featured'));
        final exercises = find.byKey(
          PageStorageKey(('duo-workout-plan', account, 'exercises')),
        );
        final rightScroll = t
            .state<ScrollableState>(verticalIn(exercises))
            .position;
        expect(rightScroll.maxScrollExtent, greaterThan(0));
        rightScroll.jumpTo(math.min(100, rightScroll.maxScrollExtent));
        await t.pumpAndSettle();
        expect(t.getRect(key('workout-featured')), cardBefore);
        await t.tap(find.widgetWithText(Tab, 'Recommended'));
        await t.pumpAndSettle();
        final title = key('recommended-workouts-heading');
        final subtitle = key('recommended-workouts-subtitle');
        expect(t.widget<Text>(title).data, 'Recommended Workouts');
        expect(
          t.widget<Text>(subtitle).data,
          'Explore routines for different goals and fitness levels.',
        );
        expect(typography(t.widget<Text>(title).style!), typography(mealTitle));
        expect(
          typography(t.widget<Text>(subtitle).style!),
          typography(mealSubtitle),
        );
        expect(baseline(t, title), closeTo(referenceBaseline, .01));
        final selected = t
            .widget<WorkoutExerciseList>(find.byType(WorkoutExerciseList))
            .plan;
        final detailTitle = find.descendant(
          of: key('discover-workout-detail-0'),
          matching: find.text(selected.title),
        );
        expect(baseline(t, detailTitle), closeTo(referenceBaseline, .01));
        expect(
          t
                  .getTopLeft(
                    find.descendant(
                      of: key('discover-workout-detail-0'),
                      matching: find.text(selected.description),
                    ),
                  )
                  .dy -
              t.getBottomLeft(detailTitle).dy,
          closeTo(8, .01),
        );
        expect(
          t.getTopLeft(key('discover-workout-0')).dy -
              t.getBottomLeft(subtitle).dy,
          closeTo(12, .01),
        );
        final detailBefore = t.getRect(detailTitle);
        final listing = find.byKey(
          PageStorageKey(('duo-workout-plan', account, 'discover-list')),
        );
        final listScroll = t
            .state<ScrollableState>(verticalIn(listing))
            .position;
        listScroll.jumpTo(math.min(150, listScroll.maxScrollExtent));
        await t.pumpAndSettle();
        expect(t.getRect(detailTitle), detailBefore);
        expect(f.api.completionCalls, 0);
        expect(f.api.recordedDays, isEmpty);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );
  }

  for (final android in [false, true]) {
    testWidgets(
      'folded tabs share Recommended content start and Android stays isolated android=$android',
      (t) async {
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
        final screen = t.widget<WorkoutsScreen>(find.byType(WorkoutsScreen));
        final workoutTop = t.getTopLeft(key('workout-featured')).dy;
        if (android) {
          expect(
            workoutTop,
            closeTo(t.getBottomLeft(find.byType(TabBar)).dy + 12, .01),
          );
        }
        await t.tap(
          find.widgetWithText(Tab, android ? 'Discover' : 'Recommended'),
        );
        await t.pumpAndSettle();
        final list = t.widget<ListView>(
          find.byKey(
            PageStorageKey((
              'workout-scroll',
              screen.user.accountId!,
              WorkoutView.moreWorkouts,
            )),
          ),
        );
        expect(list.padding!.resolve(TextDirection.ltr).top, android ? 0 : 12);
        final tabsBottom = t.getBottomLeft(find.byType(TabBar)).dy;
        final viewport = verticalIn(find.byKey(list.key!));
        expect(
          t.getTopLeft(viewport).dy,
          closeTo(tabsBottom + (android ? 12 : 0), .01),
        );
        if (android) {
          expect(key('recommended-workouts-heading'), findsNothing);
          expect(key('recommended-workouts-subtitle'), findsNothing);
          expect(key('workout-library-plan-2'), findsOneWidget);
          expect(key('workout-library-plan-3'), findsNothing);
        } else {
          expect(key('recommended-workouts-heading'), findsOneWidget);
          final subtitle = key('recommended-workouts-subtitle');
          expect(
            t.getTopLeft(key('workout-library-plan-0')).dy -
                t.getBottomLeft(subtitle).dy,
            closeTo(12, .01),
          );
          final title = t
              .widget<Text>(key('recommended-workouts-heading'))
              .style!;
          expect(title.fontFamily, 'DigiGymInter');
          expect(title.fontWeight, FontWeight.w600);
          expect(t.widget<Text>(subtitle).style!.fontWeight, FontWeight.w400);
          final referenceTop = t
              .getTopLeft(key('recommended-workouts-heading'))
              .dy;
          expect(workoutTop, closeTo(referenceTop, .01));
          await t.tap(find.widgetWithText(Tab, 'My Plans'));
          await t.pumpAndSettle();
          expect(
            t.getTopLeft(find.text('My Workout Plans')).dy,
            closeTo(referenceTop, .01),
          );
          expect(
            t
                .getTopLeft(
                  verticalIn(
                    find.byKey(const PageStorageKey('custom-workouts-compact')),
                  ),
                )
                .dy,
            closeTo(tabsBottom, .01),
          );
        }
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );
  }
}

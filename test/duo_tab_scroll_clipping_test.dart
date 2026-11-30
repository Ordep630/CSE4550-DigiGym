import 'package:digigym/screens/custom_workouts_workspace.dart';
import 'package:digigym/screens/meal_plan_editor.dart';
import 'package:digigym/screens/nutrition_workspace.dart';
import 'package:digigym/screens/workouts_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_3_integration_test.dart' as integration;
import 'duo_32_refinements_test.dart' show mount;
import 'duo_home_layout_test.dart' as native;
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;
import 'local_workout_plans_test.dart' show sample;

Finder verticals(Finder root) => find.descendant(
  of: root,
  matching: find.byWidgetPredicate(
    (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
  ),
);

// Ink paints on its Material ancestor, outside the scrolling render subtree.
// Check the actual paint clips above that canvas, including embedded Scaffolds.
Rect? inkPaintClip(Element element) {
  RenderObject child = Material.of(element) as RenderObject;
  Rect? clip;
  while (child.parent != null) {
    final parent = child.parent!;
    final localClip = parent.describeApproximatePaintClip(child);
    if (localClip != null) {
      final globalClip = MatrixUtils.transformRect(
        parent.getTransformTo(null),
        localClip,
      );
      clip = clip?.intersect(globalClip) ?? globalClip;
    }
    child = parent;
  }
  return clip;
}

Future<void> checkScrolling(
  WidgetTester t,
  Finder root, {
  required int columns,
  bool requireScrollableContent = false,
}) async {
  final tabs = find.byType(TabBar).hitTestable();
  final tabBounds = t.getRect(tabs);
  final scrolls = verticals(root);
  expect(scrolls, findsNWidgets(columns));
  final states = [
    for (final element in scrolls.evaluate())
      (element as StatefulElement).state as ScrollableState,
  ];
  final initialBounds = t.getRect(root);
  for (var index = 0; index < states.length; index++) {
    final state = states[index];
    if (requireScrollableContent) {
      expect(state.position.maxScrollExtent, greaterThan(0));
    }
    final before = states.map((s) => s.position.pixels).toList();
    // Exercise intermediate drag frames, not only a settled scroll offset.
    final gesture = await t.startGesture(t.getCenter(scrolls.at(index)));
    for (var frame = 0; frame < 6; frame++) {
      await gesture.moveBy(const Offset(0, -25));
      await t.pump(const Duration(milliseconds: 16));
      expect(
        t.getRect(scrolls.at(index)).top,
        closeTo(tabBounds.bottom, .01),
        reason: 'The scroll viewport must begin at the fixed tab divider.',
      );
    }
    await gesture.up();
    await t.pumpAndSettle();
    if (requireScrollableContent) expect(state.position.pixels, greaterThan(0));
    final clip = inkPaintClip(state.context as Element);
    expect(
      clip,
      isNotNull,
      reason: 'The scrolling ink needs a paint boundary.',
    );
    expect(
      clip!.top,
      closeTo(tabBounds.bottom, .01),
      reason: 'Ink and scrolling content share the tab-divider boundary.',
    );
    expect(t.getRect(tabs), tabBounds);
    expect(t.getRect(root), initialBounds);
    for (var other = 0; other < states.length; other++) {
      if (other != index) expect(states[other].position.pixels, before[other]);
    }
    // Lazy lists refine their maximum as the final variable-height tiles
    // are laid out. Reach the final extent rather than a stale estimate.
    for (var pass = 0; pass < 3 && state.position.extentAfter > 0; pass++) {
      final bottom = state.position.animateTo(
        state.position.maxScrollExtent,
        duration: const Duration(milliseconds: 160),
        curve: Curves.linear,
      );
      await t.pumpAndSettle();
      await bottom;
    }
    expect(state.position.extentAfter, 0);
    expect(t.takeException(), isNull);
    state.position.jumpTo(0);
    await t.pumpAndSettle();
    expect(state.position.extentBefore, 0);
  }
}

void main() {
  setUpAll(loadWorkoutVisualFonts);
  for (final unfolded in [false, true]) {
    testWidgets(
      'Workout scroll viewports meet the tabs during drags unfolded=$unfolded',
      (t) async {
        final f = integration.IntegrationFixture();
        await mount(
          t,
          f,
          unfolded ? native.rightRegions : native.outerPortraitRegions,
        );
        await integration.destination(t, 1);
        final screen = t.widget<WorkoutsScreen>(find.byType(WorkoutsScreen));
        final account = screen.user.accountId!;
        // These snapshots are held only in the test's in-memory repository.
        for (var i = 0; i < 8; i++) {
          await screen.schedule!.customPlans!.save(
            sample(name: 'Scroll plan $i'),
          );
        }
        await t.pumpAndSettle();
        for (final (label, view, unfoldedKey) in [
          ('Workout', WorkoutView.myPlan, 'duo-workout-my-plan'),
          ('Recommended', WorkoutView.moreWorkouts, 'duo-workout-discover'),
        ]) {
          await t.tap(find.widgetWithText(Tab, label));
          await t.pumpAndSettle();
          await checkScrolling(
            t,
            find.byKey(
              unfolded
                  ? ValueKey(unfoldedKey)
                  : PageStorageKey(('workout-scroll', account, view)),
            ),
            columns: unfolded ? 2 : 1,
          );
        }
        await t.tap(find.widgetWithText(Tab, 'My Plans'));
        await t.pumpAndSettle();
        final plans = find.byType(CustomWorkoutsWorkspace);
        if (unfolded) {
          await t.tap(
            find.descendant(
              of: plans,
              matching: find.byKey(const ValueKey('workout-expand-all')),
            ),
          );
          await t.pumpAndSettle();
        }
        await checkScrolling(
          t,
          plans,
          columns: unfolded ? 2 : 1,
          requireScrollableContent: true,
        );
        expect(f.api.completionCalls, 0);
        expect(f.api.recordedDays, isEmpty);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );
  }

  testWidgets(
    'Unfolded Meals My Plans scroll viewports meet the fixed tabs during drags',
    (t) async {
      final f = integration.IntegrationFixture();
      for (var i = 0; i < 8; i++) {
        await f.nutrition.createPlan('Scroll meal plan $i');
      }
      await mount(t, f, native.rightRegions);
      await integration.destination(t, 2);
      await t.tap(find.widgetWithText(Tab, 'My Plans'));
      await t.pumpAndSettle();
      final workspace = find.byType(NutritionWorkspace);
      final controller = t.widget<NutritionWorkspace>(workspace).controller;
      final day = controller.date;
      final active = controller.activeMealPlanId;
      await checkScrolling(
        t,
        find.byKey(const ValueKey('duo-meal-plans')),
        columns: 2,
        requireScrollableContent: true,
      );
      expect(find.byType(MealPlanEditor), findsOneWidget);
      expect(controller.date, day);
      expect(controller.activeMealPlanId, active);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );
}

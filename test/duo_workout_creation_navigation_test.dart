import 'dart:async';

import 'package:digigym/models/custom_workout_plan.dart';
import 'package:digigym/screens/custom_workouts_workspace.dart';
import 'package:digigym/screens/workouts_screen.dart';
import 'package:digigym/services/local_workout_plans.dart';
import 'package:digigym/widgets/plan_weekday_selector.dart';
import 'package:digigym/widgets/workout_glass_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_3_integration_test.dart' as integration;
import 'duo_32_refinements_test.dart' show mount, key;
import 'duo_39_refinements_test.dart' show tap;
import 'duo_home_layout_test.dart' as native;
import 'duo_workout_posture_navigation_test.dart'
    show unfoldWithoutBackAnimation, animatedBack;
import 'local_workout_plans_test.dart' show sample;
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

final editor = find.byType(CustomWorkoutPlanEditor);
final vertical = find.byWidgetPredicate(
  (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
);

Future<void> editorTap(WidgetTester t, String name) async {
  final target = key(name);
  if (target.evaluate().isEmpty) {
    final inside = find.descendant(of: editor, matching: vertical);
    final scroll = inside.evaluate().isNotEmpty
        ? inside.first
        : find.ancestor(of: editor, matching: vertical).first;
    await t.scrollUntilVisible(target, 180, scrollable: scroll);
  }
  await tap(t, target);
}

Future<LocalWorkoutPlans> start(
  WidgetTester t,
  integration.IntegrationFixture f, {
  bool folded = false,
  ThemeMode mode = ThemeMode.dark,
}) async {
  await mount(
    t,
    f,
    folded ? native.outerPortraitRegions : native.rightRegions,
    mode: mode,
  );
  await integration.destination(t, 1);
  await tap(t, find.widgetWithText(Tab, 'My Plans'));
  return t
      .widget<WorkoutsScreen>(find.byType(WorkoutsScreen))
      .schedule!
      .customPlans!;
}

void expectDraft(WidgetTester t, State editorState, String exerciseName) {
  expect(t.state(editor), same(editorState));
  expect(
    t.widget<TextFormField>(key('custom-workout-name')).controller!.text,
    'Duo draft',
  );
  expect(
    t.widget<PlanWeekdaySelector>(find.byType(PlanWeekdaySelector)).selected,
    3,
  );
  expect(t.widget<SwitchListTile>(key('custom-rest-day')).value, isFalse);
  expect(find.text(exerciseName), findsOneWidget);
  expect(
    t.state<CustomWorkoutPlanEditorState>(editor).hasUnsavedChanges,
    isTrue,
  );
}

void main() {
  setUpAll(loadWorkoutVisualFonts);

  testWidgets(
    'Create Plan uses the existing right card and independent scroll, then Cancel restores the selected plan',
    (t) async {
      final f = integration.IntegrationFixture();
      final store = await start(t, f, mode: ThemeMode.light);
      final plan = sample();
      await store.save(plan);
      await store.usePlan(plan.id);
      await t.pumpAndSettle();
      await tap(t, key('custom-plan-${plan.id}'));
      final left = find.byKey(const PageStorageKey('custom-workouts-list'));
      t
          .state<ScrollableState>(
            find.descendant(of: left, matching: vertical).first,
          )
          .position
          .jumpTo(0);
      await t.pumpAndSettle();
      final leftBounds = t.getRect(left);
      final buttonBounds = t.getRect(key('create-custom-workout'));
      final detail = key('custom-plan-detail-${plan.id}');
      final detailBounds = t.getRect(detail);
      final card = t.widget<WorkoutGlassCard>(detail);
      await tap(t, key('create-custom-workout'));
      expect(t.widget<CustomWorkoutPlanEditor>(editor).embedded, isTrue);
      expect(find.text('Create Workout Plan'), findsOneWidget);
      expect(Navigator.of(t.element(editor)).canPop(), isFalse);
      final panel = key('inline-workout-editor');
      final panelBounds = t.getRect(panel);
      expect(panelBounds.left, detailBounds.left);
      expect(panelBounds.top, detailBounds.top);
      expect(panelBounds.width, detailBounds.width);
      expect(t.widget<WorkoutGlassCard>(panel).padding, card.padding);
      expect(t.widget<WorkoutGlassCard>(panel).margin, card.margin);
      expect(
        find.descendant(of: panel, matching: find.byType(WorkoutGlassCard)),
        findsNothing,
      );
      expect(t.getRect(left), leftBounds);
      expect(t.getRect(key('create-custom-workout')), buttonBounds);
      expect(
        t
            .widget<TextField>(
              find.descendant(
                of: key('custom-workout-name'),
                matching: find.byType(TextField),
              ),
            )
            .maxLength,
        100,
      );
      final days = find.descendant(
        of: find.byType(PlanWeekdaySelector),
        matching: find.byType(ChoiceChip),
      );
      expect(days, findsNWidgets(7));
      for (var i = 0; i < 7; i++) {
        final rect = t.getRect(days.at(i));
        expect(rect.left, greaterThanOrEqualTo(panelBounds.left));
        expect(rect.right, lessThanOrEqualTo(panelBounds.right));
        expect(rect.top, t.getRect(days.first).top);
      }
      final state = t.state(editor);
      await tap(t, key('create-custom-workout'));
      expect(t.state(editor), same(state));
      final rightScroll = find.ancestor(of: panel, matching: vertical).first;
      final leftScroll = t.state<ScrollableState>(
        find.descendant(of: left, matching: vertical).first,
      );
      final leftOffset = leftScroll.position.pixels;
      await t.scrollUntilVisible(
        key('cancel-custom-workout'),
        180,
        scrollable: rightScroll,
      );
      await t.pumpAndSettle();
      expect(
        t.state<ScrollableState>(rightScroll).position.pixels,
        greaterThan(0),
      );
      expect(leftScroll.position.pixels, leftOffset);
      expect(t.getRect(key('create-custom-workout')), buttonBounds);
      await editorTap(t, 'cancel-custom-workout');
      expect(editor, findsNothing);
      expect(key('custom-plan-detail-${plan.id}'), findsOneWidget);
      expect(t.getRect(left), leftBounds);
      expect(t.getRect(key('create-custom-workout')), buttonBounds);
      expect(store.activePlanId, plan.id);
      expect(store.plans, hasLength(1));
      await tap(t, key('edit-custom-workout'));
      await t.enterText(key('custom-workout-name'), 'Unsaved existing edit');
      await tap(t, key('create-custom-workout'));
      await tap(t, find.text('Keep Editing'));
      expect(
        t.widget<TextFormField>(key('custom-workout-name')).controller!.text,
        'Unsaved existing edit',
      );
      await tap(t, key('create-custom-workout'));
      await tap(t, find.text('Discard'));
      expect(find.text('Create Workout Plan'), findsOneWidget);
      expect(
        t.widget<TextFormField>(key('custom-workout-name')).controller!.text,
        isEmpty,
      );
      await mount(t, f, native.outerPortraitRegions, mode: ThemeMode.light);
      await animatedBack(t, ModalRoute.of(t.element(editor))!);
      expect(store.plans.single.name, plan.name);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );

  for (final folded in [false, true]) {
    testWidgets(
      'one creation draft survives both posture directions and saves once folded=$folded',
      (t) async {
        final f = integration.IntegrationFixture();
        final store = await start(t, f, folded: folded);
        await tap(t, key('create-custom-workout'));
        expect(t.widget<CustomWorkoutPlanEditor>(editor).embedded, !folded);
        if (folded) {
          expect(
            ModalRoute.of(t.element(editor))!.transitionDuration,
            greaterThan(Duration.zero),
          );
        }
        await t.enterText(key('custom-workout-name'), 'Duo draft');
        await editorTap(t, 'custom-day-3');
        await editorTap(t, 'add-custom-exercise');
        final exerciseName = CustomWorkoutExercise.catalog(
          f.api.restoredProfile!,
        ).first.name;
        await t.enterText(key('custom-exercise-sets'), '4');
        await t.enterText(key('custom-exercise-amount'), '11');
        await tap(t, key('confirm-custom-exercise'));
        await t.pump(const Duration(milliseconds: 350));
        await t.pumpAndSettle();
        final state = t.state(editor);
        expectDraft(t, state, exerciseName);
        if (folded) {
          await unfoldWithoutBackAnimation(
            t,
            ModalRoute.of(t.element(editor))!,
            () => mount(t, f, native.rightRegions),
          );
          expectDraft(t, state, exerciseName);
        }
        for (var round = 0; round < 2; round++) {
          await mount(t, f, native.outerPortraitRegions);
          expect(t.widget<CustomWorkoutPlanEditor>(editor).embedded, isFalse);
          expect(
            ModalRoute.of(t.element(editor))!.transitionDuration,
            Duration.zero,
          );
          expectDraft(t, state, exerciseName);
          await unfoldWithoutBackAnimation(
            t,
            ModalRoute.of(t.element(editor))!,
            () => mount(t, f, native.rightRegions),
          );
          expect(t.widget<CustomWorkoutPlanEditor>(editor).embedded, isTrue);
          expectDraft(t, state, exerciseName);
          expect(editor, findsOneWidget);
        }
        await editorTap(t, 'custom-day-4');
        expect(t.widget<SwitchListTile>(key('custom-rest-day')).value, isTrue);
        await editorTap(t, 'custom-day-3');
        await t.ensureVisible(key('save-custom-workout'));
        await t.pumpAndSettle();
        final gate = Completer<void>();
        f.customWorkoutStore.writeWait = gate.future;
        final writes = f.customWorkoutStore.writes;
        final save = t
            .widget<FilledButton>(key('save-custom-workout'))
            .onPressed!;
        save();
        save();
        await t.pump();
        expect(f.customWorkoutStore.writes, writes + 1);
        gate.complete();
        await t.pumpAndSettle();
        expect(editor, findsNothing);
        final saved = store.plans.single;
        expect(saved.name, 'Duo draft');
        expect(saved.days[3].rest, isFalse);
        expect(saved.days[3].exercises.single.exercise.name, exerciseName);
        expect(saved.days[3].exercises.single.exercise.setCount, 4);
        expect(saved.days[4].rest, isTrue);
        expect(store.activePlanId, isNull);
        expect(key('custom-plan-detail-${saved.id}'), findsOneWidget);
        expect(
          Navigator.of(t.element(find.byType(WorkoutsScreen))).canPop(),
          isFalse,
        );
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );
  }

  for (final folded in [false, true]) {
    testWidgets(
      'exercise popup remains on top while the same editor changes presentation folded=$folded',
      (t) async {
        final f = integration.IntegrationFixture();
        final store = await start(t, f, folded: folded);
        await tap(t, key('create-custom-workout'));
        await t.enterText(key('custom-workout-name'), 'Popup draft');
        final state = t.state(editor);
        await editorTap(t, 'add-custom-exercise');
        await t.enterText(key('custom-exercise-sets'), '5');
        await mount(t, f, native.outerPortraitRegions);
        expect(key('custom-exercise-sets'), findsOneWidget);
        expect(
          t.widget<TextFormField>(key('custom-exercise-sets')).controller!.text,
          '5',
        );
        expect(t.state(editor), same(state));
        if (folded) {
          await mount(t, f, native.rightRegions);
          expect(
            t
                .widget<TextFormField>(key('custom-exercise-sets'))
                .controller!
                .text,
            '5',
          );
          expect(t.state(editor), same(state));
          await tap(t, find.widgetWithText(TextButton, 'Cancel').last);
          await t.pump(const Duration(milliseconds: 350));
          await t.pumpAndSettle();
        } else {
          await tap(t, find.widgetWithText(TextButton, 'Cancel').last);
          await t.pump(const Duration(milliseconds: 350));
          await t.pumpAndSettle();
          expect(t.widget<CustomWorkoutPlanEditor>(editor).embedded, isFalse);
          expect(t.state(editor), same(state));
          await unfoldWithoutBackAnimation(
            t,
            ModalRoute.of(t.element(editor))!,
            () => mount(t, f, native.rightRegions),
          );
        }
        await editorTap(t, 'cancel-custom-workout');
        await tap(t, find.text('Keep Editing'));
        expect(t.state(editor), same(state));
        await editorTap(t, 'cancel-custom-workout');
        await tap(t, find.text('Discard'));
        expect(editor, findsNothing);
        expect(store.plans, isEmpty);
        expect(store.activePlanId, isNull);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );
  }

  testWidgets('a tall keyboard is not treated as folding the native display', (
    t,
  ) async {
    final f = integration.IntegrationFixture();
    await start(t, f);
    await tap(t, key('create-custom-workout'));
    await t.enterText(key('custom-workout-name'), 'Keyboard draft');
    final state = t.state(editor);
    final before = t.getRect(key('inline-workout-editor'));
    addTearDown(t.view.resetViewInsets);
    t.view.viewInsets = const FakeViewPadding(bottom: 320);
    await t.pumpAndSettle();
    expect(t.state(editor), same(state));
    expect(t.widget<CustomWorkoutPlanEditor>(editor).embedded, isTrue);
    expect(Navigator.of(t.element(editor)).canPop(), isFalse);
    t.view.resetViewInsets();
    await t.pumpAndSettle();
    expect(t.state(editor), same(state));
    expect(
      t.widget<TextFormField>(key('custom-workout-name')).controller!.text,
      'Keyboard draft',
    );
    expect(t.getRect(key('inline-workout-editor')).left, before.left);
    expect(t.getRect(key('inline-workout-editor')).width, before.width);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('folded Create Plan keeps normal Back and Cancel navigation', (
    t,
  ) async {
    final f = integration.IntegrationFixture();
    final store = await start(t, f, folded: true);
    await tap(t, key('create-custom-workout'));
    await animatedBack(t, ModalRoute.of(t.element(editor))!);
    expect(editor, findsNothing);
    await tap(t, key('create-custom-workout'));
    await editorTap(t, 'cancel-custom-workout');
    expect(editor, findsNothing);
    expect(store.plans, isEmpty);
    await tap(t, key('create-custom-workout'));
    await t.enterText(key('custom-workout-name'), 'Folded save');
    await editorTap(t, 'save-custom-workout');
    expect(editor, findsNothing);
    expect(store.plans.single.name, 'Folded save');
    expect(store.activePlanId, isNull);
    await mount(t, f, native.rightRegions);
    expect(key('custom-plan-detail-${store.plans.single.id}'), findsOneWidget);
    expect(
      Navigator.of(t.element(find.byType(WorkoutsScreen))).canPop(),
      isFalse,
    );
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets('standard phone keeps fullscreen creation $platform', (
      t,
    ) async {
      final f = integration.IntegrationFixture();
      await integration.mount(t, f, const Size(426, 952), platform: platform);
      await integration.destination(t, 1);
      await tap(t, find.widgetWithText(Tab, 'My Plans'));
      await tap(t, key('create-custom-workout'));
      expect(t.widget<CustomWorkoutPlanEditor>(editor).embedded, isFalse);
      await integration.mount(
        t,
        f,
        native.rightRegions.size,
        platform: platform,
      );
      expect(t.widget<CustomWorkoutPlanEditor>(editor).embedded, isFalse);
      await animatedBack(t, ModalRoute.of(t.element(editor))!);
      expect(editor, findsNothing);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    });
  }
}

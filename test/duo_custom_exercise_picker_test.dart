import 'dart:convert';

import 'package:digigym/data/custom_workout_catalog.dart';
import 'package:digigym/data/workout_exercise_picker_info.dart';
import 'package:digigym/models/custom_workout_plan.dart';
import 'package:digigym/screens/custom_workouts_workspace.dart';
import 'package:digigym/services/local_workout_plans.dart';
import 'package:digigym/theme/digigym_dashboard_theme.dart';
import 'package:digigym/widgets/digigym_dialog.dart';
import 'package:digigym/widgets/dashboard_glass_card.dart';
import 'package:digigym/widgets/duo_layout.dart';
import 'package:digigym/widgets/workout_glass_card.dart';
import 'package:digigym/widgets/workout_metric_chips.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'custom_workout_catalog_test.dart' show user;
import 'duo_home_layout_test.dart' as native;
import 'local_workout_plans_test.dart' show sample;
import 'support/memory_schedule_storage.dart';
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

Finder k(String value) => find.byKey(ValueKey(value));
String input(WidgetTester t, String name) =>
    t.widget<TextFormField>(k('custom-exercise-$name')).controller!.text;
String idFor(String name) => CustomWorkoutExercise.catalogKey(
  customWorkoutCatalog.singleWhere((e) => e.name == name),
);
Finder option(String name) => k('custom-exercise-option-${idFor(name)}');
Finder verticalIn(Finder parent) => find
    .descendant(
      of: parent,
      matching: find.byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
      ),
    )
    .first;
Future<void> tap(WidgetTester t, Finder target, {Finder? within}) async {
  final scroll = verticalIn(
    within ??
        (find.byType(DigiGymDialog).evaluate().isNotEmpty
            ? find.byType(DigiGymDialog)
            : find.byType(CustomWorkoutPlanEditor)),
  );
  await t
      .state<ScrollableState>(scroll)
      .position
      .ensureVisible(t.renderObject(target));
  await t.pumpAndSettle();
  expect(target.hitTestable(), findsOneWidget);
  await t.tap(target);
  await t.pumpAndSettle();
}

Future<({LocalWorkoutPlans store, MemoryScheduleStorage storage})> host(
  WidgetTester t, {
  bool wide = false,
  bool dark = false,
  double keyboard = 0,
  bool editSaved = false,
  TargetPlatform platform = TargetPlatform.iOS,
  DuoNavigationRegions? regionsOverride,
}) async {
  final storage = MemoryScheduleStorage();
  final store = LocalWorkoutPlans(
    accountId: 'chooser-account',
    storage: storage,
  );
  await store.initialize();
  final existing = sample();
  await store.save(existing);
  await store.usePlan(existing.id);
  final regions =
      regionsOverride ??
      (wide ? native.rightRegions : native.outerPortraitRegions);
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = regions.size;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  addTearDown(() async {
    await t.pumpWidget(const SizedBox());
    store.dispose();
  });
  await t.pumpWidget(
    MaterialApp(
      theme: dark
          ? ThemeData.dark().copyWith(platform: platform)
          : ThemeData(platform: platform),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          padding: regions.safeArea,
          viewPadding: regions.safeArea,
          viewInsets: EdgeInsets.only(bottom: keyboard),
        ),
        child: DuoLayout(
          pose: regions.pose,
          navigationRegions: regions,
          expandedLandscape: wide,
          sideNavigation: wide,
          child: child!,
        ),
      ),
      home: CustomWorkoutPlanEditor(
        store: store,
        user: user(),
        plan: editSaved ? existing : null,
        onSaved: (_) {},
      ),
    ),
  );
  await t.pumpAndSettle();
  return (store: store, storage: storage);
}

Future<void> choose(WidgetTester t, String name) async {
  await tap(t, k('custom-exercise-choice'));
  await t.enterText(k('custom-exercise-search'), name);
  await t.pumpAndSettle();
  if (k('custom-exercise-option-instructions-${idFor(name)}')
      .evaluate()
      .isEmpty) {
    await tap(t, k('custom-exercise-option-expand-${idFor(name)}'));
  }
  await tap(t, k('custom-exercise-select-${idFor(name)}'));
  expect(find.byType(Dialog), findsOneWidget);
  expect(k('custom-exercise-chooser'), findsNothing);
}

void main() {
  setUpAll(loadWorkoutVisualFonts);
  test('display metadata covers the unchanged 64 identities and never guesses unknown entries', () {
    expect(customWorkoutCatalog, hasLength(64));
    for (final exercise in customWorkoutCatalog) {
      final info = workoutExercisePickerInfo(exercise.name);
      expect(info, isNotNull, reason: exercise.name);
      expect(info!.category, isNotEmpty);
      expect(info.equipment, isNotEmpty);
    }
    expect(
      workoutExercisePickerInfo('Pull-Up')!.equipment,
      'Fixed pull-up bar',
    );
    expect(workoutExercisePickerInfo('Hip Thrust')!.equipment, 'Stable bench');
    expect(workoutExercisePickerInfo('Unknown saved movement'), isNull);
  });

  for (final wide in [false, true]) {
    for (final dark in [false, true]) {
      testWidgets(
        'Duo chooser preserves drafts, validates, expands and edits without storage writes wide=$wide dark=$dark',
        (t) async {
          final h = await host(t, wide: wide, dark: dark, keyboard: 180);
          final before = Map<String, String>.of(h.storage.values);
          final writes = h.storage.writes;
          await tap(t, k('add-custom-exercise'));
          await t.enterText(k('custom-exercise-sets'), '5');
          await t.enterText(k('custom-exercise-amount'), '7');
          await tap(t, k('custom-exercise-choice'));
          expect(find.byType(Dialog), findsOneWidget);
          expect(k('custom-exercise-chooser'), findsOneWidget);
          await tap(t, k('custom-exercise-expand-all'));
          expect(find.text('Collapse All'), findsOneWidget);
          expect(find.text('How to perform'), findsNWidgets(64));
          final lastSelect = k('custom-exercise-select-${idFor('Wall Sit')}');
          final chooserScroll = verticalIn(find.byType(DigiGymDialog));
          await t
              .state<ScrollableState>(chooserScroll)
              .position
              .ensureVisible(t.renderObject(lastSelect));
          await t.pumpAndSettle();
          expect(lastSelect.hitTestable(), findsOneWidget);
          expect(
            t.getRect(lastSelect).bottom,
            lessThanOrEqualTo(t.getRect(chooserScroll).bottom + .01),
          );
          final surface = find
              .descendant(
                of: find.byType(DigiGymDialog),
                matching: find.byType(DashboardGlassCard),
              )
              .first;
          final region = wide
              ? native.rightRegions
              : native.outerPortraitRegions;
          expect(
            t.getRect(surface).right,
            lessThanOrEqualTo(region.size.width - region.safeArea.right),
          );
          expect(
            t.getRect(surface).bottom,
            lessThanOrEqualTo(
              region.size.height - 180 - region.safeArea.bottom,
            ),
          );

          await tap(t, k('custom-exercise-expand-all'));
          expect(find.text('How to perform'), findsNothing);
          await t.enterText(k('custom-exercise-search'), 'not a movement');
          await t.pumpAndSettle();
          expect(find.text('No exercises match your search.'), findsOneWidget);
          await tap(t, k('custom-exercise-back'));
          expect(input(t, 'sets'), '5');
          expect(input(t, 'amount'), '7');
          await choose(t, 'Dumbbell Bench Press');
          expect(input(t, 'sets'), '5');
          expect(input(t, 'amount'), '7');
          await choose(t, 'Wall Sit');
          expect(input(t, 'sets'), '5');
          expect(input(t, 'amount'), '30');
          expect(find.text('Seconds per set'), findsOneWidget);
          await t.enterText(k('custom-exercise-amount'), '45');
          await choose(t, 'Dumbbell Bench Press');
          expect(input(t, 'amount'), '7');
          await choose(t, 'Wall Sit');
          expect(input(t, 'amount'), '45');
          await choose(t, 'Dumbbell Bench Press');
          await t.enterText(k('custom-exercise-sets'), '0');
          await tap(t, k('confirm-custom-exercise'));
          expect(
            find.text('Enter a whole number from 1 to 20.'),
            findsOneWidget,
          );
          await t.enterText(k('custom-exercise-sets'), '5');
          await tap(t, k('confirm-custom-exercise'));
          await t.pump(const Duration(milliseconds: 350));
          await t.pumpAndSettle();
          expect(find.byType(Dialog), findsNothing);
          final card = find.byWidgetPredicate(
            (w) =>
                w is WorkoutGlassCard &&
                w.key is ValueKey<String> &&
                (w.key! as ValueKey<String>).value.startsWith(
                  'custom-exercise-row-',
                ),
          );
          expect(card, findsOneWidget);
          final title = find.descendant(
            of: card,
            matching: find.text('Dumbbell Bench Press'),
          );
          final text = t.widget<Text>(title);
          expect(text.style!.fontFamily, DigiGymDashboardTheme.textFont);
          expect(text.style!.fontWeight, FontWeight.w600);
          expect(
            text.style!.fontSize,
            Theme.of(t.element(title)).textTheme.titleMedium!.fontSize,
          );
          final exercise = t
              .widget<WorkoutMetricChips>(
                find.descendant(
                  of: card,
                  matching: find.byType(WorkoutMetricChips),
                ),
              )
              .exercise;
          expect(exercise.setCount, 5);
          expect(exercise.repetitions, 7);
          final expand = find.byTooltip('Expand Dumbbell Bench Press');
          await tap(t, expand);
          expect(find.text(exercise.description), findsOneWidget);
          expect(find.byType(Dialog), findsNothing);
          await tap(t, find.byTooltip('Collapse Dumbbell Bench Press'));
          expect(find.text(exercise.description), findsNothing);
          await tap(t, title);
          expect(input(t, 'sets'), '5');
          expect(input(t, 'amount'), '7');
          await t.enterText(k('custom-exercise-amount'), '8');
          await tap(t, k('confirm-custom-exercise'));
          await t.pump(const Duration(milliseconds: 350));
          await t.pumpAndSettle();
          expect(card, findsOneWidget);
          expect(
            t
                .widget<WorkoutMetricChips>(
                  find.descendant(
                    of: card,
                    matching: find.byType(WorkoutMetricChips),
                  ),
                )
                .exercise
                .repetitions,
            8,
          );
          await tap(t, find.byTooltip('Remove Dumbbell Bench Press'));
          expect(card, findsNothing);
          expect(find.byType(Dialog), findsNothing);
          expect(h.storage.values, before);
          expect(h.storage.writes, writes);
          expect(t.widget<SwitchListTile>(k('custom-rest-day')).value, isTrue);
          expect(t.takeException(), isNull);
        },
      );
    }
  }

  testWidgets(
    'chooser cancellation leaves saved plans untouched and Done uses the existing save path',
    (t) async {
      final h = await host(t, wide: true);
      final old = h.store.plans.single.toJson();
      final active = h.store.activePlanId;
      final before = Map<String, String>.of(h.storage.values);
      await t.enterText(k('custom-workout-name'), 'New chooser plan');
      await tap(t, k('add-custom-exercise'));
      await tap(t, k('custom-exercise-choice'));
      await tap(
        t,
        find.descendant(
          of: find.byType(DigiGymDialog),
          matching: find.text('Cancel'),
        ),
      );
      await t.pump(const Duration(milliseconds: 350));
      await t.pumpAndSettle();
      expect(h.storage.values, before);
      expect(find.byType(Dialog), findsNothing);
      await tap(t, k('add-custom-exercise'));
      await choose(t, 'Dead Bug');
      await t.enterText(k('custom-exercise-sets'), '2');
      await t.enterText(k('custom-exercise-amount'), '9');
      await tap(t, k('confirm-custom-exercise'));
      await t.pump(const Duration(milliseconds: 350));
      await t.pumpAndSettle();
      await tap(t, k('save-custom-workout'));
      expect(h.store.plans, hasLength(2));
      expect(h.store.plans.first.toJson(), old);
      expect(h.store.activePlanId, active);
      final entry = h.store.plans.last.days.first.exercises.single;
      expect(entry.catalogId, idFor('Dead Bug'));
      expect(entry.exercise.setCount, 2);
      expect(entry.exercise.repetitions, 9);
      expect(entry.exercise.eachSide, isTrue);
      expect(
        (jsonDecode(h.storage.values[h.store.storageKey]!)['plans'] as List),
        hasLength(2),
      );
      expect(t.takeException(), isNull);
    },
  );

  for (final wide in [false, true]) {
    testWidgets(
      'saved Duo editor reuses the approved chooser and expandable cards without writing plans wide=$wide',
      (t) async {
        final h = await host(t, editSaved: true, wide: wide, dark: wide);
        final saved = h.store.plans.single;
        final row = saved.days.first.exercises.single;
        final before = Map<String, String>.of(h.storage.values);
        final writes = h.storage.writes;
        final title = t.widget<Text>(k('custom-exercise-title-${row.id}'));
        expect(title.style!.fontFamily, DigiGymDashboardTheme.textFont);
        expect(title.style!.fontWeight, FontWeight.w600);
        await tap(t, k('custom-exercise-expand-${row.id}'));
        expect(k('custom-exercise-instructions-${row.id}'), findsOneWidget);
        await tap(t, k('add-custom-exercise'));
        expect(find.byType(DropdownButtonFormField<String>), findsNothing);
        await t.enterText(k('custom-exercise-sets'), '5');
        await t.enterText(k('custom-exercise-amount'), '11');
        await tap(t, k('custom-exercise-choice'));
        expect(k('custom-exercise-chooser'), findsOneWidget);
        expect(find.byType(Dialog), findsOneWidget);
        await tap(t, k('custom-exercise-expand-all'));
        expect(
          find.descendant(
            of: find.byType(DigiGymDialog),
            matching: find.text('How to perform'),
          ),
          findsNWidgets(64),
        );
        await t.enterText(k('custom-exercise-search'), 'Dumbbell Bench Press');
        await t.pumpAndSettle();
        expect(option('Dumbbell Bench Press'), findsOneWidget);
        await tap(
          t,
          k('custom-exercise-select-${idFor('Dumbbell Bench Press')}'),
        );
        expect(find.byType(Dialog), findsOneWidget);
        expect(k('custom-exercise-chooser'), findsNothing);
        expect(input(t, 'sets'), '5');
        expect(input(t, 'amount'), '11');
        await tap(
          t,
          find.descendant(
            of: find.byType(DigiGymDialog),
            matching: find.text('Cancel'),
          ),
        );
        await t.pump(const Duration(milliseconds: 350));
        await t.pumpAndSettle();
        expect(h.storage.values, before);
        expect(h.storage.writes, writes);
        expect(h.store.activePlanId, saved.id);
        expect(h.store.plans.single.toJson(), saved.toJson());
        // Editing a saved row also retains its prescription and row identity.
        await tap(t, k('custom-exercise-title-${row.id}'));
        expect(input(t, 'sets'), '${row.exercise.setCount}');
        expect(input(t, 'amount'), '${row.exercise.repetitions}');
        await tap(t, k('custom-exercise-choice'));
        await t.enterText(k('custom-exercise-search'), row.exercise.name);
        await t.pumpAndSettle();
        await tap(t, k('custom-exercise-back'));
        expect(input(t, 'sets'), '${row.exercise.setCount}');
        expect(input(t, 'amount'), '${row.exercise.repetitions}');
        await tap(t, k('confirm-custom-exercise'));
        await t.pump(const Duration(milliseconds: 350));
        await t.pumpAndSettle();
        expect(k('custom-exercise-row-${row.id}'), findsOneWidget);
        expect(h.storage.values, before);
        expect(h.storage.writes, writes);
        expect(h.store.plans.single.toJson(), saved.toJson());
        expect(t.takeException(), isNull);
      },
    );
  }
}

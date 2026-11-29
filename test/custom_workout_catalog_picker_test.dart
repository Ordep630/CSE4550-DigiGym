import 'package:digigym/models/custom_workout_plan.dart';
import 'package:digigym/screens/custom_workouts_workspace.dart';
import 'package:digigym/services/local_workout_plans.dart';
import 'package:digigym/widgets/duo_layout.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'custom_workout_catalog_test.dart' show user, additions, legacyIds;
import 'duo_home_layout_test.dart' as native;
import 'support/memory_schedule_storage.dart';
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

Finder k(String value) => find.byKey(ValueKey(value));

void main() {
  setUpAll(loadWorkoutVisualFonts);
  for (final layout in ['folded', 'unfolded', 'android']) {
    testWidgets(
      'existing Create Plan picker offers all 64 exercises and selects a new timed entry $layout',
      (t) async {
        final android = layout == 'android';
        final wide = layout == 'unfolded';
        final regions = wide
            ? native.rightRegions
            : native.outerPortraitRegions;
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = regions.size;
        addTearDown(t.view.resetPhysicalSize);
        addTearDown(t.view.resetDevicePixelRatio);
        final storage = MemoryScheduleStorage();
        final store = LocalWorkoutPlans(
          accountId: 'picker-$layout',
          storage: storage,
        );
        await store.initialize();
        addTearDown(() async {
          await t.pumpWidget(const SizedBox());
          store.dispose();
        });
        await t.pumpWidget(
          MaterialApp(
            theme: ThemeData(
              platform: android ? TargetPlatform.android : TargetPlatform.iOS,
            ),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                padding: regions.safeArea,
                viewPadding: regions.safeArea,
              ),
              child: DuoLayout(
                pose: regions.pose,
                expandedLandscape: wide,
                sideNavigation: wide,
                navigationRegions: android ? null : regions,
                child: child!,
              ),
            ),
            home: CustomWorkoutPlanEditor(store: store, user: user(minutes: 0)),
          ),
        );
        await t.pumpAndSettle();
        final add = k('add-custom-exercise');
        await t.scrollUntilVisible(
          add,
          120,
          scrollable: find.byType(Scrollable).first,
        );
        await t.tap(add);
        await t.pumpAndSettle();
        final picker = k('custom-exercise-choice');
        if (android) {
          final field = t.widget<DropdownButton<String>>(
            find.descendant(
              of: picker,
              matching: find.byType(DropdownButton<String>),
            ),
          );
          expect(field.items, hasLength(64));
          expect(field.items!.map((e) => (e.child as Text).data).toSet(), {
            ...legacyIds.keys,
            ...additions,
          });
          expect(field.items!.map((e) => e.value).toSet(), hasLength(64));
          await t.tap(picker);
          await t.pumpAndSettle();
          final choice = find.text('Wall Sit');
          await t.scrollUntilVisible(
            choice,
            250,
            scrollable: find.byType(Scrollable).last,
          );
          await t.tap(choice);
          await t.pumpAndSettle();
        } else {
          await t.enterText(k('custom-exercise-sets'), '4');
          await t.tap(picker);
          await t.pumpAndSettle();
          expect(find.byType(DropdownButtonFormField<String>), findsNothing);
          final options = find.byWidgetPredicate(
            (w) =>
                w.key is ValueKey<String> &&
                (w.key! as ValueKey<String>).value.startsWith(
                  'custom-exercise-option-',
                ) &&
                !(w.key! as ValueKey<String>).value.startsWith(
                  'custom-exercise-option-expand-',
                ) &&
                !(w.key! as ValueKey<String>).value.startsWith(
                  'custom-exercise-option-instructions-',
                ),
          );
          expect(options, findsNWidgets(64));
          await t.enterText(k('custom-exercise-search'), 'Wall Sit');
          await t.pumpAndSettle();
          await t.ensureVisible(find.byTooltip('Expand Wall Sit'));
          await t.tap(find.byTooltip('Expand Wall Sit'));
          await t.pumpAndSettle();
          await t.ensureVisible(find.text('Select Exercise'));
          await t.tap(find.text('Select Exercise'));
          await t.pumpAndSettle();
        }
        expect(
          t.widget<TextFormField>(k('custom-exercise-sets')).controller!.text,
          android ? '2' : '4',
        );
        expect(
          t.widget<TextFormField>(k('custom-exercise-amount')).controller!.text,
          '30',
        );
        expect(find.text('Seconds per set'), findsOneWidget);
        await t.ensureVisible(k('confirm-custom-exercise'));
        await t.tap(k('confirm-custom-exercise'));
        await t.pumpAndSettle();
        await t.pump(const Duration(milliseconds: 350));
        await t.pumpAndSettle();
        expect(find.text('Wall Sit'), findsOneWidget);
        expect(
          t
              .state<CustomWorkoutPlanEditorState>(
                find.byType(CustomWorkoutPlanEditor),
              )
              .hasUnsavedChanges,
          isTrue,
        );
        expect(store.plans, isEmpty);
        expect(storage.values, isEmpty);
        expect(storage.writes, 0);
        expect(CustomWorkoutExercise.catalog(user()), hasLength(64));
        expect(t.takeException(), isNull);
      },
    );
  }
}

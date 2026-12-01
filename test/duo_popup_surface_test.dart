import 'package:digigym/models/grocery_amount.dart';
import 'package:digigym/screens/quick_food_log_dialog.dart';
import 'package:digigym/services/nutrition_controller.dart';
import 'package:digigym/theme/digigym_dashboard_theme.dart';
import 'package:digigym/theme/digigym_workout_theme.dart';
import 'package:digigym/widgets/dashboard_glass_card.dart';
import 'package:digigym/widgets/digigym_dialog.dart';
import 'package:digigym/widgets/duo_layout.dart';
import 'package:digigym/widgets/duo_popup_surface.dart';
import 'package:digigym/widgets/grocery_dialog.dart';
import 'package:digigym/widgets/grocery_unit_selector.dart';
import 'package:digigym/widgets/workout_streak_dialog.dart';
import 'package:digigym_backend_client/digigym_backend_client.dart'
    show CompletedWorkout;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_home_layout_test.dart' as native;
import 'support/memory_nutrition_source.dart';
import 'support/memory_schedule_storage.dart';
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

const probe = ValueKey('content-theme-probe');

// Compare the actual painted material, including its tint, edge and shadow.
Object materialOf(WidgetTester t, Finder card) {
  final glass = t.widget<DashboardGlassCard>(card);
  final surfaces = DigiGymSurfaces.of(t.element(card));
  return (
    glass.surfaceOpacity,
    glass.backdropSigma,
    glass.lightingOpacity,
    surfaces.glass,
    surfaces.glassLighting,
    surfaces.glassEdge,
    surfaces.glassShadow,
  );
}

Finder get popupGlass => find
    .descendant(
      of: find.byType(Dialog),
      matching: find.byType(DashboardGlassCard),
    )
    .first;

Future<BuildContext> host(
  WidgetTester t, {
  bool wide = false,
  bool dark = false,
  TargetPlatform platform = TargetPlatform.iOS,
  bool geometry = true,
}) async {
  final regions = wide ? native.rightRegions : native.outerPortraitRegions;
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = regions.size;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  final theme =
      (dark
              ? DigiGymDashboardTheme.dark(ThemeData.dark())
              : DigiGymDashboardTheme.light(ThemeData()))
          .copyWith(platform: platform);
  late BuildContext page;
  await t.pumpWidget(
    MaterialApp(
      theme: theme,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(padding: regions.safeArea, viewPadding: regions.safeArea),
        child: DuoLayout(
          pose: geometry ? regions.pose : null,
          navigationRegions: geometry ? regions : null,
          sideNavigation: wide,
          expandedLandscape: wide,
          child: child!,
        ),
      ),
      home: Scaffold(
        body: Builder(
          builder: (context) {
            page = context;
            return const DashboardGlassCard(child: Text('Regular page card'));
          },
        ),
      ),
    ),
  );
  await t.pumpAndSettle();
  return page;
}

Future<void> open(WidgetTester t, BuildContext page, Widget popup) async {
  showDialog<void>(context: page, builder: (_) => popup);
  await t.pumpAndSettle();
  expect(find.byType(Dialog), findsOneWidget);
}

Future<void> close(WidgetTester t) async {
  Navigator.of(t.element(find.byType(Dialog))).pop();
  await t.pumpAndSettle();
  expect(find.byType(Dialog), findsNothing);
  expect(t.takeException(), isNull);
}

void main() {
  setUpAll(loadWorkoutVisualFonts);
  for (final wide in [false, true]) {
    for (final dark in [false, true]) {
      testWidgets('Duo popup surfaces match Quick Log wide=$wide dark=$dark', (
        t,
      ) async {
        final page = await host(t, wide: wide, dark: dark);
        final pageMaterial = materialOf(t, find.byType(DashboardGlassCard));
        final source = MemoryNutritionSource();
        final data = NutritionController(
          source: source,
          accountId: source.ownerId!,
          mealPlanPreferenceStorage: MemoryScheduleStorage(),
        );
        addTearDown(data.dispose);
        await data.initialize();
        await open(t, page, QuickFoodLogDialog(controller: data));
        final reference = materialOf(t, popupGlass);
        // Quick Log retains its pre-existing material, not a new approximation.
        final expected = DigiGymDashboardTheme.bmiDialog(
          DigiGymDashboardTheme.content(Theme.of(page)),
        ).extension<DigiGymSurfaces>()!;
        expect(reference, (
          expected.bmiSurfaceOpacity,
          expected.bmiBackdropSigma,
          1.0,
          expected.glass,
          expected.glassLighting,
          expected.glassEdge,
          expected.glassShadow,
        ));
        await close(t);
        for (final confirmation in [false, true]) {
          var cancelled = false;
          final child = Column(
            children: [
              const Text('Content', key: probe),
              const DashboardGlassCard(child: Text('Nested card')),
              for (var i = 0; i < 20; i++) Text('Scrollable row $i'),
            ],
          );
          final actions = [
            TextButton(
              onPressed: () {
                cancelled = true;
                Navigator.of(t.element(find.byType(Dialog))).pop();
              },
              child: const Text('Cancel'),
            ),
          ];
          await open(
            t,
            page,
            confirmation
                ? DigiGymDialog.workoutConfirmation(
                    title: 'Confirm',
                    content: child,
                    actions: actions,
                  )
                : GroceryDialog(
                    title: 'Edit item',
                    content: child,
                    actions: actions,
                  ),
          );
          expect(materialOf(t, popupGlass), reference);
          final dialog = t.widget<Dialog>(find.byType(Dialog));
          expect(dialog.constraints, const BoxConstraints(maxWidth: 420));
          expect(dialog.insetPadding, const EdgeInsets.all(24));
          expect(
            t.widget<DashboardGlassCard>(popupGlass).padding,
            const EdgeInsets.all(20),
          );
          final original = confirmation
              ? DigiGymWorkoutTheme.confirmation(
                  DigiGymDashboardTheme.content(Theme.of(page)),
                )
              : DigiGymDashboardTheme.content(Theme.of(page));
          final childTheme = Theme.of(t.element(find.byKey(probe)));
          expect(childTheme.textTheme, original.textTheme);
          expect(
            childTheme.extension<DigiGymSurfaces>()!.glass,
            original.extension<DigiGymSurfaces>()!.glass,
          );
          final scroll = find.descendant(
            of: find.byType(Dialog),
            matching: find.byType(SingleChildScrollView),
          );
          await t.drag(scroll, const Offset(0, -2000));
          await t.pumpAndSettle();
          expect(find.text('Scrollable row 19').hitTestable(), findsOneWidget);
          expect(
            find.widgetWithText(TextButton, 'Cancel').hitTestable(),
            findsOneWidget,
          );
          await t.tap(find.widgetWithText(TextButton, 'Cancel'));
          await t.pumpAndSettle();
          expect(cancelled, isTrue);
          expect(find.byType(Dialog), findsNothing);
        }
        await open(
          t,
          page,
          const DigiGymDialog(
            title: 'Choose',
            content: GroceryUnitSelector(
              value: GroceryUnit.gram,
              onChanged: ignoreUnit,
            ),
            actions: [],
          ),
        );
        await t.tap(find.byType(GroceryUnitSelector));
        await t.pumpAndSettle();
        final unitGlass = find.byKey(
          const ValueKey('grocery-unit-picker-surface'),
        );
        expect(materialOf(t, unitGlass), reference);
        expect(
          t
              .widget<Dialog>(find.byKey(const ValueKey('grocery-unit-picker')))
              .constraints!
              .maxWidth,
          360,
        );
        await t.tap(find.byTooltip('Close unit picker'));
        await t.pumpAndSettle();
        await close(t);
        final streak = ValueNotifier<Future<int>?>(Future.value(0));
        final history = ValueNotifier<List<CompletedWorkout>>([]);
        addTearDown(streak.dispose);
        addTearDown(history.dispose);
        await open(
          t,
          page,
          WorkoutStreakDialog(
            streak: streak,
            history: history,
            isCurrentAccount: () => true,
            clock: () => DateTime(2026, 11, 29),
            retryStreak: () {},
            loadHistory: () async {},
          ),
        );
        expect(materialOf(t, popupGlass), reference);
        await close(t);
        expect(materialOf(t, find.byType(DashboardGlassCard)), pageMaterial);
        expect(source.writes, 0);
        expect(t.takeException(), isNull);
      });
    }
  }
  for (final dark in [false, true]) {
    for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
      testWidgets(
        'Non-Duo popup material unchanged platform=$platform dark=$dark',
        (t) async {
          final page = await host(
            t,
            dark: dark,
            wide: true,
            platform: platform,
            geometry: platform == TargetPlatform.android,
          );
          final original = DigiGymSurfaces.of(page);
          await open(
            t,
            page,
            const Dialog(
              child: DuoPopupSurface(
                surface: DashboardGlassCard(
                  surfaceOpacity: .8,
                  backdropSigma: 8,
                  lightingOpacity: .6,
                  padding: EdgeInsets.all(13),
                  cornerRadius: 12,
                  child: Text('Original', key: probe),
                ),
              ),
            ),
          );
          expect(materialOf(t, popupGlass), (
            .8,
            8.0,
            .6,
            original.glass,
            original.glassLighting,
            original.glassEdge,
            original.glassShadow,
          ));
          expect(
            t.widget<DashboardGlassCard>(popupGlass).padding,
            const EdgeInsets.all(13),
          );
          expect(t.widget<DashboardGlassCard>(popupGlass).cornerRadius, 12);
          await close(t);
          await open(
            t,
            page,
            const DigiGymDialog.workoutConfirmation(
              title: 'Original confirmation',
              content: Text('Details'),
              actions: [],
            ),
          );
          final confirmed = DigiGymWorkoutTheme.confirmation(
            DigiGymDashboardTheme.content(Theme.of(page)),
          ).extension<DigiGymSurfaces>()!;
          expect(materialOf(t, popupGlass), (
            1.0,
            DigiGymWorkoutTheme.confirmationBackdropSigma,
            DigiGymWorkoutTheme.confirmationLightingOpacity,
            confirmed.glass,
            confirmed.glassLighting,
            confirmed.glassEdge,
            confirmed.glassShadow,
          ));
          await close(t);
        },
      );
    }
  }
}

void ignoreUnit(GroceryUnit _) {}

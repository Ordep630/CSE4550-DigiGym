import 'package:digigym/models/nutrition.dart';
import 'package:digigym/screens/nutrition_workspace.dart';
import 'package:digigym/screens/profile_screen.dart';
import 'package:digigym/services/nutrition_goal_preferences.dart';
import 'package:digigym/theme/digigym_dashboard_theme.dart';
import 'package:digigym/theme/nutrition_macro_colors.dart';
import 'package:digigym/widgets/dashboard_glass_card.dart';
import 'package:digigym/widgets/dashboard_number.dart';
import 'package:digigym/widgets/daily_calorie_progress_card.dart';
import 'package:digigym/widgets/diary_macro_goal_cards.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'calorie_goal_integration_test.dart'
    show mount, openGoals, leaveGoals, tap;
import 'duo_3_integration_test.dart' as integration;
import 'support/memory_schedule_storage.dart';
import 'support/mock_secure_storage.dart';
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

Finder key(String id) => find.byKey(ValueKey(id));
Finder card(String id) => key('macro-$id-card');
double fraction(WidgetTester t, String id) =>
    t.widget<FractionallySizedBox>(key('macro-$id-fill')).widthFactor!;
String readout(WidgetTester t, String id) =>
    t.widget<Text>(key('macro-$id-value')).data!;

void expectCompactReadouts() {
  for (final indicator in ['unknown', 'incomplete', '+']) {
    expect(
      find.descendant(
        of: find.byType(DiaryMacroGoalCards),
        matching: find.textContaining(indicator),
      ),
      findsNothing,
    );
  }
}

void expectNoGoals(WidgetTester t) {
  for (final id in ['protein', 'carbs', 'fat']) {
    expect(
      t.widget<Semantics>(key('macro-$id-progress')).properties.label,
      contains('No goal set'),
    );
    expect(key('macro-$id-fill'), findsNothing);
    expect(key('macro-$id-goal'), findsNothing);
  }
}

void main() {
  setUpAll(loadWorkoutVisualFonts);
  setUp(mockSecureStorage);

  for (final wide in [false, true]) {
    for (final dark in [false, true]) {
      testWidgets(
        'Duo macro cards fit the nutrition column and retain glass colors wide=$wide dark=$dark',
        (t) async {
          addTearDown(t.view.resetPhysicalSize);
          addTearDown(t.view.resetDevicePixelRatio);
          final f = integration.IntegrationFixture();
          await f.seed();
          final store = MemoryScheduleStorage();
          final goals = NutritionGoalPreferences(
            accountId: f.api.restoredProfile!.accountId!,
            storage: store,
          );
          await goals.save(
            const NutritionGoalValues(
              proteinGrams: 100,
              carbohydrateGrams: 200,
              fatGrams: 10,
            ),
          );
          goals.dispose();
          await mount(t, f, store, wide: wide, dark: dark);
          await integration.destination(t, 2);
          final calorie = find.byType(DailyCalorieProgressCard);
          final calorieSize = t.getSize(calorie);
          final rightScroll = wide
              ? t.state<ScrollableState>(
                  find
                      .descendant(
                        of: find
                            .descendant(
                              of: key('duo-nutrition-diary'),
                              matching: find.byType(ListView),
                            )
                            .last,
                        matching: find.byType(Scrollable),
                      )
                      .first,
                )
              : null;
          final rightOffset = rightScroll?.position.pixels;
          await t.ensureVisible(card('protein'));
          await t.pumpAndSettle();
          final p = t.getRect(card('protein'));
          final c = t.getRect(card('carbs'));
          final fat = t.getRect(card('fat'));
          final main = t.getRect(calorie);
          expect(p.left, closeTo(main.left, .01));
          expect(p.top - main.bottom, closeTo(14, .01));
          expect(fat.right, closeTo(main.right, .01));
          expect(p.top, closeTo(c.top, .01));
          expect(c.top, closeTo(fat.top, .01));
          expect(c.left - p.right, closeTo(8, .01));
          expect(fat.left - c.right, closeTo(8, .01));
          expect(p.width, closeTo((main.width - 16) / 3, .01));
          expect(c.width, closeTo(p.width, .01));
          expect(fat.width, closeTo(c.width, .01));
          expect(p.height, closeTo(c.height, .01));
          expect(c.height, closeTo(fat.height, .01));
          expect(p.height, inInclusiveRange(65, 90));
          final colors = NutritionMacroColors.of(t.element(card('protein')));
          for (final item in [
            ('protein', colors.protein, .276),
            ('carbs', colors.carbs, .4995),
            ('fat', colors.fat, 1.0),
          ]) {
            expect(fraction(t, item.$1), closeTo(item.$3, .000001));
            final fill = t.widget<FractionallySizedBox>(
              key('macro-${item.$1}-fill'),
            );
            final fillClip = fill.child! as ClipRRect;
            expect(fillClip.borderRadius, BorderRadius.circular(20));
            expect(fillClip.clipBehavior, Clip.antiAlias);
            expect((fillClip.child! as ColoredBox).color, item.$2);
            final track = t.widget<ClipRRect>(key('macro-${item.$1}-track'));
            expect(track.borderRadius, BorderRadius.circular(20));
            expect(track.clipBehavior, Clip.antiAlias);
            expect(
              t.getTopLeft(key('macro-${item.$1}-progress')).dy -
                  t.getBottomLeft(key('macro-${item.$1}-value')).dy,
              6,
            );
            final glass = t.widget<DashboardGlassCard>(card(item.$1));
            expect(glass.cornerRadius, 17);
            expect(glass.padding, const EdgeInsets.all(12));
            expect(glass.surfaceOpacity, .88);
            expect(glass.lightingOpacity, 1);
            expect(glass.backdropSigma, 0);
            final theme = Theme.of(t.element(card(item.$1)));
            expect(
              t.widget<Text>(key('macro-${item.$1}-value')).style,
              theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
            );
            expect(
              t.widget<Text>(key('macro-${item.$1}-label')).style,
              theme.textTheme.labelMedium?.copyWith(
                color: item.$2,
                fontWeight: NutritionMacroColors.labelWeight,
              ),
            );
            final goal = t.widget<Text>(key('macro-${item.$1}-goal'));
            expect(goal.maxLines, 1);
            expect(goal.softWrap, isFalse);
            expect(goal.style!.color, theme.colorScheme.onSurfaceVariant);
            expect(goal.style!.fontSize, 10);
            final goalBounds = t.getRect(key('macro-${item.$1}-goal'));
            final labelBounds = t.getRect(key('macro-${item.$1}-label'));
            expect(goalBounds.left, greaterThanOrEqualTo(labelBounds.right));
            expect(
              goalBounds.right,
              closeTo(t.getRect(card(item.$1)).right - 12, .01),
            );
            expect(
              goalBounds.bottom,
              lessThan(t.getTopLeft(key('macro-${item.$1}-value')).dy),
            );
          }
          expect(readout(t, 'fat'), '18.9 g');
          expect(
            find.descendant(
              of: find.byType(DiaryMacroGoalCards),
              matching: find.byType(DashboardNumber),
            ),
            findsNothing,
          );
          expect(find.text('/ 100 g'), findsOneWidget);
          expect(find.text('/ 200 g'), findsOneWidget);
          expect(find.text('/ 10 g'), findsOneWidget);
          final originalCards = [p, c, fat];
          final originalBars = [
            for (final id in ['protein', 'carbs', 'fat'])
              t.getRect(key('macro-$id-progress')),
          ];
          final data = t
              .widget<NutritionWorkspace>(find.byType(NutritionWorkspace))
              .controller;
          final missing = await data.mutate(
            () => data.source.addFoodEntry(
              'Calories-only snack',
              100,
              integration.today,
            ),
            food: true,
          );
          await t.pumpAndSettle();
          for (final pair in ['protein', 'carbs', 'fat'].indexed) {
            final bounds = t.getRect(card(pair.$2));
            expect(bounds.width, closeTo(originalCards[pair.$1].width, .001));
            expect(bounds.height, closeTo(originalCards[pair.$1].height, .001));
            final bar = t.getRect(key('macro-${pair.$2}-progress'));
            expect(bar.left, closeTo(originalBars[pair.$1].left, .001));
            expect(bar.top, closeTo(originalBars[pair.$1].top, .001));
            expect(bar.size.width, closeTo(originalBars[pair.$1].width, .001));
            expect(bar.size.height, originalBars[pair.$1].height);
          }
          expect(readout(t, 'protein'), '27.6 g');
          expect(readout(t, 'carbs'), '99.9 g');
          expect(readout(t, 'fat'), '18.9 g');
          expect(fraction(t, 'protein'), closeTo(.276, .000001));
          expect(fraction(t, 'carbs'), closeTo(.4995, .000001));
          expect(fraction(t, 'fat'), 1);
          expectCompactReadouts();
          expect(missing!.proteinGrams, isNull);
          expect(missing.carbohydrateGrams, isNull);
          expect(missing.fatGrams, isNull);
          expect(data.totals!.protein.unknownEntries, 1);
          expect(find.text('/ 100 g'), findsOneWidget);
          expect(find.text('/ 200 g'), findsOneWidget);
          expect(find.text('/ 10 g'), findsOneWidget);
          expect(
            find.descendant(
              of: find.byType(DiaryMacroGoalCards),
              matching: find.byType(InkWell),
            ),
            findsNothing,
          );
          await t.ensureVisible(key('quick-log'));
          await t.pumpAndSettle();
          if (wide) expect(rightScroll!.position.pixels, rightOffset);
          expect(t.getSize(calorie), calorieSize);
          expect(t.widget<DailyCalorieProgressCard>(calorie).consumed, 740);
          if (wide) {
            expect(key('duo-nutrition-diary'), findsOneWidget);
            expect(key('view-daily-meal-plan'), findsNothing);
          } else {
            expect(
              t.getTopLeft(key('quick-log')).dy -
                  t.getBottomLeft(key('view-daily-meal-plan')).dy,
              10,
            );
          }
          expect(t.takeException(), isNull);
          await t.pumpWidget(const SizedBox());
        },
      );
    }
  }

  testWidgets(
    'unset goals and unknown quantities retain nullable nutrition semantics',
    (t) async {
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(390, 844);
      const totals = DailyNutrition(
        0,
        MacroTotal(0, 1),
        MacroTotal(12, 1),
        MacroTotal(0, 0),
      );
      Future<void> show(
        DailyNutrition? values,
        NutritionGoalValues? goals,
      ) async {
        await t.pumpWidget(
          MaterialApp(
            theme: DigiGymDashboardTheme.light(ThemeData()),
            home: Scaffold(
              body: SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: DiaryMacroGoalCards(totals: values, goals: goals),
                ),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
      }

      await show(totals, null);
      expectNoGoals(t);
      expect(readout(t, 'protein'), '0 g');
      expect(readout(t, 'carbs'), '12 g');
      expectCompactReadouts();
      expect(totals.protein.unknownEntries, 1);
      expect(totals.carbs.label, '12 g + unknown');
      final originalSizes = [
        for (final id in ['protein', 'carbs', 'fat']) t.getSize(card(id)),
      ];
      final originalBars = [
        for (final id in ['protein', 'carbs', 'fat'])
          t.getRect(key('macro-$id-progress')),
      ];
      await show(
        totals,
        const NutritionGoalValues(
          proteinGrams: 100,
          carbohydrateGrams: 100,
          fatGrams: 100,
        ),
      );
      expect(key('macro-protein-fill'), findsNothing);
      expect(fraction(t, 'carbs'), .12);
      expect(fraction(t, 'fat'), 0);
      expect([
        for (final id in ['protein', 'carbs', 'fat']) t.getSize(card(id)),
      ], originalSizes);
      expect([
        for (final id in ['protein', 'carbs', 'fat'])
          t.getRect(key('macro-$id-progress')),
      ], originalBars);
      expect(
        t.widget<Semantics>(key('macro-carbs-progress')).properties.label,
        contains('at least'),
      );
      await show(null, const NutritionGoalValues(proteinGrams: 100));
      expect(find.text('—'), findsNWidgets(3));
      expect(key('macro-protein-fill'), findsNothing);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'large values and accessibility text stay inside narrow macro cards',
    (t) async {
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(320, 900);
      await t.pumpWidget(
        MaterialApp(
          theme: DigiGymDashboardTheme.dark(ThemeData()),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(3)),
            child: child!,
          ),
          home: const Scaffold(
            body: SingleChildScrollView(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: DiaryMacroGoalCards(
                  totals: DailyNutrition(
                    0,
                    MacroTotal(100000.25, 1),
                    MacroTotal(100000.25, 0),
                    MacroTotal(99999, 1),
                  ),
                  goals: NutritionGoalValues(
                    proteinGrams: 9007199254740991,
                    carbohydrateGrams: .001,
                    fatGrams: 9007199254740991,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      for (final id in ['protein', 'carbs', 'fat']) {
        final bounds = t.getRect(card(id));
        for (final suffix in ['label', 'goal', 'value', 'progress']) {
          final child = t.getRect(key('macro-$id-$suffix'));
          expect(child.left, greaterThanOrEqualTo(bounds.left));
          expect(child.right, lessThanOrEqualTo(bounds.right));
        }
      }
      expect(find.text('/ 0.001 g'), findsOneWidget);
      expect(fraction(t, 'carbs'), 1);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'saved macro goals, quick logging, edits, deletion and diary dates refresh progress',
    (t) async {
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final f = integration.IntegrationFixture();
      final store = MemoryScheduleStorage();
      await mount(t, f, store, wide: true);
      await integration.destination(t, 2);
      expectNoGoals(t);
      await openGoals(t);
      await t.enterText(key('nutrition-goal-protein'), '100');
      await t.enterText(key('nutrition-goal-carbohydrates'), '200');
      await t.enterText(key('nutrition-goal-fat'), '50');
      await tap(t, key('save-nutrition-goals'));
      await leaveGoals(t, wide: true);
      await integration.destination(t, 2);
      expect(fraction(t, 'protein'), 0);
      await tap(t, key('quick-log'));
      await t.enterText(key('quick-log-name'), 'Macro entry');
      await t.enterText(key('quick-log-calories'), '250');
      await t.enterText(key('quick-log-protein'), '25');
      await t.enterText(key('quick-log-carbs'), '40');
      await t.enterText(key('quick-log-fat'), '10');
      await tap(t, key('save-quick-log'));
      await t.pump(const Duration(seconds: 5));
      await t.pumpAndSettle();
      expect(fraction(t, 'protein'), .25);
      expect(fraction(t, 'carbs'), .2);
      expect(fraction(t, 'fat'), .2);
      expect(readout(t, 'protein'), '25 g');
      expect(readout(t, 'carbs'), '40 g');
      expect(readout(t, 'fat'), '10 g');
      final data = t
          .widget<NutritionWorkspace>(find.byType(NutritionWorkspace))
          .controller;
      final entry = f.nutrition.rows.single;
      expect(
        t
            .widget<DailyCalorieProgressCard>(
              find.byType(DailyCalorieProgressCard),
            )
            .consumed,
        250,
      );
      final missing = await data.mutate(
        () => data.source.addFoodEntry('Calories only', 100, integration.today),
        food: true,
      );
      await t.pumpAndSettle();
      expect(readout(t, 'protein'), '25 g');
      expectCompactReadouts();
      await data.mutate(
        () => data.source.saveFood(
          id: entry.id,
          name: entry.name,
          portion: entry.portion!.copyWith(referenceProtein: 50),
          consumedAt: entry.consumedAt,
          category: entry.mealCategory!,
          requestId: entry.requestId!,
        ),
        food: true,
      );
      await t.pumpAndSettle();
      expect(fraction(t, 'protein'), .5);
      expect(readout(t, 'protein'), '50 g');
      expect(readout(t, 'carbs'), '40 g');
      expect(readout(t, 'fat'), '10 g');
      await tap(t, find.byTooltip('Previous day'));
      expect(fraction(t, 'protein'), 0);
      await tap(t, find.byTooltip('Next day'));
      expect(fraction(t, 'protein'), .5);
      await data.mutate(
        () => data.source.deleteFoodEntry(entry.id!),
        food: true,
      );
      await t.pumpAndSettle();
      expect(key('macro-protein-fill'), findsNothing);
      expect(readout(t, 'protein'), '0 g');
      expect(readout(t, 'carbs'), '0 g');
      expect(readout(t, 'fat'), '0 g');
      expectCompactReadouts();
      expect(data.totals!.protein.unknownEntries, 1);
      expect(f.nutrition.rows.single.id, missing!.id);
      expect(f.nutrition.rows.single.proteinGrams, isNull);
      expect(f.nutrition.rows.single.carbohydrateGrams, isNull);
      expect(f.nutrition.rows.single.fatGrams, isNull);
      await openGoals(t);
      final goals = t
          .widget<ProfilePage>(find.byType(ProfilePage))
          .nutritionGoalPreferences!;
      expect(goals.values.proteinGrams, 100);
      expect(goals.values.carbohydrateGrams, 200);
      expect(goals.values.fatGrams, 50);
      await tap(t, key('restore-nutrition-goals'));
      await leaveGoals(t, wide: true);
      await integration.destination(t, 2);
      expect(goals.values.proteinGrams, isNull);
      expectNoGoals(t);
      expect(key('macro-protein-fill'), findsNothing);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );
}

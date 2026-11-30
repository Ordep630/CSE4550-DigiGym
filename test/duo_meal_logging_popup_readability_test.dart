import 'package:digigym/models/nutrition.dart';
import 'package:digigym/screens/meal_actions.dart';
import 'package:digigym/screens/quick_food_log_dialog.dart';
import 'package:digigym/services/nutrition_controller.dart';
import 'package:digigym/theme/digigym_dashboard_theme.dart';
import 'package:digigym/widgets/duo_layout.dart';
import 'package:digigym/widgets/meal_nutrition_summary.dart';
import 'package:digigym_backend_client/digigym_backend_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_home_layout_test.dart' as native;
import 'support/memory_nutrition_source.dart';
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

Finder key(String value) => find.byKey(ValueKey(value));
const instruction =
    'Enter food manually or tap the search icon for USDA nutrition per 100 g.';

Future<({MemoryNutritionSource source, NutritionController data})> host(
  WidgetTester t, {
  required bool wide,
  bool dark = false,
  TargetPlatform platform = TargetPlatform.iOS,
  double scale = 1.4,
}) async {
  final source = MemoryNutritionSource();
  final data = NutritionController(
    source: source,
    accountId: source.ownerId!,
    clock: () => DateTime(2026, 11, 30, 12),
  );
  await data.initialize();
  addTearDown(data.dispose);
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  addTearDown(t.view.resetViewInsets);
  final regions = wide ? native.rightRegions : native.outerPortraitRegions;
  t.view.physicalSize = regions.size;
  t.view.devicePixelRatio = 1;
  final base = ThemeData(platform: platform);
  final food = FoodTemplate(
    'Rice bowl',
    FoodPortion(
      quantity: 1,
      unit: 'serving',
      referenceQuantity: 1,
      referenceUnit: 'serving',
      referenceCalories: 420,
      referenceProtein: 24,
      referenceCarbs: dark ? null : 50,
      referenceFat: 14,
    ),
  );
  await t.pumpWidget(
    MaterialApp(
      theme: DigiGymDashboardTheme.content(
        dark
            ? DigiGymDashboardTheme.dark(base)
            : DigiGymDashboardTheme.light(base),
      ),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          padding: regions.safeArea,
          viewPadding: regions.safeArea,
          textScaler: TextScaler.linear(scale),
        ),
        child: DuoLayout(
          pose: regions.pose,
          navigationRegions: regions,
          expandedLandscape: wide,
          sideNavigation: wide,
          child: child!,
        ),
      ),
      home: Scaffold(
        body: Builder(
          builder: (context) => Column(
            children: [
              TextButton(
                key: keyValue('open-log-meal'),
                onPressed: () => confirmLogMeal(context, data, food),
                child: const Text('Log Meal'),
              ),
              TextButton(
                key: keyValue('open-quick-log'),
                onPressed: () => showDialog<QuickFoodLogResult>(
                  context: context,
                  builder: (_) => QuickFoodLogDialog(controller: data),
                ),
                child: const Text('Quick Log'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
  await t.pumpAndSettle();
  return (source: source, data: data);
}

ValueKey<String> keyValue(String value) => ValueKey(value);
Future<void> tap(WidgetTester t, Finder target) async {
  final ancestor = find.ancestor(of: target, matching: find.byType(Scrollable));
  if (ancestor.evaluate().isNotEmpty) {
    await t
        .state<ScrollableState>(ancestor.first)
        .position
        .ensureVisible(t.renderObject(target));
    await t.pumpAndSettle();
  }
  expect(target.hitTestable(), findsOneWidget);
  await t.tap(target);
  await t.pumpAndSettle();
}

void main() {
  setUpAll(loadWorkoutVisualFonts);
  for (final wide in [false, true]) {
    for (final dark in [false, true]) {
      testWidgets(
        'Duo logging popup labels wrap and Quick Log instruction preserves input wide=$wide dark=$dark',
        (t) async {
          final f = await host(t, wide: wide, dark: dark);
          await tap(t, key('open-log-meal'));
          final pills = find.byType(MealMacroPills);
          expect(pills, findsOneWidget);
          expect(t.widget<MealMacroPills>(pills).protein, '24 g');
          expect(
            t.widget<MealMacroPills>(pills).carbs,
            dark ? 'Unknown' : '50 g',
          );
          expect(t.widget<MealMacroPills>(pills).fat, '14 g');
          final chips = find.byType(MealMacroChip);
          expect(chips, findsNWidgets(3));
          expect(
            chips.evaluate().map((e) => (e.widget as MealMacroChip).label),
            ['Protein', 'Carbs', 'Fat'],
          );
          for (final chip in chips.evaluate()) {
            final widget = chip.widget as MealMacroChip;
            expect(widget.valueWeight, FontWeight.w600);
            expect(widget.labelWeight, FontWeight.w400);
            final bounds = t.getRect(find.byWidget(widget));
            final dialog = t.getRect(find.byType(Dialog));
            expect(bounds.left, greaterThanOrEqualTo(dialog.left + 20));
            expect(bounds.right, lessThanOrEqualTo(dialog.right - 20));
          }
          expect(
            t.getRect(key('quick-meal-calories')).bottom,
            lessThan(t.getRect(pills).top),
          );
          if (!wide) {
            expect(
              chips
                  .evaluate()
                  .map((e) => t.getTopLeft(find.byWidget(e.widget)).dy)
                  .toSet()
                  .length,
              greaterThan(1),
            );
          }
          await tap(t, key('quick-meal-servings'));
          await t.enterText(key('quick-meal-servings'), '2');
          await t.pumpAndSettle();
          expect(find.text('840 Cal'), findsOneWidget);
          expect(t.widget<MealMacroPills>(pills).protein, '48 g');
          expect(
            t.widget<MealMacroPills>(pills).carbs,
            dark ? 'Unknown' : '100 g',
          );
          await t.enterText(key('quick-meal-servings'), '-1');
          await t.pumpAndSettle();
          expect(
            t.widget<FilledButton>(key('confirm-log-meal')).onPressed,
            isNull,
          );
          await tap(t, find.text('Cancel'));
          expect(f.source.rows, isEmpty);
          await tap(t, key('open-log-meal'));
          expect(
            t.widget<TextField>(key('quick-meal-servings')).controller!.text,
            '1',
          );
          await tap(t, key('confirm-log-meal'));
          expect(f.source.rows, hasLength(1));
          expect(f.source.rows.single.calories, 420);
          expect(f.source.rows.single.carbohydrateGrams, dark ? null : 50);
          await tap(t, key('open-quick-log'));
          expect(find.text(instruction), findsOneWidget);
          final subtitle = t.widget<Text>(key('quick-log-instruction'));
          expect(
            subtitle.style!.color,
            Theme.of(t.element(find.byType(QuickFoodLogDialog)))
                .colorScheme
                .onSurfaceVariant,
          );
          expect(
            t.getRect(key('digigym-dialog-title')).bottom,
            lessThan(t.getRect(key('quick-log-instruction')).top),
          );
          expect(
            t.getRect(key('quick-log-instruction')).bottom,
            lessThan(t.getRect(key('quick-log-name')).top),
          );
          await tap(t, key('quick-log-name'));
          await t.enterText(key('quick-log-name'), 'Manual oats');
          await tap(t, key('quick-log-calories'));
          await t.enterText(key('quick-log-calories'), '123');
          await t.pumpAndSettle();
          await tap(t, key('quick-log-usda-open'));
          expect(find.text('USDA Food Search'), findsOneWidget);
          expect(find.text(instruction), findsNothing);
          await tap(t, key('quick-log-usda-back'));
          expect(find.text(instruction), findsOneWidget);
          expect(
            t.widget<TextFormField>(key('quick-log-name')).controller!.text,
            'Manual oats',
          );
          expect(
            t.widget<TextFormField>(key('quick-log-calories')).controller!.text,
            '123',
          );
          t.view.viewInsets = const FakeViewPadding(bottom: 200);
          await t.pumpAndSettle();
          await tap(t, key('quick-log-fat'));
          expect(key('save-quick-log').hitTestable(), findsOneWidget);
          expect(
            t.getRect(key('save-quick-log')).bottom,
            lessThanOrEqualTo(t.view.physicalSize.height - 200),
          );
          await tap(t, key('cancel-quick-log'));
          expect(f.source.rows, hasLength(1));
          expect(f.source.writes, 1);
          expect(t.takeException(), isNull);
          await t.pump(const Duration(seconds: 1));
          await t.pumpWidget(const SizedBox());
        },
      );
    }
  }

  testWidgets(
    'Android keeps abbreviated confirmation text and Quick Log without the new instruction',
    (t) async {
      final f = await host(
        t,
        wide: false,
        platform: TargetPlatform.android,
        scale: 1,
      );
      await tap(t, key('open-log-meal'));
      expect(find.byType(MealMacroPills), findsNothing);
      expect(find.text('P 24 g · C 50 g · F 14 g'), findsOneWidget);
      await tap(t, find.text('Cancel'));
      await tap(t, key('open-quick-log'));
      expect(find.text(instruction), findsNothing);
      expect(key('quick-log-usda-open'), findsNothing);
      await tap(t, key('cancel-quick-log'));
      expect(f.source.rows, isEmpty);
      expect(t.takeException(), isNull);
      await t.pump(const Duration(seconds: 1));
      await t.pumpWidget(const SizedBox());
    },
  );
}

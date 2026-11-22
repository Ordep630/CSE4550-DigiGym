import 'package:digigym/screens/home_screen.dart';
import 'package:digigym/screens/food_entry_editor.dart';
import 'package:digigym/models/nutrition.dart';
import 'package:digigym_backend_client/digigym_backend_client.dart';
import 'package:digigym/services/nutrition_controller.dart';
import 'package:digigym/services/meal_recommendation_service.dart';
import 'package:digigym/theme/digigym_dashboard_theme.dart';
import 'package:digigym/theme/nutrition_macro_colors.dart';
import 'package:digigym/theme/meals_theme.dart';
import 'package:digigym/widgets/floating_bottom_navigation_bar.dart';
import 'package:digigym/widgets/meal_nutrition_summary.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fit_115_flows_test.dart' as fit;
import 'support/memory_nutrition_source.dart';
import 'support/memory_schedule_storage.dart';

void main() {
  final now = DateTime(2026, 11, 21, 12);
  void viewport(WidgetTester tester, [double width = 320]) {
    tester.view.physicalSize = Size(width, 844);
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(top: 52, bottom: 34);
    tester.view.viewPadding = const FakeViewPadding(top: 52, bottom: 34);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.view.resetViewPadding);
  }

  Future<void> end(WidgetTester tester) async {
    final scroll = tester.state<ScrollableState>(
      find
          .byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          )
          .last,
    );
    // Lazy rows can revise the estimated extent after new cards are laid out.
    for (var pass = 0; pass < 5; pass++) {
      scroll.position.jumpTo(scroll.position.maxScrollExtent);
      await tester.pumpAndSettle();
      if (scroll.position.extentAfter < .1) break;
    }
  }

  List<Object> navigationMaterial(DigiGymSurfaces s) => [
    s.navigationActive,
    s.navigationInactive,
    s.navigationSurface,
    s.navigationBorder,
    s.navigationShadow,
    s.navigationGlowOpacity,
    s.navigationGlowSigma,
    s.navigationBackdropSigma,
    s.selectionGlowOpacity,
    s.iconCoreSigma,
    s.iconCoreOpacity,
    s.iconOuterSigma,
    s.iconOuterOpacity,
    s.iconStrokeHighlight,
    s.iconHighlightInset,
  ];
  for (final dark in [true, false]) {
    final mode = dark ? ThemeMode.dark : ThemeMode.light;
    final base = dark
        ? DigiGymDashboardTheme.dark(ThemeData.dark())
        : DigiGymDashboardTheme.light(ThemeData.light());
    test('content accents preserve navigation material dark=$dark', () {
      final content = DigiGymDashboardTheme.content(base);
      final expected = dark ? const Color(0xFF3CBF5F) : const Color(0xFF237C47);
      expect(content.colorScheme.primary, expected);
      expect(content.colorScheme.secondary, expected);
      expect(content.iconTheme.color, expected);
      expect(content.textSelectionTheme.cursorColor, expected);
      final original = base.extension<DigiGymSurfaces>()!;
      final scoped = content.extension<DigiGymSurfaces>()!;
      expect(scoped.accent, expected);
      expect(navigationMaterial(scoped), navigationMaterial(original));
      expect(scoped.glass, original.glass);
      expect(scoped.glassLighting, original.glassLighting);
      expect(scoped.glassEdge, original.glassEdge);
      expect(scoped.background, original.background);
      expect(base.colorScheme.primary, DigiGymDarkColors.electricGreen);
    });
    for (final width in [320.0, 1280 / 3]) {
      testWidgets(
        'diary chips and final entry clear unchanged navigation dark=$dark width=$width',
        (tester) async {
          viewport(tester, width);
          final api = fit.FitApi();
          final source = MemoryNutritionSource()..ownerId = fit.accountId;
          final entry = await source.saveFood(
            name: 'Last snack',
            portion: FoodPortion(
              quantity: 1,
              unit: 'serving',
              referenceQuantity: 1,
              referenceUnit: 'serving',
              referenceCalories: 640,
              referenceProtein: 27.6,
              referenceCarbs: 99.9,
              referenceFat: 18.9,
            ),
            consumedAt: now,
            category: 'Snacks',
            requestId: 'fixture',
          );
          final unknown = FoodEntry(
            id: 99,
            authUserId: entry.authUserId,
            name: 'Legacy snack',
            calories: 25,
            consumedAt: now,
            mealCategory: 'Snacks',
          );
          source.rows.add(unknown);
          await tester.pumpWidget(
            fit.app(
              HomeScreen(
                user: api.restoredProfile!,
                api: api,
                nutritionDataSource: source,
                clock: () => now,
                workoutSessionStorage: MemoryScheduleStorage(),
                workoutPreferenceStorage: MemoryScheduleStorage(),
                onLogout: () async {},
                onUpdateProfile: (_) {},
              ),
              mode: mode,
            ),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.descendant(
              of: find.byType(FloatingBottomNavigationBar),
              matching: find.text('Meals'),
            ),
          );
          await tester.pumpAndSettle();
          await end(tester);
          final card = tester.getRect(
            find.byKey(const ValueKey('diary-entry-99')),
          );
          final nav = tester.getRect(find.byType(FloatingBottomNavigationBar));
          expect(card.bottom, lessThanOrEqualTo(nav.top - 8));
          final chips = tester
              .widgetList<MealMacroChip>(
                find.descendant(
                  of: find.byKey(ValueKey('diary-entry-macros-${entry.id}')),
                  matching: find.byType(MealMacroChip),
                ),
              )
              .toList();
          expect(chips.map((c) => c.label), ['P', 'C', 'F']);
          expect(chips.map((c) => c.value), ['27.6 g', '99.9 g', '18.9 g']);
          final colors = NutritionMacroColors.of(
            tester.element(
              find.byKey(ValueKey('diary-entry-macros-${entry.id}')),
            ),
          );
          expect(chips.map((c) => c.labelColor), [
            colors.protein,
            colors.carbs,
            colors.fat,
          ]);
          expect(
            chips.every((c) => c.valueWeight == FontWeight.normal),
            isTrue,
          );
          final missing = tester.widgetList<MealMacroChip>(
            find.descendant(
              of: find.byKey(const ValueKey('diary-entry-macros-99')),
              matching: find.byType(MealMacroChip),
            ),
          );
          expect(missing.map((c) => c.value), ['? g', '? g', '? g']);
          final navTheme = Theme.of(
            tester.element(find.byType(FloatingBottomNavigationBar)),
          );
          final expected = MealsTheme.apply(base).extension<DigiGymSurfaces>()!;
          expect(
            navigationMaterial(navTheme.extension<DigiGymSurfaces>()!),
            navigationMaterial(expected),
          );
          expect(
            source.writes,
            1,
          ); // Rendering never writes nutrition or portions.
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
        },
      );
    }
    for (final keyboard in [false, true]) {
      testWidgets(
        'Plan Meal action clears system area dark=$dark keyboard=$keyboard',
        (tester) async {
          viewport(tester);
          final source = MemoryNutritionSource();
          final data = NutritionController(
            source: source,
            accountId: source.ownerId!,
            clock: () => now,
          );
          await tester.pumpWidget(
            fit.app(
              Builder(
                builder: (context) => MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                    padding: EdgeInsets.only(
                      top: 52,
                      bottom: keyboard ? 0 : 34,
                    ),
                    viewPadding: const EdgeInsets.only(top: 52, bottom: 34),
                    viewInsets: EdgeInsets.only(bottom: keyboard ? 280 : 0),
                  ),
                  child: FoodEntryEditor(
                    controller: data,
                    planId: 1,
                    template: FoodTemplate('Preview', manualFoodPortion()),
                  ),
                ),
              ),
              mode: mode,
            ),
          );
          await tester.pumpAndSettle();
          await end(tester);
          final save = find.byKey(const ValueKey('save-food'));
          expect(
            tester.getRect(save).bottom,
            lessThanOrEqualTo(844 - (keyboard ? 280 : 34) - 16),
          );
          expect(save.hitTestable(), findsOneWidget);
          expect(
            Theme.of(tester.element(save)).colorScheme.primary,
            DigiGymActionColors.forTheme(base),
          );
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
          data.dispose();
        },
      );
    }
    testWidgets(
      'food chooser remains scrollable above tall keyboard dark=$dark',
      (tester) async {
        viewport(tester);
        final source = MemoryNutritionSource();
        final data = NutritionController(
          source: source,
          accountId: source.ownerId!,
          clock: () => now,
        );
        await tester.pumpWidget(
          fit.app(
            Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => chooseNutritionFood(
                    context,
                    data,
                    const MealRecommendationService().recommend(fit.account()),
                  ),
                  child: const Text('Choose'),
                ),
              ),
            ),
            mode: mode,
          ),
        );
        await tester.tap(find.text('Choose'));
        await tester.pumpAndSettle();
        tester.view.viewInsets = const FakeViewPadding(bottom: 380);
        addTearDown(tester.view.resetViewInsets);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.ensureVisible(
          find.byKey(const ValueKey('manual-food-entry')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('manual-food-entry')).hitTestable(),
          findsOneWidget,
        );
        await tester.pumpWidget(const SizedBox());
        data.dispose();
      },
    );
  }
}

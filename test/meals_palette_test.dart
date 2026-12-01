import 'package:digigym/screens/nutrition_workspace.dart';
import 'package:digigym/services/nutrition_goal_preferences.dart';
import 'package:digigym/theme/digigym_dashboard_theme.dart';
import 'package:digigym/theme/nutrition_macro_colors.dart';
import 'package:digigym/widgets/dashboard_glass_card.dart';
import 'package:digigym/widgets/dashboard_number.dart';
import 'package:digigym/widgets/daily_calorie_progress_card.dart';
import 'package:digigym/widgets/floating_bottom_navigation_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'calorie_goal_integration_test.dart' show mount;
import 'duo_3_integration_test.dart' as integration;
import 'support/memory_schedule_storage.dart';
import 'support/mock_secure_storage.dart';
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

Finder key(String value) => find.byKey(ValueKey(value));

void main() {
  setUpAll(loadWorkoutVisualFonts);
  setUp(mockSecureStorage);
  for (final wide in [false, true]) {
    for (final dark in [false, true]) {
      testWidgets(
        'Food Diary palette stays local and preserves the rail wide=$wide dark=$dark',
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
              carbohydrateGrams: 100,
              fatGrams: 100,
            ),
          );
          goals.dispose();
          await mount(t, f, store, wide: wide, dark: dark);
          await integration.destination(t, 2);
          final eucalyptus = dark
              ? const Color(0xFF83B7A5)
              : const Color(0xFF287A60);
          final tabs = t.widget<TabBar>(find.byType(TabBar));
          expect(tabs.labelColor, eucalyptus);
          expect(tabs.indicatorColor, eucalyptus);
          expect(tabs.indicatorWeight, 2);
          expect(
            t
                .widget<TextButton>(key('diary-date'))
                .style!
                .foregroundColor!
                .resolve({}),
            eucalyptus,
          );
          for (final tooltip in ['Previous day', 'Next day']) {
            expect(
              t
                  .widget<IconButton>(
                    find.byWidgetPredicate(
                      (widget) =>
                          widget is IconButton && widget.tooltip == tooltip,
                    ),
                  )
                  .color,
              eucalyptus,
            );
          }
          final calorie = find.byType(DailyCalorieProgressCard);
          final before = t.getRect(calorie);
          for (final icon in [
            Icons.fitness_center_rounded,
            Icons.eco_rounded,
          ]) {
            final footer = t.widget<Icon>(
              find.descendant(of: calorie, matching: find.byIcon(icon)),
            );
            expect(footer.color, eucalyptus);
            expect(footer.size, 18);
          }
          final glass = t.widget<DashboardGlassCard>(
            find.descendant(
              of: calorie,
              matching: find.byType(DashboardGlassCard),
            ),
          );
          expect(glass.surfaceOpacity, 1);
          expect(glass.lightingOpacity, 1);
          expect(glass.cornerRadius, 24);
          expect(glass.padding, EdgeInsets.zero);
          final number = t.widget<DashboardNumber>(key('nutrition-consumed'));
          expect(number.dotted, isTrue);
          expect(number.fontSize, 48);
          expect(number.dotWeight, 860);
          final flame = t.widget<Image>(key('calorie-flame-watermark'));
          expect(
            (flame.image as AssetImage).assetName,
            'assets/images/nutrition_flame_approved.png',
          );
          expect(t.getSize(key('calorie-progress-track')).height, 12);
          final fill = t.widget<DecoratedBox>(
            find.descendant(
              of: key('calorie-progress-track'),
              matching: find.byType(DecoratedBox),
            ),
          );
          expect(
            ((fill.decoration as BoxDecoration).gradient as LinearGradient)
                .colors,
            [const Color(0xFFFF6D00), const Color(0xFFFFAA00)],
          );
          final macroColors = NutritionMacroColors.of(t.element(calorie));
          for (final pair in [
            ('protein', macroColors.protein),
            ('carbs', macroColors.carbs),
            ('fat', macroColors.fat),
          ]) {
            expect(
              t.widget<Text>(key('macro-${pair.$1}-label')).style!.color,
              pair.$2,
            );
            final macroFill = t.widget<FractionallySizedBox>(
              key('macro-${pair.$1}-fill'),
            );
            expect(
              ((macroFill.child! as ClipRRect).child! as ColoredBox).color,
              pair.$2,
            );
            expect(
              t
                  .widget<DashboardGlassCard>(key('macro-${pair.$1}-card'))
                  .surfaceOpacity,
              .88,
            );
          }
          final rail = find.byType(FloatingBottomNavigationBar);
          expect(t.widget<FloatingBottomNavigationBar>(rail).vertical, isTrue);
          final surfaces = DigiGymSurfaces.of(t.element(rail));
          final original = dark ? DigiGymSurfaces.dark : DigiGymSurfaces.light;
          expect(
            surfaces.navigationActive,
            dark ? DigiGymDarkColors.loginGreen : original.navigationActive,
          );
          expect(surfaces.navigationInactive, original.navigationInactive);
          expect(surfaces.navigationSurface, original.navigationSurface);
          expect(surfaces.navigationBorder, original.navigationBorder);
          expect(surfaces.navigationShadow, original.navigationShadow);
          expect(
            surfaces.navigationGlowOpacity,
            original.navigationGlowOpacity,
          );
          expect(surfaces.navigationGlowSigma, original.navigationGlowSigma);
          expect(
            surfaces.navigationBackdropSigma,
            original.navigationBackdropSigma,
          );
          final selected = t.widget<Icon>(
            find.descendant(
              of: find.descendant(
                of: key('navigation-icon-2'),
                matching: key('navigation-icon-foreground'),
              ),
              matching: find.byType(Icon),
            ),
          );
          expect(selected.color, original.navigationActive);
          for (final index in [0, 3, 4]) {
            expect(
              t
                  .widget<Icon>(
                    find.descendant(
                      of: find.descendant(
                        of: key('navigation-icon-$index'),
                        matching: key('navigation-icon-foreground'),
                      ),
                      matching: find.byType(Icon),
                    ),
                  )
                  .color,
              original.navigationInactive,
            );
          }
          final data = t
              .widget<NutritionWorkspace>(find.byType(NutritionWorkspace))
              .controller;
          final today = data.date;
          await t.tap(find.byTooltip('Previous day'));
          await t.pumpAndSettle();
          expect(data.date, today.subtract(const Duration(days: 1)));
          await t.tap(find.byTooltip('Next day'));
          await t.pumpAndSettle();
          expect(data.date, today);
          expect(t.getRect(calorie), before);
          expect(f.nutrition.writes, 1);
          expect(t.takeException(), isNull);
          await t.pumpWidget(const SizedBox());
        },
      );
    }
  }
}

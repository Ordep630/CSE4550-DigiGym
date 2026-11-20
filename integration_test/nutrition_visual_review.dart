import 'dart:io';

import 'package:digigym/models/user_profile.dart';
import 'package:digigym/screens/meal_page.dart';
import 'package:digigym/services/meal_recommendation_service.dart';
import 'package:digigym/services/nutrition_controller.dart';
import 'package:digigym/theme/digigym_dashboard_theme.dart';
import 'package:digigym/theme/digigym_screen_theme.dart';
import 'package:digigym/theme/meals_theme.dart';
import 'package:digigym/theme/nutrition_macro_colors.dart';
import 'package:digigym/widgets/daily_calorie_progress_card.dart';
import 'package:digigym/widgets/digigym_atmospheric_background.dart';
import 'package:digigym/widgets/floating_bottom_navigation_bar.dart';
import 'package:digigym_backend_client/digigym_backend_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import '../test/support/memory_nutrition_source.dart';

/// Android-only visual fixture. It renders the production Meals widgets and
/// standard shell with synthetic in-memory data; no auth or backend is started.
void registerNutritionVisualReview(
  IntegrationTestWidgetsFlutterBinding binding,
) {
  testWidgets('Food Diary visual refinement in both Android themes', (
    tester,
  ) async {
    if (!Platform.isAndroid) throw StateError('Use the Android emulator.');
    final date = DateTime(2026, 11, 20, 3, 15);
    final source = MemoryNutritionSource();
    for (final (name, category, calories, protein, carbs, fat) in [
      ('Oatmeal & yogurt', 'Breakfast', 345.0, 21.0, 45.0, 9.0),
      ('Chicken Rice Bowl', 'Lunch', 590.0, 56.0, 63.0, 15.0),
      ('Afternoon snack', 'Snacks', 490.0, 17.0, 60.0, 18.0),
    ]) {
      await source.saveFood(
        name: name,
        portion: FoodPortion(
          quantity: 1,
          unit: 'serving',
          referenceQuantity: 1,
          referenceUnit: 'serving',
          referenceCalories: calories,
          referenceProtein: protein,
          referenceCarbs: carbs,
          referenceFat: fat,
        ),
        consumedAt: date,
        category: category,
        requestId: name,
      );
    }
    await source.createPlan('Balanced Week');
    final controller = NutritionController(
      source: source,
      accountId: source.ownerId!,
      clock: () => date,
    );
    addTearDown(controller.dispose);
    await controller.initialize();
    final user = UserProfile(
      name: 'Visual Review',
      email: 'visual@example.test',
      accountId: source.ownerId,
      age: 28,
      height: 178,
      weight: 75,
      fitnessGoal: 'Build Muscle',
      dietaryPreference: 'No Preference',
    );
    final appearance = ValueNotifier(ThemeMode.dark);
    addTearDown(appearance.dispose);
    ThemeData theme(Brightness brightness) => brightness == Brightness.light
        ? DigiGymDashboardTheme.light(ThemeData(brightness: brightness))
        : DigiGymDashboardTheme.dark(ThemeData(brightness: brightness));
    await tester.pumpWidget(
      ValueListenableBuilder<ThemeMode>(
        valueListenable: appearance,
        builder: (_, mode, _) => MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: theme(Brightness.light),
          darkTheme: theme(Brightness.dark),
          themeMode: mode,
          home: Builder(
            builder: (context) {
              final outer = Theme.of(context);
              final content = DigiGymDashboardTheme.content(
                DigiGymScreenTheme.lightControls(outer),
              );
              return DigiGymAtmosphericBackground(
                child: Scaffold(
                  backgroundColor: Colors.transparent,
                  extendBody: true,
                  body: Theme(
                    data: content,
                    child: MealPage(
                      user: user,
                      nutrition: controller,
                      recommendations: const MealRecommendationService()
                          .recommend(user),
                    ),
                  ),
                  bottomNavigationBar: MealsTheme(
                    child: FloatingBottomNavigationBar(
                      selectedIndex: 2,
                      onDestinationSelected: (_) {},
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await binding.convertFlutterSurfaceToImage();
    Future<void> capture(String name) async {
      await tester.pumpAndSettle();
      // Let Android present the final composed frame after route animations.
      await Future<void>.delayed(const Duration(milliseconds: 500));
      await tester.pump();
      await binding.takeScreenshot(name);
    }

    final contrastGeometry = <String, Object>{};
    for (final mode in [ThemeMode.dark, ThemeMode.light]) {
      appearance.value = mode;
      await Future<void>.delayed(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(controller.totals!.calories, 1425);
      expect(controller.totals!.protein.known, 94);
      expect(controller.totals!.carbs.known, 168);
      expect(controller.totals!.fat.known, 42);
      expect(find.text('603 remaining'), findsOneWidget);
      final diaryTheme = Theme.of(
        tester.element(find.byKey(const ValueKey('diary-date'))),
      );
      expect(
        diaryTheme.colorScheme.primary,
        mode == ThemeMode.dark
            ? DigiGymDarkColors.loginGreen
            : DigiGymSurfaces.light.accent,
      );
      expect(tester.takeException(), isNull);
      List<double> rect(Rect box) => [box.left, box.top, box.width, box.height];
      String hex(Color color) =>
          (color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0');
      final summary = find.byType(DailyMacroSummary).first;
      final palette = NutritionMacroColors.of(tester.element(summary));
      final initials = find.byKey(
        ValueKey('diary-entry-macros-${source.rows.first.id}'),
      );
      final paragraph = tester.renderObject<RenderParagraph>(initials);
      final origin = paragraph.localToGlobal(Offset.zero);
      final line = tester.widget<Text>(initials).textSpan!.toPlainText();
      final samples = <String, Object>{};
      final track = tester.getRect(
        find.byKey(const ValueKey('calorie-progress-track')),
      );
      final remaining = tester.getRect(
        find.byKey(const ValueKey('calorie-remaining-label')),
      );
      expect(remaining.right, closeTo(track.right, .01));
      final card = tester.getRect(
        find.byKey(const ValueKey('daily-calorie-progress')),
      );
      final flame = tester.getRect(
        find.byKey(const ValueKey('calorie-flame-watermark')),
      );
      final previousFlameHeight =
          (card.height * .8).clamp(0.0, card.width * .66) * .95;
      expect(flame.height / previousFlameHeight, closeTo(.65, .01));
      for (final (name, finder, color) in [
        (
          'dateAccent',
          find.textContaining('Today ·'),
          diaryTheme.colorScheme.primary,
        ),
        (
          'activeTabAccent',
          find.text('Food Diary'),
          diaryTheme.colorScheme.primary,
        ),
        (
          'navAccent',
          find.descendant(
            of: find.byType(FloatingBottomNavigationBar),
            matching: find.text('Meals'),
          ),
          DigiGymSurfaces.of(
            tester.element(find.byType(FloatingBottomNavigationBar)),
          ).navigationActive,
        ),
        ('buttonInk', find.text('Add Food'), diaryTheme.colorScheme.onPrimary),
      ]) {
        samples[name] = {
          'rect': rect(tester.getRect(finder)),
          'color': hex(color),
        };
      }
      for (final (name, initial, color) in [
        ('Protein', 'P', palette.protein),
        ('Carbs', 'C', palette.carbs),
        ('Fat', 'F', palette.fat),
      ]) {
        final finder = find.descendant(of: summary, matching: find.text(name));
        samples[name] = {
          'rect': rect(tester.getRect(finder)),
          'color': hex(color),
        };
        final index = line.indexOf(initial);
        final box = paragraph
            .getBoxesForSelection(
              TextSelection(baseOffset: index, extentOffset: index + 1),
            )
            .single
            .toRect()
            .shift(origin);
        samples[initial] = {'rect': rect(box), 'color': hex(color)};
      }
      contrastGeometry[mode.name] = {
        'card': rect(card),
        'flame': rect(flame),
        'flameSizeRelativeToPrevious': flame.height / previousFlameHeight,
        'remainingRight': remaining.right,
        'trackRight': track.right,
        'logicalWidth':
            tester.view.physicalSize.width / tester.view.devicePixelRatio,
        'samples': samples,
      };
      await capture('food_diary_refined_${mode.name}');
    }
    appearance.value = ThemeMode.dark;
    await Future<void>.delayed(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    for (final (label, screenshot) in [
      ('Discover', 'discover_refined_dark'),
      ('My Plans', 'my_plans_refined_dark'),
    ]) {
      await tester.tap(find.text(label));
      await Future<void>.delayed(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await capture(screenshot);
    }
    await tester.tap(find.text('Balanced Week'));
    await Future<void>.delayed(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(
      Theme.of(tester.element(find.byKey(const ValueKey('plan-day-1'))))
          .colorScheme
          .primary,
      DigiGymDarkColors.loginGreen,
    );
    expect(tester.takeException(), isNull);
    await capture('plan_editor_refined_dark');
    binding.reportData!['verification'] = {
      'visualFixtureOnly': true,
      'backendStarted': false,
      'productionMealsWidgets': true,
      'consumed': 1425,
      'target': user.estimatedCalories,
      'remaining': 603,
      'protein': 94,
      'carbs': 168,
      'fat': 42,
      'themes': ['dark', 'light'],
      'darkMealsGreen': '3CBF5F',
      'darkDiscoverAndPlansInspected': true,
    };
    binding.reportData!['contrastGeometry'] = contrastGeometry;
  });
}

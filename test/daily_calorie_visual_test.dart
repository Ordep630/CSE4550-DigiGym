import 'package:digigym/models/user_profile.dart';
import 'package:digigym/screens/nutrition_workspace.dart';
import 'package:digigym/services/nutrition_controller.dart';
import 'package:digigym/theme/digigym_dashboard_theme.dart';
import 'package:digigym/theme/nutrition_macro_colors.dart';
import 'package:digigym/widgets/daily_calorie_progress_card.dart';
import 'package:digigym_backend_client/digigym_backend_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/memory_nutrition_source.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    for (final (family, path) in [
      (DigiGymDashboardTheme.textFont, 'assets/fonts/Inter-Variable.ttf'),
      (DigiGymDashboardTheme.numberFont, 'assets/fonts/Doto-Variable.ttf'),
    ]) {
      await (FontLoader(family)..addFont(rootBundle.load(path))).load();
    }
  });
  final user = UserProfile(
    name: 'Visual',
    email: 'visual@example.test',
    age: 28,
    height: 178,
    weight: 75,
    fitnessGoal: 'Build Muscle',
  );
  final target = user.estimatedCalories;
  ThemeData theme(Brightness brightness) => DigiGymDashboardTheme.content(
    brightness == Brightness.light
        ? DigiGymDashboardTheme.light(ThemeData(brightness: brightness))
        : DigiGymDashboardTheme.dark(ThemeData(brightness: brightness)),
  );
  for (final brightness in Brightness.values) {
    for (final scale in [1.0, 3.0]) {
      testWidgets('$brightness long labels fit a narrow card at ${scale}x', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(300, 1000);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          MaterialApp(
            theme: theme(brightness),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: Scaffold(
              body: SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: DailyCalorieProgressCard(
                    user: user,
                    consumed: 9876543,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final track = tester.getRect(
          find.byKey(const ValueKey('calorie-progress-track')),
        );
        final left = tester.getRect(
          find.byKey(const ValueKey('calorie-consumed-label')),
        );
        final right = tester.getRect(
          find.byKey(const ValueKey('calorie-remaining-label')),
        );
        expect(left.left, closeTo(track.left, .01));
        expect(right.right, closeTo(track.right, .01));
        expect(left.bottom, lessThanOrEqualTo(right.top));
        expect(find.text('9,874,515 over goal'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
    for (final consumed in [0, target - 603, target, target + 125]) {
      testWidgets(
        '$brightness $consumed Cal retains totals, fill and opposite edges',
        (tester) async {
          tester.view.physicalSize = const Size(390, 844);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          await tester.pumpWidget(
            MaterialApp(
              theme: theme(brightness),
              home: Scaffold(
                body: Padding(
                  padding: const EdgeInsets.all(20),
                  child: DailyCalorieProgressCard(
                    user: user,
                    consumed: consumed,
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text('/ 2,028 Cal'), findsOneWidget);
          final remaining = target - consumed;
          expect(
            find.text(
              remaining >= 0
                  ? '${remaining == 2028 ? '2,028' : remaining} remaining'
                  : '${-remaining} over goal',
            ),
            findsOneWidget,
          );
          final fill = tester.widget<FractionallySizedBox>(
            find.byType(FractionallySizedBox),
          );
          expect(fill.widthFactor, (consumed / target).clamp(0, 1));
          final track = tester.getRect(
            find.byKey(const ValueKey('calorie-progress-track')),
          );
          final left = tester.getRect(
            find.byKey(const ValueKey('calorie-consumed-label')),
          );
          final right = tester.getRect(
            find.byKey(const ValueKey('calorie-remaining-label')),
          );
          expect(left.left, closeTo(track.left, .01));
          expect(right.right, closeTo(track.right, .01));
          expect(right.center.dy, closeTo(left.center.dy, .01));
          final flame = tester.widget<Image>(
            find.byKey(const ValueKey('calorie-flame-watermark')),
          );
          expect(
            (flame.image as AssetImage).assetName,
            'assets/images/nutrition_flame_approved.png',
          );
          expect(tester.takeException(), isNull);
        },
      );
    }
    testWidgets('$brightness colors only Food Diary macro names and initials', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final source = MemoryNutritionSource();
      final at = DateTime(2026, 11, 20, 12);
      final entry = await source.saveFood(
        name: 'Oatmeal',
        portion: FoodPortion(
          quantity: 1,
          unit: 'serving',
          referenceQuantity: 1,
          referenceUnit: 'serving',
          referenceCalories: 345,
          referenceProtein: 21,
          referenceCarbs: 45,
          referenceFat: 9,
        ),
        consumedAt: at,
        category: 'Breakfast',
        requestId: 'macro-test',
      );
      final controller = NutritionController(
        source: source,
        accountId: source.ownerId!,
        clock: () => at,
      );
      addTearDown(controller.dispose);
      await controller.initialize();
      await tester.pumpWidget(
        MaterialApp(
          theme: theme(brightness),
          home: NutritionWorkspace(
            user: user,
            controller: controller,
            recommendations: const [],
          ),
        ),
      );
      await tester.pumpAndSettle();
      final colors = NutritionMacroColors.of(
        tester.element(find.byType(DailyMacroSummary)),
      );
      for (final (name, value, color) in [
        ('Protein', '21 g', colors.protein),
        ('Carbs', '45 g', colors.carbs),
        ('Fat', '9 g', colors.fat),
      ]) {
        expect(tester.widget<Text>(find.text(name)).style!.color, color);
        expect(
          tester.widget<Text>(find.text(name)).style!.fontWeight,
          FontWeight.w600,
        );
        expect(
          tester.widget<Text>(find.text(value)).style!.color,
          isNot(color),
        );
      }
      expect(
        [colors.protein, colors.carbs, colors.fat],
        brightness == Brightness.dark
            ? const [Color(0xFF4AC7E8), Color(0xFFF3B94F), Color(0xFFC4A4F7)]
            : const [Color(0xFF126785), Color(0xFF8A5700), Color(0xFF6C3E98)],
      );
      final macroFinder = find.byKey(
        ValueKey('diary-entry-macros-${entry.id}'),
      );
      await tester.scrollUntilVisible(
        macroFinder,
        150,
        scrollable: find
            .byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
            )
            .first,
      );
      await tester.pumpAndSettle();
      final text = tester.widget<Text>(macroFinder);
      expect(text.textSpan!.toPlainText(), 'P 21 · C 45 · F 9 g');
      final spans = (text.textSpan! as TextSpan).children!.cast<TextSpan>();
      for (final index in [0, 2, 4]) {
        expect(spans[index].style!.fontWeight, FontWeight.w600);
      }
      expect(
        [spans[0].style!.color, spans[2].style!.color, spans[4].style!.color],
        [colors.protein, colors.carbs, colors.fat],
      );
      for (final index in [1, 3, 5]) {
        expect(spans[index].style, isNull);
      }
      expect(controller.totals!.calories, 345);
      expect(tester.takeException(), isNull);
      // The shared plan summary remains opt-out and neutral.
      await tester.pumpWidget(
        MaterialApp(
          theme: theme(brightness),
          home: Scaffold(body: DailyMacroSummary(totals: controller.totals)),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(find.text('Protein')).style!.color,
        theme(brightness).textTheme.labelMedium!.color,
      );
    });
  }
}

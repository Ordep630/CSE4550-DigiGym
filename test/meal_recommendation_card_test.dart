import 'package:digigym/data/meal_data.dart';
import 'package:digigym/models/meal.dart';
import 'package:digigym/theme/digigym_dashboard_theme.dart';
import 'package:digigym/widgets/meal_recommendation_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

void main() {
  setUpAll(loadWorkoutVisualFonts);
  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    for (final light in [true, false]) {
      for (final scale in [1.0, 1.8]) {
        testWidgets('meal card ${platform.name} light=$light scale=$scale', (
          tester,
        ) async {
          tester.view.physicalSize = const Size(320, 1400);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final original = mealCatalog.first;
          final meal = Meal(
            id: original.id,
            name: '${original.name} with extra vegetables and whole grains',
            description: original.description,
            serving: original.serving,
            ingredients: original.ingredients,
            supportedGoals: original.supportedGoals,
          );
          var taps = 0;
          final base = ThemeData(useMaterial3: true, platform: platform);
          await tester.pumpWidget(
            MaterialApp(
              theme: DigiGymDashboardTheme.content(
                light
                    ? DigiGymDashboardTheme.light(base)
                    : DigiGymDashboardTheme.dark(base),
              ),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              home: Scaffold(
                body: Padding(
                  padding: const EdgeInsets.all(20),
                  child: MealRecommendationCard(
                    meal: meal,
                    iconIndex: 0,
                    selected: true,
                    onTap: () => taps++,
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.text(meal.name), findsOneWidget);
          expect(find.text('${meal.calories} Cal'), findsOneWidget);
          expect(find.textContaining('Cal Cal'), findsNothing);
          expect(find.text('Protein ${meal.proteinGrams} g'), findsOneWidget);
          expect(find.byIcon(Icons.arrow_forward_ios_rounded), findsOneWidget);
          await tester.tap(find.byType(MealRecommendationCard));
          expect(taps, 1);
        });
      }
      testWidgets(
        'meal cards golden ${platform.name} ${light ? 'light' : 'dark'}',
        (tester) async {
          tester.view.physicalSize = const Size(390, 850);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final base = ThemeData(useMaterial3: true, platform: platform);
          await tester.pumpWidget(
            MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: DigiGymDashboardTheme.content(
                light
                    ? DigiGymDashboardTheme.light(base)
                    : DigiGymDashboardTheme.dark(base),
              ),
              home: Scaffold(
                body: RepaintBoundary(
                  key: const ValueKey('meal-cards-sample'),
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        for (var i = 0; i < 3; i++) ...[
                          MealRecommendationCard(
                            meal: mealCatalog[i],
                            iconIndex: i,
                            onTap: () {},
                          ),
                          const SizedBox(height: 13),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          await expectLater(
            find.byKey(const ValueKey('meal-cards-sample')),
            matchesGoldenFile(
              'goldens/meal_cards_${light ? 'light' : 'dark'}_${platform.name}.png',
            ),
          );
        },
      );
    }
  }
}

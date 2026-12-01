import 'package:digigym/data/meal_data.dart';
import 'package:digigym/models/meal.dart';
import 'package:digigym/services/backend_meal_recommendations.dart';
import 'package:digigym/theme/digigym_dashboard_theme.dart';
import 'package:digigym/widgets/duo_layout.dart';
import 'package:digigym/widgets/meal_recommendation_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_home_layout_test.dart' as native;
import 'support/genesis_meal_options.dart';
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

final recipes = [
  ...mealCatalog,
  ...genesisMealOptions.skip(3).map(backendRecipeMeal),
];

Future<void> host(
  WidgetTester t,
  Meal meal, {
  required int index,
  bool wide = false,
  bool dark = false,
  bool nativeDuo = true,
  TargetPlatform platform = TargetPlatform.iOS,
  required VoidCallback onTap,
}) async {
  final regions = wide ? native.rightRegions : native.outerPortraitRegions;
  t.view.physicalSize = regions.size;
  t.view.devicePixelRatio = 1;
  final base = ThemeData(platform: platform);
  await t.pumpWidget(
    MaterialApp(
      theme: DigiGymDashboardTheme.content(
        dark
            ? DigiGymDashboardTheme.dark(base)
            : DigiGymDashboardTheme.light(base),
      ),
      builder: nativeDuo
          ? (context, child) => DuoLayout(
              pose: regions.pose,
              navigationRegions: regions,
              expandedLandscape: wide,
              sideNavigation: wide,
              child: child!,
            )
          : null,
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 330,
            child: MealRecommendationCard(
              meal: meal,
              iconIndex: index,
              refinedPresentation: true,
              selected: true,
              onTap: onTap,
            ),
          ),
        ),
      ),
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  setUpAll(loadWorkoutVisualFonts);
  test('all 22 recipe identities have appropriate food icons', () {
    expect(recipes, hasLength(22));
    expect(recipes.map((m) => m.id).toSet(), hasLength(22));
    expect(
      MealRecommendationCard.recipeIcons.keys.toSet(),
      recipes.map((m) => m.id).toSet(),
    );
    for (final meal in recipes) {
      final icon = MealRecommendationCard.recipeIcons[meal.id];
      if (meal.name.contains('Salad')) {
        expect(icon, Icons.eco_rounded, reason: meal.name);
      }
      if (meal.name.contains('Salmon')) {
        expect(icon, Icons.set_meal_rounded, reason: meal.name);
      }
      if (meal.name.contains('Rice') || meal.id == 'tofu-rice') {
        expect(
          icon,
          meal.name.contains('Salmon')
              ? Icons.set_meal_rounded
              : Icons.rice_bowl_rounded,
          reason: meal.name,
        );
      }
      expect(
        icon,
        isNot(Icons.lunch_dining_rounded),
        reason: 'No recipe is a burger: ${meal.name}',
      );
      expect(
        icon,
        isNot(Icons.ramen_dining_rounded),
        reason: 'No recipe is ramen: ${meal.name}',
      );
    }
    for (final id in [
      'tuna-wrap',
      'chicken-sandwich',
      'bean-burrito',
      'lemon-herb-chicken-sweet-potato',
    ]) {
      expect(MealRecommendationCard.recipeIcons[id], Icons.restaurant_rounded);
    }
    expect(
      MealRecommendationCard.recipeIcons['vegetable-omelette'],
      Icons.egg_alt_rounded,
    );
    expect(
      MealRecommendationCard.recipeIcons['lentil-stew'],
      Icons.soup_kitchen_rounded,
    );
  });

  for (final wide in [false, true]) {
    testWidgets(
      'Duo recipe icons stay stable across ordering and themes wide=$wide',
      (t) async {
        addTearDown(t.view.resetPhysicalSize);
        addTearDown(t.view.resetDevicePixelRatio);
        for (final dark in [false, true]) {
          var taps = 0;
          final ordered = dark ? recipes.reversed.toList() : recipes;
          for (var i = 0; i < ordered.length; i++) {
            final meal = ordered[i];
            await host(
              t,
              meal,
              index: (i + (dark ? 1 : 0)) % 4,
              wide: wide,
              dark: dark,
              onTap: () => taps++,
            );
            final card = find.byType(MealRecommendationCard);
            final icon = find
                .descendant(of: card, matching: find.byType(Icon))
                .first;
            expect(
              t.widget<Icon>(icon).icon,
              MealRecommendationCard.recipeIcons[meal.id],
            );
            expect(t.widget<Icon>(icon).size, 27);
            final theme = Theme.of(t.element(card));
            expect(
              t.widget<Icon>(icon).color,
              theme.colorScheme.onSurfaceVariant,
            );
            final tile = find
                .ancestor(of: icon, matching: find.byType(Container))
                .first;
            expect(t.getSize(tile), const Size(52, 52));
            final surface =
                t.widget<Container>(tile).decoration! as BoxDecoration;
            expect(surface.borderRadius, BorderRadius.circular(16));
            expect(
              surface.color,
              theme.colorScheme.onSurface.withValues(alpha: .055),
            );
            expect(find.text(meal.name), findsOneWidget);
            expect(find.text('${meal.calories} Cal'), findsOneWidget);
            expect(find.text(meal.serving), findsOneWidget);
            expect(t.widget<MealRecommendationCard>(card).selected, isTrue);
            await t.tap(card);
            expect(taps, i + 1);
            expect(t.takeException(), isNull);
          }
        }
        await t.pumpWidget(const SizedBox());
      },
    );
  }

  testWidgets(
    'unknown Duo recipes use utensils; Android and ordinary iOS retain existing icons',
    (t) async {
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final unknown = Meal(
        id: 'unknown-recipe',
        name: 'New meal',
        description: '',
        serving: '1 serving',
        ingredients: mealCatalog.first.ingredients,
        supportedGoals: mealCatalog.first.supportedGoals,
      );
      await host(t, unknown, index: 3, onTap: () {});
      expect(find.byIcon(Icons.restaurant_rounded), findsOneWidget);
      final salmon = recipes.singleWhere((m) => m.id == 'salmon-brown-rice');
      for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
        for (var index = 0; index < 4; index++) {
          await host(
            t,
            salmon,
            index: index,
            platform: platform,
            nativeDuo: platform == TargetPlatform.android,
            onTap: () {},
          );
          expect(
            find.byIcon(MealRecommendationCard.icons[index]),
            findsOneWidget,
          );
          expect(t.takeException(), isNull);
        }
      }
      await t.pumpWidget(const SizedBox());
    },
  );
}

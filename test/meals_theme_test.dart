import 'package:digigym/models/user_profile.dart';
import 'package:digigym/screens/food_entry_editor.dart';
import 'package:digigym/screens/meal_details_screen.dart';
import 'package:digigym/screens/meal_page.dart';
import 'package:digigym/services/meal_recommendation_service.dart';
import 'package:digigym/services/nutrition_controller.dart';
import 'package:digigym/theme/digigym_dashboard_theme.dart';
import 'package:digigym/theme/digigym_screen_theme.dart';
import 'package:digigym/theme/meals_theme.dart';
import 'package:digigym/widgets/digigym_form_components.dart';
import 'package:digigym/widgets/floating_bottom_navigation_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/memory_nutrition_source.dart';

void main() {
  final dark = DigiGymDashboardTheme.dark(ThemeData.dark());
  final light = DigiGymScreenTheme.lightControls(
    DigiGymDashboardTheme.light(ThemeData.light()),
  );
  final user = UserProfile(
    name: 'Review',
    email: 'review@example.test',
    fitnessGoal: 'Build Muscle',
  );
  final meals = const MealRecommendationService().recommend(user);
  const green = DigiGymDarkColors.loginGreen;
  double contrast(Color a, Color b) {
    final values = [a.computeLuminance(), b.computeLuminance()]..sort();
    return (values.last + .05) / (values.first + .05);
  }

  testWidgets('Meals reuses enabled Login green with readable button ink', (
    tester,
  ) async {
    late LinearGradient login;
    late Color ink;
    await tester.pumpWidget(
      MaterialApp(
        theme: dark,
        home: Builder(
          builder: (context) {
            login =
                digiGymFormActionSurface(context, false).gradient!
                    as LinearGradient;
            ink = digiGymFormActionInk(context);
            return const SizedBox();
          },
        ),
      ),
    );
    final scoped = MealsTheme.apply(dark);
    expect(login.colors, const [Color(0xFF3CBF5F), Color(0xFF67E780)]);
    expect(scoped.colorScheme.primary, login.colors.first);
    expect(scoped.colorScheme.onPrimary, ink);
    expect(contrast(green, ink), greaterThanOrEqualTo(4.5));
    expect(
      contrast(green, dark.colorScheme.surface),
      greaterThanOrEqualTo(4.5),
    );
    expect(dark.colorScheme.primary, DigiGymDarkColors.electricGreen);
    expect(MealsTheme.apply(light), same(light));
  });

  for (final brightness in Brightness.values) {
    testWidgets(
      '$brightness navigation preserves geometry and inactive colors',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final base = brightness == Brightness.dark ? dark : light;
        Widget app(bool scoped) {
          final nav = FloatingBottomNavigationBar(
            selectedIndex: 2,
            onDestinationSelected: (_) {},
          );
          return MaterialApp(
            theme: base,
            home: Scaffold(
              bottomNavigationBar: scoped ? MealsTheme(child: nav) : nav,
            ),
          );
        }

        await tester.pumpWidget(app(false));
        await tester.pumpAndSettle();
        final originalRect = tester.getRect(
          find.byType(FloatingBottomNavigationBar),
        );
        final inactive = tester.widget<Text>(find.text('Home')).style!.color;
        await tester.pumpWidget(app(true));
        await tester.pumpAndSettle();
        expect(
          tester.getRect(find.byType(FloatingBottomNavigationBar)),
          originalRect,
        );
        expect(tester.widget<Text>(find.text('Home')).style!.color, inactive);
        expect(
          tester.widget<Text>(find.text('Meals')).style!.color,
          brightness == Brightness.dark
              ? green
              : DigiGymSurfaces.light.navigationActive,
        );
        expect(
          tester
              .widget<Icon>(find.byIcon(Icons.restaurant_outlined).last)
              .color,
          brightness == Brightness.dark
              ? green
              : DigiGymSurfaces.light.navigationActive,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('Dark Meals scope follows tabs, dialogs and pushed editors', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final source = MemoryNutritionSource();
    final data = NutritionController(
      source: source,
      accountId: source.ownerId!,
      clock: () => DateTime(2026, 11, 20),
    );
    addTearDown(data.dispose);
    await data.initialize();
    await tester.pumpWidget(
      MaterialApp(
        theme: dark,
        home: MealPage(user: user, nutrition: data, recommendations: meals),
      ),
    );
    await tester.pumpAndSettle();
    ThemeData themeAt(Finder finder) => Theme.of(tester.element(finder));
    expect(
      themeAt(find.byKey(const ValueKey('diary-date'))).colorScheme.primary,
      green,
    );
    await tester.tap(find.text('Discover'));
    await tester.pumpAndSettle();
    expect(
      themeAt(find.byKey(const ValueKey('discover-food-search')))
          .colorScheme
          .primary,
      green,
    );
    await tester.tap(
      find
          .descendant(
            of: find.byKey(ValueKey('meal-${meals.first.id}')),
            matching: find.byType(InkWell),
          )
          .first,
    );
    await tester.pumpAndSettle();
    expect(find.byType(MealDetailsScreen), findsOneWidget);
    expect(themeAt(find.byType(FilledButton).first).colorScheme.primary, green);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('My Plans'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('create-meal-plan')));
    await tester.pumpAndSettle();
    expect(
      themeAt(find.byKey(const ValueKey('save-plan-name'))).colorScheme.primary,
      green,
    );
    await tester.enterText(
      find.byKey(const ValueKey('meal-plan-name')),
      'Visual plan',
    );
    await tester.tap(find.byKey(const ValueKey('save-plan-name')));
    await tester.pumpAndSettle();
    expect(
      themeAt(find.byKey(const ValueKey('plan-day-1'))).colorScheme.primary,
      green,
    );
    await tester.tap(find.byKey(const ValueKey('add-planned-meal')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('manual-food-entry')));
    await tester.pumpAndSettle();
    expect(find.byType(FoodEntryEditor), findsOneWidget);
    expect(
      themeAt(find.byKey(const ValueKey('food-name'))).colorScheme.primary,
      green,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('legacy meal details retain the existing palette', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: dark,
        home: MealDetailsScreen(meal: meals.first),
      ),
    );
    await tester.pumpAndSettle();
    final theme = Theme.of(tester.element(find.text(meals.first.name).first));
    expect(theme.colorScheme.primary, DigiGymDarkColors.electricGreen);
    expect(tester.takeException(), isNull);
  });
}

import 'package:digigym/models/nutrition.dart';
import 'package:digigym/models/user_profile.dart';
import 'package:digigym/screens/food_entry_editor.dart';
import 'package:digigym/screens/nutrition_workspace.dart';
import 'package:digigym/services/meal_recommendation_service.dart';
import 'package:digigym/services/nutrition_controller.dart';
import 'package:digigym/theme/digigym_dashboard_theme.dart';
import 'package:digigym/widgets/daily_calorie_progress_card.dart';
import 'package:digigym/widgets/meal_recommendation_card.dart';
import 'package:digigym_backend_client/digigym_backend_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/memory_nutrition_source.dart';

void main() {
  final user = UserProfile(
    name: 'Test',
    email: 'nutrition@example.test',
    fitnessGoal: 'Build Muscle',
    dietaryPreference: 'No Preference',
  );
  final now = DateTime(2026, 11, 20, 12);
  final meals = const MealRecommendationService().recommend(user);
  late MemoryNutritionSource source;
  late NutritionController data;
  setUp(() {
    source = MemoryNutritionSource();
    data = NutritionController(
      source: source,
      accountId: source.ownerId!,
      clock: () => now,
    );
  });
  tearDown(() => data.dispose());
  ThemeData theme(Brightness brightness) => brightness == Brightness.light
      ? DigiGymDashboardTheme.light(ThemeData(brightness: brightness))
      : DigiGymDashboardTheme.dark(ThemeData(brightness: brightness));

  testWidgets(
    'Meals tabs tap and swipe, preserve recommendation cards and plan separation',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await data.initialize();
      await tester.pumpWidget(
        MaterialApp(
          theme: theme(Brightness.dark),
          home: NutritionWorkspace(
            user: user,
            controller: data,
            recommendations: meals,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('daily-calorie-progress')),
        findsOneWidget,
      );
      await tester.tap(find.text('Recommended'));
      await tester.pumpAndSettle();
      expect(find.byType(MealRecommendationCard), findsWidgets);
      await tester.drag(find.byType(TabBarView), const Offset(-380, 0));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('create-meal-plan')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('create-meal-plan')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('meal-plan-name')),
        'My meals',
      );
      await tester.tap(find.byKey(const ValueKey('save-plan-name')));
      await tester.pumpAndSettle();
      expect(source.savedPlans.single.name, 'My meals');
      expect(source.rows, isEmpty);
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('add-planned-meal')),
        180,
        scrollable: find
            .byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
            )
            .last,
      );
      expect(find.byKey(const ValueKey('add-planned-meal')), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('failed save retains the form and exact reference precision', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await data.initialize();
    source.failWrites = true;
    final original = FoodPortion(
      quantity: 1.333333,
      unit: 'serving',
      referenceQuantity: 1,
      referenceUnit: 'serving',
      referenceCalories: 201.234567,
      referenceProtein: 10.123456,
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: theme(Brightness.light),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push<void>(
                MaterialPageRoute(
                  builder: (_) => FoodEntryEditor(
                    controller: data,
                    template: FoodTemplate('Precise', original),
                  ),
                ),
              ),
              child: const Text('Open editor'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open editor'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('save-food')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('save-food')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Could not save.'), findsOneWidget);
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('food-name')))
          .controller!
          .text,
      'Precise',
    );
    expect(source.rows, isEmpty);
    source.failWrites = false;
    await tester.ensureVisible(find.byKey(const ValueKey('save-food')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('save-food')));
    await tester.pumpAndSettle();
    expect(
      source.rows.single.portion!.referenceCalories,
      original.referenceCalories,
    );
    expect(
      source.rows.single.portion!.referenceProtein,
      original.referenceProtein,
    );
    expect(source.rows.single.portion!.quantity, original.quantity);
  });

  testWidgets('legacy foods retain an unknown meal category and macros', (
    tester,
  ) async {
    await source.addFoodEntry('Old meal', 200, now);
    await data.initialize();
    await tester.pumpWidget(
      MaterialApp(
        theme: theme(Brightness.light),
        home: NutritionWorkspace(
          user: user,
          controller: data,
          recommendations: meals,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(data.totals!.protein.unknownEntries, 1);
    await tester.scrollUntilVisible(
      find.text('Unassigned'),
      200,
      scrollable: find
          .byWidgetPredicate(
            (widget) =>
                widget is Scrollable &&
                widget.axisDirection == AxisDirection.down,
          )
          .first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Unassigned'), findsOneWidget);
    expect(source.rows.single.mealCategory, isNull);
    expect(tester.takeException(), isNull);
  });

  for (final brightness in Brightness.values) {
    testWidgets('manual editor fits narrow $brightness at large text', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await data.initialize();
      await tester.pumpWidget(
        MaterialApp(
          theme: theme(brightness),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(3)),
            child: child!,
          ),
          home: FoodEntryEditor(controller: data),
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('food-reference-calories')),
        250,
        scrollable: find
            .byWidgetPredicate(
              (widget) =>
                  widget is Scrollable &&
                  widget.axisDirection == AxisDirection.down,
            )
            .first,
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
    for (final scale in [1.0, 2.0, 3.0]) {
      testWidgets(
        'calorie card narrow $brightness text $scale handles over-target',
        (tester) async {
          tester.view.physicalSize = const Size(300, 1000);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          await tester.pumpWidget(
            MaterialApp(
              theme: theme(brightness),
              home: MediaQuery(
                data: MediaQueryData(
                  size: const Size(300, 1000),
                  textScaler: TextScaler.linear(scale),
                ),
                child: Scaffold(
                  body: SingleChildScrollView(
                    child: Column(
                      children: [
                        DailyCalorieProgressCard(
                          user: user,
                          consumed: user.estimatedCalories + 100,
                        ),
                        DailyMacroSummary(
                          totals: DailyNutrition.entries(const []),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text('100 over goal'), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
}

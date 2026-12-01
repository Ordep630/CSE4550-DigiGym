import 'dart:async';

import 'package:digigym/models/user_profile.dart';
import 'package:digigym/screens/nutrition_workspace.dart';
import 'package:digigym/services/meal_recommendation_service.dart';
import 'package:digigym/services/nutrition_controller.dart';
import 'package:digigym/theme/digigym_dashboard_theme.dart';
import 'package:digigym/widgets/duo_layout.dart';
import 'package:digigym_backend_client/digigym_backend_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_home_layout_test.dart' as native;
import 'support/memory_nutrition_source.dart';
import 'support/memory_schedule_storage.dart';
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

class _ScheduleSource extends MemoryNutritionSource {
  Completer<List<MealPlanItem>>? planRead;

  @override
  Future<List<MealPlanItem>> planItems(int id) =>
      planRead?.future ?? super.planItems(id);
}

void main() {
  setUpAll(loadWorkoutVisualFonts);
  testWidgets(
    'Duo empty and populated diary days preserve logged food and exclude loading/errors',
    (t) async {
      final user = UserProfile(
        name: 'Test',
        email: 'diary@example.test',
        fitnessGoal: 'Build Muscle',
        dietaryPreference: 'No Preference',
      );
      final recommendations = const MealRecommendationService().recommend(user);
      final today = DateTime(2026, 11, 23);
      final tomorrow = today.add(const Duration(days: 1));
      final portion = FoodPortion(
        quantity: 1,
        unit: 'serving',
        referenceQuantity: 1,
        referenceUnit: 'serving',
        referenceCalories: 320,
        referenceProtein: 24,
        referenceCarbs: 36,
        referenceFat: 9,
      );
      final scenes = [
        (wide: false, dark: false, platform: TargetPlatform.iOS),
        (wide: true, dark: false, platform: TargetPlatform.iOS),
        (wide: false, dark: true, platform: TargetPlatform.iOS),
        (wide: true, dark: true, platform: TargetPlatform.iOS),
        (wide: true, dark: false, platform: TargetPlatform.android),
      ];
      for (final scene in scenes) {
        final source = _ScheduleSource();
        final plan = await source.createPlan('Weekly fixture');
        final planned = await source.savePlanItem(
          planId: plan.id!,
          day: tomorrow.weekday,
          category: 'Breakfast',
          name: 'Scheduled breakfast',
          portion: portion,
        );
        final data = NutritionController(
          source: source,
          accountId: source.ownerId!,
          clock: () => today,
          mealPlanPreferenceStorage: MemoryScheduleStorage(),
        );
        await data.initialize();
        final regions = scene.wide
            ? native.rightRegions
            : native.outerPortraitRegions;
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = regions.size;
        addTearDown(t.view.resetDevicePixelRatio);
        addTearDown(t.view.resetPhysicalSize);
        final base = ThemeData(platform: scene.platform);
        await t.pumpWidget(
          MaterialApp(
            theme: DigiGymDashboardTheme.content(
              scene.dark
                  ? DigiGymDashboardTheme.dark(base)
                  : DigiGymDashboardTheme.light(base),
            ),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                padding: regions.safeArea,
                viewPadding: regions.safeArea,
                systemGestureInsets: const EdgeInsets.only(bottom: 24),
              ),
              child: DuoLayout(
                sideNavigation: scene.wide,
                expandedLandscape: scene.wide,
                pose: regions.pose,
                navigationRegions: regions,
                child: SafeArea(top: false, bottom: false, child: child!),
              ),
            ),
            home: NutritionWorkspace(
              user: user,
              controller: data,
              recommendations: recommendations,
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(await data.useMealPlan(plan.id!), isTrue);
        await t.pumpAndSettle();
        if (!scene.wide) {
          final view = find.byKey(const ValueKey('view-daily-meal-plan'));
          await t.ensureVisible(view);
          await t.tap(view);
          await t.pumpAndSettle();
        }
        final message = find.text('No Meals Planned');
        if (scene.platform == TargetPlatform.android) {
          expect(message, findsNothing);
          expect(find.text('No meals planned.'), findsNWidgets(4));
          await t.pumpWidget(const SizedBox());
          data.dispose();
          continue;
        }
        expect(message, findsOneWidget);
        expect(
          find.text("You don't have any meals scheduled for this day."),
          findsOneWidget,
        );
        expect(find.text('No meals planned.'), findsNothing);
        expect(find.text('Breakfast'), findsNothing);
        final area = find.byKey(const ValueKey('no-meals-planned'));
        final group = find
            .ancestor(of: message, matching: find.byType(Column))
            .first;
        expect(t.getCenter(group).dx, closeTo(t.getCenter(area).dx, .01));
        expect(t.getCenter(group).dy, closeTo(t.getCenter(area).dy, .01));
        expect(
          t.getRect(group).bottom,
          lessThanOrEqualTo(regions.size.height - regions.safeArea.bottom),
        );
        expect(t.widget<Text>(message).style!.fontWeight, FontWeight.w600);

        await data.loadDay(tomorrow);
        await t.pumpAndSettle();
        expect(message, findsNothing);
        expect(
          find.byKey(ValueKey('scheduled-meal-${planned.id}')),
          findsOneWidget,
        );
        expect(
          find.byKey(ValueKey('log-scheduled-${planned.id}')).hitTestable(),
          findsOneWidget,
        );
        expect(find.text('No meals planned.'), findsNWidgets(3));

        final logged = await source.saveFood(
          name: 'Logged on an unscheduled day',
          portion: portion,
          consumedAt: today,
          category: 'Lunch',
          requestId: 'isolated-fixture',
        );
        await data.loadDay(today);
        await t.pumpAndSettle();
        expect(message, findsOneWidget);
        expect(
          find.byKey(ValueKey('diary-entry-${logged.id}')),
          findsOneWidget,
        );
        expect(data.totals!.calories, 320);
        expect(find.text('No meals planned.'), findsNothing);

        final dayRead = Completer<List<FoodEntry>>();
        source.nextRead = dayRead;
        final loading = data.loadDay(today);
        await t.pump();
        expect(message, findsNothing);
        dayRead.complete([logged]);
        await loading;
        await t.pumpAndSettle();
        expect(message, findsOneWidget);
        source.failReads = true;
        await data.loadDay(today);
        await t.pumpAndSettle();
        expect(message, findsNothing);
        source.failReads = false;
        await data.loadDay(today);
        await t.pumpAndSettle();

        final emptyPlan = await source.createPlan('Empty fixture');
        await data.loadLibrary();
        expect(await data.useMealPlan(emptyPlan.id!), isTrue);
        final read = Completer<List<MealPlanItem>>();
        source.planRead = read;
        await t.pump();
        expect(message, findsNothing);
        read.complete([]);
        source.planRead = null;
        await t.pumpAndSettle();
        expect(message, findsOneWidget);
        expect(
          find.byKey(ValueKey('diary-entry-${logged.id}')),
          findsOneWidget,
        );
        final failedPlan = await source.createPlan('Read failure fixture');
        await data.loadLibrary();
        expect(await data.useMealPlan(failedPlan.id!), isTrue);
        final failedRead = Completer<List<MealPlanItem>>();
        source.planRead = failedRead;
        await t.pump();
        failedRead.completeError(StateError('Isolated schedule read failure'));
        source.planRead = null;
        await t.pumpAndSettle();
        expect(message, findsNothing);
        expect(
          find.text('Could not load the meal schedule. Please retry.'),
          findsOneWidget,
        );
        final retry = find.text('Retry schedule');
        await t.ensureVisible(retry);
        await t.tap(retry);
        await t.pumpAndSettle();
        expect(message, findsOneWidget);
        await data.mealPlanPreference.select(null);
        await t.pumpAndSettle();
        expect(message, findsOneWidget);
        expect(find.text('Choose a meal plan in My Plans'), findsNothing);
        expect(source.rows, hasLength(1));
        expect(source.writes, 1);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
        await t.pumpAndSettle();
        data.dispose();
      }
    },
  );
}

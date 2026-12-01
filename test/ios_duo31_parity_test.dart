import 'package:digigym/screens/workouts_screen.dart';
import 'package:digigym/models/user_profile.dart';
import 'package:digigym/screens/nutrition_workspace.dart';
import 'package:digigym/services/workout_session_controller.dart';
import 'package:digigym/widgets/workout_exercise_list.dart';
import 'package:digigym/screens/grocery_screen.dart';
import 'package:digigym/services/local_profile_personalization.dart';
import 'package:digigym/widgets/monthly_activity_calendar.dart';
import 'package:digigym/widgets/weekly_workout_schedule.dart';
import 'package:digigym/widgets/floating_bottom_navigation_bar.dart';
import 'package:digigym/widgets/dashboard_progress_card.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:digigym/widgets/daily_overview_card.dart';
import 'package:digigym/widgets/duo_layout.dart';
import 'package:digigym/widgets/profile_fitness_dashboard.dart';
import 'package:digigym/widgets/grocery_shopping_card.dart';
import 'package:digigym/widgets/meal_recommendation_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_3_integration_test.dart' as integration;
import 'fit_115_flows_test.dart' show visibleTap;
import 'duo_home_layout_test.dart' as native;
import 'profile_personalization_test.dart' show Store;
import 'live_workout_ui_test.dart' show startWorkout;
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

void main() {
  setUpAll(loadWorkoutVisualFonts);
  setUp(() {
    const channel = MethodChannel(
      'plugins.it_nomads.com/flutter_secure_storage',
    );
    final values = <String, String>{};
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          final args = (call.arguments as Map).cast<String, dynamic>();
          final id = args['key'] as String?;
          switch (call.method) {
            case 'read':
              return values[id];
            case 'write':
              values[id!] = args['value'] as String;
              return null;
            case 'delete':
              values.remove(id);
              return null;
            case 'containsKey':
              return values.containsKey(id);
            default:
              return null;
          }
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );
  });
  test('iOS ignores an interrupted Android gallery recovery marker', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final store = Store();
    await store.set(ProfilePhotoPicker.pendingOwnerKey, 'owner');
    expect(
      await ProfilePhotoPicker(ownerKey: 'owner', storage: store).recover(),
      isNull,
    );
    expect(await store.get(ProfilePhotoPicker.pendingOwnerKey), isNull);
  });
  testWidgets(
    'iOS demo presentation stays outside this authenticated migration',
    (tester) async {
      final fixture = integration.IntegrationFixture();
      fixture.api.restoredProfile = UserProfile(
        name: 'Local demo',
        email: 'local@example.test',
        isDemo: true,
      );
      await integration.mount(
        tester,
        fixture,
        const Size(426, 952),
        platform: TargetPlatform.iOS,
      );
      expect(find.byType(DailyOverviewCard), findsNothing);
      await integration.destination(tester, 3);
      expect(find.byType(GroceryShoppingCard), findsNothing);
      await integration.destination(tester, 4);
      expect(find.text('Fitness Goal: Lose Weight'), findsNothing);
      await visibleTap(tester, integration.key('profile-user-card'));
      expect(find.byType(ProfileFitnessDashboard), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
  for (final mode in [ThemeMode.dark, ThemeMode.light]) {
    testWidgets('compact iOS uses all current shared components ${mode.name}', (
      tester,
    ) async {
      final fixture = integration.IntegrationFixture();
      await fixture.seed();
      await integration.mount(
        tester,
        fixture,
        const Size(426, 952),
        platform: TargetPlatform.iOS,
        mode: mode,
      );
      expect(find.byType(DailyOverviewCard), findsOneWidget);
      expect(
        tester
            .widget<DailyOverviewCard>(find.byType(DailyOverviewCard))
            .data
            .calories,
        640,
      );
      await integration.destination(tester, 1);
      expect(
        tester.widget<WorkoutsScreen>(find.byType(WorkoutsScreen)).checklist,
        isNotNull,
      );
      await visibleTap(tester, find.text('Exercises'));
      await visibleTap(tester, integration.key('checklist-set-0-0'));
      await integration.destination(tester, 0);
      expect(
        tester
            .widget<DailyOverviewCard>(find.byType(DailyOverviewCard))
            .data
            .checklist!
            .checked,
        1,
      );
      await tester.tap(integration.key('view-workout-streak'));
      await tester.pumpAndSettle();
      expect(
        find.text('Keep building your workout consistency!'),
        findsOneWidget,
      );
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      await integration.destination(tester, 2);
      await visibleTap(tester, find.text('Discover'));
      expect(
        tester
            .widget<MealRecommendationCard>(
              find.byType(MealRecommendationCard).first,
            )
            .refinedPresentation,
        isTrue,
      );
      await integration.destination(tester, 3);
      expect(find.byType(GroceryShoppingCard), findsOneWidget);
      await integration.destination(tester, 4);
      await visibleTap(tester, integration.key('profile-user-card'));
      expect(find.byType(ProfileFitnessDashboard), findsOneWidget);
      expect(find.byType(ProfileDashboardTile), findsNWidgets(8));
      expect(integration.key('profile-photo-camera'), findsOneWidget);
      expect(fixture.api.completionCalls, 0);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }
  for (final mode in [ThemeMode.dark, ThemeMode.light]) {
    testWidgets(
      'native Duo poses render current content and coordinated panels ${mode.name}',
      (tester) async {
        final fixture = integration.IntegrationFixture();
        await fixture.seed();
        for (final regions in [
          native.rightRegions,
          native.outerPortraitRegions,
          native.innerPortraitRegions,
        ]) {
          await integration.mount(
            tester,
            fixture,
            regions.size,
            platform: TargetPlatform.iOS,
            mode: mode,
            deviceProfile: DeviceLayoutProfile.iPhoneDuo,
            regions: regions,
            insets: regions.safeArea,
          );
          await integration.destination(tester, 0);
          final overview = tester.widget<DailyOverviewCard>(
            find.byType(DailyOverviewCard),
          );
          final wide = regions == native.rightRegions;
          expect(overview.stacked, wide);
          expect(overview.data.calories, 640);
          expect(find.byType(DashboardProgressCard), findsNothing);
          expect(
            tester
                .getSize(integration.key('daily-overview-body-metrics'))
                .height,
            lessThan(120),
          );
          if (wide) {
            final rings = tester.getRect(find.byType(DailyOverviewRings));
            final legend = tester.getRect(
              integration.key('dashboard-workout-action'),
            );
            final metrics = tester.getRect(
              integration.key('daily-overview-body-metrics'),
            );
            final calendar = tester.getRect(
              find.byType(MonthlyActivityCalendar),
            );
            final week = tester.getRect(find.byType(WeeklyWorkoutSchedule));
            expect(rings.width, greaterThanOrEqualTo(168));
            expect(legend.top, greaterThan(rings.bottom));
            expect(metrics.left, greaterThan(rings.right));
            expect(metrics.top, greaterThan(calendar.bottom));
            expect(calendar.top, greaterThan(week.bottom));
          }
          for (var index = 1; index < 5; index++) {
            await integration.destination(tester, index);
            expect(
              tester
                  .widget<FloatingBottomNavigationBar>(integration.nav)
                  .vertical,
              regions != native.innerPortraitRegions,
            );
            if (index == 1) {
              expect(
                tester
                    .widget<WorkoutsScreen>(find.byType(WorkoutsScreen))
                    .checklist,
                isNotNull,
              );
            }
            if (index == 2) {
              await visibleTap(tester, find.text('Discover'));
              expect(
                tester
                    .widget<MealRecommendationCard>(
                      find.byType(MealRecommendationCard).first,
                    )
                    .refinedPresentation,
                isTrue,
              );
              await visibleTap(
                tester,
                find.byType(MealRecommendationCard).first,
              );
              expect(integration.key('log-recommended-meal'), findsOneWidget);
              if (!wide) {
                await tester.pageBack();
                await tester.pumpAndSettle();
              }
            }
            if (index == 3) {
              expect(find.byType(GroceryShoppingCard), findsOneWidget);
              if (wide) {
                expect(
                  tester.getRect(integration.key('grocery-sidebar-all')).right,
                  lessThan(
                    tester
                        .getRect(integration.key('grocery-status-filters'))
                        .left,
                  ),
                );
              }
            }
            if (index == 4) {
              await visibleTap(tester, integration.key('profile-user-card'));
              final dashboard = tester.widget<ProfileFitnessDashboard>(
                find.byType(ProfileFitnessDashboard),
              );
              expect(find.byType(ProfileDashboardTile), findsNWidgets(8));
              if (wide) expect(dashboard.preferHorizontalHeader, isTrue);
              if (!wide) {
                await tester.pageBack();
                await tester.pumpAndSettle();
              }
            }
            expect(
              tester.takeException(),
              isNull,
              reason: '${regions.pose} destination $index',
            );
          }
        }
        expect(fixture.api.completionCalls, 0);
        expect(fixture.nutrition.writes, 1);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }
  testWidgets(
    'iOS unfolded logging, plans, grocery filters and Undo use shared controllers',
    (tester) async {
      final fixture = integration.IntegrationFixture();
      await fixture.seed();
      await integration.mount(
        tester,
        fixture,
        native.rightRegions.size,
        platform: TargetPlatform.iOS,
        deviceProfile: DeviceLayoutProfile.iPhoneDuo,
        regions: native.rightRegions,
        insets: native.rightRegions.safeArea,
      );
      await integration.destination(tester, 2);
      await visibleTap(tester, find.text('Discover'));
      await visibleTap(tester, find.byType(MealRecommendationCard).first);
      await visibleTap(tester, integration.key('log-recommended-meal'));
      await visibleTap(tester, integration.key('save-food'));
      expect(fixture.nutrition.rows.length, 2);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await visibleTap(tester, find.widgetWithText(Tab, 'My Plans'));
      await visibleTap(tester, integration.key('create-meal-plan'));
      await tester.enterText(
        integration.key('meal-plan-name'),
        'iOS shared plan',
      );
      await visibleTap(tester, integration.key('save-plan-name'));
      expect(fixture.nutrition.savedPlans.single.name, 'iOS shared plan');
      expect(integration.key('duo-meal-plans'), findsOneWidget);
      await integration.destination(tester, 3);
      final groceries = tester
          .widget<GroceryScreen>(find.byType(GroceryScreen))
          .controller!;
      final first = groceries.items.first;
      final before = groceries.items.length;
      await visibleTap(tester, find.byType(Checkbox).first);
      expect(groceries.purchasedCount, 1);
      expect(find.text('1 purchased'), findsOneWidget);
      final list = find.byKey(const PageStorageKey('duo-shopping-items'));
      tester
          .state<ScrollableState>(
            find.descendant(of: list, matching: find.byType(Scrollable)).first,
          )
          .position
          .jumpTo(0);
      await tester.pumpAndSettle();
      await visibleTap(tester, integration.key('grocery-filter-toBuy'));
      expect(find.byTooltip('Remove ${first.name}'), findsNothing);
      await visibleTap(tester, integration.key('grocery-filter-purchased'));
      await visibleTap(tester, find.byTooltip('Remove ${first.name}'));
      expect(groceries.items.length, before - 1);
      await visibleTap(tester, find.text('Undo'));
      expect(groceries.items.length, before);
      expect(groceries.purchasedCount, 1);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'native folding preserves checklist, timer, search and selected recipe',
    (tester) async {
      final fixture = integration.IntegrationFixture();
      await fixture.seed();
      Future<void> pose(DuoNavigationRegions regions, {bool settle = true}) =>
          integration.mount(
            tester,
            fixture,
            regions.size,
            settle: settle,
            platform: TargetPlatform.iOS,
            deviceProfile: DeviceLayoutProfile.iPhoneDuo,
            regions: regions,
            insets: regions.safeArea,
          );
      await pose(native.outerPortraitRegions);
      await integration.destination(tester, 1);
      await visibleTap(tester, find.text('Exercises'));
      final checklist = tester
          .widget<WorkoutExerciseList>(find.byType(WorkoutExerciseList))
          .checklist!;
      await visibleTap(tester, integration.key('checklist-set-0-0'));
      await pose(native.rightRegions);
      expect(
        tester
            .widget<WorkoutExerciseList>(find.byType(WorkoutExerciseList))
            .checklist,
        same(checklist),
      );
      expect(checklist.progress!.checked, 1);
      await visibleTap(tester, find.text('My Plan'));
      await startWorkout(tester);
      final session = tester
          .widget<WorkoutsScreen>(find.byType(WorkoutsScreen))
          .session!;
      await pose(native.innerPortraitRegions, settle: false);
      expect(
        tester.widget<WorkoutsScreen>(find.byType(WorkoutsScreen)).session,
        same(session),
      );
      expect(session.phase, WorkoutSessionPhase.running);
      session.pause();
      await tester.pumpAndSettle();
      await pose(native.rightRegions);
      await integration.destination(tester, 2);
      final nutrition = tester
          .widget<NutritionWorkspace>(find.byType(NutritionWorkspace))
          .controller;
      await visibleTap(tester, find.text('Discover'));
      await visibleTap(tester, find.byType(MealRecommendationCard).first);
      expect(integration.key('duo-nutrition-discover'), findsOneWidget);
      final listing = find.byWidgetPredicate(
        (widget) =>
            widget is ListView &&
            widget.key.toString().contains('nutrition-discover-'),
      );
      tester
          .state<ScrollableState>(
            find
                .descendant(of: listing, matching: find.byType(Scrollable))
                .first,
          )
          .position
          .jumpTo(0);
      await tester.pumpAndSettle();
      await tester.enterText(
        integration.key('discover-food-search'),
        'avocado',
      );
      await tester.pumpAndSettle();
      await pose(native.outerPortraitRegions);
      expect(
        tester
            .widget<TextField>(integration.key('discover-food-search'))
            .controller!
            .text,
        'avocado',
      );
      await pose(native.rightRegions);
      expect(integration.key('log-recommended-meal'), findsOneWidget);
      expect(
        tester
            .widget<NutritionWorkspace>(find.byType(NutritionWorkspace))
            .controller,
        same(nutrition),
      );
      expect(fixture.api.completionCalls, 0);
      expect(fixture.nutrition.writes, 1);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
}

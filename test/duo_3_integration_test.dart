import 'dart:io';
import 'dart:ui' as ui;

import 'package:digigym/models/daily_overview.dart';
import 'package:digigym/screens/home_screen.dart';
import 'package:digigym/screens/workouts_screen.dart';
import 'package:digigym/screens/grocery_screen.dart';
import 'package:digigym/screens/nutrition_workspace.dart';
import 'package:digigym/services/workout_session_controller.dart';
import 'package:digigym/theme/digigym_dashboard_theme.dart';
import 'package:digigym/widgets/daily_overview_card.dart';
import 'package:digigym/widgets/meal_recommendation_card.dart';
import 'package:digigym/widgets/duo_layout.dart';
import 'package:digigym/widgets/floating_bottom_navigation_bar.dart';
import 'package:digigym/widgets/profile_fitness_dashboard.dart';
import 'package:digigym/widgets/workout_exercise_list.dart';
import 'package:digigym_backend_client/digigym_backend_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fit_115_flows_test.dart' as fit;
import 'live_workout_ui_test.dart' show startWorkout;
import 'support/memory_nutrition_source.dart';
import 'support/memory_schedule_storage.dart';
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

const review = bool.fromEnvironment('DUO3_REVIEW');
const boundaryKey = ValueKey('duo3-capture');
final today = DateTime(2026, 11, 23, 12);
Finder key(String value) => find.byKey(ValueKey(value));
Finder get nav => find.byType(FloatingBottomNavigationBar);

Future<void> destination(WidgetTester tester, int index) async {
  final target = find.descendant(
    of: nav,
    matching: key('navigation-icon-$index'),
  );
  await tester.tap(
    find.ancestor(of: target, matching: find.byType(InkWell)).first,
  );
  await tester.pumpAndSettle();
  expect(tester.widget<FloatingBottomNavigationBar>(nav).selectedIndex, index);
}

class IntegrationFixture {
  final api = fit.FitApi();
  final nutrition = MemoryNutritionSource();
  final sessionStore = MemoryScheduleStorage();
  final checklistStore = MemoryScheduleStorage();
  final preferenceStore = MemoryScheduleStorage();
  final customWorkoutStore = MemoryScheduleStorage();
  final mealPlanPreferenceStore = MemoryScheduleStorage();
  final groceryStore = MemoryScheduleStorage();
  IntegrationFixture() {
    api.restoredProfile = fit.account()
      ..fitnessGoal = 'Build Muscle'
      ..fitnessLevel = 'Intermediate';
    api.workoutSchedules[fit.accountId] = [1, 3, 5];
    api.streak = 2;
    nutrition.ownerId = fit.accountId;
  }
  Future<void> seed() => nutrition
      .saveFood(
        name: 'Preview meal',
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
        consumedAt: today,
        category: 'Lunch',
        requestId: 'fixture',
      )
      .then((_) {});
}

Future<void> mount(
  WidgetTester tester,
  IntegrationFixture fixture,
  Size size, {
  ThemeMode mode = ThemeMode.dark,
  bool settle = true,
  double textScale = 1,
  TargetPlatform platform = TargetPlatform.android,
  DeviceLayoutProfile deviceProfile = DeviceLayoutProfile.standard,
  DuoNavigationRegions? regions,
  EdgeInsets insets = const EdgeInsets.only(bottom: 24),
  List<ui.DisplayFeature> features = const [],
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  final base = ThemeData(platform: platform);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: DigiGymDashboardTheme.light(base),
      darkTheme: DigiGymDashboardTheme.dark(base),
      themeMode: mode,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          displayFeatures: features,
          textScaler: TextScaler.linear(textScale),
          padding: insets,
          viewPadding: insets,
          systemGestureInsets: const EdgeInsets.only(bottom: 24),
        ),
        child: DuoPoseScope(
          deviceProfile: deviceProfile,
          navigationRegions: regions,
          observeNativeRegions: false,
          child: RepaintBoundary(key: boundaryKey, child: child!),
        ),
      ),
      home: HomeScreen(
        user: fixture.api.restoredProfile!,
        api: fixture.api,
        nutritionDataSource: fixture.nutrition,
        onLogout: () async {},
        onUpdateProfile: (_) {},
        clock: () => today,
        observeNativeRegions: false,
        deviceProfile: deviceProfile,
        navigationRegions: regions,
        workoutSessionStorage: fixture.sessionStore,
        workoutPreferenceStorage: fixture.preferenceStore,
        workoutChecklistStorage: fixture.checklistStore,
        customWorkoutStorage: fixture.customWorkoutStore,
        mealPlanPreferenceStorage: fixture.mealPlanPreferenceStore,
        groceryStorage: fixture.groceryStore,
      ),
    ),
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump(const Duration(milliseconds: 300));
  }
}

Future<void> capture(WidgetTester tester, String name) async {
  if (!review) return;
  await tester.runAsync(() async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(boundaryKey),
    );
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!
        .buffer
        .asUint8List();
    image.dispose();
    final folder = Directory(
      Platform.environment['DUO3_REVIEW_DIRECTORY'] ??
          '${Directory.systemTemp.path}/digigym-duo3-review',
    );
    await folder.create(recursive: true);
    await File('${folder.path}/$name.png').writeAsBytes(bytes);
  });
}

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

  for (final mode in [ThemeMode.dark, ThemeMode.light]) {
    testWidgets(
      'all current screens share one navigation in phone and wide layouts ${mode.name}',
      (tester) async {
        for (final size in [
          const Size(320, 700),
          const Size(426, 952),
          const Size(1280, 900),
          const Size(900, 1200),
        ]) {
          final fixture = IntegrationFixture();
          await fixture.seed();
          await mount(tester, fixture, size, mode: mode);
          for (var index = 0; index < 5; index++) {
            await destination(tester, index);
            expect(nav, findsOneWidget);
            expect(
              tester.widget<FloatingBottomNavigationBar>(nav).vertical,
              size.width >= 840,
            );
            if (index == 0) {
              expect(find.byType(DailyOverviewCard), findsOneWidget);
              expect(
                tester
                    .widget<DailyOverviewCard>(find.byType(DailyOverviewCard))
                    .data
                    .calories,
                640,
              );
            }
            if (index == 2) {
              expect(find.byType(NutritionWorkspace), findsOneWidget);
            }
            if (index == 3) expect(key('grocery-summary'), findsOneWidget);
            if (size == const Size(1280, 900) && mode == ThemeMode.dark) {
              await capture(
                tester,
                '0${index + 1}-unfolded-${['home', 'workout', 'meals', 'groceries', 'profile'][index]}-dark-fixture',
              );
            }
            if (size == const Size(426, 952) &&
                mode == ThemeMode.dark &&
                index < 2) {
              await capture(
                tester,
                '0${index + 7}-folded-${index == 0 ? 'home' : 'workout'}-dark-fixture',
              );
            }
            if (size == const Size(1280, 900) &&
                mode == ThemeMode.light &&
                index == 2) {
              await capture(tester, '09-unfolded-meals-light-fixture');
            }
            expect(
              tester.takeException(),
              isNull,
              reason: '$size $mode destination $index',
            );
          }
          final card = key('profile-user-card');
          await tester.ensureVisible(card);
          await tester.tap(card);
          await tester.pumpAndSettle();
          expect(find.byType(ProfileFitnessDashboard), findsOneWidget);
          expect(find.byType(ProfileDashboardTile), findsNWidgets(8));
          expect(key('profile-photo-camera'), findsOneWidget);
          if (size == const Size(1280, 900)) {
            await capture(
              tester,
              mode == ThemeMode.dark
                  ? '06-unfolded-profile-details-dark-fixture'
                  : '10-unfolded-profile-details-light-fixture',
            );
          }
          expect(tester.takeException(), isNull, reason: '$size $mode Details');
          expect(fixture.api.completionCalls, 0);
          expect(fixture.nutrition.writes, 1);
          await tester.pumpWidget(const SizedBox());
        }
      },
    );
  }

  testWidgets('startup waits for a nonempty Android surface', (tester) async {
    final fixture = IntegrationFixture();
    await mount(tester, fixture, Size.zero);
    expect(find.byType(DailyOverviewCard), findsNothing);
    tester.view.physicalSize = const Size(426, 952);
    await tester.pumpAndSettle();
    expect(find.byType(DailyOverviewCard), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'wide Home keeps dynamic rest and recovery, streak and history actions',
    (tester) async {
      final fixture = IntegrationFixture();
      await fixture.seed();
      await mount(tester, fixture, const Size(1280, 900));
      await destination(tester, 1);
      final schedule = tester
          .widget<WorkoutsScreen>(find.byType(WorkoutsScreen))
          .schedule!;
      await destination(tester, 0);
      for (final (days, kind) in [
        (<int>{0}, OverviewWorkoutDay.rest),
        (<int>{0, 1}, OverviewWorkoutDay.recovery),
      ]) {
        await schedule.save(days);
        await tester.pumpAndSettle();
        final data = tester
            .widget<DailyOverviewCard>(find.byType(DailyOverviewCard))
            .data;
        expect(data.workoutDay, kind);
        expect(data.workoutProgress, 0);
        expect(data.calories, 640);
        await tester.tap(key('view-workout-streak'));
        await tester.pumpAndSettle();
        expect(tester.widget<Text>(key('streak-count')).data, '2');
        expect(key('streak-today-status'), findsOneWidget);
        await tester.tap(find.byTooltip('Close'));
        await tester.pumpAndSettle();
      }
      expect(fixture.api.recordedDays, isEmpty);
      expect(fixture.api.completionCalls, 0);
      expect(fixture.nutrition.writes, 1);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'wide recipe logging, meal plans and grocery Undo use their shared state',
    (tester) async {
      final fixture = IntegrationFixture();
      await fixture.seed();
      await mount(tester, fixture, const Size(1280, 900));
      await destination(tester, 2);
      await fit.visibleTap(tester, find.text('Discover'));
      await fit.visibleTap(tester, find.byType(MealRecommendationCard).first);
      expect(tester.takeException(), isNull);
      await fit.visibleTap(tester, key('log-recommended-meal'));
      await fit.visibleTap(tester, key('save-food'));
      expect(fixture.nutrition.rows.length, 2);
      expect(fixture.nutrition.rows.last.calories, 640);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await fit.visibleTap(tester, find.text('My Plans'));
      await fit.visibleTap(tester, key('create-meal-plan'));
      await tester.enterText(key('meal-plan-name'), 'Wide plan');
      await fit.visibleTap(tester, key('save-plan-name'));
      expect(fixture.nutrition.savedPlans.single.name, 'Wide plan');
      expect(fixture.nutrition.rows.length, 2);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await destination(tester, 3);
      final groceries = tester
          .widget<GroceryScreen>(find.byType(GroceryScreen))
          .controller!;
      final before = groceries.items.length;
      final name = groceries.items.first.name;
      await fit.visibleTap(tester, find.byTooltip('Remove $name'));
      expect(groceries.items.length, before - 1);
      await fit.visibleTap(tester, find.text('Undo'));
      expect(groceries.items.length, before);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'checklist, active timer, nutrition and grocery state survive width changes',
    (tester) async {
      final fixture = IntegrationFixture();
      await fixture.seed();
      await mount(tester, fixture, const Size(426, 952));
      await destination(tester, 1);
      await fit.visibleTap(tester, find.text('Exercises'));
      final checklist = tester
          .widget<WorkoutExerciseList>(find.byType(WorkoutExerciseList))
          .checklist!;
      await fit.visibleTap(tester, key('checklist-set-0-0'));
      expect(checklist.progress!.checked, 1);
      tester.view.physicalSize = const Size(1280, 900);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<WorkoutExerciseList>(find.byType(WorkoutExerciseList))
            .checklist,
        same(checklist),
      );
      expect(checklist.progress!.checked, 1);
      await fit.visibleTap(tester, find.text('My Plan'));
      await startWorkout(tester);
      final session = tester
          .widget<WorkoutsScreen>(find.byType(WorkoutsScreen))
          .session!;
      expect(session.phase, WorkoutSessionPhase.running);
      tester.view.physicalSize = const Size(900, 1200);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        tester.widget<WorkoutsScreen>(find.byType(WorkoutsScreen)).session,
        same(session),
      );
      expect(session.phase, WorkoutSessionPhase.running);
      session.pause();
      await tester.pumpAndSettle();
      await destination(tester, 2);
      final nutrition = tester
          .widget<NutritionWorkspace>(find.byType(NutritionWorkspace))
          .controller;
      await fit.visibleTap(tester, find.text('Discover'));
      await tester.enterText(key('discover-food-search'), 'avocado');
      await tester.pumpAndSettle();
      tester.view.physicalSize = const Size(426, 952);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<NutritionWorkspace>(find.byType(NutritionWorkspace))
            .controller,
        same(nutrition),
      );
      expect(
        tester.widget<TextField>(key('discover-food-search')).controller!.text,
        'avocado',
      );
      expect(nutrition.entries.single.calories, 640);
      await destination(tester, 3);
      final groceries = tester
          .widget<GroceryScreen>(find.byType(GroceryScreen))
          .controller!;
      await fit.visibleTap(tester, find.byType(Checkbox).first);
      expect(groceries.purchasedCount, 1);
      tester.view.physicalSize = const Size(1280, 900);
      await tester.pumpAndSettle();
      expect(
        tester.widget<GroceryScreen>(find.byType(GroceryScreen)).controller,
        same(groceries),
      );
      expect(groceries.purchasedCount, 1);
      expect(fixture.nutrition.writes, 1);
      expect(fixture.api.completionCalls, 0);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'reported vertical hinge separates panels and pushed details avoid it',
    (tester) async {
      // Synthetic layout data only; no physical Duo hinge coordinates are assumed.
      const hinge = Rect.fromLTWH(600, 0, 24, 900);
      final fixture = IntegrationFixture();
      await fixture.seed();
      await mount(
        tester,
        fixture,
        const Size(1280, 900),
        features: const [
          ui.DisplayFeature(
            bounds: hinge,
            type: ui.DisplayFeatureType.hinge,
            state: ui.DisplayFeatureState.unknown,
          ),
        ],
      );
      for (var index = 0; index < 5; index++) {
        await destination(tester, index);
        expect(nav, findsOneWidget);
        for (final element
            in find.byType(IconButton).hitTestable().evaluate()) {
          expect(
            tester.getRect(find.byWidget(element.widget)).overlaps(hinge),
            isFalse,
            reason: 'destination $index icon',
          );
        }
        for (final element
            in find.byType(FilledButton).hitTestable().evaluate()) {
          expect(
            tester.getRect(find.byWidget(element.widget)).overlaps(hinge),
            isFalse,
            reason: 'destination $index action',
          );
        }
        expect(
          tester.takeException(),
          isNull,
          reason: 'hinge destination $index',
        );
      }
      await tester.tap(key('profile-user-card'));
      await tester.pumpAndSettle();
      for (final element in find.byType(ProfileDashboardTile).evaluate()) {
        final tile = element.widget as ProfileDashboardTile;
        expect(
          tester.getRect(find.byWidget(element.widget)).overlaps(hinge),
          isFalse,
          reason: '${tile.id} ${tester.getRect(find.byWidget(element.widget))}',
        );
      }
      await tester.tap(key('profile-photo-camera'));
      await tester.pumpAndSettle();
      expect(find.text('Profile Picture'), findsOneWidget);
      expect(
        tester.getRect(find.byType(Scaffold).last).right,
        lessThanOrEqualTo(hinge.left),
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  test('horizontal fold and enlarged text select an unobstructed region', () {
    const feature = ui.DisplayFeature(
      bounds: Rect.fromLTWH(0, 500, 1000, 20),
      type: ui.DisplayFeatureType.hinge,
      state: ui.DisplayFeatureState.unknown,
    );
    final geometry = DuoWindowGeometry.resolve(
      const MediaQueryData(size: Size(1000, 1100), displayFeatures: [feature]),
    )!;
    expect(geometry.content.overlaps(feature.bounds), isFalse);
    if (geometry.rail != null) {
      expect(geometry.rail!.overlaps(feature.bounds), isFalse);
    }
    const vertical = ui.DisplayFeature(
      bounds: Rect.fromLTWH(600, 0, 24, 900),
      type: ui.DisplayFeatureType.hinge,
      state: ui.DisplayFeatureState.unknown,
    );
    final largeText = DuoWindowGeometry.resolve(
      const MediaQueryData(
        size: Size(1280, 900),
        displayFeatures: [vertical],
        textScaler: TextScaler.linear(3),
      ),
    )!;
    expect(largeText.content.overlaps(vertical.bounds), isFalse);
  });
}

import 'package:digigym/models/meal.dart';
import 'package:digigym/models/user_profile.dart';
import 'package:digigym/screens/meal_details_screen.dart';
import 'package:digigym/screens/meal_page.dart';
import 'package:digigym/screens/workouts_screen.dart';
import 'package:digigym/services/workout_session_controller.dart';
import 'package:digigym/widgets/dashboard_card_action.dart';
import 'package:digigym/widgets/duo_layout.dart';
import 'package:digigym/widgets/floating_bottom_navigation_bar.dart';
import 'package:digigym/widgets/meal_nutrition_summary.dart';
import 'package:digigym/widgets/workout_week_view.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_home_layout_test.dart' as home;
import 'fit_115_flows_test.dart' show app, visibleTap;
import 'live_workout_ui_test.dart'
    show
        countdown,
        countdownGlyphs,
        controlBounds,
        startWorkout,
        tapWithCountdown;
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

const labels = ['Home', 'Workout', 'Meals', 'Groceries', 'Profile'];
final navigation = find.byType(FloatingBottomNavigationBar);
final sidePill = named('duo-navigation-pill');
final mealPage = find.byType(MealPage);
final details = find.byType(MealDetailsContent);
const dayHint = 'Tap a day to view its workout or rest day.';

List<Meal> recommendations(WidgetTester tester) =>
    tester.widget<MealPage>(mealPage).getMeals();

Finder mealCard(Meal meal) => named('meal-${meal.id}');
Finder mealButton(Meal meal) =>
    find.descendant(of: mealCard(meal), matching: find.byType(InkWell));

Finder named(String key) => find.byKey(ValueKey(key));
Finder destination(int index) => named('navigation-icon-$index');
Finder destinationButton(int index) =>
    find.ancestor(of: destination(index), matching: find.byType(InkWell)).first;

void configureView(WidgetTester tester) {
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetPadding);
  addTearDown(tester.view.resetViewPadding);
}

void expectAdjacent(WidgetTester tester, Finder first, Finder second) {
  final left = tester.getRect(first);
  final right = tester.getRect(second);
  expect(right.left - left.right, closeTo(DuoLayout.columnGap, .01));
  expect(right.top, closeTo(left.top, .01));
  expect(right.right, lessThan(tester.getTopLeft(sidePill).dx + .01));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadWorkoutVisualFonts);

  test(
    'model identification accepts only an exact native iPhone Duo',
    () async {
      const channel = MethodChannel('digigym/device_layout');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      String? hardware = 'iPhone19,4';
      var calls = 0;
      var missing = false;
      messenger.setMockMethodCallHandler(channel, (call) async {
        expect(call.method, 'hardwareModel');
        calls++;
        if (missing) throw MissingPluginException();
        return hardware;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      try {
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        expect(
          await DeviceLayoutProfile.detect(),
          DeviceLayoutProfile.iPhoneDuo,
        );
        for (final model in [
          'iPhone18,4',
          'iPhone19,2',
          'iPad17,3',
          '',
          null,
        ]) {
          hardware = model;
          expect(
            await DeviceLayoutProfile.detect(),
            DeviceLayoutProfile.standard,
          );
        }
        missing = true;
        expect(
          await DeviceLayoutProfile.detect(),
          DeviceLayoutProfile.standard,
        );

        hardware = 'iPhone19,4';
        calls = 0;
        debugDefaultTargetPlatformOverride = TargetPlatform.android;
        expect(
          await DeviceLayoutProfile.detect(),
          DeviceLayoutProfile.standard,
        );
        expect(calls, 0);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    },
  );

  for (final theme in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('Duo landscape lays out all five tabs in ${theme.name}', (
      tester,
    ) async {
      configureView(tester);
      home.setViewport(tester, home.innerLandscape);
      await home.pumpHome(tester, home.homeApi(), mode: theme);

      final pill = tester.getRect(sidePill);
      expect(pill.size, const Size(56, 252));
      expect(pill.bottom, 669 - 34 - 8);
      expect(pill.center.dx, 903);
      expect(pill.top, greaterThan(669 / 2));
      expectAdjacent(tester, home.progress, home.schedule);
      for (final (index, label) in labels.indexed) {
        expect(
          find.descendant(of: navigation, matching: find.text(label)),
          findsNothing,
        );
        final tapTarget = destinationButton(index);
        expect(tester.getSize(tapTarget), const Size.square(48));
        expect(tapTarget.hitTestable(), findsOneWidget);
        final semanticLabel = find.descendant(
          of: navigation,
          matching: find.bySemanticsLabel(label),
        );
        expect(semanticLabel, findsOneWidget);
      }

      await visibleTap(tester, destinationButton(1));
      expectAdjacent(
        tester,
        named('workout-featured'),
        find.byType(WorkoutWeekView),
      );
      expect(find.byTooltip('Start Workout'), findsOneWidget);
      expect(find.text(dayHint), findsNothing);
      final scheduleTitle = tester.widget<Text>(find.text('Weekly Schedule'));
      final preview = find.text('Exercise preview');
      expect(tester.widget<Text>(preview).style, scheduleTitle.style);
      expect(
        tester.getTopLeft(preview).dy,
        tester.getBottomRight(find.byType(WorkoutWeekView)).dy + 16,
      );
      expect(tester.getTopLeft(find.text('Workout')).dx, 20);

      await visibleTap(tester, destinationButton(2));
      expect(tester.getTopLeft(find.text('Meals')).dx, 20);
      final meals = recommendations(tester);
      expect(
        tester.getTopLeft(mealCard(meals.first)).dx,
        tester.getTopLeft(named('daily-nutrition')).dx,
      );
      expect(
        tester.getTopLeft(mealCard(meals[1])).dy,
        greaterThan(tester.getBottomRight(mealCard(meals.first)).dy),
      );
      expect(find.text('Select a meal to view its details.'), findsOneWidget);

      await visibleTap(tester, destinationButton(3));
      expect(tester.getTopLeft(find.text('Groceries')).dx, 20);
      final categories = [
        for (final category in GroceryCategory.values)
          if (named('grocery-category-${category.name}').evaluate().isNotEmpty)
            named('grocery-category-${category.name}'),
      ];
      expect(categories.length, greaterThanOrEqualTo(2));
      expectAdjacent(tester, categories[0], categories[1]);
      expect(named('grocery-add').hitTestable(), findsOneWidget);

      await visibleTap(tester, destinationButton(4));
      expect(tester.getTopLeft(find.text('Profile')).dx, 20);
      expectAdjacent(
        tester,
        named('profile-user-card'),
        named('profile-settings-menu'),
      );
      final glow = find.descendant(
        of: destination(4),
        matching: named('navigation-icon-glow'),
      );
      expect(glow, findsOneWidget);

      home.setViewport(tester, home.closed);
      await tester.pumpAndSettle();
      expect(sidePill, findsNothing);
      expect(home.featuredStatistics, findsNothing);
      expect(named('profile-user-card'), findsOneWidget);
      expect(tester.widget<AppBar>(find.byType(AppBar)).centerTitle, isNull);
      expect(
        tester.widget<FloatingBottomNavigationBar>(navigation).selectedIndex,
        4,
      );
      expect(
        find.descendant(of: navigation, matching: find.text('Profile')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    for (final (name, index) in [('workout', 1), ('meals', 2)]) {
      testWidgets('Duo $name golden ${theme.name}', (tester) async {
        configureView(tester);
        home.setViewport(tester, home.innerLandscape);
        final shadows = debugDisableShadows;
        debugDisableShadows = false;
        try {
          await home.pumpHome(tester, home.homeApi(), mode: theme);
          await visibleTap(tester, destinationButton(index));
          if (index == 2) {
            await visibleTap(tester, mealButton(recommendations(tester).first));
          }
          await tester.runAsync(
            () => precacheImage(
              const AssetImage('assets/images/digigym_workout_icon.png'),
              tester.element(navigation),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          await expectLater(
            find.byType(MaterialApp),
            matchesGoldenFile(
              'goldens/duo_${name}_inner_landscape_${theme.name}.png',
            ),
          );
        } finally {
          debugDisableShadows = shadows;
        }
      });
    }
  }

  testWidgets('Duo Meals shares details and keeps selection across rotation', (
    tester,
  ) async {
    configureView(tester);
    home.setViewport(tester, home.innerLandscape);
    await home.pumpHome(tester, home.homeApi());
    await visibleTap(tester, destinationButton(2));
    final [first, second, ...] = recommendations(tester);
    final ingredients = find.text('Ingredients');

    await visibleTap(tester, mealButton(first));
    expect(
      tester.widget<DashboardCardAction>(mealCard(first)).selected,
      isTrue,
    );
    expect(tester.widget<MealDetailsContent>(details).meal.id, first.id);
    expect(find.byType(MealDetailsScreen), findsNothing);
    expect(
      tester.getTopLeft(details).dx,
      greaterThan(tester.getBottomRight(mealCard(first)).dx),
    );
    expect(
      find.descendant(of: details, matching: find.text(first.description)),
      findsOneWidget,
    );

    await visibleTap(tester, mealButton(second));
    final detailMeal = tester.widget<MealDetailsContent>(details).meal;
    expect(detailMeal.id, second.id);
    expect(
      tester.widget<DashboardCardAction>(mealCard(first)).selected,
      isFalse,
    );
    expect(
      tester.widget<DashboardCardAction>(mealCard(second)).selected,
      isTrue,
    );
    expect(ingredients, findsOneWidget);
    expect(
      find.descendant(
        of: details,
        matching: find.text('Serving: ${second.serving}'),
      ),
      findsOneWidget,
    );
    final macros = find.descendant(
      of: details,
      matching: find.byType(MealNutritionSummary),
    );
    expect(tester.widget<MealNutritionSummary>(macros).meal, same(detailMeal));
    expect(
      tester.widget<FloatingBottomNavigationBar>(navigation).selectedIndex,
      2,
    );

    for (final viewport in [
      home.closedLandscape,
      home.innerPortrait,
      home.innerLandscape,
    ]) {
      home.setViewport(tester, viewport);
      await tester.pumpAndSettle();
      if (viewport == home.innerLandscape) {
        expect(tester.widget<MealDetailsContent>(details).meal.id, second.id);
      } else {
        expect(details, findsNothing);
      }
    }

    home.setViewport(tester, home.innerPortrait);
    await tester.pumpAndSettle();
    await visibleTap(tester, mealButton(first));
    expect(find.byType(MealDetailsScreen), findsOneWidget);
    expect(tester.widget<MealDetailsContent>(details).embedded, isFalse);
    expect(tester.widget<MealDetailsContent>(details).meal.id, first.id);

    home.setViewport(tester, home.innerLandscape);
    await tester.pumpAndSettle();
    expect(find.byType(MealDetailsScreen), findsOneWidget);
    await visibleTap(tester, find.byTooltip('Back'));
    expect(find.byType(MealDetailsScreen), findsNothing);
    expect(tester.widget<MealDetailsContent>(details).meal.id, first.id);
    expect(tester.widget<MealDetailsContent>(details).embedded, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Duo Meals has independently scrollable panes at 3x text', (
    tester,
  ) async {
    configureView(tester);
    tester.platformDispatcher.textScaleFactorTestValue = 3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    home.setViewport(tester, home.innerLandscape);
    await home.pumpHome(tester, home.homeApi());
    await visibleTap(tester, destinationButton(2));
    final first = recommendations(tester).first;
    final browserScroll = find
        .descendant(of: mealPage, matching: find.byType(Scrollable))
        .first;
    await tester.scrollUntilVisible(
      mealButton(first),
      180,
      scrollable: browserScroll,
    );
    await visibleTap(tester, mealButton(first));
    final browserPosition = tester
        .state<ScrollableState>(browserScroll)
        .position;
    final browserOffset = browserPosition.pixels;
    final detailScroll = find.descendant(
      of: details,
      matching: find.byType(Scrollable),
    );
    final detailPosition = tester.state<ScrollableState>(detailScroll).position;
    final detailHeading = find.descendant(
      of: details,
      matching: find.text(first.name),
    );
    final detailFocus = Focus.of(tester.element(detailHeading));
    expect(detailFocus.skipTraversal, isFalse);
    detailFocus.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
    await tester.pumpAndSettle();
    expect(detailPosition.pixels, greaterThan(0));
    expect(browserPosition.pixels, browserOffset);

    await tester.scrollUntilVisible(
      find.text('Ingredients'),
      180,
      scrollable: detailScroll,
    );
    expect(find.text('Ingredients').hitTestable(), findsOneWidget);
    expect(browserPosition.pixels, browserOffset);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Duo Meals keeps the empty state and does not leak a selection', (
    tester,
  ) async {
    configureView(tester);
    home.setViewport(tester, home.innerLandscape);
    final profile = home.homeApi().restoredProfile!;
    Future<void> pumpMeals(String email, List<Meal>? meals) async {
      await tester.pumpWidget(
        app(
          DuoLayout(
            sideNavigation: true,
            child: MealPage(
              user: UserProfile(
                name: profile.name,
                email: email,
                fitnessGoal: profile.fitnessGoal,
              ),
              recommendations: meals,
            ),
          ),
          platform: TargetPlatform.iOS,
          mode: ThemeMode.dark,
        ),
      );
      await tester.pumpAndSettle();
    }

    await pumpMeals(profile.email, null);
    final first = recommendations(tester).first;
    await visibleTap(tester, mealButton(first));
    expect(details, findsOneWidget);
    await pumpMeals(profile.email, []);
    expect(named('meals-empty'), findsOneWidget);
    expect(details, findsNothing);
    await pumpMeals('another-account@example.test', null);
    expect(find.text('Select a meal to view its details.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'a short Duo keeps the side bar and uses the compact Meals list',
    (tester) async {
      configureView(tester);
      const size = Size(951, 345);
      home.setViewport(tester, (
        size: size,
        padding: home.innerLandscape.padding,
      ));
      await home.pumpHome(
        tester,
        home.homeApi(),
        navigationRegions: const DuoNavigationRegions(
          size: size,
          safeArea: EdgeInsets.only(right: 84, bottom: 34),
          edge: DuoNavigationEdge.right,
          occlusions: [Rect.fromLTWH(867, 0, 84, 50)],
        ),
      );
      expect(sidePill, findsOneWidget);
      await visibleTap(tester, destinationButton(2));
      expect(find.text('Select a meal to view its details.'), findsNothing);
      final first = recommendations(tester).first;
      await tester.scrollUntilVisible(mealButton(first), 150);
      await visibleTap(tester, mealButton(first));
      expect(find.byType(MealDetailsScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'native edge events move one selected pill and reject stale frames',
    (tester) async {
      configureView(tester);
      const channel = 'digigym/duo_navigation_regions';
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(
        const MethodChannel(channel),
        (_) async => null,
      );
      addTearDown(
        () => messenger.setMockMethodCallHandler(
          const MethodChannel(channel),
          null,
        ),
      );

      Future<void> emitGeometry(List<num> geometry) async {
        await messenger.handlePlatformMessage(
          channel,
          const StandardMethodCodec().encodeSuccessEnvelope(geometry),
          (_) {},
        );
        await tester.pumpAndSettle();
      }

      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      try {
        home.setViewport(tester, home.innerLandscape);
        await home.pumpHome(tester, home.homeApi(), navigationRegions: null);
        expect(sidePill, findsNothing);
        await emitGeometry([951, 669, 0, 0, 84, 34, 2, 1, 867, 0, 84, 124]);
        expect(
          tester.getRect(sidePill),
          const Rect.fromLTWH(875, 375, 56, 252),
        );
        await visibleTap(tester, destinationButton(3));

        home.setViewport(tester, home.closedLandscape);
        await tester.pumpAndSettle();
        expect(sidePill, findsNothing);
        await emitGeometry([678, 466, 84, 0, 0, 34, 1, 1, 0, 0, 84, 82]);
        expect(tester.getRect(sidePill), const Rect.fromLTWH(20, 172, 56, 252));
        expect(tester.getRect(named('grocery-summary')).left, greaterThan(84));
        expect(
          tester.widget<FloatingBottomNavigationBar>(navigation).selectedIndex,
          3,
        );
        await visibleTap(tester, destinationButton(4));
        expect(
          tester.getRect(named('profile-user-card')).left,
          greaterThan(84),
        );

        await emitGeometry([678, 466, 84, 0, 0, 34, 1, 1, 0, 384, 84, 82]);
        expect(sidePill, findsNothing);
        await emitGeometry([678, 466, 84, 0, 0, 34, 0, 0]);
        expect(sidePill, findsNothing);
        expect(
          tester.widget<FloatingBottomNavigationBar>(navigation).selectedIndex,
          4,
        );
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    },
  );

  test(
    'centers on UIKit status geometry or the full strip with fixed height',
    () {
      const viewport = MediaQueryData(
        size: Size(951, 669),
        padding: EdgeInsets.only(right: 84, bottom: 34),
        viewPadding: EdgeInsets.only(right: 84, bottom: 34),
      );
      const geometry = DuoNavigationRegions(
        size: Size(951, 669),
        safeArea: EdgeInsets.only(right: 84, bottom: 34),
        edge: DuoNavigationEdge.right,
        occlusions: [Rect.fromLTWH(871, 0, 80, 124)],
      );
      expect(
        geometry.pillFrame(viewport),
        const Rect.fromLTWH(883, 375, 56, 252),
      );
      expect(
        home.rightRegions.pillFrame(viewport),
        const Rect.fromLTWH(875, 375, 56, 252),
      );
      expect(
        geometry.pillFrame(
          viewport.copyWith(
            systemGestureInsets: const EdgeInsets.only(right: 24),
          ),
        ),
        isNull,
      );
      expect(
        geometry.pillFrame(
          viewport.copyWith(viewInsets: const EdgeInsets.only(bottom: 400)),
        ),
        isNull,
      );
      const smallCamera = DuoNavigationRegions(
        size: Size(951, 669),
        safeArea: EdgeInsets.only(right: 84, bottom: 34),
        edge: DuoNavigationEdge.right,
        occlusions: [Rect.fromLTWH(925, 12, 26, 48)],
      );
      expect(
        smallCamera.pillFrame(viewport),
        const Rect.fromLTWH(875, 375, 56, 252),
      );
    },
  );

  testWidgets('a short verified Duo keeps every destination reachable', (
    tester,
  ) async {
    configureView(tester);
    home.setViewport(tester, (
      size: const Size(760, 255),
      padding: const FakeViewPadding(right: 84, bottom: 34),
    ));
    await home.pumpHome(tester, home.homeApi());
    expect(sidePill, findsNothing);
    for (var index = 0; index < labels.length; index++) {
      expect(destinationButton(index).hitTestable(), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });

  for (final (name, size, platform) in [
    ('standard iPhone', const Size(951, 669), TargetPlatform.iOS),
    ('iPhone Air', const Size(912, 420), TargetPlatform.iOS),
    ('iPad', const Size(1194, 834), TargetPlatform.iOS),
    ('Pixel', const Size(952, 426), TargetPlatform.android),
  ]) {
    testWidgets('$name retains the standard landscape shell and layouts', (
      tester,
    ) async {
      configureView(tester);
      home.setViewport(tester, (
        size: size,
        padding: const FakeViewPadding(bottom: 24),
      ));
      await home.pumpHome(
        tester,
        home.homeApi(),
        deviceProfile: DeviceLayoutProfile.standard,
        platform: platform,
      );
      expect(sidePill, findsNothing);
      expect(home.featuredStatistics, findsNothing);
      expect(tester.getSize(home.schedule).width, lessThanOrEqualTo(640));
      expect(
        tester.getTopLeft(home.schedule).dx,
        tester.getTopLeft(home.progress).dx,
      );
      expect(
        tester.getTopLeft(home.schedule).dy,
        greaterThan(tester.getBottomRight(home.progress).dy),
      );
      expect(
        find.descendant(of: navigation, matching: find.text('Home')),
        findsOneWidget,
      );
      await visibleTap(tester, destinationButton(1));
      expect(find.text(dayHint), findsOneWidget);
      expect(
        tester.getTopLeft(find.byType(WorkoutWeekView)).dy,
        greaterThan(tester.getBottomRight(named('workout-featured')).dy),
      );
      for (final index in [2, 3]) {
        await visibleTap(tester, destinationButton(index));
        expect(find.byType(DuoCardGrid), findsNothing);
      }
      await visibleTap(tester, destinationButton(4));
      expect(
        tester.getTopLeft(named('profile-settings-menu')).dy,
        greaterThan(tester.getBottomRight(named('profile-user-card')).dy),
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('paused and overtime workouts retain their approved geometry', (
    tester,
  ) async {
    configureView(tester);
    home.setViewport(tester, home.innerLandscape);
    final api = home.homeApi();
    var elapsed = Duration.zero;
    await home.pumpHome(tester, api, workoutClock: () => elapsed);
    await visibleTap(tester, destinationButton(1));
    await startWorkout(tester);
    final session = tester
        .widget<WorkoutsScreen>(find.byType(WorkoutsScreen))
        .session!;
    final visibleGlyphHeight = tester.getSize(countdownGlyphs.first).height;
    final runningBounds = controlBounds(tester);
    elapsed = const Duration(seconds: 20);
    await tapWithCountdown(tester, named('pause-resume-workout'));
    expect(controlBounds(tester), runningBounds);
    expect(session.phase, WorkoutSessionPhase.paused);

    home.setViewport(tester, home.closedLandscape);
    elapsed += const Duration(minutes: 2);
    await tester.pumpAndSettle();
    expect(session.elapsed, const Duration(seconds: 20));
    expect(tester.getSize(countdownGlyphs.first).height, visibleGlyphHeight);

    await tapWithCountdown(tester, named('pause-resume-workout'));
    elapsed += session.planned;
    home.setViewport(tester, home.innerPortrait);
    await tester.pump(const Duration(milliseconds: 32));
    expect(session.elapsed - session.planned, const Duration(seconds: 20));
    expect(find.bySemanticsLabel(RegExp(r'^\+.* overtime$')), findsOneWidget);

    home.setViewport(tester, home.innerLandscape);
    await tester.pump(const Duration(milliseconds: 32));
    expect(
      tester.widget<WorkoutsScreen>(find.byType(WorkoutsScreen)).session,
      same(session),
    );
    expect(tester.getSize(countdownGlyphs.first).height, visibleGlyphHeight);
    expect(countdown, findsOneWidget);
    expect(session.phase, WorkoutSessionPhase.running);
    expect(api.completionCalls, 0);
    expect(tester.takeException(), isNull);
  });
}

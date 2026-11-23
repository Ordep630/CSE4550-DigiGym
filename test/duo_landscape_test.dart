import 'package:digigym/models/meal.dart';
import 'package:digigym/models/user_profile.dart';
import 'package:digigym/screens/grocery_screen.dart';
import 'package:digigym/screens/meal_details_screen.dart';
import 'package:digigym/screens/meal_page.dart';
import 'package:digigym/screens/workouts_screen.dart';
import 'package:digigym/services/workout_session_controller.dart';
import 'package:digigym/widgets/duo_layout.dart';
import 'package:digigym/widgets/daily_overview_card.dart';
import 'package:digigym/widgets/floating_bottom_navigation_bar.dart';
import 'package:digigym/widgets/meal_nutrition_summary.dart';
import 'package:digigym/widgets/meal_recommendation_card.dart';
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
import 'workouts_screen_test.dart' show swipeWorkout, verticalScrollables;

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
Finder planPane(String account, String pane) =>
    find.byKey(PageStorageKey(('duo-workout-plan', account, pane)));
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
      final segments = named('workout-segments');
      final pages = named('workout-pages');
      final heading = find.text('Workout');
      final header = tester.getRect(segments);
      expect(header.width, 460);
      expect(header.center.dx, tester.getCenter(pages).dx);
      expect(tester.getBottomRight(heading).dy, lessThan(header.top));
      expect(tester.getTopLeft(heading).dy, closeTo(20, 2));
      expect(
        header.top,
        tester.getRect(named('open-workout-history')).bottom + 6,
      );
      expect(tester.getRect(named('workout-featured')).top, header.bottom + 24);
      expectAdjacent(
        tester,
        named('workout-featured'),
        find.byType(WorkoutWeekView),
      );
      expect(find.byTooltip('Start Workout'), findsOneWidget);
      expect(find.text(dayHint), findsNothing);
      final scheduleTitle = tester.widget<Text>(find.text('Weekly Schedule'));
      final preview = find.text('Exercise preview');
      final notice = named('workout-timing-notice');
      expect(
        tester.widget<Text>(notice).data,
        'Estimated time includes warm-up, cool-down, and rests. Actual time may vary.',
      );
      expect(tester.getTopLeft(notice).dx, tester.getTopLeft(preview).dx);
      expect(
        tester.getTopLeft(notice).dy,
        greaterThan(tester.getBottomRight(preview).dy),
      );
      expect(find.text('View all exercises'), findsNothing);
      expect(tester.widget<Text>(preview).style, scheduleTitle.style);
      expect(
        tester.getTopLeft(preview).dy,
        tester.getBottomRight(find.byType(WorkoutWeekView)).dy + 16,
      );
      expect(tester.getTopLeft(find.text('Workout')).dx, 20);
      final scroll = Scrollable.of(tester.element(notice)).position;
      scroll.jumpTo(scroll.maxScrollExtent);
      await tester.pumpAndSettle();
      expect(tester.getRect(segments), header);
      expect(tester.getTopLeft(pages).dy, greaterThan(header.bottom));
      final viewport = tester.getRect(pages);
      expect(viewport.bottom, home.innerLandscape.size.height - 34);
      expect(
        tester.getRect(notice).bottom,
        lessThanOrEqualTo(viewport.bottom - 20),
      );

      await visibleTap(tester, destinationButton(2));
      expect(tester.getTopLeft(find.text('Meals')).dx, 20);
      expect(tester.getTopLeft(find.text('Meals')).dy, closeTo(20, 2));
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
      expect(tester.getTopLeft(find.text('Groceries')).dy, closeTo(20, 2));
      final overview = named('duo-grocery-overview');
      final shoppingList = named('duo-grocery-list');
      expectAdjacent(tester, overview, shoppingList);
      final left = tester.getRect(overview);
      final right = tester.getRect(shoppingList);
      expect(left.width / (left.width + right.width), closeTo(.34, .01));
      expect(left.bottom, right.bottom);
      expect(right.bottom, lessThan(home.innerLandscape.size.height - 34));
      expect(find.byType(DuoCardGrid), findsNothing);
      expect(find.text('YOUR SHOPPING LIST'), findsOneWidget);
      expect(named('grocery-add').hitTestable(), findsOneWidget);

      await visibleTap(tester, destinationButton(4));
      expect(tester.getTopLeft(find.text('Profile')).dx, 20);
      expect(tester.getTopLeft(find.text('Profile')).dy, closeTo(20, 2));
      final identity = tester.getRect(named('profile-user-card'));
      final menu = tester.getRect(named('profile-settings-menu'));
      final detail = tester.getRect(named('duo-profile-detail'));
      expect(menu.top, greaterThan(identity.bottom));
      expect(detail.left - identity.right, closeTo(DuoLayout.columnGap, .01));
      expect(
        identity.width / (identity.width + detail.width),
        closeTo(.38, .01),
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

    for (final (name, index) in [
      ('workout', 1),
      ('meals', 2),
      ('groceries', 3),
      ('profile', 4),
    ]) {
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

  testWidgets('Duo shopping filters categories and preserves the All order', (
    tester,
  ) async {
    configureView(tester);
    home.setViewport(tester, home.innerLandscape);
    await home.pumpHome(tester, home.homeApi());
    await visibleTap(tester, destinationButton(3));
    final controller = tester
        .widget<GroceryScreen>(find.byType(GroceryScreen))
        .controller!;
    final left = named('duo-grocery-overview');
    final right = named('duo-grocery-list');
    final heading = named('duo-grocery-list-heading');
    final progress = named('grocery-purchased-count');
    final initialItems = controller.items;
    final first = initialItems.first;
    final other = initialItems.firstWhere(
      (item) => item.category != first.category,
    );
    final check = named('grocery-check-${first.id}');
    final row = named('grocery-row-${first.id}');
    Finder option(String category) => named('duo-grocery-category-$category');
    Finder filter(String status) => named('duo-grocery-filter-$status');
    String? value(Finder finder) => tester.widget<Text>(finder).data;

    expect(value(heading), 'All Items');
    expect(value(progress), '0 / ${initialItems.length}');
    expect(
      find.text('Changes are saved for this session only.'),
      findsOneWidget,
    );
    for (final category in GroceryCategory.values) {
      final count = initialItems
          .where((item) => item.category == category)
          .length;
      if (count == 0) {
        expect(option(category.name), findsNothing);
      } else {
        expect(
          find.descendant(
            of: option(category.name),
            matching: find.text('$count'),
          ),
          findsOneWidget,
        );
      }
    }
    final before = tester.getRect(row);
    await tester.tap(check);
    await tester.pumpAndSettle();
    expect(tester.getRect(row), before);
    expect(
      controller.items.map((item) => item.id),
      initialItems.map((item) => item.id),
    );
    expect(value(progress), '1 / ${initialItems.length}');
    expect(
      tester
          .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
          .value,
      1 / initialItems.length,
    );

    await visibleTap(tester, option(first.category.name));
    expect(value(heading), first.category.label);
    expect(row, findsOneWidget);
    expect(named('grocery-row-${other.id}'), findsNothing);
    await visibleTap(tester, filter('toBuy'));
    expect(row, findsNothing);
    await visibleTap(tester, filter('purchased'));
    expect(row, findsOneWidget);
    await visibleTap(tester, check);
    expect(row, findsNothing);
    expect(find.text('No purchased items yet.'), findsOneWidget);
    expect(value(progress), '0 / ${initialItems.length}');

    await visibleTap(tester, option('all'));
    await visibleTap(tester, filter('all'));
    final rightScroll = find.descendant(
      of: right,
      matching: verticalScrollables,
    );
    final leftScroll = find.descendant(of: left, matching: verticalScrollables);
    final leftPosition = tester.state<ScrollableState>(leftScroll).position;
    final startOffset = leftPosition.pixels;
    final lastRow = named('grocery-row-${initialItems.last.id}');
    await tester.scrollUntilVisible(lastRow, 240, scrollable: rightScroll);
    final rightPosition = tester.state<ScrollableState>(rightScroll).position;
    rightPosition.jumpTo(rightPosition.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(rightPosition.pixels, greaterThan(0));
    expect(leftPosition.pixels, startOffset);
    expect(lastRow.hitTestable(), findsOneWidget);
    expect(
      tester.getRect(lastRow).bottom,
      lessThan(tester.getRect(right).bottom),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Duo Add Item and removal use the existing session list', (
    tester,
  ) async {
    configureView(tester);
    home.setViewport(tester, home.innerLandscape);
    await home.pumpHome(tester, home.homeApi(), mode: ThemeMode.light);
    await visibleTap(tester, destinationButton(3));
    final controller = tester
        .widget<GroceryScreen>(find.byType(GroceryScreen))
        .controller!;
    final total = controller.items.length;
    final category = named('duo-grocery-category-pantry');
    final right = named('duo-grocery-list');
    final rightScroll = find.descendant(
      of: right,
      matching: verticalScrollables,
    );
    final pantryCount = controller.items
        .where((item) => item.category == GroceryCategory.pantry)
        .length;
    await visibleTap(tester, named('duo-grocery-filter-purchased'));
    await visibleTap(tester, named('grocery-add'));
    final dialog = find.byType(Dialog);
    expect(find.text('Add grocery item'), findsOneWidget);
    await tester.enterText(named('grocery-custom-name'), 'Agar flakes');
    await tester.enterText(named('grocery-custom-quantity'), '2');
    final submit = find.descendant(of: dialog, matching: find.text('Add item'));
    await visibleTap(tester, submit);
    final item = controller.items.singleWhere(
      (item) => item.name == 'Agar flakes',
    );
    expect(controller.items.length, total + 1);
    expect(
      find.descendant(of: category, matching: find.text('${pantryCount + 1}')),
      findsOneWidget,
    );
    expect(
      tester.widget<ChoiceChip>(named('duo-grocery-filter-all')).selected,
      isTrue,
    );
    await visibleTap(tester, category);
    expect(find.text('2 items'), findsOneWidget);
    final row = named('grocery-row-${item.id}');
    expect(row.hitTestable(), findsOneWidget);
    await visibleTap(tester, named('grocery-check-${item.id}'));
    await visibleTap(tester, find.byTooltip('Remove Agar flakes'));
    expect(controller.items.length, total);
    expect(row, findsNothing);
    await visibleTap(tester, find.text('Undo'));
    expect(
      controller.items.singleWhere((saved) => saved.id == item.id).purchased,
      isTrue,
    );

    home.setViewport(tester, home.innerPortrait);
    await tester.pumpAndSettle();
    expect(right, findsNothing);
    expect(named('grocery-summary'), findsOneWidget);
    home.setViewport(tester, home.innerLandscape);
    await tester.pumpAndSettle();
    expect(rightScroll, findsOneWidget);
    expect(controller.items.length, total + 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Duo shopping panels remain scrollable at 3x text', (
    tester,
  ) async {
    configureView(tester);
    tester.platformDispatcher.textScaleFactorTestValue = 3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    home.setViewport(tester, home.innerLandscape);
    await home.pumpHome(tester, home.homeApi());
    await visibleTap(tester, destinationButton(3));
    final left = named('duo-grocery-overview');
    final right = named('duo-grocery-list');
    final leftScroll = find.descendant(of: left, matching: verticalScrollables);
    final rightScroll = find.descendant(
      of: right,
      matching: verticalScrollables,
    );
    expectAdjacent(tester, left, right);
    final sessionNotice = find.text('Changes are saved for this session only.');
    await tester.scrollUntilVisible(sessionNotice, 220, scrollable: leftScroll);
    await tester.pumpAndSettle();
    expect(
      tester.getRect(sessionNotice).bottom,
      lessThan(tester.getRect(left).bottom),
    );
    final items = tester
        .widget<GroceryScreen>(find.byType(GroceryScreen))
        .controller!
        .items;
    final last = find.byTooltip('Remove ${items.last.name}');
    await tester.scrollUntilVisible(last, 220, scrollable: rightScroll);
    await tester.pumpAndSettle();
    expect(last.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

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
      tester.widget<MealRecommendationCard>(mealCard(first)).selected,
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
      tester.widget<MealRecommendationCard>(mealCard(first)).selected,
      isFalse,
    );
    expect(
      tester.widget<MealRecommendationCard>(mealCard(second)).selected,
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
          display: DuoDisplay.inner,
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

      Future<void> emitRegions(DuoNavigationRegions regions) => emitGeometry([
        regions.size.width,
        regions.size.height,
        regions.safeArea.left,
        regions.safeArea.top,
        regions.safeArea.right,
        regions.safeArea.bottom,
        switch (regions.edge) {
          DuoNavigationEdge.left => 1,
          DuoNavigationEdge.right => 2,
          null => 0,
        },
        regions.display == DuoDisplay.outer ? 1 : 2,
        regions.occlusions.length,
        for (final rect in [...regions.occlusions, ...regions.divisions]) ...[
          rect.left,
          rect.top,
          rect.width,
          rect.height,
        ],
      ]);

      void expectNavigation(int index, {Rect? frame}) {
        expect(navigation, findsOneWidget);
        final control = tester.widget<FloatingBottomNavigationBar>(navigation);
        expect(control.selectedIndex, index);
        expect(control.vertical, frame != null);
        if (frame != null) expect(tester.getRect(sidePill), frame);
        expect(
          find.descendant(
            of: destination(index),
            matching: named('navigation-icon-glow'),
          ),
          findsOneWidget,
        );
      }

      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      try {
        home.setViewport(tester, home.innerLandscape);
        await home.pumpHome(tester, home.homeApi(), navigationRegions: null);
        expect(sidePill, findsNothing);
        await emitRegions(home.rightRegions);
        expect(
          tester.getRect(sidePill),
          const Rect.fromLTWH(875, 375, 56, 252),
        );
        await visibleTap(tester, destinationButton(3));

        home.setViewport(tester, home.closedLandscape);
        await tester.pumpAndSettle();
        expect(sidePill, findsNothing);
        expect(navigation, findsNothing);
        await emitRegions(home.leftRegions);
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

        await emitGeometry([678, 466, 84, 0, 0, 34, 1, 1, 1, 0, 384, 84, 82]);
        expect(sidePill, findsNothing);
        await emitGeometry([678, 466, 84, 0, 0, 34, 0, 1, 0]);
        expect(sidePill, findsNothing);
        expect(
          tester.widget<FloatingBottomNavigationBar>(navigation).selectedIndex,
          4,
        );

        // UIKit may publish first on the next pose change.
        await emitRegions(home.outerLandscapeRightRegions);
        expect(navigation, findsNothing);
        home.setViewport(tester, home.closedLandscapeRight);
        await tester.pumpAndSettle();
        expectNavigation(4, frame: const Rect.fromLTWH(602, 124, 56, 252));
        expect(
          tester.getRect(named('profile-user-card')).right,
          lessThan(tester.getRect(sidePill).left),
        );

        home.setViewport(tester, home.closed);
        await tester.pumpAndSettle();
        expect(navigation, findsNothing);
        await emitRegions(home.outerPortraitRegions);
        const portraitFrame = Rect.fromLTWH(390, 384, 56, 252);
        expectNavigation(4, frame: portraitFrame);
        expect(named('duo-profile-detail'), findsNothing);
        for (var index = 0; index < labels.length; index++) {
          final target = destinationButton(index);
          expect(tester.getSize(target), const Size.square(48));
          await visibleTap(tester, target);
          expectNavigation(index, frame: portraitFrame);
        }

        home.setViewport(tester, home.innerPortrait);
        await emitRegions(home.innerPortraitRegions);
        expectNavigation(4);
        expect(sidePill, findsNothing);
        home.setViewport(tester, home.innerLandscape);
        await emitRegions(home.rightRegions);
        expectNavigation(4, frame: const Rect.fromLTWH(875, 375, 56, 252));
        expect(named('duo-profile-detail'), findsOneWidget);
        expect(tester.takeException(), isNull);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    },
  );

  test('uses the same outer portrait offsets and clears the lower camera', () {
    MediaQueryData query(DuoNavigationRegions regions) =>
        MediaQueryData(size: regions.size, viewPadding: regions.safeArea);

    final portrait = home.outerPortraitRegions;
    final expanded = home.rightRegions;
    final right = home.outerLandscapeRightRegions;
    expect(portrait.pose, DuoPose.closedPortrait);
    expect(home.leftRegions.pose, DuoPose.closedLandscapeUpperLeft);
    expect(right.pose, DuoPose.closedLandscapeLowerRight);
    expect(expanded.pose, DuoPose.expandedLandscape);
    expect(home.innerPortraitRegions.pose, DuoPose.expandedPortrait);
    expect(
      home.innerPortraitRegions.pillFrame(query(home.innerPortraitRegions)),
      isNull,
    );
    final closedFrame = portrait.pillFrame(query(portrait))!;
    final expandedFrame = expanded.pillFrame(query(expanded))!;
    expect(closedFrame.size, const Size(56, 252));
    expect(closedFrame.size, expandedFrame.size);
    expect(portrait.size.width - closedFrame.right, 20);
    expect(
      portrait.size.width - closedFrame.right,
      expanded.size.width - expandedFrame.right,
    );
    expect(portrait.size.height - closedFrame.bottom, 42);
    expect(
      portrait.size.height - closedFrame.bottom,
      expanded.size.height - expandedFrame.bottom,
    );
    final cameraFrame = right.pillFrame(query(right))!;
    final reservation = right.occlusions.last;
    expect(reservation.top - cameraFrame.bottom, DuoLayout.pillEdge);
    expect(right.occlusions.any(cameraFrame.overlaps), isFalse);
    expect(right.size.width - cameraFrame.right, 20);
    expect(right.pillFrame(query(home.leftRegions)), isNull);
  });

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
        display: DuoDisplay.inner,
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
        display: DuoDisplay.inner,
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
      final progress = platform == TargetPlatform.android
          ? find.byType(DailyOverviewCard)
          : home.progress;
      expect(
        tester.getTopLeft(home.schedule).dx,
        tester.getTopLeft(progress).dx,
      );
      expect(
        tester.getTopLeft(home.schedule).dy,
        greaterThan(tester.getBottomRight(progress).dy),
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
      expect(named('duo-grocery-overview'), findsNothing);
      expect(named('grocery-summary'), findsOneWidget);
      await visibleTap(tester, destinationButton(4));
      expect(
        tester.getTopLeft(named('profile-settings-menu')).dy,
        greaterThan(tester.getBottomRight(named('profile-user-card')).dy),
      );
      expect(tester.takeException(), isNull);
    });
  }

  for (final (pose, viewport, regions) in [
    ('open portrait', home.innerPortrait, home.rightRegions),
    ('closed portrait', home.closed, home.rightRegions),
    ('closed landscape', home.closedLandscape, home.leftRegions),
  ]) {
    testWidgets('Duo $pose keeps the regular Workout controls with swipes', (
      tester,
    ) async {
      configureView(tester);
      home.setViewport(tester, viewport);
      await home.pumpHome(tester, home.homeApi(), navigationRegions: regions);
      await visibleTap(tester, destinationButton(1));
      expect(tester.widget<AppBar>(find.byType(AppBar)).title, isA<Text>());
      expect(
        tester.getSize(named('workout-segments')).width,
        tester.getSize(named('workout-pages')).width - 40,
      );
      expect(find.text('View all exercises'), findsNothing);
      await swipeWorkout(tester, forward: true);
      expect(named('workout-featured'), findsNothing);
      expect(find.text('Intermediate Plan'), findsOneWidget);
      await swipeWorkout(tester, forward: false);
      expect(named('workout-featured'), findsOneWidget);
      expect(
        tester.getRect(named('workout-pages')).bottom,
        viewport.size.height,
      );
      await visibleTap(tester, destinationButton(3));
      expect(named('duo-grocery-list'), findsNothing);
      expect(named('grocery-summary'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'expanded My Plan panes scroll independently during a live workout',
    (tester) async {
      configureView(tester);
      home.setViewport(tester, home.innerLandscape);
      final api = home.homeApi();
      final account = api.restoredProfile!.accountId!;
      var elapsed = Duration.zero;
      await home.pumpHome(tester, api, workoutClock: () => elapsed);
      await visibleTap(tester, destinationButton(1));
      await startWorkout(tester);

      // Shorten the usable viewport so the current session card also needs to
      // scroll, without changing the verified display or the column widths.
      tester.view.viewInsets = const FakeViewPadding(bottom: 275);
      addTearDown(tester.view.resetViewInsets);
      await tester.pump(const Duration(milliseconds: 32));
      final left = planPane(account, 'overview');
      final right = planPane(account, 'schedule');
      ScrollPosition position(Finder pane) => tester
          .state<ScrollableState>(
            find.descendant(of: pane, matching: verticalScrollables),
          )
          .position;
      final header = tester.getRect(named('workout-segments'));
      final title = tester.getRect(find.text('Workout'));
      final leftPosition = position(left);
      final rightPosition = position(right);
      expect(leftPosition.maxScrollExtent, greaterThan(0));
      expect(rightPosition.maxScrollExtent, greaterThan(0));
      await tester.drag(left, const Offset(0, -100));
      await tester.pump(const Duration(milliseconds: 400));
      final leftOffset = leftPosition.pixels;
      expect(leftOffset, greaterThan(0));
      expect(rightPosition.pixels, 0);
      await tester.drag(right, const Offset(0, -100));
      await tester.pump(const Duration(milliseconds: 400));
      final rightOffset = rightPosition.pixels;
      expect(rightOffset, greaterThan(0));
      expect(leftPosition.pixels, closeTo(leftOffset, .01));
      expect(tester.getRect(named('workout-segments')), header);
      expect(tester.getRect(find.text('Workout')), title);

      final session = tester
          .widget<WorkoutsScreen>(find.byType(WorkoutsScreen))
          .session!;
      elapsed = const Duration(seconds: 42);
      await swipeWorkout(tester, forward: true);
      expect(find.byType(WorkoutWeekView), findsNothing);
      await swipeWorkout(tester, forward: false);
      expect(position(left).pixels, closeTo(leftOffset, 1));
      expect(position(right).pixels, closeTo(rightOffset, 1));
      expect(session.phase, WorkoutSessionPhase.running);
      expect(session.elapsed, elapsed);
      expect(api.completionCalls, 0);
      expect(tester.takeException(), isNull);
    },
  );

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
    final pausedBounds = controlBounds(tester);
    for (var index = 0; index < runningBounds.length; index++) {
      final before = runningBounds[index];
      final after = pausedBounds[index];
      expect(after.left, closeTo(before.left, .01));
      expect(after.top, closeTo(before.top, .01));
      expect(after.width, closeTo(before.width, .01));
      expect(after.height, closeTo(before.height, .01));
    }
    expect(session.phase, WorkoutSessionPhase.paused);
    await swipeWorkout(tester, forward: true);
    expect(countdown, findsNothing);
    await swipeWorkout(tester, forward: false);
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
    await swipeWorkout(tester, forward: true);
    expect(countdown, findsNothing);
    elapsed += const Duration(seconds: 5);
    await swipeWorkout(tester, forward: false);
    expect(session.elapsed - session.planned, const Duration(seconds: 25));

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

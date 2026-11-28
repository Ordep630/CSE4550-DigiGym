import 'dart:async';

import 'package:digigym/models/nutrition.dart';
import 'package:digigym/models/grocery_amount.dart';
import 'package:digigym/models/meal.dart';
import 'package:digigym/models/meal_recipe.dart';
import 'package:digigym/models/user_profile.dart';
import 'package:digigym/screens/food_entry_editor.dart';
import 'package:digigym/screens/meal_details_screen.dart';
import 'package:digigym/screens/nutrition_workspace.dart';
import 'package:digigym/screens/quick_food_log_dialog.dart';
import 'package:digigym/services/grocery_list_controller.dart';
import 'package:digigym/services/meal_recommendation_service.dart';
import 'package:digigym/services/nutrition_controller.dart';
import 'package:digigym/theme/digigym_dashboard_theme.dart';
import 'package:digigym/widgets/duo_layout.dart';
import 'package:digigym/widgets/daily_calorie_progress_card.dart';
import 'package:digigym/widgets/dashboard_glass_card.dart';
import 'package:digigym_backend_client/digigym_backend_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_313_groceries_test.dart' show GroceryMemoryStore;
import 'support/memory_nutrition_source.dart';
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

Finder k(String name) => find.byKey(ValueKey(name));
Future<void> tap(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.tap(f);
  await t.pumpAndSettle();
}

/// Models a committed write whose first response is lost, using the backend's
/// per-account request identity when the client retries.
class _LostResponseSource extends MemoryNutritionSource {
  final attempts =
      <({String request, String name, DateTime at, String portion})>[];
  @override
  Future<FoodEntry> saveFood({
    int? id,
    required String name,
    required FoodPortion portion,
    required DateTime consumedAt,
    required String category,
    required String requestId,
  }) async {
    attempts.add((
      request: requestId,
      name: name,
      at: consumedAt,
      portion: portion.toJson().toString(),
    ));
    final saved =
        rows.where((row) => row.requestId == requestId).firstOrNull ??
        await super.saveFood(
          id: id,
          name: name,
          portion: portion,
          consumedAt: consumedAt,
          category: category,
          requestId: requestId,
        );
    if (attempts.length == 1) throw StateError('Save response lost');
    return saved;
  }
}

void main() {
  setUpAll(loadWorkoutVisualFonts);
  final user = UserProfile(
    name: 'Test',
    email: 'meals@example.test',
    fitnessGoal: 'Build Muscle',
    dietaryPreference: 'No Preference',
  );
  final meals = const MealRecommendationService().recommend(user);
  final now = DateTime(2026, 11, 25, 12);
  late MemoryNutritionSource source;
  late NutritionController data;
  late GroceryListController groceries;
  setUp(() {
    source = MemoryNutritionSource();
    data = NutritionController(
      source: source,
      accountId: source.ownerId!,
      clock: () => now,
      mealPlanPreferenceStorage: GroceryMemoryStore(),
    );
    groceries = GroceryListController(accountKey: source.ownerId!);
  });
  tearDown(() {
    data.dispose();
    groceries.dispose();
  });
  Future<ValueNotifier<DuoPose>> host(
    WidgetTester t, {
    bool wide = true,
    bool dark = false,
    double scale = 1,
    double keyboard = 0,
    TargetPlatform platform = TargetPlatform.iOS,
    List<Meal>? recommendations,
  }) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = wide ? const Size(956, 672) : const Size(466, 778);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final foods = recommendations ?? meals;
    data.configureMeals(foods);
    await data.initialize();
    final pose = ValueNotifier(
      wide ? DuoPose.expandedLandscape : DuoPose.closedPortrait,
    );
    addTearDown(pose.dispose);
    final base = ThemeData(platform: platform, useMaterial3: true);
    await t.pumpWidget(
      MaterialApp(
        theme: DigiGymDashboardTheme.content(
          dark
              ? DigiGymDashboardTheme.dark(base)
              : DigiGymDashboardTheme.light(base),
        ),
        builder: (context, child) => ValueListenableBuilder<DuoPose>(
          valueListenable: pose,
          builder: (context, value, _) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              padding: const EdgeInsets.only(right: 84, bottom: 20),
              viewPadding: const EdgeInsets.only(right: 84, bottom: 20),
              viewInsets: EdgeInsets.only(bottom: keyboard),
              textScaler: TextScaler.linear(scale),
            ),
            child: DuoLayout(
              pose: value,
              sideNavigation: value == DuoPose.expandedLandscape,
              expandedLandscape: value == DuoPose.expandedLandscape,
              child: SafeArea(top: false, bottom: false, child: child!),
            ),
          ),
        ),
        home: NutritionWorkspace(
          user: user,
          controller: data,
          recommendations: foods,
          groceries: groceries,
        ),
      ),
    );
    await t.pumpAndSettle();
    return pose;
  }

  Future<void> reveal(WidgetTester t, Finder f) async {
    for (var i = 0; i < 8 && f.evaluate().isEmpty; i++) {
      await t.drag(find.byType(ListView).first, const Offset(0, -300));
      await t.pumpAndSettle();
    }
    await t.ensureVisible(f);
    await t.pumpAndSettle();
  }

  for (final dark in [false, true]) {
    testWidgets(
      'pearl slate View Plan preserves folded button geometry and navigation dark=$dark',
      (t) async {
        await host(t, wide: false, dark: dark);
        await reveal(t, k('quick-log'));
        final view = k('view-daily-meal-plan');
        final button = t.widget<FilledButton>(view);
        final bounds = t.getRect(view);
        expect(bounds.height, 48);
        expect(
          bounds.width,
          t.getSize(find.byType(DailyCalorieProgressCard)).width,
        );
        expect(t.getTopLeft(k('quick-log')).dy - bounds.bottom, 10);
        expect(
          button.style!.padding!.resolve({}),
          const EdgeInsets.symmetric(horizontal: 12),
        );
        final fill = button.style!.backgroundColor!.resolve({})!;
        expect(fill, dark ? const Color(0xFF38494F) : const Color(0xFFD2DCE0));
        expect(fill.a, 1);
        expect(
          button.style!.side!.resolve({}),
          BorderSide(
            color: dark ? const Color(0xFF53686C) : const Color(0xFFA3B2BA),
          ),
        );
        final ink = button.style!.foregroundColor!.resolve({});
        expect(ink, dark ? const Color(0xFFD0DEE0) : const Color(0xFF395662));
        expect(
          (fill.computeLuminance() + .05) / (ink!.computeLuminance() + .05) >
                  4.5 ||
              (ink.computeLuminance() + .05) / (fill.computeLuminance() + .05) >
                  4.5,
          isTrue,
        );
        expect(button.style!.iconColor!.resolve({}), ink);
        expect(
          button.style!.overlayColor!.resolve({WidgetState.pressed})!.a,
          greaterThan(0),
        );
        expect(
          t
              .widget<Icon>(
                find.descendant(of: view, matching: find.byType(Icon)),
              )
              .icon,
          Icons.arrow_forward_rounded,
        );
        expect(
          find.descendant(of: view, matching: find.byType(BackdropFilter)),
          findsNothing,
        );
        final planMaterial = find
            .descendant(of: view, matching: find.byType(Material))
            .first;
        final quickMaterial = find
            .descendant(of: k('quick-log'), matching: find.byType(Material))
            .first;
        final pill = t.getRect(planMaterial);
        final quickPill = t.getRect(quickMaterial);
        expect(t.widget<Material>(planMaterial).color, fill);
        expect(pill.left, quickPill.left);
        expect(pill.right, quickPill.right);
        expect(pill.height, quickPill.height);
        expect(t.widget<Material>(planMaterial).shape, isA<StadiumBorder>());
        expect(t.widget<Material>(quickMaterial).shape, isA<StadiumBorder>());
        final arrow = t.getRect(
          find.descendant(of: view, matching: find.byType(Icon)),
        );
        final label = t.getRect(
          find.descendant(of: view, matching: find.text('View Plan')),
        );
        final content = arrow.expandToInclude(label);
        expect(content.center.dx, closeTo(pill.center.dx, .01));
        expect(content.center.dy, closeTo(pill.center.dy, .01));
        final quick = t.widget<OutlinedButton>(k('quick-log'));
        expect(
          quick.style!.backgroundColor!.resolve({}),
          dark ? const Color(0xFF3E4A54) : const Color(0xFF303A43),
        );
        expect(quick.style!.foregroundColor!.resolve({}), Colors.white);
        for (final x in [pill.left + 12, pill.right - 12]) {
          await t.tapAt(Offset(x, pill.center.dy));
          await t.pumpAndSettle();
          expect(find.text('Daily Meal Plan'), findsOneWidget);
          await tap(t, find.byType(BackButton));
          expect(find.text('Daily Meal Plan'), findsNothing);
          expect(t.getRect(view), bounds);
        }
        expect(source.writes, 0);
        expect(t.takeException(), isNull);
      },
    );
  }

  for (final wide in [false, true]) {
    for (final dark in [false, true]) {
      testWidgets(
        'diary schedule, compact confirm, recommendation selection and plan cards wide=$wide dark=$dark',
        (t) async {
          await host(t, wide: wide, dark: dark);
          expect(data.totals!.calories, 0);
          final item = data.scheduledMeals.first;
          if (!wide) {
            await reveal(t, k('view-daily-meal-plan'));
            expect(find.text('Breakfast'), findsNothing);
            expect(k('log-scheduled-${item.id}'), findsNothing);
            expect(
              t.getBottomLeft(k('view-daily-meal-plan')).dy,
              lessThan(t.getTopLeft(k('quick-log')).dy),
            );
            await tap(t, k('view-daily-meal-plan'));
            expect(find.text('Daily Meal Plan'), findsOneWidget);
          } else {
            expect(k('view-daily-meal-plan'), findsNothing);
          }
          await reveal(t, k('log-scheduled-${item.id}'));
          await tap(t, k('log-scheduled-${item.id}'));
          expect(find.byType(FoodEntryEditor), findsNothing);
          await t.enterText(k('quick-meal-servings'), '2');
          await t.pumpAndSettle();
          await tap(t, find.text('Cancel'));
          expect(source.rows, isEmpty);
          await tap(t, k('log-scheduled-${item.id}'));
          await tap(t, k('confirm-log-meal'));
          expect(source.rows, hasLength(1));
          expect(data.totals!.calories, portionTotals(item.portion).calories);
          expect(find.text('Logged'), findsOneWidget);
          expect(k('log-scheduled-${item.id}'), findsNothing);
          if (!wide) {
            await tap(t, find.byType(BackButton));
            expect(find.text('Daily Meal Plan'), findsNothing);
            expect(k('view-daily-meal-plan'), findsOneWidget);
            expect(k('quick-log'), findsOneWidget);
            expect(find.text('Breakfast'), findsNothing);
            expect(find.text('Logged'), findsNothing);
          }
          await tap(t, find.text('Recommended'));
          expect(find.text('Recent & custom foods'), findsNothing);
          expect(find.text('Enter Food Manually'), findsNothing);
          if (wide) {
            expect(
              t
                  .widget<MealDetailsContent>(find.byType(MealDetailsContent))
                  .meal
                  .id,
              meals.first.id,
            );
          }
          await t.enterText(k('discover-food-search'), 'nomatchingrecipe');
          await t.pumpAndSettle();
          expect(find.text('No meals match your search.'), findsOneWidget);
          expect(find.byType(MealDetailsContent), findsNothing);
          await t.enterText(k('discover-food-search'), meals.last.name);
          await t.pumpAndSettle();
          if (wide) {
            expect(
              t
                  .widget<MealDetailsContent>(find.byType(MealDetailsContent))
                  .meal
                  .id,
              meals.last.id,
            );
          }
          await tap(t, find.text('My Plans'));
          expect(k('recommended-meal-plan'), findsOneWidget);
          if (!wide) await tap(t, k('recommended-meal-plan'));
          expect(k('plan-day-1'), findsOneWidget);
          await tap(t, k('plan-day-3'));
          expect(data.viewedPlanDay(0), 3);
          await reveal(t, k('meal-expand-all'));
          await tap(t, k('meal-expand-all'));
          expect(find.text('Collapse All'), findsOneWidget);
          expect(source.savedPlans, isEmpty);
          expect(groceries.items, isEmpty);
          expect(t.takeException(), isNull);
        },
      );
    }
  }
  testWidgets(
    'folded daily meal plan preserves the selected day and separately logged foods',
    (t) async {
      final selectedDay = DateTime(2026, 11, 24, 12);
      final logged = await source.addFoodEntry(
        'Selected day snack',
        125,
        selectedDay,
      );
      await source.addFoodEntry('Today snack', 200, now);
      await host(t, wide: false);
      await tap(t, find.byTooltip('Previous day'));
      final selectedDateLabel = MaterialLocalizations.of(
        t.element(k('diary-date')),
      ).formatMediumDate(selectedDay);
      expect(data.date, nutritionLocalDate(selectedDay));
      expect(data.totals!.calories, 125);
      final planned = data.scheduledMeals.first;
      await reveal(t, k('view-daily-meal-plan'));
      expect(k('scheduled-meal-${planned.id}'), findsNothing);
      expect(k('diary-entry-${logged.id}'), findsNothing);
      await tap(t, k('view-daily-meal-plan'));
      expect(find.text('Daily Meal Plan'), findsOneWidget);
      expect(find.text(selectedDateLabel), findsOneWidget);
      await reveal(t, k('scheduled-meal-${planned.id}'));
      expect(k('log-scheduled-${planned.id}'), findsOneWidget);
      await reveal(t, k('diary-entry-${logged.id}'));
      expect(find.text('Selected day snack'), findsOneWidget);
      expect(find.text('Today snack'), findsNothing);
      await tap(t, find.byType(BackButton));
      expect(data.date, nutritionLocalDate(selectedDay));
      expect(data.totals!.calories, 125);
      expect(k('diary-entry-${logged.id}'), findsNothing);
      await reveal(t, k('quick-log'));
      await tap(t, k('quick-log'));
      expect(k('detailed-food-log'), findsNothing);
      await tap(t, k('cancel-quick-log'));
      expect(k('food-picker-search'), findsNothing);
      expect(source.rows, hasLength(2));
      expect(source.writes, 0);
      expect(t.takeException(), isNull);
    },
  );
  for (final wide in [false, true]) {
    for (final dark in [false, true]) {
      testWidgets(
        'Quick Log saves without a plan and refreshes diary and Home totals wide=$wide dark=$dark',
        (t) async {
          await host(t, wide: wide, dark: dark, recommendations: const []);
          expect(data.activeMealPlanId, isNull);
          await reveal(t, k('quick-log'));
          expect(k('add-food'), findsNothing);
          final button = t.widget<OutlinedButton>(k('quick-log'));
          expect(button.style!.foregroundColor!.resolve({}), Colors.white);
          final background = button.style!.backgroundColor!.resolve({})!;
          expect(
            background,
            dark ? const Color(0xFF3E4A54) : const Color(0xFF303A43),
          );
          expect(button.style!.side!.resolve({}), BorderSide.none);
          expect(button.style!.iconColor!.resolve({}), Colors.white);
          expect(
            t
                .widget<Icon>(
                  find.descendant(
                    of: k('quick-log'),
                    matching: find.byType(Icon),
                  ),
                )
                .icon,
            Icons.edit_note_rounded,
          );
          expect(
            (Colors.white.computeLuminance() + .05) /
                (background.computeLuminance() + .05),
            greaterThan(4.5),
          );
          expect(
            button.style!.overlayColor!.resolve({WidgetState.pressed})!.a,
            greaterThan(0),
          );
          if (!wide) {
            expect(
              t.getTopLeft(k('quick-log')).dy -
                  t.getBottomLeft(k('view-daily-meal-plan')).dy,
              10,
            );
          } else {
            expect(k('view-daily-meal-plan'), findsNothing);
            expect(k('duo-nutrition-diary'), findsOneWidget);
          }
          await tap(t, k('quick-log'));
          expect(k('detailed-food-log'), findsNothing);
          expect(find.text('Detailed Food Log'), findsNothing);
          await t.enterText(k('quick-log-name'), '  Quick snack  ');
          await t.enterText(k('quick-log-calories'), '125');
          await tap(t, k('save-quick-log'));
          // The taller macro section can place Quick Log behind the existing
          // confirmation snackbar until it expires before the next entry.
          await t.pump(const Duration(seconds: 5));
          await t.pumpAndSettle();
          expect(find.byType(QuickFoodLogDialog), findsNothing);
          final todayEntry = source.rows.single;
          expect(todayEntry.name, 'Quick snack');
          expect(todayEntry.consumedAt, now);
          expect(todayEntry.proteinGrams, isNull);
          expect(todayEntry.carbohydrateGrams, isNull);
          expect(todayEntry.fatGrams, isNull);
          expect(todayEntry.portion!.referenceProtein, isNull);
          expect(data.totals!.calories, 125);
          expect(data.todayTotals!.calories, 125);
          expect(
            t
                .widget<DailyCalorieProgressCard>(
                  find.byType(DailyCalorieProgressCard),
                )
                .consumed,
            125,
          );
          await reveal(t, find.byTooltip('Previous day'));
          await tap(t, find.byTooltip('Previous day'));
          final day = data.date;
          await reveal(t, k('quick-log'));
          await tap(t, k('quick-log'));
          await t.enterText(k('quick-log-name'), 'Yesterday snack');
          await t.enterText(k('quick-log-calories'), '210');
          await t.enterText(k('quick-log-protein'), '12.5');
          await t.enterText(k('quick-log-fat'), '0');
          await tap(t, k('save-quick-log'));
          final entry = source.rows.last;
          expect(
            entry.consumedAt,
            DateTime(day.year, day.month, day.day, now.hour, now.minute),
          );
          expect(entry.proteinGrams, 12.5);
          expect(entry.carbohydrateGrams, isNull);
          expect(entry.fatGrams, 0);
          expect(data.totals!.calories, 210);
          expect(data.totals!.protein.known, 12.5);
          expect(data.totals!.carbs.unknownEntries, 1);
          expect(data.todayTotals!.calories, 125);
          expect(source.savedPlans, isEmpty);
          expect(data.activeMealPlanId, isNull);
          expect(groceries.items, isEmpty);
          expect(t.takeException(), isNull);
        },
      );
    }
  }

  testWidgets(
    'Quick Log validates required and nonnegative finite nutrition, accepting zero calories',
    (t) async {
      await host(t, wide: false);
      await reveal(t, k('quick-log'));
      await tap(t, k('quick-log'));
      await tap(t, k('save-quick-log'));
      expect(source.writes, 0);
      expect(find.textContaining('1–200 characters'), findsOneWidget);
      await t.enterText(k('quick-log-name'), 'Water');
      for (final value in ['-1', 'NaN', 'Infinity', '100001']) {
        await t.enterText(k('quick-log-calories'), value);
        await tap(t, k('save-quick-log'));
        expect(source.writes, 0);
      }
      await t.enterText(k('quick-log-calories'), '0');
      for (final field in ['protein', 'carbs', 'fat']) {
        await t.enterText(k('quick-log-$field'), '-2');
        await tap(t, k('save-quick-log'));
        expect(source.writes, 0);
        await t.enterText(k('quick-log-$field'), '');
      }
      await tap(t, k('save-quick-log'));
      expect(source.rows.single.calories, 0);
      expect(source.rows.single.proteinGrams, isNull);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('Quick Log blocks repeated saves and dismissal while saving', (
    t,
  ) async {
    await host(t, wide: false);
    await reveal(t, k('quick-log'));
    await tap(t, k('quick-log'));
    await t.enterText(k('quick-log-name'), 'Snack');
    await t.enterText(k('quick-log-calories'), '80');
    source.writeGate = Completer<void>();
    final submit = t.widget<FilledButton>(k('save-quick-log')).onPressed!;
    submit();
    submit();
    await t.pump();
    expect(source.writes, 1);
    expect(t.widget<FilledButton>(k('save-quick-log')).onPressed, isNull);
    expect(t.widget<OutlinedButton>(k('cancel-quick-log')).onPressed, isNull);
    await t.binding.handlePopRoute();
    await t.pump();
    expect(find.byType(QuickFoodLogDialog), findsOneWidget);
    source.writeGate!.complete();
    await t.pumpAndSettle();
    expect(source.rows, hasLength(1));
    expect(data.todayTotals!.calories, 80);
    expect(t.takeException(), isNull);
  });

  testWidgets(
    'Quick Log retry preserves the saved snapshot, timestamp and request after a lost response',
    (t) async {
      final retrySource = _LostResponseSource();
      source = retrySource;
      data.dispose();
      var clock = DateTime.utc(2026, 11, 25, 23, 43, 12, 123, 456);
      data = NutritionController(
        source: source,
        accountId: source.ownerId!,
        clock: () => clock,
        mealPlanPreferenceStorage: GroceryMemoryStore(),
      );
      await host(t, wide: false);
      await reveal(t, k('quick-log'));
      await tap(t, k('quick-log'));
      await t.enterText(k('quick-log-name'), 'Retry snack');
      await t.enterText(k('quick-log-calories'), '180');
      await t.enterText(k('quick-log-protein'), '9.5');
      await tap(t, k('save-quick-log'));
      expect(find.textContaining('Could not save.'), findsOneWidget);
      expect(source.rows, hasLength(1));
      expect(data.totals!.calories, 0);
      expect(t.widget<TextFormField>(k('quick-log-name')).enabled, isFalse);
      expect(source.rows.single.consumedAt, clock.toLocal());
      clock = clock.add(const Duration(minutes: 5));
      await tap(t, k('save-quick-log'));
      expect(retrySource.attempts, hasLength(2));
      expect(retrySource.attempts.first, retrySource.attempts.last);
      expect(source.rows, hasLength(1));
      expect(data.todayTotals!.calories, 180);
      expect(data.todayTotals!.protein.known, 9.5);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('Quick Log cancellation and account changes do not write food', (
    t,
  ) async {
    await host(t, wide: false);
    await reveal(t, k('quick-log'));
    await tap(t, k('quick-log'));
    await t.enterText(k('quick-log-name'), 'Cancelled');
    await t.enterText(k('quick-log-calories'), '100');
    await tap(t, find.text('Cancel'));
    expect(source.writes, 0);
    await tap(t, k('quick-log'));
    await t.enterText(k('quick-log-name'), 'Wrong account');
    await t.enterText(k('quick-log-calories'), '100');
    source.ownerId = '00000000-0000-4000-8000-000000000121';
    await tap(t, k('save-quick-log'));
    expect(
      find.textContaining('account or diary date changed'),
      findsOneWidget,
    );
    expect(source.writes, 0);
    expect(source.rows, isEmpty);
    expect(data.todayTotals, isNull);
    expect(t.takeException(), isNull);
  });

  for (final wide in [false, true]) {
    for (final dark in [false, true]) {
      testWidgets(
        'Quick Log has equal pill actions without a detailed shortcut wide=$wide dark=$dark',
        (t) async {
          await host(t, wide: wide, dark: dark);
          await reveal(t, k('quick-log'));
          await tap(t, k('quick-log'));
          expect(find.text('Detailed Food Log'), findsNothing);
          expect(k('detailed-food-log'), findsNothing);
          expect(k('food-picker-search'), findsNothing);
          final cancel = t.getRect(k('cancel-quick-log'));
          final save = t.getRect(k('save-quick-log'));
          expect(cancel.width, closeTo(save.width, .001));
          expect(cancel.height, save.height);
          expect(cancel.height, greaterThanOrEqualTo(48));
          expect(cancel.top, save.top);
          expect(save.left - cancel.right, 8);
          final glass = find.descendant(
            of: find.byType(QuickFoodLogDialog),
            matching: find.byType(DashboardGlassCard),
          );
          expect(cancel.left, t.getRect(glass).left + 20);
          expect(save.right, t.getRect(glass).right - 20);
          expect(t.getRect(glass).width, lessThanOrEqualTo(420));
          final cancelStyle = t
              .widget<OutlinedButton>(k('cancel-quick-log'))
              .style!;
          final saveStyle = t.widget<FilledButton>(k('save-quick-log')).style!;
          expect(cancelStyle.shape!.resolve({}), isA<StadiumBorder>());
          expect(saveStyle.shape!.resolve({}), isA<StadiumBorder>());
          expect(saveStyle.foregroundColor!.resolve({}), Colors.white);
          final cancelInk = cancelStyle.foregroundColor!.resolve({})!;
          final redFill = cancelStyle.backgroundColor!.resolve({})!;
          expect(redFill.a, inExclusiveRange(0, .2));
          expect(
            cancelStyle.side!.resolve({})!.color.a,
            inExclusiveRange(0, 1),
          );
          final cancelBackground = Color.alphaBlend(
            redFill,
            Theme.of(t.element(k('cancel-quick-log'))).colorScheme.surface,
          );
          double contrast(Color a, Color b) {
            final first = a.computeLuminance() + .05;
            final second = b.computeLuminance() + .05;
            return first > second ? first / second : second / first;
          }

          expect(
            contrast(cancelInk, cancelBackground),
            greaterThanOrEqualTo(4.5),
          );
          expect(
            contrast(Colors.white, saveStyle.backgroundColor!.resolve({})!),
            greaterThanOrEqualTo(4.5),
          );
          for (final style in [cancelStyle, saveStyle]) {
            expect(
              style.overlayColor!.resolve({WidgetState.pressed})!.a,
              greaterThan(0),
            );
          }
          expect(k('cancel-quick-log').hitTestable(), findsOneWidget);
          expect(k('save-quick-log').hitTestable(), findsOneWidget);
          await t.enterText(k('quick-log-name'), 'Cancelled snack');
          await t.enterText(k('quick-log-calories'), '120');
          await tap(t, k('cancel-quick-log'));
          expect(find.byType(QuickFoodLogDialog), findsNothing);
          expect(k('food-picker-search'), findsNothing);
          expect(source.writes, 0);
          expect(source.rows, isEmpty);
          expect(t.takeException(), isNull);
        },
      );
    }
  }

  testWidgets('Android keeps Add Food even with folded geometry', (t) async {
    await host(t, wide: false, platform: TargetPlatform.android);
    await reveal(t, k('add-food'));
    expect(k('quick-log'), findsNothing);
    expect(k('view-daily-meal-plan'), findsNothing);
    await tap(t, k('add-food'));
    expect(k('food-picker-search'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  for (final wide in [false, true]) {
    testWidgets(
      'Quick Log remains scrollable with a large font and keyboard wide=$wide',
      (t) async {
        await host(t, wide: wide, dark: true, scale: 1.5, keyboard: 220);
        await reveal(t, k('quick-log'));
        await tap(t, k('quick-log'));
        await t.ensureVisible(k('quick-log-name'));
        await t.enterText(k('quick-log-name'), 'Compact snack');
        await t.ensureVisible(k('quick-log-calories'));
        await t.enterText(k('quick-log-calories'), '120');
        await t.ensureVisible(k('quick-log-fat'));
        await t.enterText(k('quick-log-fat'), '2.5');
        final cancel = t.getRect(k('cancel-quick-log'));
        final save = t.getRect(k('save-quick-log'));
        expect(cancel.width, closeTo(save.width, .001));
        expect(cancel.height, save.height);
        expect(cancel.top, save.top);
        expect(
          save.bottom,
          lessThanOrEqualTo(t.view.physicalSize.height - 220),
        );
        expect(k('cancel-quick-log').hitTestable(), findsOneWidget);
        expect(k('save-quick-log').hitTestable(), findsOneWidget);
        await tap(t, k('save-quick-log'));
        expect(source.rows.single.fatGrams, 2.5);
        expect(t.takeException(), isNull);
      },
    );
  }
  testWidgets('Android detailed manual editor stays available from Add Food', (
    t,
  ) async {
    await host(t, platform: TargetPlatform.android);
    await tap(t, k('add-food'));
    expect(k('food-picker-search'), findsOneWidget);
    await tap(t, k('manual-food-entry'));
    expect(find.byType(FoodEntryEditor), findsOneWidget);
    expect(find.text('Log Food'), findsOneWidget);
    await t.enterText(k('food-name'), 'Manual snack');
    await t.enterText(k('food-reference-calories'), '125');
    await reveal(t, k('save-food'));
    await tap(t, k('save-food'));
    expect(source.rows.single.name, 'Manual snack');
    expect(data.totals!.calories, 125);
    expect(t.takeException(), isNull);
  });
  testWidgets(
    'recipe scheduling uses one compact modal with day category and servings',
    (t) async {
      final plan = await source.createPlan('Existing week');
      await host(t);
      await tap(t, find.text('Recommended'));
      await tap(t, k('plan-recommended-meal'));
      expect(find.byType(FoodEntryEditor), findsNothing);
      expect(k('schedule-plan'), findsOneWidget);
      expect(k('schedule-day'), findsOneWidget);
      expect(k('schedule-category'), findsOneWidget);
      await t.enterText(k('schedule-servings'), '2');
      await tap(t, k('save-scheduled-meal'));
      final rows = await source.planItems(plan.id!);
      expect(rows, hasLength(1));
      expect(rows.single.portion.quantity, 2);
      expect(source.rows, isEmpty);
      expect(groceries.items, isEmpty);
      await tap(t, find.text('My Plans'));
      await tap(t, k('meal-plan-select-${plan.id}'));
      expect(data.itemsFor(plan.id!), hasLength(1));
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'custom planning saves editable ingredients and honest unknown nutrition',
    (t) async {
      final plan = await source.createPlan('Custom meals');
      await host(t);
      await tap(t, find.text('Recommended'));
      await tap(t, k('plan-recommended-meal'));
      await reveal(t, k('schedule-custom-meal'));
      await tap(t, k('schedule-custom-meal'));
      expect(find.text('Plan Meal'), findsOneWidget);
      expect(find.text('Quantity consumed'), findsNothing);
      await t.enterText(k('food-name'), 'Custom soup');
      await reveal(t, k('add-recipe-ingredient'));
      await tap(t, k('add-recipe-ingredient'));
      await t.enterText(k('recipe-ingredient-name'), 'Custom stock');
      await t.enterText(k('recipe-ingredient-quantity'), '100');
      await tap(t, k('save-recipe-ingredient'));
      expect(find.text('Custom stock'), findsOneWidget);
      await reveal(t, k('save-food'));
      await tap(t, k('save-food'));
      final rows = await source.planItems(plan.id!);
      expect(rows, hasLength(1));
      expect(
        data.recipeIngredients(rows.single.portion).single.name,
        'Custom stock',
      );
      expect(DailyNutrition.planned(rows).unknownCalories, 1);
      expect(source.rows, isEmpty);
      expect(groceries.items, isEmpty);
      expect(t.takeException(), isNull);
    },
  );
  for (final wide in [false, true]) {
    testWidgets(
      'meal plans omit grocery integration while recipe actions remain available wide=$wide',
      (t) async {
        final plan = await source.createPlan('Keep editing meals');
        await host(t, wide: wide);
        await tap(t, find.text('My Plans'));
        await tap(t, k('meal-plan-select-${plan.id}'));
        expect(k('plan-add-groceries'), findsNothing);
        expect(find.text('Add Ingredients to Groceries'), findsNothing);
        expect(k('add-planned-meal'), findsOneWidget);
        expect(k('plan-day-1'), findsOneWidget);
        await tap(t, k('plan-day-3'));
        expect(data.viewedPlanDay(plan.id!), 3);
        await tap(t, k('add-planned-meal'));
        expect(k('save-scheduled-meal'), findsOneWidget);
        await tap(t, find.text('Cancel'));
        if (!wide) await tap(t, find.byType(BackButton));
        await tap(
          t,
          find.descendant(
            of: find.byType(TabBar),
            matching: find.text('Recommended'),
          ),
        );
        if (!wide) await tap(t, k('meal-${meals.first.id}'));
        final recipeAction = t.widget<OutlinedButton>(
          k('recipe-add-groceries'),
        );
        expect(recipeAction.onPressed, isNotNull);
        recipeAction.onPressed!();
        await t.pumpAndSettle();
        expect(k('grocery-confirm-update'), findsOneWidget);
        await tap(t, find.text('Cancel'));
        expect(groceries.items, isEmpty);
        expect(groceries.personalLibrary, isEmpty);
        expect(groceries.savedLists, isEmpty);
        expect(source.rows, isEmpty);
        expect(t.takeException(), isNull);
      },
    );
  }
  testWidgets(
    'search and plan day survive posture changes; large keyboard dialogs remain scrollable',
    (t) async {
      final pose = await host(t, dark: true, scale: 1.5, keyboard: 220);
      await tap(t, find.text('Recommended'));
      await t.enterText(k('discover-food-search'), meals.last.name);
      await t.pumpAndSettle();
      t.view.physicalSize = const Size(466, 778);
      pose.value = DuoPose.closedPortrait;
      await t.pumpAndSettle();
      expect(
        t.widget<TextField>(k('discover-food-search')).controller!.text,
        meals.last.name,
      );
      await t.enterText(k('discover-food-search'), '');
      await t.pumpAndSettle();
      await tap(t, find.text('My Plans'));
      await tap(t, k('recommended-meal-plan'));
      await tap(t, k('plan-day-5'));
      expect(data.viewedPlanDay(0), 5);
      await reveal(t, k('meal-expand-all'));
      await tap(t, k('meal-expand-all'));
      expect(find.text('Collapse All'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'invalid and oversized quick-log servings cannot create food entries',
    (t) async {
      await host(t);
      await tap(t, k('log-scheduled-${data.scheduledMeals.first.id}'));
      for (final input in ['0', '-1', 'NaN', '100001', '100000']) {
        await t.enterText(k('quick-meal-servings'), input);
        await t.pumpAndSettle();
        expect(t.widget<FilledButton>(k('confirm-log-meal')).onPressed, isNull);
        expect(source.rows, isEmpty);
        expect(t.takeException(), isNull);
      }
      await tap(t, find.text('Cancel'));
    },
  );
  testWidgets(
    'saved custom ingredients reopen and edit one occurrence without rewriting another',
    (t) async {
      final plan = await source.createPlan('Saved recipe week');
      await data.mealRecipes.initialize();
      final recipe = await data.mealRecipes.save(
        'Saved soup',
        FoodTemplate.meal(meals.first).portion,
        [
          RecipeIngredient(
            name: 'Stock',
            category: GroceryCategory.pantry,
            amount: GroceryAmount(2, GroceryUnit.cup),
          ),
        ],
      );
      final first = await source.savePlanItem(
        planId: plan.id!,
        day: 3,
        category: 'Lunch',
        name: recipe.name,
        portion: recipe.portion,
      );
      final second = await source.savePlanItem(
        planId: plan.id!,
        day: 4,
        category: 'Lunch',
        name: recipe.name,
        portion: recipe.portion,
      );
      await host(t);
      await tap(t, find.text('My Plans'));
      await tap(t, k('meal-plan-select-${plan.id}'));
      await tap(t, k('plan-day-3'));
      await reveal(t, find.byTooltip('Expand meal'));
      await tap(t, find.byTooltip('Expand meal'));
      await reveal(t, k('edit-meal-ingredients-${first.id}'));
      await tap(t, k('edit-meal-ingredients-${first.id}'));
      expect(find.text('Stock'), findsOneWidget);
      await tap(t, find.text('Stock'));
      await t.enterText(k('recipe-ingredient-quantity'), '3');
      await tap(t, k('save-recipe-ingredient'));
      await reveal(t, k('save-food'));
      await tap(t, k('save-food'));
      final rows = await source.planItems(plan.id!);
      expect(rows, hasLength(2));
      expect(
        data
            .recipeIngredients(rows.firstWhere((i) => i.id == first.id).portion)
            .single
            .amount
            .value,
        3,
      );
      expect(
        data
            .recipeIngredients(
              rows.firstWhere((i) => i.id == second.id).portion,
            )
            .single
            .amount
            .value,
        2,
      );
      expect(
        data.mealRecipes.find(recipe.id)!.ingredients.single.amount.value,
        2,
      );
      expect(source.rows, isEmpty);
      expect(groceries.items, isEmpty);
      expect(t.takeException(), isNull);
    },
  );
}

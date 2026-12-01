import 'dart:async';

import 'package:digigym/models/user_profile.dart';
import 'package:digigym/screens/food_entry_editor.dart';
import 'package:digigym/screens/nutrition_workspace.dart';
import 'package:digigym/services/meal_recommendation_service.dart';
import 'package:digigym/services/nutrition_controller.dart';
import 'package:digigym/theme/digigym_dashboard_theme.dart';
import 'package:digigym/theme/meals_theme.dart';
import 'package:digigym/widgets/duo_layout.dart';
import 'package:digigym/widgets/meal_information_card.dart';
import 'package:digigym/widgets/meal_nutrition_summary.dart';
import 'package:digigym/widgets/workout_glass_card.dart';
import 'package:digigym_backend_client/digigym_backend_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_home_layout_test.dart' as native;
import 'recommended_workout_routines_widgets_test.dart'
    show verticalIn, revealAndTap;
import 'support/memory_nutrition_source.dart';
import 'support/memory_schedule_storage.dart';
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

Finder key(String value) => find.byKey(ValueKey(value));
Finder card(MealPlanItem item) => key('scheduled-meal-${item.id}');
Finder macros(Finder item) =>
    find.descendant(of: item, matching: find.byType(MealMacroPills));
Finder status(Finder item) =>
    find.descendant(of: item, matching: key('meal-logged-status'));

class DiaryFixture {
  final source = MemoryNutritionSource();
  final now = DateTime(2026, 11, 23, 12);
  late NutritionController data;
  late UserProfile user;
  late List<MealPlanItem> items;
  late MealPlan plan;

  Future<void> initialize({double quantity = 1}) async {
    user = UserProfile(
      accountId: source.ownerId,
      name: 'Test',
      email: 'diary-layout@example.test',
      fitnessGoal: 'Build Muscle',
    );
    plan = await source.createPlan('Layout fixture');
    final portion = FoodPortion(
      quantity: quantity,
      unit: 'serving',
      referenceQuantity: 1,
      referenceUnit: 'serving',
      referenceCalories: 420,
      referenceProtein: 24,
      referenceCarbs: 50,
      referenceFat: 14,
    );
    items = [
      await source.savePlanItem(
        planId: plan.id!,
        day: now.weekday,
        category: 'Breakfast',
        name: 'Roasted chicken with rice, vegetables and herbs',
        portion: portion,
      ),
      await source.savePlanItem(
        planId: plan.id!,
        day: now.weekday,
        category: 'Breakfast',
        name: 'Fruit bowl',
        portion: portion,
      ),
      await source.savePlanItem(
        planId: plan.id!,
        day: now.weekday,
        category: 'Dinner',
        name: 'Vegetable soup',
        portion: portion,
      ),
    ];
    data = NutritionController(
      source: source,
      accountId: source.ownerId!,
      clock: () => now,
      mealPlanPreferenceStorage: MemoryScheduleStorage(),
    );
    await data.initialize();
  }
}

Future<void> host(
  WidgetTester t,
  DiaryFixture f, {
  required bool wide,
  bool dark = false,
  double scale = 1,
  TargetPlatform platform = TargetPlatform.iOS,
}) async {
  final regions = wide ? native.rightRegions : native.outerPortraitRegions;
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = regions.size;
  addTearDown(t.view.resetDevicePixelRatio);
  addTearDown(t.view.resetPhysicalSize);
  final base = ThemeData(platform: platform);
  await t.pumpWidget(
    MaterialApp(
      theme: DigiGymDashboardTheme.content(
        dark
            ? DigiGymDashboardTheme.dark(base)
            : DigiGymDashboardTheme.light(base),
      ),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          padding: regions.safeArea,
          viewPadding: regions.safeArea,
          textScaler: TextScaler.linear(scale),
          systemGestureInsets: const EdgeInsets.only(bottom: 24),
        ),
        child: DuoLayout(
          pose: regions.pose,
          navigationRegions: regions,
          expandedLandscape: wide,
          sideNavigation: wide,
          child: SafeArea(top: false, bottom: false, child: child!),
        ),
      ),
      home: MealsTheme(
        child: NutritionWorkspace(
          user: f.user,
          controller: f.data,
          recommendations: const MealRecommendationService().recommend(f.user),
        ),
      ),
    ),
  );
  await t.pumpAndSettle();
  await f.data.useMealPlan(f.plan.id!);
  await t.pumpAndSettle();
  if (!wide) {
    await revealAndTap(
      t,
      key('view-daily-meal-plan'),
      verticalIn(find.byType(NutritionWorkspace)),
    );
  }
}

Finder diaryScroll(WidgetTester t, Finder item) =>
    find.ancestor(of: item, matching: find.byType(Scrollable)).first;
Future<void> reveal(WidgetTester t, Finder item) async {
  final scroll = diaryScroll(t, item);
  await t
      .state<ScrollableState>(scroll)
      .position
      .ensureVisible(t.renderObject(item));
  await t.pumpAndSettle();
}

void alignedAction(WidgetTester t, Finder item, Finder action) {
  final folded = DuoLayout.poseOf(t.element(item)) == DuoPose.closedPortrait;
  final title = find.descendant(
    of: item,
    matching: find.text(t.widget<MealInformationCard>(item).name),
  );
  expect(
    t.getCenter(action).dy,
    closeTo(t.getCenter(folded ? title : item).dy, .01),
  );
  expect(t.getRect(action).right, closeTo(t.getRect(item).right - 16, .01));
  expect(t.getSize(action).width, greaterThanOrEqualTo(44));
  expect(t.getSize(action).height, greaterThanOrEqualTo(44));
  expect(t.widget<MealInformationCard>(item).footer, isNull);
}

void foldedLoggedLine(WidgetTester t, Finder item) {
  if (DuoLayout.poseOf(t.element(item)) != DuoPose.closedPortrait) return;
  final calories = find.descendant(
    of: item,
    matching: find.text(t.widget<MealInformationCard>(item).calories),
  );
  final badge = status(item);
  expect(t.getRect(badge).left, closeTo(t.getRect(calories).right + 8, .01));
  expect(t.getCenter(badge).dy, closeTo(t.getCenter(calories).dy, .01));
  expect(t.getRect(badge).bottom, lessThan(t.getRect(macros(item)).top));
  final servingRow = find
      .ancestor(of: badge, matching: find.byType(Wrap))
      .first;
  expect(
    t.renderObject<RenderBox>(servingRow).constraints.maxWidth,
    closeTo(t.getSize(item).width - 32, .01),
  );
}

void bottomGap(WidgetTester t, Finder item) => expect(
  t.getRect(item).bottom - t.getRect(macros(item)).bottom,
  closeTo(12, .01),
);

void main() {
  setUpAll(loadWorkoutVisualFonts);
  for (final wide in [false, true]) {
    for (final dark in [false, true]) {
      testWidgets(
        'Duo diary logged cards reuse per-item actions without height changes wide=$wide dark=$dark',
        (t) async {
          final f = DiaryFixture();
          await f.initialize();
          addTearDown(f.data.dispose);
          await host(t, f, wide: wide, dark: dark);
          final first = f.items[0];
          final second = f.items[1];
          final dinner = f.items[2];
          final category = key('diary-category-Breakfast');
          final line = find
              .descendant(of: category, matching: find.byType(Divider))
              .first;
          final firstSize = t.getSize(card(first));
          final firstAction = t
              .getRect(key('log-scheduled-${first.id}'))
              .shift(-t.getTopLeft(card(first)));
          final titleBefore = t
              .getRect(
                find.descendant(
                  of: card(first),
                  matching: find.text(first.name),
                ),
              )
              .shift(-t.getTopLeft(card(first)));
          final badgesBefore = t
              .getRect(macros(card(first)))
              .shift(-t.getTopLeft(card(first)));
          final dividerBefore = t.getRect(line).shift(-t.getTopLeft(category));
          final secondSize = t.getSize(card(second));
          alignedAction(t, card(first), key('log-scheduled-${first.id}'));
          alignedAction(t, card(second), key('log-scheduled-${second.id}'));
          bottomGap(t, card(first));
          expect(
            find.descendant(
              of: card(first),
              matching: find.byIcon(Icons.edit_note_rounded),
            ),
            findsOneWidget,
          );
          final initialWrites = f.source.writes;
          await revealAndTap(
            t,
            key('log-scheduled-${first.id}'),
            diaryScroll(t, card(first)),
          );
          expect(find.text('Log Meal'), findsOneWidget);
          await t.tap(find.text('Confirm'));
          await t.pumpAndSettle();
          expect(f.source.writes, initialWrites + 1);
          expect(f.source.rows, hasLength(1));
          expect(f.data.loggedMeal(first), isNotNull);
          expect(t.getSize(card(first)), firstSize);
          final menu = key('logged-scheduled-options-${first.id}');
          alignedAction(t, card(first), menu);
          expect(
            t.getRect(menu).shift(-t.getTopLeft(card(first))),
            firstAction,
          );
          expect(
            t
                .getRect(
                  find.descendant(
                    of: card(first),
                    matching: find.text(first.name),
                  ),
                )
                .shift(-t.getTopLeft(card(first))),
            titleBefore,
          );
          expect(
            t.getRect(macros(card(first))).shift(-t.getTopLeft(card(first))),
            badgesBefore,
          );
          expect(t.getRect(line).shift(-t.getTopLeft(category)), dividerBefore);
          expect(status(card(first)), findsOneWidget);
          foldedLoggedLine(t, card(first));
          expect(key('log-scheduled-${first.id}'), findsNothing);
          expect(key('log-scheduled-${second.id}'), findsOneWidget);
          final badge = status(card(first));
          final icon = t.widget<Icon>(
            find.descendant(of: badge, matching: find.byType(Icon)),
          );
          expect(icon.color, DigiGymActionColors.of(t.element(card(first))));
          expect(
            t
                .widget<Text>(
                  find.descendant(of: badge, matching: find.text('Logged')),
                )
                .style!
                .color,
            icon.color,
          );
          bottomGap(t, card(first));
          expect(
            find.descendant(
              of: category,
              matching: find.text('420 Cal logged'),
            ),
            findsOneWidget,
          );
          await revealAndTap(t, menu, diaryScroll(t, card(first)));
          await t.tap(find.text('Edit Log'));
          await t.pumpAndSettle();
          expect(
            t.widget<FoodEntryEditor>(find.byType(FoodEntryEditor)).entry!.id,
            f.data.loggedMeal(first)!.id,
          );
          if (wide) {
            await t.tap(find.widgetWithText(TextButton, 'Cancel'));
          } else {
            await t.pageBack();
          }
          await t.pumpAndSettle();
          await revealAndTap(t, menu, diaryScroll(t, card(first)));
          await t.tap(find.text('Log Another Serving'));
          await t.pumpAndSettle();
          expect(find.text('Log another serving?'), findsOneWidget);
          await t.tap(find.text('Cancel'));
          await t.pumpAndSettle();
          expect(f.source.rows, hasLength(1));
          await f.data.logScheduledMeal(second, f.data.date, 1);
          await t.pumpAndSettle();
          expect(t.getSize(card(first)), firstSize);
          expect(t.getSize(card(second)), secondSize);
          for (final item in [first, second]) {
            alignedAction(
              t,
              card(item),
              key('logged-scheduled-options-${item.id}'),
            );
            bottomGap(t, card(item));
            expect(status(card(item)), findsOneWidget);
            foldedLoggedLine(t, card(item));
          }
          expect(
            find.descendant(
              of: category,
              matching: find.text('840 Cal logged'),
            ),
            findsOneWidget,
          );
          expect(
            t.getRect(card(second)).top - t.getRect(card(first)).bottom,
            closeTo(1, .01),
          );
          expect(
            t.getRect(category).bottom - 12,
            closeTo(t.getRect(card(second)).bottom, .01),
          );
          expect(
            find.descendant(
              of: category,
              matching: find.byType(WorkoutGlassCard),
            ),
            findsNothing,
          );
          await reveal(t, card(dinner));
          final dinnerSize = t.getSize(card(dinner));
          alignedAction(t, card(dinner), key('log-scheduled-${dinner.id}'));
          final gate = Completer<void>();
          f.source.writeGate = gate;
          final saving = f.data.logScheduledMeal(dinner, f.data.date, 1);
          await t.pump();
          expect(
            t.widget<IconButton>(key('log-scheduled-${dinner.id}')).onPressed,
            isNull,
          );
          expect(t.widget<PopupMenuButton<String>>(menu).enabled, isFalse);
          gate.complete();
          await saving;
          f.source.writeGate = null;
          await t.pumpAndSettle();
          expect(t.getSize(card(dinner)), dinnerSize);
          alignedAction(
            t,
            card(dinner),
            key('logged-scheduled-options-${dinner.id}'),
          );
          bottomGap(t, card(dinner));
          foldedLoggedLine(t, card(dinner));
          final dinnerCategory = key('diary-category-Dinner');
          expect(
            t.getRect(dinnerCategory).bottom - 12,
            closeTo(t.getRect(card(dinner)).bottom, .01),
          );
          final extra = await f.source.saveFood(
            name: 'Extra logged serving',
            portion: first.portion,
            consumedAt: f.now,
            category: 'Breakfast',
            requestId: 'extra-layout-only',
          );
          await f.data.loadDay(f.data.date);
          await t.pumpAndSettle();
          final extraCard = key('diary-entry-${extra.id}');
          await reveal(t, extraCard);
          alignedAction(t, extraCard, key('diary-entry-options-${extra.id}'));
          expect(status(extraCard), findsOneWidget);
          foldedLoggedLine(t, extraCard);
          await revealAndTap(
            t,
            key('diary-entry-options-${extra.id}'),
            diaryScroll(t, extraCard),
          );
          await t.tap(find.text('Remove Log'));
          await t.pumpAndSettle();
          expect(find.text('Remove log?'), findsOneWidget);
          await t.tap(find.text('Cancel'));
          await t.pumpAndSettle();
          expect(f.source.rows, hasLength(4));
          await revealAndTap(
            t,
            key('diary-entry-options-${extra.id}'),
            diaryScroll(t, extraCard),
          );
          await t.tap(find.text('Remove Log'));
          await t.pumpAndSettle();
          await t.tap(find.text('Remove Log'));
          await t.pumpAndSettle();
          expect(extraCard, findsNothing);
          expect(f.source.rows, hasLength(3));
          expect(f.data.loggedMeal(first), isNotNull);
          expect(f.data.loggedMeal(second), isNotNull);
          expect(f.data.loggedMeal(dinner), isNotNull);
          expect(f.data.totals!.calories, 1260);
          expect(f.data.activeMealPlanId, f.plan.id);
          expect(f.data.date, DateTime(2026, 11, 23));
          expect(f.source.savedPlans.single.toJson(), f.plan.toJson());
          expect(t.takeException(), isNull);
          await t.pumpWidget(const SizedBox());
        },
      );
    }
  }

  for (final wide in [false, true]) {
    testWidgets(
      'Lunch mixes planned and logged meals with uniform Duo spacing wide=$wide',
      (t) async {
        final f = DiaryFixture();
        await f.initialize();
        addTearDown(f.data.dispose);
        final lunch = await f.source.savePlanItem(
          planId: f.plan.id!,
          day: f.now.weekday,
          category: 'Lunch',
          name: 'Chicken Rice Bowl',
          portion: f.items.first.portion.copyWith(referenceCalories: 590),
        );
        final snack = await f.source.saveFood(
          name: 'Single logged snack',
          portion: f.items.first.portion,
          consumedAt: f.now,
          category: 'Snacks',
          requestId: 'single-snack',
        );
        await f.data.loadDay(f.data.date);
        await host(t, f, wide: wide);
        final lunchCard = card(lunch);
        final category = key('diary-category-Lunch');
        final snackCard = key('diary-entry-${snack.id}');
        final scroll = diaryScroll(t, lunchCard);
        Future<void> show(Finder target) async {
          t.state<ScrollableState>(scroll).position.jumpTo(0);
          await t.pumpAndSettle();
          if (target.evaluate().isEmpty) {
            await t.scrollUntilVisible(target, 180, scrollable: scroll);
          }
          await t
              .state<ScrollableState>(scroll)
              .position
              .ensureVisible(t.renderObject(target));
          await t.pumpAndSettle();
        }

        Future<Size> itemSize(Finder target) async {
          await show(target);
          return t.getSize(target);
        }

        final singleLunchSize = await itemSize(lunchCard);
        final singleSnackSize = await itemSize(snackCard);
        final dinnerSize = await itemSize(card(f.items.last));
        await show(lunchCard);
        final headerSize = t.getSize(category);
        final title = find.descendant(
          of: lunchCard,
          matching: find.text(lunch.name),
        );
        final titleOffset = t.getTopLeft(title) - t.getTopLeft(category);
        expect(
          t.widget<MealInformationCard>(snackCard).compactSpacing,
          isFalse,
        );
        final salmon = await f.source.saveFood(
          name: 'Salmon Brown Rice Plate',
          portion: f.items.first.portion.copyWith(referenceCalories: 520),
          consumedAt: f.now,
          category: 'Lunch',
          requestId: 'salmon-lunch',
        );
        await f.data.loadDay(f.data.date);
        await t.pumpAndSettle();
        final salmonCard = key('diary-entry-${salmon.id}');
        expect(await itemSize(snackCard), singleSnackSize);
        expect(await itemSize(card(f.items.last)), dinnerSize);
        await show(salmonCard);
        expect(t.getSize(lunchCard), singleLunchSize);
        expect(t.getTopLeft(title) - t.getTopLeft(category), titleOffset);
        expect(t.getSize(snackCard), singleSnackSize);
        expect(t.getSize(card(f.items.last)), dinnerSize);
        expect(
          t.widget<MealInformationCard>(salmonCard).compactSpacing,
          isTrue,
        );
        expect(
          t.widget<MealInformationCard>(salmonCard).serving,
          contains('12:00 PM'),
        );
        final separators = find.descendant(
          of: category,
          matching: find.byType(Divider),
        );
        expect(separators, findsNWidgets(2));
        expect(t.widget<Divider>(separators.last).height, 1);
        expect(
          t.getRect(salmonCard).top - t.getRect(lunchCard).bottom,
          closeTo(1, .01),
        );
        expect(
          t.getSize(category).height,
          closeTo(headerSize.height + t.getSize(salmonCard).height + 1, .01),
        );
        alignedAction(t, lunchCard, key('log-scheduled-${lunch.id}'));
        alignedAction(t, salmonCard, key('diary-entry-options-${salmon.id}'));
        foldedLoggedLine(t, salmonCard);
        expect(
          find.descendant(of: category, matching: find.text('520 Cal logged')),
          findsOneWidget,
        );
        expect(
          t.getRect(salmonCard).bottom - t.getRect(macros(salmonCard)).bottom,
          closeTo(12, .01),
        );
        await f.data.logScheduledMeal(lunch, f.data.date, 1);
        await t.pumpAndSettle();
        expect(t.getSize(lunchCard), singleLunchSize);
        alignedAction(
          t,
          lunchCard,
          key('logged-scheduled-options-${lunch.id}'),
        );
        foldedLoggedLine(t, lunchCard);
        if (wide) {
          final calories = find.descendant(
            of: lunchCard,
            matching: find.text('590 Cal'),
          );
          final badge = status(lunchCard);
          expect(
            t.getRect(badge).left,
            closeTo(t.getRect(calories).right + 8, .01),
          );
          expect(t.getCenter(badge).dy, closeTo(t.getCenter(calories).dy, .01));
        }
        final third = await f.source.saveFood(
          name: 'Lentil bowl',
          portion: f.items.first.portion,
          consumedAt: f.now,
          category: 'Lunch',
          requestId: 'third-lunch',
        );
        await f.data.loadDay(f.data.date);
        await t.pumpAndSettle();
        final thirdCard = key('diary-entry-${third.id}');
        await show(thirdCard);
        expect(separators, findsNWidgets(3));
        for (final entry in [salmon, third]) {
          final item = key('diary-entry-${entry.id}');
          expect(t.widget<MealInformationCard>(item).compactSpacing, isTrue);
          alignedAction(t, item, key('diary-entry-options-${entry.id}'));
          foldedLoggedLine(t, item);
        }
        expect(
          t.getRect(thirdCard).top - t.getRect(salmonCard).bottom,
          closeTo(1, .01),
        );
        expect(
          t.getRect(category).bottom - 12,
          closeTo(t.getRect(thirdCard).bottom, .01),
        );
        expect(await itemSize(snackCard), singleSnackSize);
        expect(await itemSize(card(f.items.last)), dinnerSize);
        expect(f.data.entries, hasLength(4));
        expect(f.data.activeMealPlanId, f.plan.id);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );
  }

  testWidgets(
    'narrow folded logged line keeps calories and status together below the title',
    (t) async {
      final f = DiaryFixture();
      await f.initialize(quantity: 12.5);
      addTearDown(f.data.dispose);
      await host(t, f, wide: false, scale: 1.5);
      final item = f.items.first;
      final size = t.getSize(card(item));
      final servingRow = find
          .descendant(of: card(item), matching: find.byType(Wrap))
          .first;
      final servingHeight = t.getSize(servingRow).height;
      final action = t
          .getRect(key('log-scheduled-${item.id}'))
          .shift(-t.getTopLeft(card(item)));
      await f.data.logScheduledMeal(item, f.data.date, 12.5);
      await t.pumpAndSettle();
      // Extra lines at larger text sizes use only their natural text height.
      expect(
        t.getSize(card(item)).height,
        closeTo(
          size.height + t.getSize(servingRow).height - servingHeight,
          .01,
        ),
      );
      final menu = key('logged-scheduled-options-${item.id}');
      alignedAction(t, card(item), menu);
      expect(t.getRect(menu).shift(-t.getTopLeft(card(item))), action);
      foldedLoggedLine(t, card(item));
      expect(
        t.getRect(status(card(item))).top,
        greaterThanOrEqualTo(t.getRect(menu).bottom),
      );
      expect(
        t.getRect(status(card(item))).right,
        lessThanOrEqualTo(t.getRect(card(item)).right - 16 + .01),
      );
      for (final text
          in find
              .descendant(of: card(item), matching: find.byType(Text))
              .evaluate()) {
        final bounds = t.getRect(find.byWidget(text.widget));
        expect(
          bounds.right,
          lessThanOrEqualTo(t.getRect(card(item)).right - 16 + .01),
        );
        expect(
          bounds.left,
          greaterThanOrEqualTo(t.getRect(card(item)).left + 16 - .01),
        );
      }
      bottomGap(t, card(item));
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'Android reuses compact per-item actions and inline Logged without extra height',
    (t) async {
      final f = DiaryFixture();
      await f.initialize();
      addTearDown(f.data.dispose);
      await host(t, f, wide: false, platform: TargetPlatform.android);
      final item = f.items.first;
      final unlogged = t.widget<MealInformationCard>(card(item));
      expect(unlogged.trailing, isNotNull);
      expect(unlogged.loggedStatus, isFalse);
      final size = t.getSize(card(item));
      await f.data.logScheduledMeal(item, f.data.date, 1);
      await t.pumpAndSettle();
      final legacy = t.widget<MealInformationCard>(card(item));
      expect(legacy.footer, isNull);
      expect(legacy.trailing, isNotNull);
      expect(legacy.loggedStatus, isTrue);
      expect(t.getSize(card(item)), size);
      alignedAction(t, card(item), key('logged-scheduled-options-${item.id}'));
      foldedLoggedLine(t, card(item));
      expect(status(card(item)), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );
}

import 'package:digigym/screens/food_entry_editor.dart';
import 'package:digigym/screens/nutrition_workspace.dart';
import 'package:digigym/services/meal_recommendation_service.dart';
import 'package:digigym/theme/digigym_dashboard_theme.dart';
import 'package:digigym/theme/meals_theme.dart';
import 'package:digigym/widgets/duo_layout.dart';
import 'package:digigym/widgets/meal_nutrition_summary.dart';
import 'package:digigym/widgets/daily_calorie_progress_card.dart';
import 'package:digigym_backend_client/digigym_backend_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_diary_logged_card_layout_test.dart' as diary;
import 'duo_home_layout_test.dart' as native;
import 'recommended_workout_routines_widgets_test.dart'
    show revealAndTap, verticalIn;
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

Finder key(String value) => find.byKey(ValueKey(value));
Finder get editor => find.byType(FoodEntryEditor);
Finder scroll() => verticalIn(editor);

Future<void> show(WidgetTester t, Finder target) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await t.pumpAndSettle();
  final viewport = scroll();
  t.state<ScrollableState>(viewport).position.jumpTo(0);
  await t.pumpAndSettle();
  if (target.evaluate().isEmpty) {
    await t.scrollUntilVisible(target, 160, scrollable: viewport);
  }
  await t
      .state<ScrollableState>(viewport)
      .position
      .ensureVisible(t.renderObject(target));
  await t.pumpAndSettle();
}

Future<void> tap(WidgetTester t, Finder target) async {
  await show(t, target);
  expect(target.hitTestable(), findsOneWidget);
  await t.tap(target);
  await t.pumpAndSettle();
}

Future<void> open(
  WidgetTester t,
  diary.DiaryFixture f,
  FoodEntry row, {
  required bool wide,
}) async {
  await f.data.loadDay(f.data.date);
  await diary.host(t, f, wide: wide);
  final item = key('diary-entry-${row.id}');
  await revealAndTap(
    t,
    key('diary-entry-options-${row.id}'),
    diary.diaryScroll(t, item),
  );
  await t.tap(find.text('Edit Log'));
  await t.pumpAndSettle();
  expect(editor, findsOneWidget);
}

void main() {
  setUpAll(loadWorkoutVisualFonts);
  for (final wide in [false, true]) {
    testWidgets(
      'Duo edit shows collapsed details and saves unchanged exact numeric values wide=$wide',
      (t) async {
        final f = diary.DiaryFixture();
        await f.initialize();
        addTearDown(f.data.dispose);
        final portion = FoodPortion(
          quantity: 1.3333333333333333,
          unit: 'serving',
          referenceQuantity: 1,
          referenceUnit: 'serving',
          referenceCalories: 201.23456789012345,
          referenceProtein: 27.599999999999998,
          referenceCarbs: null,
          referenceFat: 18.9,
          sourceType: 'custom',
          sourceId: 'precise-reference',
          description: 'Original serving information.',
        );
        final row = await f.source.saveFood(
          name: 'Precise meal',
          portion: portion,
          consumedAt: f.now,
          category: 'Breakfast',
          requestId: 'precise-editor',
        );
        await open(t, f, row, wide: wide);
        expect(t.widget<FoodEntryEditor>(editor).duoDiary, isTrue);
        expect(t.widget<FoodEntryEditor>(editor).embedded, wide);
        final back = find.descendant(
          of: editor,
          matching: find.byType(BackButton),
        );
        expect(back, wide ? findsNothing : findsOneWidget);
        if (wide) {
          final header = t.getRect(key('duo-food-editor-header'));
          expect(header.top, closeTo(t.getRect(editor).top + 16, .01));
          expect(header.height, greaterThanOrEqualTo(kMinInteractiveDimension));
          expect(
            t.getRect(find.text('Edit Food')).left,
            closeTo(header.left, .01),
          );
          expect(
            t.getRect(find.text('Edit Food')).center.dy,
            closeTo(header.center.dy, .01),
          );
        }
        final nutrition = t.widget<MealNutritionValues>(key('portion-preview'));
        expect(nutrition.calories, 268);
        expect(nutrition.protein, '36.8 g');
        expect(nutrition.carbs, 'Unknown');
        final previewChips = find.descendant(
          of: key('portion-preview'),
          matching: find.byType(MealMacroChip),
        );
        for (final chip in previewChips.evaluate()) {
          expect((chip.widget as MealMacroChip).labelWeight, FontWeight.w400);
          expect((chip.widget as MealMacroChip).valueWeight, FontWeight.w600);
        }
        final workspaceRoute = ModalRoute.of(
          t.element(find.byType(NutritionWorkspace, skipOffstage: false)),
        );
        expect(
          ModalRoute.of(t.element(editor)),
          wide ? same(workspaceRoute) : isNot(same(workspaceRoute)),
        );
        if (wide) {
          expect(find.byType(DailyCalorieProgressCard), findsOneWidget);
          expect(
            t.getRect(editor).left,
            greaterThan(t.getRect(find.byType(DailyCalorieProgressCard)).right),
          );
        }
        await show(t, key('food-nutrition-details'));
        expect(find.text('Nutrition Details'), findsOneWidget);
        expect(find.text('Reference serving & nutrition'), findsNothing);
        expect(key('food-protein').hitTestable(), findsNothing);
        expect(
          t
              .widget<ExpansionTile>(key('food-nutrition-details'))
              .initiallyExpanded,
          isFalse,
        );
        await tap(t, key('food-nutrition-details'));
        await show(t, key('food-protein'));
        expect(
          t.widget<TextField>(key('food-protein')).controller!.text,
          '27.6',
        );
        expect(
          t.widget<TextField>(key('food-carbs')).controller!.text,
          isEmpty,
        );
        expect(find.text('Original serving information.'), findsOneWidget);
        await show(t, key('food-name'));
        await t.enterText(key('food-name'), 'Same precision, new name');
        await t.pumpAndSettle();
        await show(t, key('save-food'));
        expect(key('save-food').hitTestable(), findsOneWidget);
        expect(
          t.getRect(key('save-food')).bottom,
          lessThanOrEqualTo(t.view.physicalSize.height - 34),
        );
        if (!wide) {
          expect(
            t.getRect(key('save-food')).right,
            lessThanOrEqualTo(t.view.physicalSize.width - 84),
          );
        }
        await t.tap(key('save-food'));
        await t.pumpAndSettle();
        expect(editor, findsNothing);
        final saved = f.source.rows.single;
        expect(saved.id, row.id);
        expect(saved.name, 'Same precision, new name');
        expect(saved.portion!.toJson(), portion.toJson());
        expect(saved.consumedAt, row.consumedAt);
        expect(saved.mealCategory, row.mealCategory);
        expect(f.source.writes, 2);
        if (wide) {
          expect(
            find.byKey(
              PageStorageKey(
                'diary-entries-${f.data.accountId}-${f.data.date}',
              ),
            ),
            findsOneWidget,
          );
        }
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );

    testWidgets(
      'Duo editing recalculates accurately and keeps Save reachable with keyboard and details wide=$wide',
      (t) async {
        final f = diary.DiaryFixture();
        await f.initialize();
        addTearDown(f.data.dispose);
        addTearDown(t.view.resetViewInsets);
        final row = await f.source.saveFood(
          name: 'Weighted food',
          portion: FoodPortion(
            quantity: 150,
            unit: 'g',
            referenceQuantity: 100,
            referenceUnit: 'g',
            referenceCalories: 165,
            referenceProtein: 31,
            referenceCarbs: null,
            referenceFat: 4,
            sourceType: 'custom',
            description: 'Imported nutrition for 100 g.',
          ),
          consumedAt: f.now,
          category: 'Breakfast',
          requestId: 'weighted-editor',
        );
        await open(t, f, row, wide: wide);
        await tap(t, key('food-nutrition-details'));
        await show(t, key('food-fat'));
        await t.enterText(key('food-fat'), '');
        await t.pumpAndSettle();
        await tap(t, key('save-food'));
        expect(editor, findsOneWidget);
        expect(f.source.writes, 1);
        expect(find.textContaining('Keep existing macros'), findsOneWidget);
        await show(t, key('food-fat'));
        await t.enterText(key('food-fat'), '4');
        await show(t, key('food-quantity'));
        await t.enterText(key('food-quantity'), '-1');
        await t.pumpAndSettle();
        await tap(t, key('save-food'));
        expect(editor, findsOneWidget);
        expect(f.source.writes, 1);
        await show(t, key('food-quantity'));
        await t.enterText(key('food-quantity'), '200');
        await t.pumpAndSettle();
        final unit = find.descendant(
          of: key('portion-unit-g'),
          matching: find.byType(DropdownButton<String>),
        );
        expect(
          t.widget<DropdownButton<String>>(unit).items!.map((i) => i.value),
          isNot(contains('ml')),
        );
        await show(t, key('food-protein'));
        await t.enterText(key('food-protein'), '30.25');
        await show(t, key('food-reference-calories'));
        await t.enterText(key('food-reference-calories'), '200');
        await t.pumpAndSettle();
        await show(t, key('portion-preview'));
        expect(find.textContaining('400 Cal'), findsOneWidget);
        expect(
          find.byWidgetPredicate(
            (w) =>
                w is MealMacroChip &&
                w.label == 'Carbs' &&
                w.value == 'Unknown',
          ),
          findsOneWidget,
        );
        t.view.viewInsets = const FakeViewPadding(bottom: 220);
        await t.pumpAndSettle();
        await show(t, key('save-food'));
        expect(key('save-food').hitTestable(), findsOneWidget);
        expect(
          t.getRect(key('save-food')).bottom,
          lessThanOrEqualTo(t.view.physicalSize.height - 220),
        );
        await t.tap(key('save-food'));
        await t.pumpAndSettle();
        expect(editor, findsNothing);
        final saved = f.source.rows.single;
        expect(saved.id, row.id);
        expect(saved.calories, 400);
        expect(saved.proteinGrams, 60.5);
        expect(saved.carbohydrateGrams, isNull);
        expect(saved.fatGrams, 8);
        expect(saved.portion!.unit, 'g');
        expect(saved.portion!.referenceUnit, 'g');
        expect(saved.portion!.description, row.portion!.description);
        expect(f.data.todayTotals!.calories, 400);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );
  }

  testWidgets(
    'unfolded editor Cancel restores and reopens the diary without changing the left column or entry',
    (t) async {
      final f = diary.DiaryFixture();
      await f.initialize();
      addTearDown(f.data.dispose);
      final row = await f.source.saveFood(
        name: 'Unchanged food',
        portion: f.items.first.portion,
        consumedAt: f.now,
        category: 'Breakfast',
        requestId: 'cancel-editor',
      );
      await f.data.loadDay(f.data.date);
      await diary.host(t, f, wide: true);
      final calorieRect = t.getRect(find.byType(DailyCalorieProgressCard));
      final sourceSnapshot = row.toJson();
      final item = key('diary-entry-${row.id}');
      for (var attempt = 0; attempt < 2; attempt++) {
        await revealAndTap(
          t,
          key('diary-entry-options-${row.id}'),
          diary.diaryScroll(t, item),
        );
        await t.tap(find.text('Edit Log'));
        await t.pumpAndSettle();
        expect(t.getRect(find.byType(DailyCalorieProgressCard)), calorieRect);
        await t.enterText(key('food-name'), 'Unsaved name');
        await t.pumpAndSettle();
        expect(
          find.descendant(of: editor, matching: find.byType(BackButton)),
          findsNothing,
        );
        await t.tap(find.widgetWithText(TextButton, 'Cancel'));
        await t.pumpAndSettle();
        expect(editor, findsNothing);
        expect(
          find.byKey(
            PageStorageKey('diary-entries-${f.data.accountId}-${f.data.date}'),
          ),
          findsOneWidget,
        );
        expect(t.getRect(find.byType(DailyCalorieProgressCard)), calorieRect);
        expect(f.source.rows.single.toJson(), sourceSnapshot);
        expect(f.source.writes, 1);
      }
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'unfolded edit draft survives folded and unfolded posture changes',
    (t) async {
      final f = diary.DiaryFixture();
      await f.initialize();
      addTearDown(f.data.dispose);
      final wide = ValueNotifier(true);
      addTearDown(wide.dispose);
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = native.rightRegions.size;
      final row = await f.source.saveFood(
        name: 'Posture draft',
        portion: f.items.first.portion,
        consumedAt: f.now,
        category: 'Breakfast',
        requestId: 'posture-draft',
      );
      await f.data.loadDay(f.data.date);
      await t.pumpWidget(
        MaterialApp(
          theme: DigiGymDashboardTheme.content(
            DigiGymDashboardTheme.light(
              ThemeData(platform: TargetPlatform.iOS),
            ),
          ),
          builder: (context, child) => ValueListenableBuilder<bool>(
            valueListenable: wide,
            builder: (context, isWide, _) {
              final regions = isWide
                  ? native.rightRegions
                  : native.outerPortraitRegions;
              return MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  padding: regions.safeArea,
                  viewPadding: regions.safeArea,
                  systemGestureInsets: const EdgeInsets.only(bottom: 34),
                ),
                child: DuoLayout(
                  pose: regions.pose,
                  navigationRegions: regions,
                  expandedLandscape: isWide,
                  sideNavigation: isWide,
                  child: SafeArea(top: false, bottom: false, child: child!),
                ),
              );
            },
          ),
          home: MealsTheme(
            child: NutritionWorkspace(
              user: f.user,
              controller: f.data,
              recommendations: const MealRecommendationService().recommend(
                f.user,
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      await f.data.useMealPlan(f.plan.id!);
      await t.pumpAndSettle();
      await revealAndTap(
        t,
        key('diary-entry-options-${row.id}'),
        diary.diaryScroll(t, key('diary-entry-${row.id}')),
      );
      await t.tap(find.text('Edit Log'));
      await t.pumpAndSettle();
      final state = t.state(editor);
      await t.enterText(key('food-name'), 'Unsaved posture draft');
      await t.pumpAndSettle();
      t.view.physicalSize = native.outerPortraitRegions.size;
      wide.value = false;
      await t.pumpAndSettle();
      expect(t.state(editor), same(state));
      expect(
        t.widget<TextField>(key('food-name')).controller!.text,
        'Unsaved posture draft',
      );
      t.view.physicalSize = native.rightRegions.size;
      wide.value = true;
      await t.pumpAndSettle();
      expect(t.state(editor), same(state));
      expect(
        t.widget<TextField>(key('food-name')).controller!.text,
        'Unsaved posture draft',
      );
      expect(find.byType(DailyCalorieProgressCard), findsOneWidget);
      await t.tap(find.widgetWithText(TextButton, 'Cancel'));
      await t.pumpAndSettle();
      expect(editor, findsNothing);
      expect(f.source.rows.single.name, 'Posture draft');
      expect(f.source.writes, 1);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );
}

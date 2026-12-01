import 'dart:io';
import 'dart:ui' as ui;

import 'package:digigym/models/daily_overview.dart';
import 'package:digigym/models/workout_checklist.dart';
import 'package:digigym/models/workout_plan.dart';
import 'package:digigym/screens/food_entry_editor.dart';
import 'package:digigym/screens/home_screen.dart';
import 'package:digigym/screens/nutrition_workspace.dart';
import 'package:digigym/services/meal_recommendation_service.dart';
import 'package:digigym/services/nutrition_controller.dart';
import 'package:digigym/services/workout_schedule_controller.dart';
import 'package:digigym/services/workout_scheduling.dart';
import 'package:digigym/theme/home_activity_colors.dart';
import 'package:digigym/widgets/daily_overview_card.dart';
import 'package:digigym/widgets/soft_glow_icon.dart';
import 'package:digigym/widgets/meal_nutrition_summary.dart';
import 'package:digigym/widgets/meal_recommendation_card.dart';
import 'package:digigym_backend_client/digigym_backend_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'daily_overview_test.dart' as overview;
import 'fit_115_flows_test.dart' as fit;
import 'support/memory_nutrition_source.dart';
import 'support/memory_schedule_storage.dart';
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

final today = DateTime(2026, 11, 23, 12);
final user = fit.account()
  ..fitnessLevel = 'Intermediate'
  ..fitnessGoal = 'Build Muscle'
  ..workoutTime = 30;
final plan = WorkoutPlan.forUser(user);
AssignedWorkoutDay assigned(Set<int>? days, [DateTime? at]) =>
    WorkoutScheduling.week(
      user: user,
      workoutDays: days,
      date: at ?? today,
    ).firstWhere((day) => day.date == DateUtils.dateOnly(at ?? today));
DailyOverviewData data({
  Set<int>? days = const {1},
  List<CompletedWorkout> rows = const [],
  WorkoutChecklistProgress? marks,
  DateTime? at,
  String? owner = fit.accountId,
  OverviewHistoryStatus status = OverviewHistoryStatus.ready,
}) => DailyOverviewData.read(
  accountId: owner,
  now: at ?? today,
  history: rows,
  historyStatus: status,
  calories: 640,
  target: 2009,
  checklist: marks,
  assignment: assigned(days, at),
);
WorkoutChecklistProgress marks({String? id, DateTime? date}) =>
    WorkoutChecklistProgress(
      accountId: fit.accountId,
      date: date ?? DateUtils.dateOnly(today),
      planId: id ?? workoutChecklistPlanId(plan),
      checked: 5,
      total: 17,
    );
Finder key(String value) => find.byKey(ValueKey(value));
Future<void> viewport(WidgetTester tester) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(1280 / 3, 952);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
}

Future<void> capture(WidgetTester tester, String name) async {
  if (!const bool.fromEnvironment('DIGIGYM24_REVIEW')) return;
  await tester.runAsync(() async {
    final context = tester.element(find.byType(HomeScreen));
    await precacheImage(
      const AssetImage('assets/branding/digigym_horizontal_dark.png'),
      context,
    );
    await precacheImage(
      const AssetImage('assets/branding/digigym_horizontal_light.png'),
      context,
    );
    await precacheImage(
      const AssetImage('assets/images/digigym_workout_icon.png'),
      context,
    );
  });
  await tester.pumpAndSettle();
  final root = tester.renderObject<RenderRepaintBoundary>(
    find.byType(RepaintBoundary).first,
  );
  await tester.runAsync(() async {
    final image = await root.toImage(pixelRatio: 3);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    final output = File('build/digigym24-review/$name.png');
    output.parent.createSync(recursive: true);
    output.writeAsBytesSync(png!.buffer.asUint8List());
    image.dispose();
  });
}

void main() {
  setUpAll(loadWorkoutVisualFonts);
  test('neutral schedule display changes neither workout completion nor calorie/weekly credit', () {
    final training = data();
    for (final (days, kind) in [
      (<int>{0}, OverviewWorkoutDay.rest),
      (<int>{0, 1}, OverviewWorkoutDay.recovery),
    ]) {
      final d = data(days: days);
      expect(d.workoutDay, kind);
      expect(d.workoutProgress, 0);
      expect(d.activeDays, 0);
      expect(d.calorieProgress, training.calorieProgress);
      expect(d.consistencyProgress, training.consistencyProgress);
      expect(d.checklist, isNull);
      // Old strength marks cannot turn a non-recording assignment green.
      expect(data(days: days, marks: marks()).workoutDay, kind);
      expect(data(days: days, marks: marks()).checklist, isNull);
    }
  });
  test('saved legacy, detailed and partial activity precede rest/recovery without summing progress', () {
    final partial = overview.row(
      2,
      today,
      outcome: WorkoutOutcome.partiallyCompleted,
      progress: 2 / 17,
      prescribed: 17,
      fulfilled: 2,
    );
    for (final days in [
      <int>{0},
      <int>{0, 1},
    ]) {
      for (final record in [
        overview.row(1, today),
        partial,
        overview.row(3, today, outcome: WorkoutOutcome.completedAsPlanned),
      ]) {
        final d = data(days: days, rows: [record]);
        expect(d.workoutDay, OverviewWorkoutDay.training);
        expect(
          d.workoutProgress,
          record == partial ? closeTo(2 / 17, .00001) : 1,
        );
        expect(d.activeDays, 1);
      }
      expect(
        data(
          days: days,
          rows: [
            overview.row(
              4,
              today,
              outcome: WorkoutOutcome.endedWithoutActivity,
            ),
          ],
        ).workoutDay,
        days.length == 1
            ? OverviewWorkoutDay.rest
            : OverviewWorkoutDay.recovery,
      );
    }
  });
  test('supported local progress, dates, ownership and missing schedule stay honest', () {
    expect(data(marks: marks()).workoutProgress, 5 / 17);
    expect(data(marks: marks()).workoutDay, OverviewWorkoutDay.training);
    expect(data(marks: marks(id: 'another-plan')).workoutProgress, 0);
    expect(data(marks: marks(date: DateTime(2026, 11, 22))).workoutProgress, 0);
    expect(data(days: null).workoutDay, OverviewWorkoutDay.training);
    for (final state in [
      OverviewHistoryStatus.loading,
      OverviewHistoryStatus.unavailable,
    ]) {
      expect(
        data(days: {0}, status: state).workoutDay,
        OverviewWorkoutDay.training,
      );
    }
    expect(
      data(days: {0}, owner: null).workoutDay,
      OverviewWorkoutDay.training,
    );
    final tomorrow = DateTime(2026, 11, 24, 12);
    final d = data(days: {2}, at: tomorrow, rows: [overview.row(1, today)]);
    expect(d.workoutDay, OverviewWorkoutDay.training);
    expect(d.workoutProgress, 0);
    expect(d.activeDays, 1);
  });
  for (final dark in [true, false]) {
    testWidgets(
      'neutral ring geometry and other rings remain intact dark=$dark',
      (tester) async {
        await viewport(tester);
        Size? geometry;
        for (final days in [
          <int>{1},
          <int>{0},
          <int>{0, 1},
        ]) {
          final d = data(days: days);
          await tester.pumpWidget(
            fit.app(
              Scaffold(body: DailyOverviewCard(data: d)),
              mode: dark ? ThemeMode.dark : ThemeMode.light,
            ),
          );
          await tester.pumpAndSettle();
          final outer = tester.widget<CircularProgressIndicator>(
            key('daily-overview-workout-ring'),
          );
          final neutral = d.workoutDay != OverviewWorkoutDay.training;
          expect(outer.value, neutral ? 1 : 0);
          expect(outer.strokeWidth, 15);
          expect(outer.strokeCap, StrokeCap.round);
          expect(
            outer.color,
            neutral
                ? (dark ? const Color(0xFF9CA8B3) : const Color(0xFF5C6873))
                : isNotNull,
          );
          final size = tester.getSize(key('daily-overview-rings'));
          geometry ??= size;
          expect(size, geometry);
          expect(
            tester
                .widget<CircularProgressIndicator>(
                  key('daily-overview-calories-ring'),
                )
                .value,
            d.calorieProgress,
          );
          expect(
            tester
                .widget<CircularProgressIndicator>(
                  key('daily-overview-consistency-ring'),
                )
                .value,
            0,
          );
          if (neutral) {
            expect(
              find.byWidgetPredicate(
                (widget) =>
                    widget is SoftGlowIcon &&
                    widget.icon == Icons.bedtime_outlined,
              ),
              findsOneWidget,
            );
          }
          expect(tester.takeException(), isNull);
        }
        await tester.pumpWidget(const SizedBox());
      },
    );
    testWidgets(
      'Home and streak respond to real assignment notifications without credit dark=$dark',
      (tester) async {
        await viewport(tester);
        final api = fit.FitApi()
          ..restoredProfile = user
          ..streak = 2;
        api.workoutSchedules[fit.accountId] = [1];
        final schedule = WorkoutScheduleController(
          accountId: fit.accountId,
          api: api,
        );
        await schedule.initialize();
        final nutrition = MemoryNutritionSource()..ownerId = fit.accountId;
        await tester.pumpWidget(
          fit.app(
            HomeScreen(
              user: user,
              api: api,
              clock: () => today,
              workoutSchedule: schedule,
              nutritionDataSource: nutrition,
              workoutSessionStorage: MemoryScheduleStorage(),
              workoutPreferenceStorage: MemoryScheduleStorage(),
              workoutChecklistStorage: MemoryScheduleStorage(),
              onLogout: () async {},
              onUpdateProfile: (_) {},
            ),
            mode: dark ? ThemeMode.dark : ThemeMode.light,
          ),
        );
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<DailyOverviewCard>(find.byType(DailyOverviewCard))
              .data
              .workoutDay,
          OverviewWorkoutDay.training,
        );
        if (dark) await capture(tester, '01-workout-day-fixture');
        for (final (days, kind, label) in [
          (<int>{0}, OverviewWorkoutDay.rest, 'Rest Day'),
          (<int>{0, 1}, OverviewWorkoutDay.recovery, 'Recovery Day'),
        ]) {
          await schedule.save(days);
          await tester.pumpAndSettle();
          expect(
            tester
                .widget<DailyOverviewCard>(find.byType(DailyOverviewCard))
                .data
                .workoutDay,
            kind,
          );
          expect(find.text(label), findsOneWidget);
          if (dark || kind == OverviewWorkoutDay.rest) {
            await capture(
              tester,
              '${kind.name}-${dark ? 'dark' : 'light'}-fixture',
            );
          }
          await tester.tap(key('view-workout-streak'));
          await tester.pumpAndSettle();
          expect(find.text(label), findsWidgets);
          expect(tester.widget<Text>(key('streak-count')).data, '2');
          expect(key('streak-today-status'), findsOneWidget);
          expect(find.byTooltip('View Workout History'), findsOneWidget);
          await tester.tap(find.byTooltip('Close'));
          await tester.pumpAndSettle();
        }
        expect(api.completionCalls, 0);
        expect(api.recordedDays, isEmpty);
        expect(api.history, isEmpty);
        expect(nutrition.writes, 0);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        schedule.dispose();
      },
    );
    testWidgets(
      'Meals calories, neutral icons and Diary hierarchy preserve data dark=$dark',
      (tester) async {
        await viewport(tester);
        final source = MemoryNutritionSource()..ownerId = fit.accountId;
        final entry = await source.saveFood(
          name: 'Black Bean & Avocado Burrito',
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
        );
        final snapshot = entry.toJson();
        final writes = source.writes;
        final controller = NutritionController(
          source: source,
          accountId: fit.accountId,
          clock: () => today,
        );
        await controller.initialize();
        final meals = const MealRecommendationService().recommend(user);
        await tester.pumpWidget(
          fit.app(
            NutritionWorkspace(
              user: user,
              controller: controller,
              recommendations: meals,
            ),
            mode: dark ? ThemeMode.dark : ThemeMode.light,
          ),
        );
        await tester.pumpAndSettle();
        final card = key('diary-entry-${entry.id}');
        await tester.scrollUntilVisible(
          card,
          250,
          scrollable: find
              .byWidgetPredicate(
                (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
              )
              .first,
        );
        final calorie = find.descendant(
          of: card,
          matching: find.text('640 Cal'),
        );
        expect(
          tester.widget<Text>(calorie).style!.color,
          HomeActivityColors.calories(
            dark ? Brightness.dark : Brightness.light,
          ),
        );
        expect(tester.widget<Text>(calorie).style!.fontWeight, FontWeight.w600);
        expect(
          tester
              .widget<Text>(
                find.descendant(of: card, matching: find.text(entry.name)),
              )
              .style!
              .fontWeight,
          FontWeight.w800,
        );
        final serving =
            tester
                    .widget<Text>(key('diary-entry-serving-${entry.id}'))
                    .textSpan!
                as TextSpan;
        expect(serving.children!.first.style!.fontWeight, FontWeight.w600);
        final chips = tester.widgetList<MealMacroChip>(
          find.descendant(of: card, matching: find.byType(MealMacroChip)),
        );
        expect(chips.map((c) => c.value), ['27.6 g', '99.9 g', '18.9 g']);
        expect(chips.map((c) => c.label), ['Protein', 'Carbs', 'Fat']);
        expect(chips.every((c) => c.valueWeight == FontWeight.w800), isTrue);
        await tester.tap(find.text('Discover'));
        await tester.pumpAndSettle();
        final mealCard = find.byType(MealRecommendationCard).first;
        await Scrollable.ensureVisible(tester.element(mealCard), alignment: .5);
        await tester.pumpAndSettle();
        final meal = tester.widget<MealRecommendationCard>(mealCard);
        expect(meal.refinedPresentation, isTrue);
        final cal = find.descendant(
          of: mealCard,
          matching: find.text('${meal.meal.calories} Cal'),
        );
        expect(
          tester.widget<Text>(cal).style!.color,
          HomeActivityColors.calories(
            dark ? Brightness.dark : Brightness.light,
          ),
        );
        expect(tester.widget<Text>(cal).style!.fontWeight, FontWeight.w600);
        expect(tester.widget<Text>(cal).style!.fontSize, 17);
        final foodIcon = tester.widget<Icon>(
          find.descendant(
            of: mealCard,
            matching: find.byIcon(MealRecommendationCard.icons.first),
          ),
        );
        expect(
          foodIcon.color,
          Theme.of(tester.element(mealCard)).colorScheme.onSurfaceVariant,
        );
        await tester.tap(mealCard);
        await tester.pumpAndSettle();
        await Scrollable.ensureVisible(
          tester.element(key('log-recommended-meal')),
        );
        await tester.tap(key('log-recommended-meal'));
        await tester.pumpAndSettle();
        expect(find.byType(FoodEntryEditor), findsNothing);
        expect(key('quick-meal-servings'), findsOneWidget);
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(source.rows.single.toJson(), snapshot);
        expect(source.writes, writes);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        controller.dispose();
      },
    );
  }
}

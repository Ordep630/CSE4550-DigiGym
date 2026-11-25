import 'package:digigym/models/workout_plan.dart';
import 'package:digigym/models/workout_record_details.dart';
import 'package:digigym/models/workout_schedule_day.dart';
import 'package:digigym/screens/home_screen.dart';
import 'package:digigym/screens/workouts_screen.dart';
import 'package:digigym/screens/workout_exercises_screen.dart';
import 'package:digigym/screens/workout_history_screen.dart';
import 'package:digigym/services/workout_schedule_controller.dart';
import 'package:digigym/services/workout_session_controller.dart';
import 'package:digigym/widgets/meal_nutrition_summary.dart';
import 'package:digigym/widgets/monthly_activity_calendar.dart';
import 'package:digigym/widgets/workout_assignment_heading.dart';
import 'package:digigym/widgets/dot_matrix_text.dart';
import 'package:digigym/theme/digigym_dot_typography.dart';
import 'package:digigym_backend_client/digigym_backend_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fit_115_flows_test.dart' as fit;
import 'support/memory_nutrition_source.dart';
import 'support/memory_schedule_storage.dart';

class _HistoryApi extends fit.FitApi {
  int reads = 0;
  @override
  Future<List<CompletedWorkout>> getWorkoutHistory() {
    reads++;
    return super.getWorkoutHistory();
  }
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    for (final font in ['Inter', 'Doto']) {
      await (FontLoader(
        'DigiGym$font',
      )..addFont(rootBundle.load('assets/fonts/$font-Variable.ttf'))).load();
    }
  });
  final now = DateTime(2026, 11, 22, 12);
  final user = fit.account()
    ..fitnessLevel = 'Intermediate'
    ..fitnessGoal = 'Build Muscle'
    ..workoutTime = 30;
  CompletedWorkout row(
    int id,
    String name,
    DateTime time, {
    WorkoutOutcome? outcome,
  }) => CompletedWorkout(
    id: id,
    authUserId: UuidValue.fromString(fit.accountId),
    workoutName: name,
    completedAt: time,
    durationMinutes: 30,
    outcome: outcome,
    details: '{"version":1,"activeMilliseconds":140000,"plannedSeconds":1800,"exercises":[]}',
  );
  List<CompletedWorkout> rows() => [
    row(1, 'Nov 21 session', DateTime(2026, 11, 21, 12).toUtc()),
    row(2, 'Nov 22 early', DateTime(2026, 11, 22, 8).toUtc()),
    row(3, 'Nov 20 session', DateTime(2026, 11, 20, 12).toUtc()),
    row(
      4,
      'Nov 22 late partial',
      DateTime(2026, 11, 22, 11).toUtc(),
      outcome: WorkoutOutcome.partiallyCompleted,
    ),
    row(
      5,
      'Nov 22 planned',
      DateTime(2026, 11, 22, 9).toUtc(),
      outcome: WorkoutOutcome.completedAsPlanned,
    ),
  ];
  Finder key(String value) => find.byKey(ValueKey(value));
  Future<void> size(
    WidgetTester tester, {
    double width = 420,
    double height = 1500,
  }) async {
    tester.view.physicalSize = Size(width, height);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await Scrollable.ensureVisible(tester.element(finder), alignment: .5);
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> pick(WidgetTester tester, DateTime date) async {
    await tap(tester, key('workout-history-calendar'));
    expect(find.byType(DatePickerDialog), findsOneWidget);
    tester
        .widget<CalendarDatePicker>(find.byType(CalendarDatePicker))
        .onDateChanged(date);
    await tester.pump();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
  }

  Future<WorkoutSessionController> history(
    WidgetTester tester,
    _HistoryApi api, {
    DateTime? day,
    bool dark = true,
  }) async {
    final session = WorkoutSessionController(
      accountId: fit.accountId,
      api: api,
      storage: MemoryScheduleStorage(),
      wallNow: () => now,
    );
    await session.initialize();
    await tester.pumpWidget(
      fit.app(
        WorkoutHistoryScreen(
          api: api,
          session: session,
          day: day,
          clock: () => now,
        ),
        mode: dark ? ThemeMode.dark : ThemeMode.light,
      ),
    );
    await tester.pumpAndSettle();
    return session;
  }

  for (final dark in [true, false]) {
    testWidgets(
      'history groups actual local dates, filters, clears and retains records dark=$dark',
      (tester) async {
        await size(tester);
        final api = _HistoryApi()..history.addAll(rows());
        final original = api.history.map((r) => r.toJson()).toList();
        final session = await history(tester, api, dark: dark);
        expect(find.text('Workout History'), findsOneWidget);
        final names = tester
            .widgetList<ListTile>(find.byType(ListTile))
            .map((tile) => (tile.title as Text).data)
            .toList();
        expect(names, [
          'Nov 22 late partial',
          'Nov 22 planned',
          'Nov 22 early',
          'Nov 21 session',
          'Nov 20 session',
        ]);
        for (final day in [20, 21, 22]) {
          expect(
            key('history-date-${DateTime(2026, 11, day).toIso8601String()}'),
            findsOneWidget,
          );
        }
        expect(find.textContaining('Partial workout'), findsOneWidget);
        expect(find.textContaining('Completed as planned'), findsOneWidget);
        await pick(tester, DateTime(2026, 11, 22));
        expect(find.text('Workout History'), findsOneWidget);
        expect(find.byType(ListTile), findsNWidgets(3));
        expect(find.textContaining('3 of 5'), findsOneWidget);
        expect(find.text('Nov 21 session'), findsNothing);
        await tap(tester, find.text('Nov 22 early'));
        expect(find.text('Active time: 02:20'), findsOneWidget);
        Navigator.of(tester.element(find.byType(BottomSheet))).pop();
        await tester.pumpAndSettle();
        expect(find.byType(BottomSheet), findsNothing);
        await pick(tester, DateTime(2026, 11, 19));
        expect(find.text('No workouts recorded on this day.'), findsOneWidget);
        expect(key('clear-workout-history-filter'), findsOneWidget);
        await tap(tester, key('clear-workout-history-filter'));
        expect(find.byType(ListTile), findsNWidgets(5));
        expect(api.reads, 1);
        expect(api.history.map((r) => r.toJson()).toList(), original);
        expect(api.deleted, isNull);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        session.dispose();
      },
    );
  }
  testWidgets(
    'calendar cancel keeps selection; changed and cleared filters drop hidden selections',
    (tester) async {
      await size(tester);
      final api = _HistoryApi()..history.addAll(rows());
      final session = await history(tester, api, day: DateTime(2026, 11, 22));
      await tester.longPress(find.text('Nov 22 early'));
      await tester.pumpAndSettle();
      expect(find.text('1 selected'), findsOneWidget);
      await tap(tester, key('workout-history-calendar'));
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('1 selected'), findsOneWidget);
      await pick(tester, DateTime(2026, 11, 21));
      expect(find.text('1 selected'), findsNothing);
      expect(find.byTooltip('Select workouts to delete'), findsOneWidget);
      await tester.longPress(find.text('Nov 21 session'));
      await tester.pumpAndSettle();
      await tap(tester, key('clear-workout-history-filter'));
      expect(find.text('1 selected'), findsNothing);
      expect(find.byTooltip('Select workouts to delete'), findsOneWidget);
      expect(api.deleted, isNull);
      await tester.pumpWidget(const SizedBox());
      session.dispose();
    },
  );
  testWidgets(
    'UTC timestamps and non-midnight incoming filters use the established local day',
    (tester) async {
      await size(tester);
      final utc = DateTime.utc(2026, 11, 22, 1, 30);
      final localDay = workoutLocalDate(utc);
      final api = _HistoryApi()
        ..history.addAll([
          row(1, 'UTC record', utc),
          row(2, 'Local record', utc.toLocal().add(const Duration(minutes: 1))),
          row(3, 'Other day', localDay.subtract(const Duration(days: 1))),
        ]);
      final session = await history(
        tester,
        api,
        day: localDay.add(const Duration(hours: 17)),
      );
      expect(find.text('UTC record'), findsOneWidget);
      expect(find.text('Local record'), findsOneWidget);
      expect(find.text('Other day'), findsNothing);
      expect(key('history-date-${localDay.toIso8601String()}'), findsOneWidget);
      expect(find.textContaining('2 of 3'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      session.dispose();
    },
  );
  testWidgets(
    'history app bar and calendar remain usable at narrow width in both themes',
    (tester) async {
      await size(tester, width: 320);
      for (final dark in [true, false]) {
        final api = _HistoryApi()..history.addAll(rows());
        final session = await history(tester, api, dark: dark);
        await tap(tester, key('workout-history-calendar'));
        expect(
          Theme.of(tester.element(find.byType(CalendarDatePicker))).brightness,
          dark ? Brightness.dark : Brightness.light,
        );
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        session.dispose();
      }
    },
  );
  testWidgets(
    'More Workouts uses actual metadata chips and semibold names without changing View Workout',
    (tester) async {
      await size(tester, width: 320);
      final api = _HistoryApi()..restoredProfile = user;
      final schedule = WorkoutScheduleController(
        accountId: fit.accountId,
        api: api,
      );
      await schedule.initialize();
      await tester.pumpWidget(
        fit.app(
          WorkoutsScreen(
            user: user,
            api: api,
            schedule: schedule,
            clock: () => now,
          ),
        ),
      );
      await tester.tap(key('workout-view-moreWorkouts'));
      await tester.pumpAndSettle();
      final alternatives = WorkoutPlan.alternativesForUser(user);
      final title = tester.widget<Text>(find.text(alternatives.first.title));
      expect(title.style!.fontWeight, FontWeight.w600);
      final chips = tester.widgetList<MealMacroChip>(
        find.byType(MealMacroChip),
      );
      expect(
        chips.any(
          (c) =>
              c.label == '${alternatives.first.durationMinutes}' &&
              c.value == 'min',
        ),
        isTrue,
      );
      expect(
        chips.any(
          (c) =>
              c.label == '${alternatives.first.exercises.length}' &&
              c.value == 'exercises',
        ),
        isTrue,
      );
      await tap(tester, key('workout-library-exercises-0'));
      expect(
        tester
            .widget<WorkoutExercisesScreen>(find.byType(WorkoutExercisesScreen))
            .plan
            .title,
        alternatives.first.title,
      );
      expect(api.completionCalls, 0);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      schedule.dispose();
    },
  );
  testWidgets(
    'details show a readable assignment and compact secondary walkthrough with unchanged instructions',
    (tester) async {
      await size(tester, width: 320);
      final plan = WorkoutPlan.forUser(user);
      await tester.pumpWidget(
        fit.app(
          WorkoutExercisesScreen(
            plan: plan,
            offersWalkthrough: true,
            assignmentLabel: "Tuesday's Workout · 11/24",
            canRecord: () => false,
            prescriptionChips: true,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(WorkoutAssignmentHeading), findsOneWidget);
      expect(
        tester.widget<Text>(find.text(plan.title)).style!.fontWeight,
        FontWeight.w600,
      );
      expect(
        tester.widget<OutlinedButton>(key('workout-start')).onPressed,
        isNotNull,
      );
      expect(find.text('Guide'), findsOneWidget);
      expect(find.text('Guided Walkthrough'), findsNothing);
      expect(
        tester.getSize(key('workout-start')).height,
        lessThanOrEqualTo(48),
      );
      await tap(tester, key('workout-start'));
      expect(key('workout-walkthrough-step'), findsOneWidget);
      expect(find.text(plan.exercises.first.description), findsOneWidget);
      expect(find.text('Next Exercise'), findsOneWidget);
      expect(key('complete-workout-button'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'monthly History action preserves date readout, navigation and activity indicators',
    (tester) async {
      await size(tester, width: 320);
      var opened = 0;
      await tester.pumpWidget(
        fit.app(
          Scaffold(
            body: MonthlyActivityCalendar(
              clock: () => now,
              integratedHeader: true,
              refinedDateLabel: true,
              onViewHistory: () => opened++,
              onCompletedDate: (_) {},
              days: [
                WorkoutScheduleDay(
                  date: DateTime(2026, 10, 20),
                  isCompleted: true,
                ),
                WorkoutScheduleDay(
                  date: DateTime(2026, 11, 21),
                  isCompleted: true,
                ),
              ],
              verifiedCalorieGoalDays: {DateTime(2026, 11, 21)},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final month = tester.widget<Text>(key('activity-month'));
      expect(month.style!.fontSize, 13);
      expect(month.style!.fontWeight, FontWeight.w600);
      expect(
        tester.widget<DotMatrixText>(key('activity-date')).height,
        DigiGymDotTypography.calendarHeight,
      );
      expect(key('activity-state-21'), findsOneWidget);
      expect(key('nutrition-goal-2026-11-21'), findsOneWidget);
      await tap(tester, key('monthly-workout-history'));
      expect(opened, 1);
      await tap(tester, find.byTooltip('Previous activity month'));
      expect(tester.widget<Text>(key('activity-month')).data, 'OCT');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'Home Monthly Activity History opens the existing complete Workout History',
    (tester) async {
      await size(tester);
      final api = _HistoryApi()
        ..restoredProfile = user
        ..history.addAll(rows());
      await tester.pumpWidget(
        fit.app(
          HomeScreen(
            user: user,
            api: api,
            clock: () => now,
            workoutSessionStorage: MemoryScheduleStorage(),
            workoutPreferenceStorage: MemoryScheduleStorage(),
            workoutChecklistStorage: MemoryScheduleStorage(),
            nutritionDataSource: MemoryNutritionSource()
              ..ownerId = fit.accountId,
            onLogout: () async {},
            onUpdateProfile: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tap(tester, key('monthly-workout-history'));
      expect(find.byType(WorkoutHistoryScreen), findsOneWidget);
      expect(find.text('Workout History'), findsOneWidget);
      expect(key('workout-history-filter-summary'), findsNothing);
      expect(api.deleted, isNull);
      expect(api.completionCalls, 0);
      await tester.pumpWidget(const SizedBox());
    },
  );
}

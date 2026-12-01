import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:digigym/models/workout_checklist.dart';
import 'package:digigym/models/workout_plan.dart';
import 'package:digigym/models/workout_record_details.dart';
import 'package:digigym/screens/workout_exercises_screen.dart';
import 'package:digigym/screens/workouts_screen.dart';
import 'package:digigym/services/workout_checklist_controller.dart';
import 'package:digigym/services/workout_schedule_controller.dart';
import 'package:digigym/services/workout_session_controller.dart';
import 'package:digigym/services/workout_start_preference.dart';
import 'package:digigym/services/workout_scheduling.dart';
import 'package:digigym/widgets/meal_nutrition_summary.dart';
import 'package:digigym/widgets/workout_exercise_list.dart';
import 'package:digigym/widgets/workout_overview.dart';
import 'package:digigym/widgets/workout_start_button.dart';

import 'fit_115_flows_test.dart' as fit;
import 'support/memory_schedule_storage.dart';
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    if (const bool.fromEnvironment('DIGIGYM_WORKOUT23_REVIEW')) {
      await loadWorkoutVisualFonts();
      return;
    }
    for (final font in ['Inter', 'Doto']) {
      await (FontLoader(
        'DigiGym$font',
      )..addFont(rootBundle.load('assets/fonts/$font-Variable.ttf'))).load();
    }
  });
  var now = DateTime(2026, 11, 22, 12);
  final user = fit.account()
    ..fitnessLevel = 'Intermediate'
    ..fitnessGoal = 'Build Muscle'
    ..workoutTime = 30;
  late fit.FitApi api;
  late WorkoutScheduleController schedule;
  late WorkoutSessionController session;
  late WorkoutChecklistController checklist;
  late MemoryScheduleStorage storage;
  final primary = WorkoutPlan.forUser(user);
  var closed = true;
  Future<void> setup() async {
    closed = false;
    now = DateTime(2026, 11, 22, 12);
    api = fit.FitApi()..restoredProfile = user;
    api.workoutSchedules[fit.accountId] = [0, 1, 3, 5];
    schedule = WorkoutScheduleController(accountId: fit.accountId, api: api);
    session = WorkoutSessionController(
      accountId: fit.accountId,
      api: api,
      storage: MemoryScheduleStorage(),
      wallNow: () => now,
    );
    storage = MemoryScheduleStorage();
    checklist = WorkoutChecklistController(
      accountId: fit.accountId,
      plans: [primary, ...WorkoutPlan.alternativesForUser(user)],
      storage: storage,
      clock: () => now,
    );
    await schedule.initialize();
    await session.initialize();
    await checklist.refreshDate();
  }

  void cleanup() {
    if (closed) return;
    closed = true;
    checklist.dispose();
    session.dispose();
    schedule.dispose();
  }

  tearDown(cleanup);
  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    cleanup();
  }

  Finder key(String value) => find.byKey(ValueKey(value));
  Future<void> host(WidgetTester tester, {bool dark = true}) async {
    tester.view.physicalSize =
        const bool.fromEnvironment('DIGIGYM_WORKOUT23_REVIEW')
        ? const Size(1280 / 3, 952)
        : const Size(320, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      fit.app(
        WorkoutsScreen(
          user: user,
          api: api,
          schedule: schedule,
          session: session,
          checklist: checklist,
          clock: () => now,
          startPreference: WorkoutStartPreference(
            accountId: fit.accountId,
            storage: MemoryScheduleStorage(),
          ),
        ),
        mode: dark ? ThemeMode.dark : ThemeMode.light,
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder f) async {
    if (f.evaluate().isEmpty) {
      final vertical = find.byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
      );
      await tester.scrollUntilVisible(f, -300, scrollable: vertical.first);
    }
    await Scrollable.ensureVisible(tester.element(f), alignment: .5);
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  Future<void> select(WidgetTester tester, int weekday) async {
    await tap(tester, key('week-day-2026-11-${22 + weekday}'));
  }

  WorkoutPlan displayed(WidgetTester tester) =>
      tester.widget<WorkoutOverview>(find.byType(WorkoutOverview).first).plan;
  AssignedWorkoutDay assigned(int day) => WorkoutScheduling.week(
    user: user,
    workoutDays: schedule.workoutDays,
    date: now,
  )[day];
  testWidgets(
    'only tab content swipes; shared controls and saved marks stay put',
    (tester) async {
      await setup();
      await checklist.toggle(primary, 0, 0);
      final before = Map.of(storage.values);
      await host(tester);
      final segments = key('workout-segments');
      final headerRect = tester.getRect(segments);
      final historyRect = tester.getRect(key('open-workout-history'));
      final pages = key('workout-pages');
      expect(
        tester.getRect(pages).top,
        greaterThanOrEqualTo(headerRect.bottom),
      );
      expect(tester.getRect(pages).width, 320);
      await tester.drag(pages, const Offset(-270, 0));
      await tester.pumpAndSettle();
      expect(segments, findsOneWidget);
      expect(tester.getRect(segments), headerRect);
      expect(tester.getRect(key('open-workout-history')), historyRect);
      expect(find.text('1 / 17 sets marked'), findsOneWidget);
      final pager = tester.widget<PageView>(pages).controller!;
      expect(pager.page, 1);
      await tester.drag(pages, const Offset(-270, 0));
      await tester.pumpAndSettle();
      expect(pager.page, 2);
      expect(tester.getRect(segments), headerRect);
      expect(
        find.text(
          'Explore workouts suited to your goals. Your main plan stays unchanged.',
        ),
        findsOneWidget,
      );
      await tester.drag(pages, const Offset(0, -200));
      await tester.pumpAndSettle();
      expect(pager.page, 2);
      await tap(tester, key('workout-view-myPlan'));
      expect(pager.page, 0);
      expect(storage.values, before);
      expect(checklist.progress!.checked, 1);
      expect(api.completionCalls, 0);
      expect(tester.takeException(), isNull);
      await close(tester);
    },
  );
  for (final dark in [true, false]) {
    testWidgets(
      'today and another day share exact prescriptions and direct preview chips dark=$dark',
      (tester) async {
        await setup();
        await host(tester, dark: dark);
        expect(
          workoutChecklistPlanId(displayed(tester)),
          workoutChecklistPlanId(assigned(0).plan!),
        );
        expect(find.text("Today's Workout"), findsOneWidget);
        expect(find.byType(WorkoutStartButton), findsOneWidget);
        if (const bool.fromEnvironment('DIGIGYM_WORKOUT23_REVIEW')) {
          final folder = Directory('build/workout23-review')
            ..createSync(recursive: true);
          final size = tester.getSize(key('workout-featured'));
          File('${folder.path}/strength-today-fixture-size.txt')
              .writeAsStringSync('$size');
          final root = tester.renderObject<RenderRepaintBoundary>(
            find.byType(RepaintBoundary).first,
          );
          await tester.runAsync(() async {
            final image = await root.toImage(pixelRatio: 3);
            final bytes = await image.toByteData(
              format: ui.ImageByteFormat.png,
            );
            File('${folder.path}/02-today-supported-fixture.png')
                .writeAsBytesSync(bytes!.buffer.asUint8List());
            image.dispose();
          });
        }
        final preview = tester.widget<WorkoutExerciseList>(
          find.byType(WorkoutExerciseList).first,
        );
        expect(preview.prescriptionChips, isTrue);
        expect(preview.checklist, isNull);
        expect(preview.limit, 3);
        expect(find.byType(MealMacroChip), findsNWidgets(6));
        expect(
          find
              .byType(ExpansionTile)
              .evaluate()
              .every((e) => !(e.widget as ExpansionTile).initiallyExpanded),
          isTrue,
        );
        await tap(tester, find.text('Push Ups'));
        expect(find.text('How to perform'), findsOneWidget);
        expect(find.text('Exercise Preview'), findsOneWidget);
        await select(tester, 3);
        expect(find.text(assigned(3).plan!.title), findsWidgets);
        expect(find.byType(Dialog), findsNothing);
        final plan = assigned(3).plan!;
        expect(
          workoutChecklistPlanId(displayed(tester)),
          workoutChecklistPlanId(plan),
        );
        expect(displayed(tester).estimatedSeconds, plan.estimatedSeconds);
        expect(find.byType(WorkoutStartButton), findsNothing);
        expect(find.textContaining('Preview only'), findsOneWidget);
        await tap(tester, key('workout-featured-exercises'));
        final route = tester.widget<WorkoutExercisesScreen>(
          find.byType(WorkoutExercisesScreen),
        );
        expect(
          workoutChecklistPlanId(route.plan),
          workoutChecklistPlanId(plan),
        );
        expect(route.session, isNull);
        expect(route.checklist, isNull);
        expect(key('complete-workout-button'), findsNothing);
        expect(key('checklist-set-0-0'), findsNothing);
        await tester.pageBack();
        await tester.pumpAndSettle();
        await tap(tester, key('workout-view-exercises'));
        final full = tester.widget<WorkoutExerciseList>(
          find.byType(WorkoutExerciseList).last,
        );
        expect(workoutChecklistPlanId(full.plan), workoutChecklistPlanId(plan));
        expect(full.checklist, isNull);
        expect(api.completionCalls, 0);
        expect(tester.takeException(), isNull);
        await close(tester);
      },
    );
  }
  testWidgets(
    'recovery and genuine rest remain non-recording and never borrow strength exercises',
    (tester) async {
      await setup();
      await host(tester);
      await select(tester, 1);
      expect(find.byType(Dialog), findsNothing);
      await tap(tester, key('workout-featured-exercises'));
      final recovery = assigned(1).plan!;
      expect(recovery.isRecovery, isTrue);
      expect(
        tester
            .widget<WorkoutExercisesScreen>(find.byType(WorkoutExercisesScreen))
            .plan
            .title,
        recovery.title,
      );
      expect(key('complete-workout-button'), findsNothing);
      expect(
        tester
            .widgetList<MealMacroChip>(find.byType(MealMacroChip))
            .any((c) => c.label == 'Duration'),
        isTrue,
      );
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(displayed(tester).title, recovery.title);
      await select(tester, 2);
      expect(find.byType(Dialog), findsNothing);
      expect(find.text('Rest Day'), findsOneWidget);
      expect(
        find.text('No exercises assigned for this rest day.'),
        findsOneWidget,
      );
      expect(find.byType(WorkoutStartButton), findsNothing);
      expect(find.byType(WorkoutExerciseList), findsNothing);
      expect(api.completionCalls, 0);
      expect(api.recordedDays, isEmpty);
      await close(tester);
    },
  );
  testWidgets(
    'schedule browsing preserves marks; today restores the same checklist without writes',
    (tester) async {
      await setup();
      await checklist.toggle(primary, 0, 0);
      final before = Map.of(storage.values);
      final beforeProgress = checklist.progress!;
      await host(tester);
      await select(tester, 3);
      expect(find.byType(Dialog), findsNothing);
      expect(storage.values, before);
      expect(checklist.progress!.planId, beforeProgress.planId);
      expect(checklist.progress!.checked, beforeProgress.checked);
      await select(tester, 0);
      expect(find.byType(Dialog), findsNothing);
      await tap(tester, key('workout-view-exercises'));
      expect(key('checklist-set-0-0'), findsOneWidget);
      expect(find.text('1 / 17 sets marked'), findsOneWidget);
      await tap(tester, key('checklist-set-0-0'));
      expect(checklist.progress!.checked, 0);
      expect(api.completionCalls, 0);
      await close(tester);
    },
  );
  testWidgets(
    'schedule edits refresh assignment while preserving an active immutable session',
    (tester) async {
      await setup();
      await checklist.toggle(primary, 0, 0);
      session.start(primary);
      session.pause();
      final snapshot = WorkoutRecordDetails.snapshot(primary);
      await host(tester);
      await schedule.save({0, 1, 2, 3, 5});
      await tester.pumpAndSettle();
      expect(session.title, primary.title);
      expect(session.exercises, snapshot);
      await schedule.save({1, 3, 5});
      await tester.pumpAndSettle();
      expect(find.text('Rest Day'), findsOneWidget);
      expect(find.byType(WorkoutRetainedSession), findsOneWidget);
      expect(key('pause-resume-workout'), findsOneWidget);
      expect(key('finish-workout'), findsOneWidget);
      expect(session.phase, WorkoutSessionPhase.paused);
      expect(checklist.progress!.checked, 1);
      expect(api.completionCalls, 0);
      await close(tester);
    },
  );
  testWidgets(
    'open full plan becomes read-only at midnight and stale Save cannot post',
    (tester) async {
      await setup();
      await host(tester);
      await tap(tester, key('workout-featured-exercises'));
      await tester.scrollUntilVisible(key('complete-workout-button'), 250);
      final staleSave = tester
          .widget<FilledButton>(key('complete-workout-button'))
          .onPressed!;
      now = DateTime(2026, 11, 23, 0, 1);
      await checklist.refreshDate();
      await tester.pumpAndSettle();
      expect(key('complete-workout-button'), findsNothing);
      expect(key('checklist-set-0-0'), findsNothing);
      staleSave();
      await tester.pumpAndSettle();
      expect(api.completionCalls, 0);
      expect(session.phase, isNull);
      await close(tester);
    },
  );
  testWidgets(
    'schedule change during Play confirmation cannot start stale prescription',
    (tester) async {
      await setup();
      await host(tester);
      await tap(tester, key('start-live-workout'));
      expect(key('confirm-workout-start'), findsOneWidget);
      await schedule.save({1, 3, 5});
      await tester.pumpAndSettle();
      await tap(tester, key('confirm-workout-start'));
      expect(session.phase, isNull);
      expect(storage.writes, 0);
      expect(api.completionCalls, 0);
      await close(tester);
    },
  );
  testWidgets(
    'today starts and saves its assigned lower-body prescription, never the primary plan',
    (tester) async {
      await setup();
      now = DateTime(2026, 11, 25, 12);
      await checklist.refreshDate();
      await host(tester);
      final selected = assigned(3).plan!;
      expect(selected.title, isNot(primary.title));
      expect(displayed(tester).title, selected.title);
      await tap(tester, key('start-live-workout'));
      await tester.tap(key('confirm-workout-start'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(session.title, selected.title);
      expect(session.planned.inSeconds, selected.estimatedSeconds);
      expect(session.exercises, WorkoutRecordDetails.snapshot(selected));
      session.pause();
      api.failStreakWrite = true;
      await session.finish();
      await tester.pumpAndSettle();
      expect(api.completionCalls, 1);
      expect(api.history.single.workoutName, selected.title);
      expect(api.history.single.durationMinutes, selected.durationMinutes);
      expect(
        WorkoutRecordDetails.decode(api.history.single.details).exercises,
        WorkoutRecordDetails.snapshot(selected),
      );
      await schedule.save({});
      await tester.pumpAndSettle();
      expect(find.byType(WorkoutRetainedSession), findsOneWidget);
      expect(key('retry-workout-streak'), findsOneWidget);
      expect(api.completionCalls, 1);
      await close(tester);
    },
  );
  testWidgets(
    'missing, failed and all-rest schedules remain honest; loading never offers Play',
    (tester) async {
      await setup();
      api.workoutSchedules.remove(fit.accountId);
      await schedule.reload();
      await host(tester);
      expect(find.text('Schedule not configured'), findsOneWidget);
      expect(find.byType(WorkoutStartButton), findsNothing);
      api.scheduleReadError = StateError('offline');
      await schedule.reload();
      await tester.pumpAndSettle();
      expect(find.text('Schedule not configured'), findsOneWidget);
      expect(find.text('No assigned exercises are available.'), findsOneWidget);
      api.scheduleReadError = null;
      await schedule.reload();
      await schedule.save({});
      await tester.pumpAndSettle();
      expect(find.text('Rest Day'), findsOneWidget);
      expect(find.byType(WorkoutExerciseList), findsNothing);
      expect(api.completionCalls, 0);
      await close(tester);
    },
  );
}

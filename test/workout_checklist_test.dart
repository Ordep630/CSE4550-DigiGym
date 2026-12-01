import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import 'package:digigym/models/daily_overview.dart';
import 'package:digigym/models/exercise.dart';
import 'package:digigym/models/workout_checklist.dart';
import 'package:digigym/models/workout_plan.dart';
import 'package:digigym/screens/dashboard_screen.dart';
import 'package:digigym/screens/home_screen.dart';
import 'package:digigym/screens/workout_exercises_screen.dart';
import 'package:digigym/services/workout_checklist_controller.dart';
import 'package:digigym/theme/digigym_workout_theme.dart';
import 'package:digigym/widgets/floating_bottom_navigation_bar.dart';
import 'package:digigym/widgets/meal_nutrition_summary.dart';
import 'package:digigym/widgets/daily_overview_card.dart';
import 'package:digigym/widgets/workout_exercise_list.dart';
import 'package:digigym_backend_client/digigym_backend_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fit_115_flows_test.dart' as fit;
import 'support/memory_nutrition_source.dart';
import 'support/memory_schedule_storage.dart';

class _ChecklistApi extends fit.FitApi {
  final DateTime Function() clock;
  _ChecklistApi(this.clock);
  @override
  Future<CompletedWorkout> completeWorkout({
    required String workoutName,
    required int durationMinutes,
    required String details,
  }) async {
    final row = await super.completeWorkout(
      workoutName: workoutName,
      durationMinutes: durationMinutes,
      details: details,
    );
    row.completedAt = clock().toUtc();
    return row;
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
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
    if (const bool.fromEnvironment('DIGIGYM_CHECKLIST_REVIEW')) {
      // The test engine normally substitutes Ahem for platform fonts. Load its
      // bundled Roboto only for the optional review image, never app runtime.
      final artifacts = File(Platform.resolvedExecutable).parent.parent.parent;
      await (FontLoader('Roboto')..addFont(
            File('${artifacts.path}/material_fonts/Roboto-Regular.ttf')
                .readAsBytes()
                .then((bytes) => ByteData.sublistView(bytes)),
          ))
          .load();
    }
  });
  var now = DateTime(2026, 11, 22, 12);
  final user = fit.account()
    ..fitnessLevel = 'Intermediate'
    ..fitnessGoal = 'Build Muscle'
    ..workoutTime = 30;
  final plan = WorkoutPlan.forUser(user);
  late MemoryScheduleStorage storage;
  WorkoutChecklistController controller({
    String owner = fit.accountId,
    List<WorkoutPlan>? plans,
  }) => WorkoutChecklistController(
    accountId: owner,
    plans: plans ?? [plan, ...WorkoutPlan.alternativesForUser(user)],
    storage: storage,
    clock: () => now,
  );
  setUp(() {
    storage = MemoryScheduleStorage();
    now = DateTime(2026, 11, 22, 12);
  });
  test('actual typed prescriptions and stable slot identities', () {
    expect(plan.exercises.fold(0, (n, e) => n + e.setCount), 17);
    expect(
      workoutChecklistPlanId(plan),
      workoutChecklistPlanId(WorkoutPlan.forUser(user)),
    );
    final id = workoutChecklistPlanId(plan);
    expect(
      workoutChecklistSetId(id, 0, 0),
      isNot(workoutChecklistSetId(id, 1, 0)),
    );
    expect(
      workoutChecklistSetId(id, 0, 0),
      isNot(workoutChecklistSetId(id, 0, 1)),
    );
    expect(
      checklistTarget(
        Exercise(name: 'Lunges', sets: '3 x 12 each leg', description: ''),
      ),
      '12 each leg',
    );
    expect(
      checklistTarget(
        Exercise(name: 'Plank', sets: '2 x 45 seconds', description: ''),
      ),
      '45 sec',
    );
    expect(
      checklistTarget(
        Exercise(name: 'Walk', sets: '10-15 minutes', description: ''),
      ),
      '10-15 min',
    );
    final changed = fit.account()
      ..fitnessLevel = 'Intermediate'
      ..fitnessGoal = 'Build Muscle'
      ..workoutTime = 10;
    expect(workoutChecklistPlanId(WorkoutPlan.forUser(changed)), isNot(id));
  });
  test('marks and Undo survive recreation with the same stable IDs', () async {
    final c = controller();
    await c.refreshDate();
    expect(c.progress!.total, 17);
    await c.toggle(plan, 0, 0);
    await c.toggle(plan, 0, 1);
    await c.toggle(plan, 0, 0);
    expect(c.progress!.checked, 1);
    expect(c.isChecked(plan, 0, 1), isTrue);
    c.dispose();
    final restored = controller();
    await restored.refreshDate();
    expect(restored.isChecked(plan, 0, 0), isFalse);
    expect(restored.isChecked(plan, 0, 1), isTrue);
    expect(restored.progress!.fraction, closeTo(1 / 17, .0001));
    expect(jsonDecode(storage.values.values.single)['version'], 1);
    restored.dispose();
  });
  test(
    'rapid serialized writes publish only durable marks and preserve Undo',
    () async {
      final c = controller();
      await c.refreshDate();
      final gate = Completer<void>();
      storage.writeWait = gate.future;
      final a = c.toggle(plan, 0, 0);
      await Future<void>.delayed(Duration.zero);
      final b = c.toggle(plan, 0, 1);
      final undo = c.toggle(plan, 0, 0);
      expect(c.saving, isTrue);
      expect(c.progress!.checked, 0);
      gate.complete();
      expect(await Future.wait([a, b, undo]), [true, true, true]);
      expect(c.progress!.checked, 1);
      expect(c.isChecked(plan, 0, 1), isTrue);
      c.dispose();
      final restored = controller();
      await restored.refreshDate();
      expect(restored.progress!.checked, 1);
      restored.dispose();
    },
  );
  test('account, local day and changed plan are isolated', () async {
    final c = controller();
    await c.refreshDate();
    await c.toggle(plan, 0, 0);
    final other = controller(owner: fit.secondAccountId);
    await other.refreshDate();
    expect(other.progress!.checked, 0);
    now = DateTime(2026, 11, 23, 0, 1);
    expect(c.progress, isNull);
    await c.refreshDate();
    expect(c.progress!.checked, 0);
    await c.toggle(plan, 0, 1);
    expect(c.progress!.checked, 1);
    now = DateTime(2026, 11, 22, 23, 59);
    await c.refreshDate();
    expect(c.isChecked(plan, 0, 0), isTrue);
    expect(c.isChecked(plan, 0, 1), isFalse);
    final changed = WorkoutPlan.forUser(fit.account()..workoutTime = 10);
    final different = controller(plans: [changed]);
    await different.refreshDate();
    expect(different.progress!.checked, 0);
    c.dispose();
    other.dispose();
    different.dispose();
  });
  test(
    'switching plans restores each checklist without summing percentages',
    () async {
      final otherPlan = WorkoutPlan.alternativesForUser(user).first;
      final c = controller();
      await c.refreshDate();
      await c.toggle(plan, 0, 0);
      await c.toggle(otherPlan, 0, 0);
      expect(c.progress!.planId, workoutChecklistPlanId(otherPlan));
      expect(c.progressFor(plan).checked, 1);
      expect(c.progressFor(otherPlan).checked, 1);
      c.dispose();
      final restored = controller();
      await restored.refreshDate();
      expect(restored.progress!.planId, workoutChecklistPlanId(otherPlan));
      restored.dispose();
    },
  );
  test(
    'storage failure keeps previous durable marks and is recoverable',
    () async {
      final c = controller();
      await c.refreshDate();
      await c.toggle(plan, 0, 0);
      storage.writeError = StateError('disk unavailable');
      expect(await c.toggle(plan, 0, 1), isFalse);
      expect(c.progress!.checked, 1);
      expect(c.error, isNotNull);
      storage.writeError = null;
      await c.refreshDate(retry: true);
      expect(c.error, isNull);
      expect(c.progress!.checked, 1);
      c.dispose();
    },
  );
  test(
    'failed or wrong-account storage loads never overwrite existing data',
    () async {
      final c = controller();
      storage.readError = StateError('unavailable');
      await c.refreshDate();
      expect(c.ready, isFalse);
      expect(await c.toggle(plan, 0, 0), isFalse);
      expect(storage.writes, 0);
      storage.readError = null;
      await c.refreshDate(retry: true);
      await c.toggle(plan, 0, 0);
      c.dispose();
      final key = storage.values.keys.single;
      final saved = jsonDecode(storage.values[key]!) as Map<String, dynamic>;
      saved['account'] = fit.secondAccountId;
      storage.values[key] = jsonEncode(saved);
      final wrong = controller();
      await wrong.refreshDate();
      expect(wrong.ready, isFalse);
      final count = storage.writes;
      expect(await wrong.toggle(plan, 0, 1), isFalse);
      expect(storage.writes, count);
      wrong.dispose();
    },
  );
  test('new explicit workout archives the old round without erasing reference marks', () async {
    final c = controller();
    await c.refreshDate();
    await c.toggle(plan, 0, 0);
    expect(
      await c.beginWorkout(plan),
      isFalse,
    ); // first Play preserves pre-timer marks
    expect(c.progress!.checked, 1);
    expect(await c.beginWorkout(plan), isTrue); // subsequent explicit workout
    expect(c.progress!.checked, 0);
    var document = jsonDecode(storage.values.values.single);
    final id = workoutChecklistPlanId(plan);
    expect(document['archives'][id].single['markedSets'], [
      workoutChecklistSetId(id, 0, 0),
    ]);
    await c.toggle(plan, 0, 1);
    expect(await c.beginWorkout(plan, savedLog: true), isTrue);
    document = jsonDecode(storage.values.values.single);
    expect(document['archives'][id], hasLength(2));
    c.dispose();
    final restored = controller();
    await restored.refreshDate();
    expect(restored.progress!.checked, 0);
    restored.dispose();
  });
  test('empty plans and invalid slots safely produce no progress', () async {
    final empty = WorkoutPlan.forUser(fit.account()..workoutTime = 0);
    final c = controller(plans: [empty]);
    await c.refreshDate();
    expect(c.progress!.total, 0);
    expect(await c.toggle(empty, 0, 0), isFalse);
    expect(storage.writes, 0);
    c.dispose();
    final c2 = controller();
    await c2.refreshDate();
    expect(await c2.toggle(plan, -1, 0), isFalse);
    expect(await c2.toggle(plan, 0, 99), isFalse);
    c2.dispose();
  });
  test(
    'disposal during an old-account write cannot publish into a new account',
    () async {
      final c = controller();
      await c.refreshDate();
      final gate = Completer<void>();
      storage.writeWait = gate.future;
      final write = c.toggle(plan, 0, 0);
      await Future<void>.delayed(Duration.zero);
      c.dispose();
      final other = controller(owner: fit.secondAccountId);
      await other.refreshDate();
      gate.complete();
      expect(await write, isFalse);
      expect(other.progress!.checked, 0);
      other.dispose();
    },
  );
  CompletedWorkout row({
    WorkoutOutcome? outcome,
    double? progress,
    bool? eligible,
  }) => CompletedWorkout(
    id: 1,
    authUserId: UuidValue.fromString(fit.accountId),
    workoutName: plan.title,
    durationMinutes: 30,
    details: '{}',
    completedAt: now.toUtc(),
    outcome: outcome,
    activityEligible: eligible,
    clientSessionId: outcome == null
        ? null
        : UuidValue.fromString(fit.accountId),
    completionPolicyVersion: outcome == null ? null : 1,
    recordedCompletion: progress,
    prescribedWorkUnits: 12,
    completedPrescribedWorkUnits: 8,
  );
  DailyOverviewData overview(
    List<CompletedWorkout> rows,
    WorkoutChecklistProgress? p,
  ) => DailyOverviewData.read(
    accountId: fit.accountId,
    now: now,
    history: rows,
    historyStatus: OverviewHistoryStatus.ready,
    calories: 640,
    target: 2000,
    checklist: p,
  );
  test(
    'Home precedence and saved activity remain distinct from local marks',
    () {
      WorkoutChecklistProgress local(
        int n, {
        String owner = fit.accountId,
        DateTime? date,
      }) => WorkoutChecklistProgress(
        accountId: owner,
        date: date ?? DateTime(2026, 11, 22),
        planId: workoutChecklistPlanId(plan),
        checked: n,
        total: 17,
      );
      final p = overview([], local(5));
      expect(p.workoutProgress, closeTo(5 / 17, .00001));
      expect(p.workoutLabel, '5 / 17 sets marked');
      expect(p.activeDays, 0);
      expect(p.consistencyProgress, 0);
      expect(p.calorieProgress, .32);
      expect(overview([], local(0)).workoutProgress, 0);
      expect(overview([], local(17)).workoutProgress, 1);
      expect(overview([], local(17)).workoutLabel, '17 / 17 sets marked');
      expect(overview([row()], local(5)).workoutProgress, 1);
      expect(overview([row()], local(5)).workoutLabel, 'Workout logged');
      final partial = row(
        outcome: WorkoutOutcome.partiallyCompleted,
        progress: 8 / 12,
        eligible: true,
      );
      expect(
        overview([partial], local(16)).workoutProgress,
        closeTo(8 / 12, .00001),
      );
      expect(
        overview([partial, row()], local(16)).workoutLabel,
        'Workout logged',
      );
      expect(
        overview([
          row(outcome: WorkoutOutcome.activityRecorded, eligible: true),
        ], null).workoutProgress,
        0,
      );
      expect(
        overview([
          row(outcome: WorkoutOutcome.endedWithoutActivity, eligible: false),
        ], null).workoutProgress,
        0,
      );
      expect(
        overview([], local(5, owner: fit.secondAccountId)).workoutProgress,
        0,
      );
      expect(
        overview([], local(5, date: DateTime(2026, 11, 21))).workoutProgress,
        0,
      );
    },
  );
  for (final dark in [true, false]) {
    testWidgets(
      'collapsed chips, independent checks and expansion dark=$dark',
      (tester) async {
        tester.view.physicalSize = const Size(320, 1000);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final c = controller();
        await c.refreshDate();
        await tester.pumpWidget(
          fit.app(
            Builder(
              builder: (context) => Theme(
                data: DigiGymWorkoutTheme.apply(Theme.of(context)),
                child: Scaffold(
                  body: SingleChildScrollView(
                    child: WorkoutExerciseList(plan: plan, checklist: c),
                  ),
                ),
              ),
            ),
            mode: dark ? ThemeMode.dark : ThemeMode.light,
          ),
        );
        await tester.pumpAndSettle();
        Finder instructions(int n) =>
            find.byKey(ValueKey('checklist-instructions-$n'));
        expect(instructions(0), findsNothing);
        expect(instructions(1), findsNothing);
        final set = find.byKey(const ValueKey('checklist-set-0-0'));
        expect(tester.getSize(set), const Size.square(44));
        await tester.tap(set);
        await tester.pumpAndSettle();
        expect(c.progress!.checked, 1);
        expect(instructions(0), findsNothing);
        await tester.tap(find.byKey(const ValueKey('workout-expand-all')));
        await tester.pumpAndSettle();
        expect(instructions(0), findsOneWidget);
        expect(instructions(1), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('checklist-expand-0')));
        await tester.pumpAndSettle();
        expect(instructions(0), findsNothing);
        expect(instructions(1), findsOneWidget);
        expect(find.text('Expand All'), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('workout-expand-all')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('workout-expand-all')));
        await tester.pumpAndSettle();
        expect(instructions(0), findsNothing);
        expect(instructions(1), findsNothing);
        await tester.tap(set);
        await tester.pumpAndSettle();
        expect(c.progress!.checked, 0);
        final chips = tester.widgetList<MealMacroChip>(
          find.byType(MealMacroChip),
        );
        expect(chips.every((c) => c.valueWeight == FontWeight.w600), isTrue);
        expect(
          chips.any((c) => c.label == 'Reps' && c.value == '12 each leg'),
          isTrue,
        );
        expect(
          chips.any((c) => c.label == 'Duration' && c.value == '45 sec'),
          isTrue,
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        c.dispose();
      },
    );
  }
  testWidgets(
    'pending and failed saves retain local progress without false history credit',
    (tester) async {
      final api = _ChecklistApi(() => now)..restoredProfile = user;
      await tester.pumpWidget(
        fit.app(
          HomeScreen(
            user: user,
            api: api,
            nutritionDataSource: MemoryNutritionSource()
              ..ownerId = fit.accountId,
            clock: () => now,
            workoutSessionStorage: MemoryScheduleStorage(),
            workoutPreferenceStorage: MemoryScheduleStorage(),
            workoutChecklistStorage: storage,
            onLogout: () async {},
            onUpdateProfile: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      final page = tester.widget<DashboardPage>(find.byType(DashboardPage));
      await page.checklist!.toggle(plan, 0, 0);
      api.pendingSave = Completer<CompletedWorkout>();
      final pending = page.session!.markCompleted(plan);
      await tester.pumpAndSettle();
      expect(find.text('1 / 17 sets marked'), findsOneWidget);
      expect(find.text('Workout logged'), findsNothing);
      expect(page.session!.history.value, isEmpty);
      api.pendingSave!.completeError(StateError('network unavailable'));
      await pending;
      await tester.pumpAndSettle();
      expect(find.text('1 / 17 sets marked'), findsOneWidget);
      expect(find.text('Workout logged'), findsNothing);
      expect(api.history, isEmpty);
      expect(api.recordedDays, isEmpty);
      expect(page.checklist!.progress!.checked, 1);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'Home and plan share durable marks; checking never saves a workout',
    (tester) async {
      tester.view.physicalSize = const Size(1280 / 3, 952);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final api = _ChecklistApi(() => now)..restoredProfile = user;
      api.workoutSchedules[fit.accountId] = [0];
      final nutrition = MemoryNutritionSource()..ownerId = fit.accountId;
      await tester.pumpWidget(
        fit.app(
          HomeScreen(
            user: user,
            api: api,
            nutritionDataSource: nutrition,
            clock: () => now,
            workoutSessionStorage: MemoryScheduleStorage(),
            workoutPreferenceStorage: MemoryScheduleStorage(),
            workoutChecklistStorage: storage,
            onLogout: () async {},
            onUpdateProfile: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      final page = tester.widget<DashboardPage>(find.byType(DashboardPage));
      final c = page.checklist!;
      await c.toggle(plan, 0, 0);
      await tester.pumpAndSettle();
      expect(find.text('1 / 17 sets marked'), findsOneWidget);
      if (const bool.fromEnvironment('DIGIGYM_CHECKLIST_REVIEW')) {
        for (final (e, set) in [(0, 1), (0, 2), (1, 0), (1, 1)]) {
          await c.toggle(plan, e, set);
        }
        await tester.runAsync(
          () => Future.wait([
            for (final asset in [
              'assets/branding/digigym_horizontal_light.png',
              'assets/images/digigym_workout_icon.png',
            ])
              precacheImage(
                AssetImage(asset),
                tester.element(find.byType(HomeScreen)),
              ),
          ]),
        );
        await tester.pumpAndSettle();
        final root = tester.renderObject<RenderRepaintBoundary>(
          find.byType(RepaintBoundary).first,
        );
        await tester.runAsync(() async {
          final image = await root.toImage(pixelRatio: 3);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          final file = File('build/workout21-review/home-partial-fixture.png');
          file.parent.createSync(recursive: true);
          file.writeAsBytesSync(bytes!.buffer.asUint8List());
          image.dispose();
        });
        for (final (e, set) in [(0, 1), (0, 2), (1, 0), (1, 1)]) {
          await c.toggle(plan, e, set);
        }
        await tester.pumpAndSettle();
      }
      expect(api.completionCalls, 0);
      expect(nutrition.writes, 0);
      await c.toggle(plan, 0, 0);
      await tester.pumpAndSettle();
      expect(page.session!.history.value, isEmpty);
      expect(
        tester
            .widget<DailyOverviewCard>(find.byType(DailyOverviewCard))
            .data
            .confirmedLegacyLog,
        isFalse,
      );
      await tester.tap(
        find.descendant(
          of: find.byType(FloatingBottomNavigationBar),
          matching: find.text('Workout'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const ValueKey('workout-featured-exercises')),
      );
      await tester.tap(
        find.byKey(const ValueKey('workout-featured-exercises')),
      );
      await tester.pumpAndSettle();
      expect(find.byType(WorkoutExercisesScreen), findsOneWidget);
      expect(find.byKey(const ValueKey('checklist-set-0-0')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('checklist-set-0-0')));
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(FloatingBottomNavigationBar),
          matching: find.text('Home'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('1 / 17 sets marked'), findsOneWidget);
      // The old explicit save remains independent of checklist counts.
      final save = page.session!.markCompleted(plan);
      final repeatedTap = page.session!.markCompleted(plan);
      await Future.wait([save, repeatedTap]);
      await tester.pumpAndSettle();
      expect(api.completionCalls, 1);
      expect(page.session!.history.value, hasLength(1));
      expect(
        tester
            .widget<DailyOverviewCard>(find.byType(DailyOverviewCard))
            .data
            .confirmedLegacyLog,
        isTrue,
      );
      expect(c.progress!.checked, 1);
      await tester.pumpWidget(const SizedBox());
    },
  );
}

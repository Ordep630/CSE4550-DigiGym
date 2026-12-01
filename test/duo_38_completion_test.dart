import 'dart:async';
import 'dart:convert';

import 'package:digigym/models/workout_plan.dart';
import 'package:digigym/services/workout_checklist_controller.dart';
import 'package:digigym/services/workout_session_controller.dart';
import 'package:digigym/services/workout_scheduling.dart';
import 'package:digigym/widgets/workout_completion_controls.dart';
import 'package:digigym/widgets/workout_exercise_list.dart';
import 'package:digigym_backend_client/digigym_backend_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fit_115_flows_test.dart' as fit;
import 'local_workout_plans_test.dart' show sample;
import 'support/memory_schedule_storage.dart';
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

final today = DateTime(2026, 11, 23);

class ConfirmApi extends fit.FitApi {
  Completer<void>? gate;
  bool loseReply = false;
  int attempts = 0;
  @override
  Future<CompletedWorkout> completeWorkout({
    required String workoutName,
    required int durationMinutes,
    required String details,
  }) async {
    attempts++;
    await gate?.future;
    final row = await super.completeWorkout(
      workoutName: workoutName,
      durationMinutes: durationMinutes,
      details: details,
    );
    row.completedAt = today.add(const Duration(hours: 12)).toUtc();
    if (loseReply) throw StateError('Lost reply after commit');
    return row;
  }
}

Finder key(String s) => find.byKey(ValueKey(s));
void main() {
  setUpAll(loadWorkoutVisualFonts);
  final user = fit.account()
    ..fitnessLevel = 'Intermediate'
    ..fitnessGoal = 'Build Muscle'
    ..workoutTime = 30;
  final plan = WorkoutPlan.forUser(user);
  final custom = WorkoutScheduling.customWeek(
    user: user,
    custom: sample(),
    date: today,
  ).firstWhere((d) => d.date == today).plan!;
  late MemoryScheduleStorage storage;
  late WorkoutChecklistController c;
  late ConfirmApi api;
  late WorkoutSessionController session;
  var closed = false;
  Future<void> initialize() async {
    closed = false;
    storage = MemoryScheduleStorage();
    c = WorkoutChecklistController(
      accountId: fit.accountId,
      plans: [plan],
      storage: storage,
      clock: () => today,
    )..registerCustomPlans(fit.accountId, [custom]);
    await c.refreshDate();
    api = ConfirmApi();
    session = WorkoutSessionController(
      accountId: fit.accountId,
      api: api,
      storage: MemoryScheduleStorage(),
      wallNow: () => today,
    );
    await session.initialize();
  }

  void close() {
    if (!closed) {
      c.dispose();
      session.dispose();
      closed = true;
    }
  }

  tearDown(close);

  Future<void> mount(WidgetTester t) async => t.pumpWidget(
    MaterialApp(
      theme: ThemeData(platform: TargetPlatform.iOS),
      home: Scaffold(
        body: SingleChildScrollView(
          child: Column(
            children: [
              WorkoutExerciseList(
                plan: plan,
                checklist: c,
                prescriptionChips: true,
                concise: true,
              ),
              WorkoutCompletionControls(
                plan: plan,
                session: session,
                checklist: c,
                date: today,
                canRecord: () => true,
              ),
            ],
          ),
        ),
      ),
    ),
  );
  Future<void> tapComplete(WidgetTester t) async {
    await t.ensureVisible(key('complete-workout-button'));
    await t.tap(key('complete-workout-button'));
    await t.pumpAndSettle();
    await t.tap(key('confirm-workout-action'));
    await t.pumpAndSettle();
  }

  for (final count in [0, 1, 17]) {
    testWidgets(
      'recommended completion with $count prior marks waits for confirmation, marks all and submits once',
      (t) async {
        await initialize();
        for (var e = 0, n = 0; e < plan.exercises.length; e++) {
          for (
            var s = 0;
            s < plan.exercises[e].setCount && n < count;
            s++, n++
          ) {
            await c.toggle(plan, e, s);
          }
        }
        final before = c.progressFor(plan).checked;
        api.gate = Completer<void>();
        await mount(t);
        await t.pumpAndSettle();
        await t.ensureVisible(key('complete-workout-button'));
        await t.tap(key('complete-workout-button'));
        await t.pumpAndSettle();
        await t.tap(key('confirm-workout-action'));
        await t.pumpAndSettle();
        expect(api.attempts, 1);
        expect(c.progressFor(plan).checked, before);
        expect(key('recommended-workout-completed'), findsNothing);
        api.gate!.complete();
        await t.pumpAndSettle();
        expect(c.progressFor(plan).fraction, 1);
        expect(key('recommended-workout-completed'), findsOneWidget);
        expect(find.text('Completed'), findsOneWidget);
        expect(api.completionCalls, 1);
        expect(api.history.length, 1);
        expect(api.recordedDays.length, 1);
        expect(key('complete-workout-button'), findsNothing);
        await c.confirmRecommended(
          plan,
          date: today,
          receipt: api.history.single,
          canComplete: () => true,
        );
        expect(api.completionCalls, 1);
        if (count == 0) {
          final restored = WorkoutChecklistController(
            accountId: fit.accountId,
            plans: [plan],
            storage: storage,
            clock: () => today,
          );
          await restored.refreshDate();
          expect(restored.progressFor(plan).fraction, 1);
          expect(restored.isConfirmedCompleted(plan, api.history.single), true);
          restored.dispose();
        }
        await t.pumpWidget(const SizedBox());
        close();
      },
    );
  }
  testWidgets(
    'backend rejection keeps partial checkmarks truthful and never records local success',
    (t) async {
      await initialize();
      await c.toggle(plan, 0, 0);
      api.saveError = StateError('Rejected');
      await mount(t);
      await t.pumpAndSettle();
      await tapComplete(t);
      expect(c.progressFor(plan).checked, 1);
      expect(api.history, isEmpty);
      expect(api.recordedDays, isEmpty);
      expect(key('recommended-workout-completed'), findsNothing);
      expect(key('check-workout-save'), findsOneWidget);
      expect(key('complete-workout-button'), findsNothing);
      expect(
        (jsonDecode(storage.values.values.single) as Map)['confirmed'],
        isEmpty,
      );
      await t.pumpWidget(const SizedBox());
      close();
    },
  );
  testWidgets(
    'lost reply reconciliation applies marks without a second backend submission',
    (t) async {
      await initialize();
      api.loseReply = true;
      await mount(t);
      await t.pumpAndSettle();
      await tapComplete(t);
      expect(c.progressFor(plan).checked, 0);
      expect(api.history.length, 1);
      await t.ensureVisible(key('check-workout-save'));
      await t.tap(key('check-workout-save'));
      await t.pumpAndSettle();
      expect(c.progressFor(plan).fraction, 1);
      expect(api.attempts, 1);
      expect(key('recommended-workout-completed'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
      close();
    },
  );
  testWidgets(
    'confirmed backend save plus failed local write shows pending and retries only checkmarks',
    (t) async {
      await initialize();
      await c.toggle(plan, 0, 0);
      storage.writeError = StateError('locked');
      await mount(t);
      await t.pumpAndSettle();
      await tapComplete(t);
      expect(api.history.length, 1);
      expect(c.progressFor(plan).checked, 1);
      expect(find.text('Saved · checkmarks pending'), findsOneWidget);
      storage.writeError = null;
      await t.ensureVisible(key('retry-completion-checkmarks'));
      await t.tap(key('retry-completion-checkmarks'));
      await t.pumpAndSettle();
      expect(c.progressFor(plan).fraction, 1);
      expect(api.attempts, 1);
      expect(find.text('Completed'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
      close();
    },
  );
  for (final count in [0, 1, 3]) {
    test(
      'custom completion from $count marks commits all marks and receipt atomically, duplicate-safe across restart',
      () async {
        await initialize();
        for (var s = 0; s < count; s++) {
          await c.toggle(custom, 0, s);
        }
        expect(
          await c.completeCustom(custom, date: today, canComplete: () => true),
          true,
        );
        final writes = storage.writes;
        expect(c.progressFor(custom).fraction, 1);
        expect(
          await c.completeCustom(custom, date: today, canComplete: () => true),
          true,
        );
        expect(storage.writes, writes);
        final fresh = WorkoutChecklistController(
          accountId: fit.accountId,
          plans: [plan],
          storage: storage,
          clock: () => today,
        )..registerCustomPlans(fit.accountId, [custom]);
        await fresh.refreshDate();
        expect(fresh.isLocallyCompleted(custom), true);
        expect(fresh.progressFor(custom).fraction, 1);
        fresh.dispose();
        expect(api.completionCalls, 0);
        expect(api.history, isEmpty);
        expect(api.recordedDays, isEmpty);
      },
    );
  }
  test('custom write failure retains previous marks and no false receipt; retry succeeds', () async {
    await initialize();
    await c.toggle(custom, 0, 0);
    final before = storage.values.values.single;
    storage.writeError = StateError('locked');
    expect(
      await c.completeCustom(custom, date: today, canComplete: () => true),
      false,
    );
    expect(c.progressFor(custom).checked, 1);
    expect(c.isLocallyCompleted(custom), false);
    expect(storage.values.values.single, before);
    storage.writeError = null;
    expect(
      await c.completeCustom(custom, date: today, canComplete: () => true),
      true,
    );
    expect(c.progressFor(custom).fraction, 1);
  });
  testWidgets(
    'old 3.7 custom receipt reconciles sets while retaining its timestamp and compact completion area',
    (t) async {
      await initialize();
      await c.completeCustom(custom, date: today, canComplete: () => true);
      await c.toggle(custom, 0, 0);
      await c.toggle(custom, 0, 1);
      await c.toggle(custom, 0, 2);
      final raw = jsonDecode(storage.values.values.single) as Map;
      final timestamp = (raw['completions'] as Map).values.single;
      await t.pumpWidget(
        MaterialApp(
          theme: ThemeData(platform: TargetPlatform.iOS),
          home: Scaffold(
            body: LocalWorkoutCompletionControls(
              plan: custom,
              checklist: c,
              date: today,
              canComplete: () => true,
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(c.progressFor(custom).checked, 3);
      expect(find.text('Completed'), findsOneWidget);
      expect(find.text('Local only'), findsOneWidget);
      expect(t.getSize(key('custom-workout-completed')).height, 48);
      expect(find.text('Mark remaining sets'), findsNothing);
      expect(c.progressFor(custom).fraction, 1);
      expect((jsonDecode(storage.values.values.single) as Map)['completions'], {
        (raw['completions'] as Map).keys.single: timestamp,
      });
      await t.pumpWidget(const SizedBox());
      close();
    },
  );
  testWidgets(
    'Android keeps receipt-only custom completion and the previous preview renderer',
    (t) async {
      await initialize();
      await c.toggle(custom, 0, 0);
      await t.pumpWidget(
        MaterialApp(
          theme: ThemeData(platform: TargetPlatform.android),
          home: Scaffold(
            body: LocalWorkoutCompletionControls(
              plan: custom,
              checklist: c,
              date: today,
              canComplete: () => true,
            ),
          ),
        ),
      );
      await t.tap(key('complete-custom-workout-button'));
      await t.pumpAndSettle();
      expect(c.isLocallyCompleted(custom), true);
      expect(c.progressFor(custom).checked, 1);
      expect(find.text('Completed on this device'), findsOneWidget);
      expect(find.text('Mark remaining sets'), findsNothing);
      expect(api.completionCalls, 0);
      await t.pumpWidget(
        MaterialApp(
          theme: ThemeData(platform: TargetPlatform.android),
          home: Scaffold(
            body: WorkoutExerciseList(plan: custom, prescriptionChips: true),
          ),
        ),
      );
      expect(find.byType(ExpansionTile), findsOneWidget);
      expect(key('workout-expand-all'), findsNothing);
      await t.pumpWidget(const SizedBox());
      close();
    },
  );
  testWidgets(
    'legacy recommended controls do not apply iOS completion checkmarks',
    (t) async {
      await initialize();
      await c.toggle(plan, 0, 0);
      await t.pumpWidget(
        MaterialApp(
          theme: ThemeData(platform: TargetPlatform.android),
          home: Scaffold(
            body: WorkoutCompletionControls(
              plan: plan,
              session: session,
              canRecord: () => true,
            ),
          ),
        ),
      );
      await t.tap(key('complete-workout-button'));
      await t.pumpAndSettle();
      expect(api.completionCalls, 1);
      expect(session.phase, WorkoutSessionPhase.saved);
      expect(c.progressFor(plan).checked, 1);
      expect(key('recommended-workout-completed'), findsNothing);
      expect(key('complete-workout-button'), findsNothing);
      await t.pumpWidget(const SizedBox());
      close();
    },
  );
  test('unrelated account date prescription or unconfirmed receipt cannot mark recommended sets', () async {
    await initialize();
    await session.markCompleted(plan);
    final row = api.history.single;
    for (final bad in [
      row.copyWith(authUserId: UuidValue.fromString(fit.secondAccountId)),
      row.copyWith(completedAt: today.subtract(const Duration(days: 1))),
      row.copyWith(details: '[]'),
      row.copyWith(workoutName: 'Other workout'),
    ]) {
      expect(
        await c.confirmRecommended(
          plan,
          date: today,
          receipt: bad,
          canComplete: () => true,
        ),
        false,
      );
    }
    expect(
      await c.confirmRecommended(
        plan,
        date: today,
        receipt: row,
        canComplete: () => false,
      ),
      false,
    );
    expect(c.progressFor(plan).checked, 0);
  });
}

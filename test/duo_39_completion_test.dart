import 'dart:async';
import 'dart:convert';

import 'package:digigym/models/daily_overview.dart';
import 'package:digigym/models/workout_plan.dart';
import 'package:digigym/models/workout_checklist.dart';
import 'package:digigym/services/workout_checklist_controller.dart';
import 'package:digigym/services/workout_session_controller.dart';
import 'package:digigym/services/workout_scheduling.dart';
import 'package:digigym/widgets/daily_overview_card.dart';
import 'package:digigym/widgets/workout_completion_controls.dart';
import 'package:digigym/widgets/workout_exercise_list.dart';
import 'package:digigym/widgets/workout_set_progress.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_38_completion_test.dart' show ConfirmApi, today;
import 'fit_115_flows_test.dart' as fit;
import 'local_workout_plans_test.dart' show sample;
import 'support/memory_schedule_storage.dart';
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

Finder key(String s) => find.byKey(ValueKey(s));

class CompletionFixture {
  final storage = MemoryScheduleStorage();
  final api = ConfirmApi();
  final user = fit.account()
    ..fitnessLevel = 'Intermediate'
    ..fitnessGoal = 'Build Muscle'
    ..workoutTime = 30;
  late final WorkoutPlan recommended = WorkoutPlan.forUser(user);
  late final WorkoutPlan custom = WorkoutScheduling.customWeek(
    user: user,
    custom: sample(),
    date: today,
  ).firstWhere((d) => d.date == today).plan!;
  late final c = WorkoutChecklistController(
    accountId: fit.accountId,
    plans: [recommended],
    storage: storage,
    clock: () => today,
  )..registerCustomPlans(fit.accountId, [custom]);
  late final session = WorkoutSessionController(
    accountId: fit.accountId,
    api: api,
    storage: MemoryScheduleStorage(),
    wallNow: () => today,
  );
  Future<void> init() async {
    await c.refreshDate();
    await session.initialize();
  }

  Map<String, dynamic> get document =>
      jsonDecode(storage.values.values.single) as Map<String, dynamic>;
  void dispose() {
    c.dispose();
    session.dispose();
  }

  Future<void> mount(
    WidgetTester t, {
    bool backend = false,
    bool eligible = true,
  }) async {
    final plan = backend ? recommended : custom;
    await t.pumpWidget(
      MaterialApp(
        theme: ThemeData(platform: TargetPlatform.iOS),
        home: Scaffold(
          body: SingleChildScrollView(
            child: ListenableBuilder(
              listenable: c,
              builder: (context, _) => Column(
                children: [
                  DailyOverviewCard(
                    data: DailyOverviewData.read(
                      accountId: fit.accountId,
                      now: today,
                      history: api.history,
                      historyStatus: OverviewHistoryStatus.ready,
                      calories: 1810,
                      target: 2009,
                      checklist: c.progressFor(plan),
                      assignment: AssignedWorkoutDay(
                        date: today,
                        configured: true,
                        isWorkout: true,
                        plan: plan,
                      ),
                      preferLocalSetProgress: true,
                    ),
                  ),
                  WorkoutSetProgress(plan: plan, checklist: c),
                  WorkoutExerciseList(
                    plan: plan,
                    checklist: c,
                    prescriptionChips: true,
                    concise: true,
                    canRecord: () => eligible,
                  ),
                  if (backend)
                    WorkoutCompletionControls(
                      plan: plan,
                      session: session,
                      checklist: c,
                      date: today,
                      canRecord: () => eligible,
                    )
                  else
                    LocalWorkoutCompletionControls(
                      plan: plan,
                      checklist: c,
                      date: today,
                      canComplete: () => eligible,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
  }
}

Future<void> tap(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.tap(f);
  await t.pumpAndSettle();
}

Future<void> withFixture(
  WidgetTester t,
  Future<void> Function(CompletionFixture) run,
) async {
  final f = CompletionFixture();
  await f.init();
  try {
    await run(f);
  } finally {
    await t.pumpWidget(const SizedBox());
    f.dispose();
  }
}

void main() {
  setUpAll(loadWorkoutVisualFonts);
  testWidgets(
    'completion dialog cancel and dismissal leave all custom state unchanged',
    (t) async {
      await withFixture(t, (f) async {
        await f.c.toggle(f.custom, 0, 0);
        final raw = Map.of(f.storage.values);
        final writes = f.storage.writes;
        await f.mount(t);
        for (final cancel in [true, false]) {
          await tap(t, key('complete-custom-workout-button'));
          expect(find.text('Complete Workout?'), findsOneWidget);
          expect(f.storage.writes, writes);
          if (cancel) {
            await tap(t, find.text('Cancel'));
          } else {
            Navigator.pop(t.element(find.text('Complete Workout?')));
            await t.pumpAndSettle();
          }
          expect(f.storage.values, raw);
          expect(f.c.progressFor(f.custom).checked, 1);
          expect(f.c.isLocallyCompleted(f.custom), false);
          expect(
            t
                .widget<DailyOverviewCard>(find.byType(DailyOverviewCard))
                .data
                .workoutProgress,
            closeTo(1 / 3, .0001),
          );
        }
        expect(f.api.completionCalls, 0);
      });
    },
  );
  for (final prior in [0, 1, 3]) {
    testWidgets(
      'confirmed custom completion from $prior marks synchronizes all surfaces and persists',
      (t) async {
        await withFixture(t, (f) async {
          for (var s = 0; s < prior; s++) {
            await f.c.toggle(f.custom, 0, s);
          }
          await f.mount(t);
          await tap(t, key('complete-custom-workout-button'));
          expect(f.c.progressFor(f.custom).checked, prior);
          await tap(t, key('confirm-workout-action'));
          expect(f.c.progressFor(f.custom).fraction, 1);
          expect(find.text('Completed'), findsOneWidget);
          expect(find.text('Mark remaining sets'), findsNothing);
          expect(key('complete-custom-workout-button'), findsNothing);
          expect(
            t
                .widget<DailyOverviewCard>(find.byType(DailyOverviewCard))
                .data
                .workoutProgress,
            1,
          );
          expect(
            t
                .widget<LinearProgressIndicator>(
                  key('workout-set-progress-bar'),
                )
                .value,
            1,
          );
          final restored = WorkoutChecklistController(
            accountId: fit.accountId,
            plans: [f.recommended],
            storage: f.storage,
            clock: () => today,
          )..registerCustomPlans(fit.accountId, [f.custom]);
          await restored.refreshDate();
          expect(restored.isLocallyCompleted(f.custom), true);
          expect(restored.progressFor(f.custom).fraction, 1);
          restored.dispose();
          expect(f.api.history, isEmpty);
          expect(f.api.recordedDays, isEmpty);
        });
      },
    );
  }
  testWidgets(
    'valid 3.7 receipt is reconciled once without changing timestamp or unrelated records',
    (t) async {
      await withFixture(t, (f) async {
        await f.c.completeCustom(
          f.custom,
          date: today,
          canComplete: () => true,
          markRemainingSets: false,
        );
        final completions = Map.of(f.document['completions'] as Map);
        expect(f.c.progressFor(f.custom).checked, 0);
        await f.mount(t);
        expect(f.c.progressFor(f.custom).fraction, 1);
        expect(f.document['completions'], completions);
        expect(find.text('Mark remaining sets'), findsNothing);
        final writes = f.storage.writes;
        await f.mount(t);
        expect(f.storage.writes, writes);
      });
    },
  );
  testWidgets(
    'reopening by unchecking requires confirmation and archives only that receipt atomically',
    (t) async {
      await withFixture(t, (f) async {
        await f.c.completeCustom(
          f.custom,
          date: today,
          canComplete: () => true,
        );
        final before = Map.of(f.storage.values);
        final timestamp = (f.document['completions'] as Map).values.single;
        await f.mount(t);
        await tap(t, key('checklist-set-0-0'));
        expect(find.text('Reopen Workout?'), findsOneWidget);
        await tap(t, find.text('Cancel'));
        expect(f.storage.values, before);
        await tap(t, key('checklist-set-0-0'));
        await tap(t, key('confirm-workout-action'));
        expect(f.c.isLocallyCompleted(f.custom), false);
        expect(f.c.progressFor(f.custom).checked, 2);
        expect(key('complete-custom-workout-button'), findsOneWidget);
        final archive =
            ((f.document['archives'] as Map).values.single as List).single
                as Map;
        expect(archive['completionTimestamp'], timestamp);
        expect(archive['reason'], 'explicitly-reopened');
        await f.mount(t);
        expect(f.c.progressFor(f.custom).checked, 2);
        expect(key('custom-workout-completed'), findsNothing);
      });
    },
  );
  testWidgets(
    'reopen failure preserves the completed record and all checkmarks',
    (t) async {
      await withFixture(t, (f) async {
        await f.c.completeCustom(
          f.custom,
          date: today,
          canComplete: () => true,
        );
        final before = Map.of(f.storage.values);
        await f.mount(t);
        f.storage.writeError = StateError('locked');
        await tap(t, key('reopen-custom-workout'));
        await tap(t, key('confirm-workout-action'));
        expect(f.c.isLocallyCompleted(f.custom), true);
        expect(f.c.progressFor(f.custom).fraction, 1);
        expect(f.storage.values, before);
        expect(f.c.error, contains('Could not reopen'));
      });
    },
  );
  testWidgets(
    'legacy repair failure stays truthful and retries without a new completion timestamp',
    (t) async {
      await withFixture(t, (f) async {
        await f.c.completeCustom(
          f.custom,
          date: today,
          canComplete: () => true,
          markRemainingSets: false,
        );
        final receipt = Map.of(f.document['completions'] as Map);
        f.storage.writeError = StateError('locked');
        await f.mount(t);
        expect(f.c.progressFor(f.custom).checked, 0);
        expect(find.text('Saved · checkmarks pending'), findsOneWidget);
        f.storage.writeError = null;
        await tap(t, find.text('Retry checkmarks'));
        expect(f.c.progressFor(f.custom).fraction, 1);
        expect(f.document['completions'], receipt);
        expect(f.api.completionCalls, 0);
      });
    },
  );
  testWidgets(
    'a receipt with another calendar date is preserved but cannot imply current completion',
    (t) async {
      await withFixture(t, (f) async {
        await f.c.completeCustom(
          f.custom,
          date: today,
          canComplete: () => true,
          markRemainingSets: false,
        );
        final doc = f.document;
        final badTimestamp = today
            .subtract(const Duration(days: 1))
            .toUtc()
            .toIso8601String();
        (doc['completions'] as Map)[workoutChecklistPlanId(f.custom)] =
            badTimestamp;
        f.storage.values[f.storage.values.keys.single] = jsonEncode(doc);
        await f.c.refreshDate(retry: true);
        await f.mount(t);
        expect(f.c.isLocallyCompleted(f.custom), false);
        expect(key('complete-custom-workout-button'), findsOneWidget);
        expect(f.c.progressFor(f.custom).checked, 0);
        await tap(t, key('complete-custom-workout-button'));
        await tap(t, key('confirm-workout-action'));
        expect(f.c.isLocallyCompleted(f.custom), true);
        final archive =
            ((f.document['archives'] as Map).values.single as List).single
                as Map;
        expect(archive['completionTimestamp'], badTimestamp);
        expect(archive['reason'], 'receipt-date-mismatch');
      });
    },
  );
  testWidgets(
    'recommended confirmation cancels without writes and prevents duplicate rapid submissions',
    (t) async {
      await withFixture(t, (f) async {
        await f.c.toggle(f.recommended, 0, 0);
        final before = Map.of(f.storage.values);
        f.api.gate = Completer<void>();
        await f.mount(t, backend: true);
        await tap(t, key('complete-workout-button'));
        expect(f.api.attempts, 0);
        await tap(t, find.text('Cancel'));
        expect(f.storage.values, before);
        await tap(t, key('complete-workout-button'));
        expect(
          t.widget<FilledButton>(key('complete-workout-button')).onPressed,
          isNull,
        );
        await tap(t, key('confirm-workout-action'));
        expect(f.api.attempts, 1);
        expect(f.c.progressFor(f.recommended).checked, 1);
        f.api.gate!.complete();
        await t.pumpAndSettle();
        expect(f.c.progressFor(f.recommended).fraction, 1);
        expect(f.api.history.length, 1);
        expect(f.api.recordedDays.length, 1);
      });
    },
  );
  testWidgets(
    'ineligible previews expose no completion or reconciliation action',
    (t) async {
      await withFixture(t, (f) async {
        await f.mount(t, eligible: false);
        expect(key('complete-custom-workout-button'), findsNothing);
        expect(key('reopen-custom-workout'), findsNothing);
        expect(
          await f.c.reopenCustom(
            f.custom,
            date: today.add(const Duration(days: 1)),
            canComplete: () => true,
          ),
          false,
        );
        expect(f.storage.writes, 0);
      });
    },
  );
}

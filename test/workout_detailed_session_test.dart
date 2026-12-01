import 'dart:async';
import 'dart:convert';

import 'package:digigym/models/workout_plan.dart';
import 'package:digigym/demo/demo_clock.dart';
import 'package:digigym/demo/demo_seed.dart';
import 'package:digigym/demo/offline_demo_repository.dart';
import 'package:digigym/models/workout_record_details.dart';
import 'package:digigym/services/serverpod_digigym_data_source.dart';
import 'package:digigym/services/workout_session_controller.dart';
import 'package:digigym/services/workout_submission.dart';
import 'package:digigym_backend_client/digigym_backend_client.dart';
import 'package:digigym_workout/digigym_workout.dart' as policy;
import 'package:flutter_test/flutter_test.dart';

import 'fit_115_flows_test.dart' show FitApi, accountId, secondAccountId;
import 'support/memory_schedule_storage.dart';
import 'workouts_screen_test.dart' show profile;

UuidValue id(int n) => UuidValue.fromString(
  '00000000-0000-4000-8000-${n.toString().padLeft(12, '0')}',
);
WorkoutExercisePlan strength({
  int count = 3,
  int order = 0,
  int identity = 1,
}) => WorkoutExercisePlan(
  clientExerciseId: id(identity),
  name: 'Squat',
  exerciseOrder: order,
  kind: WorkoutExerciseKind.strength,
  originalPrescription: true,
  plannedSetCount: count,
  targetRepetitions: 8,
  restSeconds: 60,
  loadKind: WorkoutLoadKind.externalLoad,
);
WorkoutExercisePlan timed() => WorkoutExercisePlan(
  clientExerciseId: id(2),
  name: 'Hold',
  exerciseOrder: 1,
  kind: WorkoutExerciseKind.timed,
  originalPrescription: true,
  plannedSetCount: 1,
  targetDurationSeconds: 60,
);

class DetailedSource extends ServerpodDigiGymDataSource {
  final FitApi fake;
  String? owner = accountId;
  bool failBeforeCommit = false, loseResponse = false, conflict = false;
  bool reject = false;
  bool failLookup = false, failActivity = false;
  Completer<void>? wait;
  int calls = 0, lookups = 0;
  void Function()? onCommit;
  final bodies = <String>[];
  final committed = <String, (String, WorkoutFinalizationReceipt)>{};
  DetailedSource(this.fake) : super(api: fake, detailedWorkoutsEnabled: true);
  @override
  String? get ownerId => owner;
  @override
  Future<WorkoutFinalizationReceipt?> getFinalizationReceipt(
    UuidValue clientSessionId,
  ) async {
    lookups++;
    if (failLookup) throw TimeoutException('lookup');
    return committed[clientSessionId.toString()]?.$2;
  }

  @override
  Future<WorkoutFinalizationReceipt> finalizeWorkout(
    WorkoutFinalizationRequest request,
  ) async {
    calls++;
    final body = jsonEncode(request.toJson());
    bodies.add(body);
    await wait?.future;
    if (failBeforeCommit) throw TimeoutException('not received');
    if (reject) {
      throw WorkoutFinalizationException(code: 'invalid', message: 'rejected');
    }
    final old = committed[request.clientSessionId.toString()];
    if (conflict || (old != null && old.$1 != body)) {
      throw WorkoutFinalizationException(
        code: 'conflict',
        message: 'immutable payload',
      );
    }
    if (old != null) return old.$2;
    final a = policy.WorkoutFinalizationRules.assess(
      workoutSubmission(request),
      now: request.endedAt,
    );
    final receipt = WorkoutFinalizationReceipt(
      clientSessionId: request.clientSessionId,
      historyId: committed.length + 1,
      finalizedAt: request.endedAt,
      outcome: WorkoutOutcome.values.byName(a.outcome.name),
      completionPolicyVersion: 1,
      prescribedWorkUnits: a.prescribed,
      completedPrescribedWorkUnits: a.completed,
      recordedCompletion: a.progress,
      activityEligible: a.activityEligible,
      planCompletionEligible: a.planCompletionEligible,
    );
    committed[request.clientSessionId.toString()] = (body, receipt);
    fake.history.add(
      CompletedWorkout(
        id: receipt.historyId,
        authUserId: UuidValue.fromString(owner!),
        workoutName: request.workoutName,
        durationMinutes: ((request.plannedSeconds ?? 0) / 60).ceil(),
        completedAt: request.endedAt,
        details: jsonEncode(
          WorkoutRecordDetails(
            sessionId: request.clientSessionId.toString(),
            activeTime: Duration(milliseconds: request.activeMilliseconds),
            plannedSeconds: request.plannedSeconds,
          ).toJson(),
        ),
      ),
    );
    onCommit?.call();
    if (loseResponse) throw TimeoutException('committed response lost');
    return receipt;
  }

  @override
  Future<WorkoutActivityDetails?> getWorkoutActivity(int historyId) async {
    if (failActivity) throw StateError('history offline');
    final row = fake.history.where((w) => w.id == historyId).firstOrNull;
    return row == null
        ? null
        : WorkoutActivityDetails(workout: row, exercises: [], sets: []);
  }
}

class ForwardingApi extends FitApi {
  final DetailedSource target;
  ForwardingApi(this.target);
  @override
  Future<WorkoutFinalizationReceipt> finalizeWorkout(
    WorkoutFinalizationRequest request,
  ) => target.finalizeWorkout(request);
  @override
  Future<WorkoutFinalizationReceipt?> getFinalizationReceipt(
    UuidValue clientSessionId,
  ) => target.getFinalizationReceipt(clientSessionId);
  @override
  Future<WorkoutActivityDetails?> getWorkoutActivity(int historyId) =>
      target.getWorkoutActivity(historyId);
}

class Harness {
  final storage = MemoryScheduleStorage();
  final api = FitApi();
  late final source = DetailedSource(api);
  Duration clock = Duration.zero;
  DateTime wall = DateTime(2026, 11, 20, 12);
  int sequence = 100;
  final controllers = <WorkoutSessionController>[];
  WorkoutSessionController make({
    String owner = accountId,
    Duration timeout = const Duration(seconds: 1),
  }) {
    final c = WorkoutSessionController(
      accountId: owner,
      dataSource: source,
      storage: storage,
      monotonicNow: () => clock,
      wallNow: () => wall,
      newUuid: () => id(sequence++),
      saveTimeout: timeout,
    );
    controllers.add(c);
    return c;
  }

  void advance([int seconds = 60]) {
    clock += Duration(seconds: seconds);
    wall = wall.add(Duration(seconds: seconds));
  }

  Future<WorkoutSessionController> start({
    List<WorkoutExercisePlan>? plan,
  }) async {
    final c = make();
    await c.initialize();
    expect(
      await c.startDetailedSession(
        workoutName: 'Session',
        originalPlan: plan ?? [strength()],
        plannedSeconds: 600,
        planCalorieEstimate: 150,
      ),
      isTrue,
    );
    advance();
    return c;
  }

  void dispose() {
    for (final c in controllers) {
      c.dispose();
    }
  }

  String get key => 'digigym.workout.session.v1.$accountId';
  Map<String, dynamic> get draft =>
      jsonDecode(storage.values[key]!) as Map<String, dynamic>;
}

void main() {
  late Harness h;
  setUp(() {
    h = Harness();
  });
  tearDown(() {
    h.dispose();
  });

  test('work set records exact metrics and shared partial progress after durable write', () async {
    final c = await h.start();
    final set = await c.recordSet(
      eventId: 'one',
      exerciseId: id(1),
      repetitions: 8,
      weight: 20,
      weightUnit: WorkoutWeightUnit.kg,
    );
    expect(set, isNotNull);
    expect(c.recordedSets.single.prescribedSlot, 1);
    expect(c.recordedSets.single.weight, 20);
    expect(c.recordedProgress!.progress, closeTo(1 / 3, 1e-10));
    expect(c.recordedOutcome, WorkoutOutcome.partiallyCompleted);
    expect(h.draft['activity']['sets'].single['clientSetId'], set.toString());
  });

  test(
    'warm-up, extra and under-target work cannot inflate original completion',
    () async {
      final c = await h.start(plan: [strength(count: 12)]);
      for (var i = 0; i < 8; i++) {
        await c.recordSet(eventId: 'work$i', exerciseId: id(1), repetitions: 8);
      }
      await c.recordSet(
        eventId: 'warm',
        exerciseId: id(1),
        setType: WorkoutSetType.warmUp,
        repetitions: 8,
      );
      await c.recordSet(
        eventId: 'extra',
        exerciseId: id(1),
        extra: true,
        repetitions: 20,
      );
      final short = await c.recordSet(
        eventId: 'short',
        exerciseId: id(1),
        repetitions: 2,
      );
      expect(c.recordedProgress!.progress, closeTo(8 / 12, 1e-10));
      await c.correctSet(short!, repetitions: 8);
      expect(c.recordedProgress!.completed, 9);
    },
  );

  test(
    'duplicate events retain identity; conflicting event values reject',
    () async {
      final c = await h.start();
      final a = await c.recordSet(
        eventId: 'same',
        exerciseId: id(1),
        repetitions: 8,
      );
      final b = await c.recordSet(
        eventId: 'same',
        exerciseId: id(1),
        repetitions: 8,
      );
      expect(a, b);
      expect(c.recordedSets, hasLength(1));
      await expectLater(
        c.recordSet(eventId: 'same', exerciseId: id(1), repetitions: 9),
        throwsArgumentError,
      );
      expect(c.recordedSets, hasLength(1));
    },
  );

  test('correction preserves set identity; undo is idempotent and late duplicate cannot resurrect', () async {
    final c = await h.start();
    final a = (await c.recordSet(
      eventId: 'same',
      exerciseId: id(1),
      repetitions: 8,
    ))!;
    await c.correctSet(
      a,
      repetitions: 12,
      weight: 30,
      weightUnit: WorkoutWeightUnit.lb,
    );
    expect(c.recordedSets.single.clientSetId, a);
    expect(c.recordedSets.single.repetitions, 12);
    await c.undoSet(a);
    await c.undoSet(a);
    expect(
      await c.recordSet(eventId: 'same', exerciseId: id(1), repetitions: 8),
      isNull,
    );
    expect(c.recordedSets, isEmpty);
    await c.recordSet(eventId: 'new', exerciseId: id(1), repetitions: 8);
    expect(c.recordedSets.single.setOrder, 1);
  });

  for (final bad in [0, -1, 10001]) {
    test(
      'invalid repetitions $bad reject without changing durable state',
      () async {
        final c = await h.start();
        final before = h.storage.values[h.key];
        await expectLater(
          c.recordSet(eventId: 'bad', exerciseId: id(1), repetitions: bad),
          throwsArgumentError,
        );
        expect(c.recordedSets, isEmpty);
        expect(h.storage.values[h.key], before);
      },
    );
  }
  test('invalid load, missing unit and nonfinite values reject', () async {
    final c = await h.start();
    for (final weight in [-1.0, 2001.0, double.infinity, double.nan]) {
      await expectLater(
        c.recordSet(
          eventId: 'bad',
          exerciseId: id(1),
          repetitions: 8,
          weight: weight,
          weightUnit: WorkoutWeightUnit.kg,
        ),
        throwsA(anything),
      );
    }
    await expectLater(
      c.recordSet(
        eventId: 'bad',
        exerciseId: id(1),
        repetitions: 8,
        weight: 20,
      ),
      throwsArgumentError,
    );
    expect(c.recordedSets, isEmpty);
  });

  test(
    'timed work uses duration fraction, not reps or invented load',
    () async {
      final c = await h.start(plan: [strength(count: 1), timed()]);
      await c.selectExercise(id(2));
      await c.recordSet(
        eventId: 'timed',
        exerciseId: id(2),
        durationSeconds: 30,
      );
      expect(c.recordedProgress!.progress, .25);
      await expectLater(
        c.recordSet(eventId: 'bad', exerciseId: id(2), repetitions: 8),
        throwsArgumentError,
      );
      await c.correctSet(
        c.recordedSets.single.clientSetId,
        durationSeconds: 60,
      );
      expect(c.recordedProgress!.progress, .5);
    },
  );

  test(
    'additional exercise and skipping cannot shorten original denominator',
    () async {
      final c = await h.start(
        plan: [strength(), strength(order: 1, identity: 2)],
      );
      await c.advanceExercise();
      expect(c.currentExerciseId, id(2));
      await c.addAdditionalExercise(
        WorkoutExercisePlan(
          clientExerciseId: id(3),
          name: 'Alternative',
          exerciseOrder: 5,
          kind: WorkoutExerciseKind.strength,
          originalPrescription: false,
        ),
      );
      await c.recordSet(
        eventId: 'extra exercise',
        exerciseId: id(3),
        repetitions: 8,
      );
      expect(c.recordedProgress!.progress, 0);
      expect(c.recordedProgress!.prescribed, 6);
      expect(c.exercisePrescriptions.first.plannedSetCount, 3);
      c.exercisePrescriptions.first.plannedSetCount = 1;
      expect(c.exercisePrescriptions.first.plannedSetCount, 3);
    },
  );

  test(
    'full original work reconciles server outcome without legacy reward call',
    () async {
      final c = await h.start(plan: [strength(count: 1)]);
      await c.recordSet(eventId: 'done', exerciseId: id(1), repetitions: 8);
      await c.finish();
      expect(c.phase, WorkoutSessionPhase.saved);
      expect(c.finalizationReceipt!.outcome, WorkoutOutcome.completedAsPlanned);
      expect(c.finalizationReceipt!.planCompletionEligible, isTrue);
      expect(c.history.value, hasLength(1));
      expect(h.api.recordedDays, isEmpty);
      expect(h.api.completionCalls, 0);
      expect(c.streakPending, isFalse);
    },
  );

  test(
    'empty sessions remain ineligible and unstructured activity has no percent',
    () async {
      final c = await h.start();
      await c.finishDetailed();
      expect(c.recordedOutcome, WorkoutOutcome.endedWithoutActivity);
      expect(c.finalizationReceipt!.activityEligible, isFalse);
      await c.startDetailedSession(
        workoutName: 'Open',
        originalPlan: [
          WorkoutExercisePlan(
            clientExerciseId: id(7),
            name: 'Open activity',
            exerciseOrder: 0,
            kind: WorkoutExerciseKind.unstructured,
            originalPrescription: true,
          ),
        ],
      );
      h.advance();
      await c.recordSet(
        eventId: 'open',
        exerciseId: id(7),
        durationSeconds: 30,
      );
      expect(c.recordedProgress!.progress, isNull);
      await c.finishDetailed();
      expect(c.recordedOutcome, WorkoutOutcome.activityRecorded);
    },
  );

  test('draft recovery retains UUIDs, original snapshot, metrics, selection, and pauses interrupted time', () async {
    final c = await h.start(plan: [strength(), timed()]);
    final set = await c.recordSet(
      eventId: 'one',
      exerciseId: id(1),
      repetitions: 8,
      weight: 22.5,
      weightUnit: WorkoutWeightUnit.kg,
    );
    await c.selectExercise(id(2));
    final session = c.clientSessionId;
    h.advance(600); // Deliberately no checkpoint: simulates killed process.
    final recovered = h.make();
    await recovered.initialize();
    expect(recovered.phase, WorkoutSessionPhase.paused);
    expect(recovered.elapsed.inSeconds, 60);
    expect(recovered.clientSessionId, session);
    expect(recovered.currentExerciseId, id(2));
    expect(recovered.recordedSets.single.clientSetId, set);
    expect(recovered.recordedSets.single.weight, 22.5);
    expect(recovered.exercisePrescriptions.first.targetRepetitions, 8);
    expect(
      await recovered.recordSet(
        eventId: 'one',
        exerciseId: id(1),
        repetitions: 8,
        weight: 22.5,
        weightUnit: WorkoutWeightUnit.kg,
      ),
      set,
    );
  });

  test('account-scoped key and envelope block another owner', () async {
    await h.start();
    h.source.owner = secondAccountId;
    final other = h.make(owner: secondAccountId);
    await other.initialize();
    expect(other.isDetailed, isFalse);
    h.storage.values['digigym.workout.session.v1.$secondAccountId'] =
        h.storage.values[h.key]!;
    final tampered = h.make(owner: secondAccountId);
    await tampered.initialize();
    expect(tampered.ready, isFalse);
    expect(tampered.storageFailed, isTrue);
  });

  test('rapid actions serialize writes and never publish before durable acknowledgement', () async {
    final c = await h.start();
    final gate = Completer<void>();
    h.storage.writeWait = gate.future;
    final a = c.recordSet(eventId: 'a', exerciseId: id(1), repetitions: 8);
    final b = c.recordSet(eventId: 'b', exerciseId: id(1), repetitions: 8);
    await Future<void>.delayed(Duration.zero);
    expect(c.recordedSets, isEmpty);
    expect(c.draftPersistenceState, WorkoutDraftPersistenceState.writing);
    gate.complete();
    await Future.wait([a, b]);
    expect(c.recordedSets, hasLength(2));
    expect(h.draft['activity']['sets'], hasLength(2));
    expect(c.recordedSets.map((s) => s.setOrder), [0, 1]);
  });

  test('storage failure keeps last safe state, blocks overwrite, and retries latest candidate', () async {
    final c = await h.start();
    h.storage.writeError = StateError('disk');
    expect(
      await c.recordSet(eventId: 'a', exerciseId: id(1), repetitions: 8),
      isNull,
    );
    expect(c.recordedSets, isEmpty);
    expect(c.storageFailed, isTrue);
    expect(c.detailedError, isNotNull);
    expect(
      await c.recordSet(eventId: 'b', exerciseId: id(1), repetitions: 9),
      isNull,
    );
    await c.finish();
    expect(h.source.calls, 0);
    h.storage.writeError = null;
    await c.retryStorage();
    expect(c.recordedSets.single.repetitions, 8);
    expect(c.storageFailed, isFalse);
    final recovered = h.make();
    await recovered.initialize();
    expect(recovered.recordedSets, hasLength(1));
  });

  test('start write failure does not acknowledge a durable session and can be discarded', () async {
    final c = h.make();
    await c.initialize();
    h.storage.writeError = StateError('disk');
    expect(
      await c.startDetailedSession(
        workoutName: 'Failed',
        originalPlan: [strength()],
      ),
      isFalse,
    );
    expect(c.phase, isNull);
    expect(c.canStart, isFalse);
    h.storage.writeError = null;
    expect(await c.discard(), isTrue);
    expect(c.canStart, isTrue);
    expect(h.storage.values, isEmpty);
  });

  test(
    'pause/resume persists monotonic active time and logout pauses safely',
    () async {
      final c = await h.start();
      await c.pauseDetailed();
      h.advance(300);
      expect(c.elapsed.inSeconds, 60);
      await c.resumeDetailed();
      h.advance(20);
      await c.prepareLogout();
      expect(c.elapsed.inSeconds, 80);
      expect(c.phase, WorkoutSessionPhase.paused);
      final recovered = h.make();
      await recovered.initialize();
      expect(recovered.elapsed.inSeconds, 80);
    },
  );

  test(
    'discard survives restart and queued checkpoints do not resurrect data',
    () async {
      final c = await h.start();
      await c.recordSet(eventId: 'a', exerciseId: id(1), repetitions: 8);
      c.foregroundChanged(foreground: false);
      expect(await c.discard(), isTrue);
      await Future<void>.delayed(Duration.zero);
      expect(h.storage.values, isEmpty);
      final recovered = h.make();
      await recovered.initialize();
      expect(recovered.phase, isNull);
    },
  );

  test('discard storage failure retains session and sets', () async {
    final c = await h.start();
    await c.recordSet(eventId: 'a', exerciseId: id(1), repetitions: 8);
    h.storage.writeError = StateError('disk');
    expect(await c.discard(), isFalse);
    expect(c.recordedSets, hasLength(1));
    h.storage.writeError = null;
    expect(await c.discard(), isTrue);
    expect(h.storage.values, isEmpty);
  });

  test('finish persists frozen payload before submission, concurrent Finish only dispatches once', () async {
    final c = await h.start();
    await c.recordSet(eventId: 'a', exerciseId: id(1), repetitions: 8);
    h.source.wait = Completer<void>();
    final first = c.finishDetailed();
    final second = c.finishDetailed();
    await Future<void>.delayed(Duration.zero);
    expect(h.draft['pendingJson'], c.pendingFinalizationJson);
    expect(c.remoteSaveState, WorkoutRemoteSaveState.submitting);
    final lateEdit = c.recordSet(
      eventId: 'late',
      exerciseId: id(1),
      repetitions: 8,
    );
    h.source.wait!.complete();
    await Future.wait([first, second]);
    expect(await lateEdit, isNull);
    expect(h.source.calls, 1);
    expect(h.api.history, hasLength(1));
  }, timeout: const Timeout(Duration(seconds: 5)));

  test('pending local-write failure prevents any remote submission', () async {
    final c = await h.start();
    h.storage.writeError = StateError('disk');
    await c.finishDetailed();
    expect(h.source.calls, 0);
    expect(c.storageFailed, isTrue);
    h.storage.writeError = null;
    await c.retryStorage();
    expect(c.pendingFinalizationJson, isNotNull);
    await c.retryFinalization();
    expect(c.phase, WorkoutSessionPhase.saved);
  });

  test('lost response replays identical bytes and original receipt without duplicate history', () async {
    final c = await h.start();
    await c.recordSet(eventId: 'a', exerciseId: id(1), repetitions: 8);
    h.source.loseResponse = true;
    await c.finishDetailed();
    final frozen = c.pendingFinalizationJson;
    expect(c.phase, WorkoutSessionPhase.unconfirmed);
    expect(h.api.history, hasLength(1));
    h.advance(300);
    h.source.loseResponse = false;
    await c.retryFinalization();
    expect(c.phase, WorkoutSessionPhase.saved);
    expect(c.pendingFinalizationJson, frozen);
    expect(h.source.bodies[0], h.source.bodies[1]);
    expect(h.api.history, hasLength(1));
    expect(h.source.lookups, 2);
  });

  test(
    'request never received and lookup timeout retain exact payload for retry',
    () async {
      final c = await h.start();
      h.source.failBeforeCommit = true;
      await c.finishDetailed();
      final frozen = c.pendingFinalizationJson;
      expect(h.api.history, isEmpty);
      h.source.failLookup = true;
      await c.retryFinalization();
      expect(c.pendingFinalizationJson, frozen);
      h.source.failLookup = false;
      h.source.failBeforeCommit = false;
      await c.retryFinalization();
      expect(c.phase, WorkoutSessionPhase.saved);
      expect(h.api.history, hasLength(1));
      expect(h.source.bodies.toSet(), hasLength(1));
    },
  );

  test('restart pending save recovers paused clock and retries exact immutable payload', () async {
    final c = await h.start();
    await c.recordSet(eventId: 'a', exerciseId: id(1), repetitions: 8);
    h.source.failBeforeCommit = true;
    await c.finishDetailed();
    final frozen = c.pendingFinalizationJson;
    h.advance(200);
    final recovered = h.make();
    await recovered.initialize();
    expect(recovered.phase, WorkoutSessionPhase.unconfirmed);
    expect(recovered.elapsed.inSeconds, 60);
    expect(recovered.recordedSets, hasLength(1));
    h.source.failBeforeCommit = false;
    await recovered.retryFinalization();
    expect(recovered.pendingFinalizationJson, frozen);
    expect(recovered.phase, WorkoutSessionPhase.saved);
    final saved = h.make();
    await saved.initialize();
    expect(saved.finalizationReceipt!.historyId, 1);
  });

  test('conflicting retry preserves all local data even when lookup finds a receipt', () async {
    final c = await h.start();
    await c.recordSet(eventId: 'a', exerciseId: id(1), repetitions: 8);
    h.source.loseResponse = true;
    await c.finishDetailed();
    final frozen = c.pendingFinalizationJson;
    h.source.conflict = true;
    await c.retryFinalization();
    expect(c.remoteSaveState, WorkoutRemoteSaveState.conflict);
    expect(c.pendingFinalizationJson, frozen);
    expect(c.recordedSets, hasLength(1));
    expect(c.finalizationReceipt, isNull);
    expect(h.api.history, hasLength(1));
  });

  test(
    'history enrichment failure does not negate successful finalization',
    () async {
      final c = await h.start();
      h.source.failActivity = true;
      await c.finishDetailed();
      expect(c.phase, WorkoutSessionPhase.saved);
      expect(c.finalizationReceipt, isNotNull);
    },
  );

  test('disabled production adapter never invokes detailed endpoint', () async {
    final source = ServerpodDigiGymDataSource(api: h.api);
    final c = WorkoutSessionController(
      accountId: accountId,
      dataSource: source,
      storage: h.storage,
    );
    addTearDown(c.dispose);
    await c.initialize();
    expect(c.supportsDetailedWorkouts, isFalse);
    expect(
      await c.startDetailedSession(
        workoutName: 'disabled',
        originalPlan: [strength()],
      ),
      isFalse,
    );
    expect(
      () => source.getFinalizationReceipt(id(100)),
      throwsUnsupportedError,
    );
  });

  test(
    'legacy UI still uses version-1 history and existing completion path',
    () async {
      final c = h.make();
      await c.initialize();
      c.start(WorkoutPlan.forUser(profile()));
      h.advance();
      await c.finish();
      expect(c.isDetailed, isFalse);
      expect(c.recordedOutcome, isNull);
      expect(h.source.calls, 0);
      expect(h.api.completionCalls, 1);
      expect(h.api.recordedDays, hasLength(1));
      expect(jsonDecode(h.api.history.single.details)['version'], 1);
      expect(
        WorkoutRecordDetails.decode(h.api.history.single.details)
            .caloriesBurned,
        isNotNull,
      );
    },
  );
  test('timeout with an outstanding request keeps pending data and resolves a late commit', () async {
    final c = h.make(timeout: const Duration(milliseconds: 10));
    await c.initialize();
    await c.startDetailedSession(
      workoutName: 'Timeout',
      originalPlan: [strength()],
    );
    h.advance();
    h.source.wait = Completer<void>();
    await c.finishDetailed();
    expect(c.phase, WorkoutSessionPhase.unconfirmed);
    final frozen = c.pendingFinalizationJson;
    h.source.wait!.complete();
    await Future<void>.delayed(Duration.zero);
    expect(h.api.history, hasLength(1));
    await c.retryFinalization();
    expect(c.phase, WorkoutSessionPhase.saved);
    expect(c.pendingFinalizationJson, frozen);
    expect(h.api.history, hasLength(1));
  });

  test('server commit followed by local receipt-write failure retains recoverable pending data', () async {
    final c = await h.start();
    await c.recordSet(eventId: 'one', exerciseId: id(1), repetitions: 8);
    h.source.onCommit = () {
      h.storage.writeError = StateError('disk at confirmation');
    };
    await c.finishDetailed();
    expect(c.storageFailed, isTrue);
    expect(c.finalizationReceipt, isNull);
    expect(h.api.history, hasLength(1));
    final frozen = c.pendingFinalizationJson;
    h.storage.writeError = null;
    await c.retryStorage();
    expect(c.phase, WorkoutSessionPhase.saved);
    expect(c.finalizationReceipt, isNotNull);
    expect(c.pendingFinalizationJson, frozen);
    expect(c.detailedError, isNull);
    expect(h.source.calls, 1);
  });

  test('restart during saving reconciles immutable request without a second history row', () async {
    final c = await h.start();
    h.source.wait = Completer<void>();
    final saving = c.finishDetailed();
    await Future<void>.delayed(Duration.zero);
    final frozen = c.pendingFinalizationJson;
    final restored = h.make();
    await restored.initialize();
    expect(restored.phase, WorkoutSessionPhase.unconfirmed);
    expect(restored.pendingFinalizationJson, frozen);
    h.source.wait!.complete();
    await saving;
    await restored.retryFinalization();
    expect(restored.phase, WorkoutSessionPhase.saved);
    expect(h.api.history, hasLength(1));
  });

  test('account changes during remote save cannot reconcile or award another account', () async {
    final c = await h.start();
    h.source.wait = Completer<void>();
    final saving = c.finishDetailed();
    await Future<void>.delayed(Duration.zero);
    h.source.owner = secondAccountId;
    h.source.wait!.complete();
    await saving;
    expect(c.finalizationReceipt, isNull);
    expect(c.history.value, isEmpty);
    expect(h.api.recordedDays, isEmpty);
    expect(h.draft['ownerId'], accountId);
    expect(h.draft['pendingJson'], isNotNull);
    expect(
      await c.recordSet(
        eventId: 'wrong owner',
        exerciseId: id(1),
        repetitions: 8,
      ),
      isNull,
    );
  });

  test(
    'enabled production adapter routes all three methods through injected API',
    () async {
      final adapter = ServerpodDigiGymDataSource(
        api: ForwardingApi(h.source),
        detailedWorkoutsEnabled: true,
      );
      final c = WorkoutSessionController(
        accountId: accountId,
        dataSource: adapter,
        storage: h.storage,
        wallNow: () => h.wall,
        monotonicNow: () => h.clock,
      );
      addTearDown(c.dispose);
      await c.initialize();
      await c.startDetailedSession(
        workoutName: 'Adapter',
        originalPlan: [strength()],
      );
      h.advance();
      await c.finishDetailed();
      expect(c.phase, WorkoutSessionPhase.saved);
      expect(h.source.calls, 1);
      expect(h.source.lookups, 1);
      expect(c.history.value, hasLength(1));
    },
  );

  test(
    'duplicate prescribed slot and incompatible warm-up slot are rejected',
    () async {
      final c = await h.start();
      await c.recordSet(
        eventId: 'one',
        exerciseId: id(1),
        repetitions: 8,
        prescribedSlot: 1,
      );
      await expectLater(
        c.recordSet(
          eventId: 'two',
          exerciseId: id(1),
          repetitions: 8,
          prescribedSlot: 1,
        ),
        throwsArgumentError,
      );
      await expectLater(
        c.recordSet(
          eventId: 'warm',
          exerciseId: id(1),
          repetitions: 8,
          prescribedSlot: 2,
          setType: WorkoutSetType.warmUp,
        ),
        throwsArgumentError,
      );
      expect(c.recordedSets, hasLength(1));
    },
  );

  test(
    'correction failure leaves saved set intact and can retry exact correction',
    () async {
      final c = await h.start();
      final set = (await c.recordSet(
        eventId: 'one',
        exerciseId: id(1),
        repetitions: 8,
      ))!;
      h.storage.writeError = StateError('disk');
      expect(await c.correctSet(set, repetitions: 10), isFalse);
      expect(c.recordedSets.single.repetitions, 8);
      h.storage.writeError = null;
      await c.retryStorage();
      expect(c.recordedSets.single.repetitions, 10);
      expect(c.recordedSets.single.clientSetId, set);
    },
  );

  test(
    'malformed pending draft is retained and never sent as a legacy workout',
    () async {
      final c = await h.start();
      h.source.failBeforeCommit = true;
      await c.finishDetailed();
      final json = h.draft;
      json['activity']['workoutName'] = 'mutated after freeze';
      h.storage.values[h.key] = jsonEncode(json);
      final restored = h.make();
      await restored.initialize();
      expect(restored.ready, isFalse);
      expect(restored.storageFailed, isTrue);
      expect(h.storage.values[h.key], isNotNull);
      expect(restored.canStart, isFalse);
      expect(h.api.completionCalls, 0);
    },
  );
  test('Demo repository has no detailed capability and never falls back to production', () async {
    final clock = DemoClock.forDate('2026-11-17', elapsed: () => Duration.zero);
    final demo = OfflineDemoRepository(clock: clock);
    final c = WorkoutSessionController(
      accountId: DemoSeed.ownerId,
      dataSource: demo,
      storage: h.storage,
    );
    addTearDown(() {
      c.dispose();
      demo.close();
      clock.dispose();
    });
    await c.initialize();
    expect(c.supportsDetailedWorkouts, isFalse);
    expect(
      await c.startDetailedSession(
        workoutName: 'disabled',
        originalPlan: [strength()],
      ),
      isFalse,
    );
    expect((await demo.getWorkoutHistory()), hasLength(12));
    expect(h.source.calls, 0);
  });
  test(
    'failed local action blocks logout until recovered or explicitly discarded',
    () async {
      final c = await h.start();
      h.storage.writeError = StateError('disk');
      await c.recordSet(eventId: 'one', exerciseId: id(1), repetitions: 8);
      await expectLater(c.prepareLogout(), throwsStateError);
      h.storage.writeError = null;
      await c.retryStorage();
      await c.prepareLogout();
      expect(c.recordedSets, hasLength(1));
      expect(c.phase, WorkoutSessionPhase.paused);
    },
  );
  test(
    'server rejection is distinct from transport failure and survives restart',
    () async {
      final c = await h.start();
      h.source.reject = true;
      await c.finishDetailed();
      expect(c.remoteSaveState, WorkoutRemoteSaveState.rejected);
      expect(h.api.history, isEmpty);
      final recovered = h.make();
      await recovered.initialize();
      expect(recovered.remoteSaveState, WorkoutRemoteSaveState.rejected);
      expect(recovered.detailedError, contains('rejected'));
      expect(recovered.pendingFinalizationJson, c.pendingFinalizationJson);
    },
  );
}

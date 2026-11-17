import 'dart:convert';
import 'dart:io';

import 'package:digigym/client.dart' as real;
import 'package:digigym/demo/demo_clock.dart';
import 'package:digigym/demo/demo_seed.dart';
import 'package:digigym/demo/offline_demo_repository.dart';
import 'package:digigym/models/workout_plan.dart';
import 'package:digigym/models/workout_record_details.dart';
import 'package:digigym/utils/measurement_units.dart';
import 'package:flutter_test/flutter_test.dart';

String completionDetails(String id, WorkoutPlan plan) => jsonEncode(
  WorkoutRecordDetails(
    sessionId: id,
    plannedSeconds: plan.estimatedSeconds,
    activeTime: Duration(seconds: plan.estimatedSeconds),
    exercises: WorkoutRecordDetails.snapshot(plan),
  ).toJson(),
);

void main() {
  late DemoClock clock;
  late OfflineDemoRepository repository;
  setUp(() {
    clock = DemoClock.forDate('2026-11-17', elapsed: () => Duration.zero);
    repository = OfflineDemoRepository(clock: clock);
  });
  tearDown(() {
    repository.close();
    clock.dispose();
  });

  test(
    'Demo User identity and existing profile calculations are exact',
    () async {
      final user = await repository.loadProfile();
      expect(user.name, 'Demo User');
      expect(user.email, 'demo@digigym.test');
      expect(user.isDemo, isTrue);
      expect(user.accountId, DemoSeed.ownerId);
      expect(repository.ownsProfile(user), isTrue);
      expect(DemoSeed.avatarInitials, 'DU');
      expect(user.age, 31);
      expect(user.height, 180);
      expect(user.weight, 80);
      expect(MeasurementUnits.formatWeight(user.weight), '176.4 lb');
      expect(user.bmi.toStringAsFixed(1), '24.7');
      expect(user.estimatedCalories, 2075);
      expect(user.fitnessLevel, 'Intermediate');
      expect(user.fitnessGoal, 'Build Muscle');
      expect(user.workoutTime, 45);
      expect(repository.canManageSchedule('another-owner'), isFalse);
    },
  );

  test(
    '12 deterministic records supply the exact local calendar dates',
    () async {
      final rows = await repository.getWorkoutHistory();
      expect(rows, hasLength(12));
      expect(rows.map((row) => row.id).toSet(), hasLength(12));
      final expected = DemoSeed.historyDayOffsets.map(
        (offset) => DateTime(2026, 11, 17 - offset),
      );
      expect(rows.map((row) => workoutLocalDate(row.completedAt)), expected);
      expect(
        rows.any(
          (row) => workoutLocalDate(row.completedAt) == clock.referenceDay,
        ),
        isFalse,
      );
      final plans = [
        WorkoutPlan.forUser(DemoSeed.profile()),
        ...WorkoutPlan.alternativesForUser(DemoSeed.profile())
            .where((plan) => !plan.isRecovery),
      ];
      final names = plans.map((plan) => plan.title).toSet();
      final exercises = plans
          .expand((plan) => plan.exercises)
          .map((exercise) => exercise.name)
          .toSet();
      for (final row in rows) {
        expect(row.authUserId.toString(), DemoSeed.ownerId);
        expect(names, contains(row.workoutName));
        final details = (await repository.getWorkoutCompletionDetails(
          row.id!,
        ))!;
        expect(details.sessionId, isNotEmpty);
        expect(details.exercises, isNotEmpty);
        expect(
          details.exercises.every(
            (exercise) => exercises.contains(exercise.name),
          ),
          isTrue,
        );
        expect(row.durationMinutes, (details.plannedSeconds! / 60).ceil());
        expect(details.activeTime!.inSeconds, greaterThan(0));
        expect(
          details.activeTime!.inSeconds,
          lessThanOrEqualTo(details.plannedSeconds!),
        );
      }
      final second = OfflineDemoRepository(clock: clock);
      addTearDown(second.close);
      expect(
        (await second.getWorkoutHistory()).map((row) => row.toJson()),
        rows.map((row) => row.toJson()),
      );
      expect(await repository.getWorkoutCompletionDetails(999), isNull);
      expect(await repository.getWorkoutStreak(clock.now()), 3);
    },
  );

  test(
    'completion is atomic and idempotent, including concurrent retries',
    () async {
      final plan = WorkoutPlan.forUser(DemoSeed.profile());
      final details = completionDetails('new-local-session', plan);
      final receipts = await Future.wait(
        List.generate(
          3,
          (_) => repository.completeWorkout(
            workoutName: plan.title,
            durationMinutes: plan.durationMinutes,
            details: details,
          ),
        ),
      );
      expect(receipts.map((row) => row.id).toSet(), {13});
      expect(await repository.getWorkoutHistory(), hasLength(13));
      expect(receipts.first.completedAt, clock.now().toUtc());
      expect(
        await repository.recordWorkoutCompletion(receipts.first.completedAt),
        4,
      );
      expect(
        await repository.recordWorkoutCompletion(receipts.first.completedAt),
        4,
      );
      await repository.completeWorkout(
        workoutName: plan.title,
        durationMinutes: plan.durationMinutes,
        details: completionDetails('second-session-same-day', plan),
      );
      expect(await repository.getWorkoutStreak(clock.now()), 4);
      expect(await repository.getWorkoutStreak(DateTime(2026, 11, 18, 12)), 4);
      expect(await repository.getWorkoutStreak(DateTime(2026, 11, 19, 12)), 0);
    },
  );

  test(
    'deletion recalculates streaks and cannot recreate a deleted session',
    () async {
      final plan = WorkoutPlan.forUser(DemoSeed.profile());
      final details = completionDetails('delete-me', plan);
      final row = await repository.completeWorkout(
        workoutName: plan.title,
        durationMinutes: plan.durationMinutes,
        details: details,
      );
      expect(await repository.getWorkoutStreak(clock.now()), 4);
      expect(await repository.deleteWorkoutHistory([row.id!, row.id!, 999]), 1);
      expect(await repository.getWorkoutStreak(clock.now()), 3);
      await expectLater(
        repository.completeWorkout(
          workoutName: plan.title,
          durationMinutes: plan.durationMinutes,
          details: details,
        ),
        throwsStateError,
      );
      final history = await repository.getWorkoutHistory();
      await repository.deleteWorkoutHistory([history[1].id!]);
      expect(await repository.getWorkoutStreak(clock.now()), 1);
      await repository.deleteWorkoutHistory(
        history.map((row) => row.id!).toList(),
      );
      expect(await repository.recordWorkoutCompletion(clock.now()), 0);
      expect(await repository.getWorkoutHistory(), isEmpty);
    },
  );

  test('invalid and conflicting completions cannot mutate history', () async {
    final plan = WorkoutPlan.forUser(DemoSeed.profile());
    for (final details in [
      '[]',
      'not-json',
      jsonEncode(
        WorkoutRecordDetails(
          plannedSeconds: plan.estimatedSeconds,
          exercises: WorkoutRecordDetails.snapshot(plan),
        ).toJson(),
      ),
    ]) {
      await expectLater(
        repository.completeWorkout(
          workoutName: plan.title,
          durationMinutes: plan.durationMinutes,
          details: details,
        ),
        throwsFormatException,
      );
    }
    final details = completionDetails('conflict', plan);
    await expectLater(
      repository.completeWorkout(
        workoutName: plan.title,
        durationMinutes: 0,
        details: details,
      ),
      throwsFormatException,
    );
    expect(await repository.getWorkoutHistory(), hasLength(12));
    await repository.completeWorkout(
      workoutName: plan.title,
      durationMinutes: plan.durationMinutes,
      details: details,
    );
    await expectLater(
      repository.completeWorkout(
        workoutName: 'Different workout',
        durationMinutes: plan.durationMinutes,
        details: details,
      ),
      throwsArgumentError,
    );
    expect(await repository.getWorkoutHistory(), hasLength(13));
  });

  test('schedule validation and snapshots are local and isolated', () async {
    expect(await repository.getMyWorkoutSchedule(), [0, 2, 4]);
    final days = [6, 1];
    expect(await repository.updateMyWorkoutSchedule(days), [1, 6]);
    days.clear();
    expect(await repository.getMyWorkoutSchedule(), [1, 6]);
    for (final invalid in [
      [7],
      [-1],
      [1, 1],
    ]) {
      await expectLater(
        repository.updateMyWorkoutSchedule(invalid),
        throwsArgumentError,
      );
    }
    expect(await repository.updateMyWorkoutSchedule([]), isEmpty);
    final user = await repository.loadProfile();
    user.name = 'Changed outside the repository';
    expect((await repository.loadProfile()).name, 'Demo User');
    final rows = await repository.getWorkoutHistory();
    rows.first.workoutName = 'Changed outside the repository';
    expect(
      (await repository.getWorkoutHistory()).first.workoutName,
      isNot(rows.first.workoutName),
    );
    expect(() => rows.clear(), throwsUnsupportedError);
  });

  test('reference date handles month, leap-year, and DST boundaries', () async {
    for (final date in [
      '2027-01-01',
      '2024-03-01',
      '2026-11-02',
      '2026-03-09',
    ]) {
      final alternateClock = DemoClock.forDate(
        date,
        elapsed: () => Duration.zero,
      );
      final alternate = OfflineDemoRepository(clock: alternateClock);
      expect(
        await alternate.getWorkoutStreak(alternateClock.now()),
        3,
        reason: date,
      );
      expect(await alternate.getWorkoutHistory(), hasLength(12));
      alternate.close();
      alternateClock.dispose();
    }
    for (final invalid in [
      '2026-02-30',
      '2026-13-01',
      '2026-1-01',
      '0000-01-01',
    ]) {
      expect(() => DemoClock.forDate(invalid), throwsArgumentError);
    }
    var elapsed = Duration.zero;
    final advancing = DemoClock(
      referenceTime: DateTime(2026, 11, 17, 23, 59),
      elapsed: () => elapsed,
    );
    elapsed = const Duration(minutes: 2);
    expect(advancing.now(), DateTime(2026, 11, 18, 0, 1));
  });

  test(
    'repository needs no HTTP client or initialized real auth client',
    () async {
      var attempts = 0;
      expect(() => real.client, throwsA(isA<Error>()));
      await HttpOverrides.runZoned(
        () async {
          await repository.loadProfile();
          await repository.updateMyWorkoutSchedule([1, 3]);
          final plan = WorkoutPlan.forUser(DemoSeed.profile());
          final receipt = await repository.completeWorkout(
            workoutName: plan.title,
            durationMinutes: plan.durationMinutes,
            details: completionDetails('offline-proof', plan),
          );
          await repository.getWorkoutCompletionDetails(receipt.id!);
          await repository.getWorkoutHistory();
          await repository.recordWorkoutCompletion(receipt.completedAt);
          await repository.deleteWorkoutHistory([receipt.id!]);
          expect(await repository.getWorkoutStreak(clock.now()), 3);
        },
        createHttpClient: (_) {
          attempts++;
          throw StateError('Network access is forbidden in this test.');
        },
      );
      expect(attempts, 0);
      expect(() => real.client, throwsA(isA<Error>()));
    },
  );
}

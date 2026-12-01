import 'package:digigym/demo/demo_clock.dart';
import 'package:digigym/demo/demo_environment.dart';
import 'package:digigym/demo/demo_seed.dart';
import 'package:digigym/demo/demo_storage.dart';
import 'package:digigym/demo/offline_demo_repository.dart';
import 'package:digigym/models/workout_plan.dart';
import 'package:digigym/models/workout_record_details.dart';
import 'package:digigym/services/workout_schedule_controller.dart';
import 'package:digigym/services/workout_session_controller.dart';
import 'package:digigym/theme/appearance_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/memory_schedule_storage.dart';

void main() {
  test(
    'existing controller times, pauses, saves and deletes with local data',
    () async {
      final clock = DemoClock.forDate(
        '2026-11-17',
        elapsed: () => Duration.zero,
      );
      final repository = OfflineDemoRepository(clock: clock);
      var elapsed = Duration.zero;
      var streakUpdates = 0;
      final session = WorkoutSessionController(
        accountId: DemoSeed.ownerId,
        dataSource: repository,
        storage: DemoMemoryStorage(),
        monotonicNow: () => elapsed,
        onStreakUpdated: () => streakUpdates++,
      );
      addTearDown(session.dispose);
      addTearDown(repository.close);
      await session.initialize();
      expect(await session.fetchHistory(), hasLength(12));
      final plan = WorkoutPlan.forUser(DemoSeed.profile());
      session.start(plan);
      elapsed = const Duration(seconds: 42);
      session.pause();
      elapsed += const Duration(minutes: 2);
      expect(session.elapsed, const Duration(seconds: 42));
      session.resume();
      elapsed += const Duration(seconds: 18);
      await session.finish();
      expect(session.phase, WorkoutSessionPhase.saved);
      expect(session.history.value, hasLength(13));
      final receipt = session.history.value.first;
      expect(
        WorkoutRecordDetails.decode(receipt.details).activeTime,
        const Duration(minutes: 1),
      );
      expect(await repository.getWorkoutStreak(clock.now()), 4);
      expect(streakUpdates, 1);
      await session.finish();
      expect(await repository.getWorkoutHistory(), hasLength(13));
      await session.deleteHistory([receipt.id!]);
      expect(session.history.value, hasLength(12));
      expect(await repository.getWorkoutStreak(clock.now()), 3);
      expect(streakUpdates, 2);
    },
  );

  test(
    'local scope rejects other identities and closed environments',
    () async {
      final clock = DemoClock.forDate('2026-11-17');
      final repository = OfflineDemoRepository(clock: clock);
      final schedule = WorkoutScheduleController(
        accountId: DemoSeed.ownerId,
        dataSource: repository,
      );
      addTearDown(schedule.dispose);
      await schedule.initialize();
      expect(schedule.canEdit, isTrue);
      expect(schedule.workoutDays, {0, 2, 4});
      expect(await schedule.save({1, 6}), isTrue);
      expect(await repository.getMyWorkoutSchedule(), [1, 6]);
      final other = WorkoutSessionController(
        accountId: 'another-account',
        dataSource: repository,
        storage: DemoMemoryStorage(),
      );
      addTearDown(other.dispose);
      await other.initialize();
      expect(other.canStart, isFalse);
      expect(await other.fetchHistory(), isEmpty);
      final current = WorkoutSessionController(
        accountId: DemoSeed.ownerId,
        dataSource: repository,
        storage: DemoMemoryStorage(),
      );
      addTearDown(current.dispose);
      await current.initialize();
      expect(current.canStart, isTrue);
      repository.close();
      expect(current.canStart, isFalse);
      expect(schedule.canEdit, isFalse);
      await expectLater(repository.getWorkoutHistory(), throwsStateError);
      clock.dispose();
    },
  );

  test('environment isolates appearance keys, profile edits, and disposal', () async {
    final storage = MemoryScheduleStorage()
      ..values[AppearanceController.storageKey] = ThemeMode.light.name;
    final environment = await DemoEnvironment.create(
      appearanceStorage: storage,
    );
    expect(environment.appearance.mode, ThemeMode.dark);
    await environment.appearance.select(ThemeMode.system);
    expect(
      storage.values[AppearanceController.storageKey],
      ThemeMode.light.name,
    );
    expect(
      storage
          .values['${DemoAppearanceStorage.prefix}${AppearanceController.storageKey}'],
      ThemeMode.system.name,
    );
    final profile = environment.profile..workoutTime = 30;
    environment.updateProfile(profile);
    expect(environment.profile.workoutTime, 30);
    final foreign = DemoSeed.profile();
    foreign.email = 'real@example.test';
    expect(() => environment.updateProfile(foreign), throwsArgumentError);
    environment.dispose();
    expect(environment.repository.ownerId, isNull);
    await expectLater(
      environment.sessionStorage.get('draft'),
      throwsStateError,
    );
    final reopened = await DemoEnvironment.create(appearanceStorage: storage);
    expect(reopened.profile.workoutTime, 45);
    expect(await reopened.repository.getWorkoutHistory(), hasLength(12));
    expect(reopened.appearance.mode, ThemeMode.system);
    reopened.dispose();
  });
}

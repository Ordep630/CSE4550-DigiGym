import 'dart:async';

import 'package:digigym/demo/demo_clock.dart';
import 'package:digigym/demo/demo_environment.dart';
import 'package:digigym/demo/demo_seed.dart';
import 'package:digigym/demo/demo_storage.dart';
import 'package:digigym/models/workout_plan.dart';
import 'package:digigym/services/workout_start_preference.dart';
import 'package:digigym/theme/appearance_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'offline_demo_repository_test.dart' show completionDetails;
import 'support/memory_schedule_storage.dart';

void main() {
  test('reset retires all old data, rewinds the clock, and restores defaults', () async {
    var elapsed = Duration.zero;
    final storage = MemoryScheduleStorage();
    final environment = await DemoEnvironment.create(
      clock: DemoClock.forDate('2028-03-01', elapsed: () => elapsed),
      appearanceStorage: storage,
    );
    addTearDown(environment.dispose);
    final oldRepository = environment.repository;
    final oldDrafts = environment.sessionStorage;
    final oldPreferences = environment.preferenceStorage;
    final plan = WorkoutPlan.forUser(environment.profile);
    await oldRepository.completeWorkout(
      workoutName: plan.title,
      durationMinutes: plan.durationMinutes,
      details: completionDetails('before-reset', plan),
    );
    await oldRepository.updateMyWorkoutSchedule([1, 5]);
    environment.updateProfile(environment.profile..name = 'Edited Demo');
    await oldDrafts.set('draft', 'old draft');
    final preferences = WorkoutStartPreference(
      accountId: DemoSeed.ownerId,
      storage: oldPreferences,
    );
    await preferences.setConfirmationEnabled(false);
    await environment.appearance.select(ThemeMode.light);
    elapsed = const Duration(days: 4, hours: 3);

    await environment.reset();
    expect(environment.generation, 1);
    expect(environment.clock.now(), DateTime(2028, 3, 1, 12));
    expect(environment.profile.name, 'Demo User');
    expect(await environment.repository.getWorkoutHistory(), hasLength(12));
    expect(
      await environment.repository.getWorkoutStreak(environment.clock.now()),
      3,
    );
    expect(await environment.repository.getMyWorkoutSchedule(), [0, 2, 4]);
    expect(await environment.sessionStorage.get('draft'), isNull);
    expect(
      await WorkoutStartPreference(
        accountId: DemoSeed.ownerId,
        storage: environment.preferenceStorage,
      ).confirmationEnabled(),
      isTrue,
    );
    expect(environment.appearance.mode, ThemeMode.dark);
    expect(
      storage
          .values['${DemoAppearanceStorage.prefix}${AppearanceController.storageKey}'],
      'dark',
    );
    expect(oldRepository.ownerId, isNull);
    await expectLater(
      oldRepository.completeWorkout(
        workoutName: plan.title,
        durationMinutes: plan.durationMinutes,
        details: completionDetails('late-save', plan),
      ),
      throwsStateError,
    );
    await expectLater(oldDrafts.set('draft', 'late write'), throwsStateError);
    await expectLater(
      oldPreferences.set('preference', 'late write'),
      throwsStateError,
    );
    expect(await environment.repository.getWorkoutHistory(), hasLength(12));
    expect(environment.isCurrent(0), isFalse);
  });

  test('reset serializes appearance writes and ignores duplicate reset requests', () async {
    final storage = MemoryScheduleStorage()
      ..values[AppearanceController.storageKey] = 'light';
    final environment = await DemoEnvironment.create(
      appearanceStorage: storage,
    );
    addTearDown(environment.dispose);
    final gate = Completer<void>();
    storage.writeWait = gate.future;
    final oldWrite = environment.appearance.select(ThemeMode.light);
    final first = environment.reset();
    final second = environment.reset();
    expect(second, same(first));
    expect(environment.resetting, isTrue);
    expect(environment.appearance.mode, ThemeMode.dark);
    gate.complete();
    await Future.wait([first, second, oldWrite]);
    expect(environment.generation, 1);
    expect(environment.resetting, isFalse);
    expect(storage.values[AppearanceController.storageKey], 'light');
    expect(
      storage
          .values['${DemoAppearanceStorage.prefix}${AppearanceController.storageKey}'],
      'dark',
    );
    environment.dispose();
    final reopened = await DemoEnvironment.create(appearanceStorage: storage);
    expect(reopened.appearance.mode, ThemeMode.dark);
    expect(await reopened.repository.getWorkoutHistory(), hasLength(12));
    reopened.dispose();
  });
}

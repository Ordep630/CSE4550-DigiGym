import 'dart:async';

import 'package:digigym/models/user_profile.dart';
import 'package:digigym/screens/workouts_screen.dart';
import 'package:digigym/services/workout_schedule_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_digigym_api.dart';
import 'support/memory_schedule_storage.dart';
import 'support/mock_secure_storage.dart';

const _account = '123e4567-e89b-12d3-a456-426614174000';

UserProfile _user({String? accountId = _account}) => UserProfile(
  accountId: accountId,
  name: 'Fixture',
  email: 'fixture@example.test',
);

class _ScheduleApi extends FakeDigiGymApi {
  int reads = 0;
  int writes = 0;

  @override
  Future<List<int>?> getMyWorkoutSchedule() {
    reads++;
    return super.getMyWorkoutSchedule();
  }

  @override
  Future<List<int>> updateMyWorkoutSchedule(List<int> days) {
    writes++;
    return super.updateMyWorkoutSchedule(days);
  }
}

class _Schedule extends WorkoutScheduleController {
  int refreshes = 0;

  _Schedule(UserProfile user, _ScheduleApi api)
    : super(accountId: user.accountId, api: api);

  @override
  Future<void> reload() {
    refreshes++;
    return super.reload();
  }
}

Widget _host(UserProfile user, _ScheduleApi api, {_Schedule? schedule}) {
  final screen = WorkoutsScreen(
    user: user,
    api: api,
    schedule: schedule,
    customWorkoutStorage: MemoryScheduleStorage(),
    clock: () => DateTime(2026, 12, 3, 9),
  );
  return MaterialApp(
    theme: ThemeData(platform: TargetPlatform.android),
    // Reproduce Home's ancestor listener while the Workout child mounts.
    home: schedule == null
        ? screen
        : AnimatedBuilder(animation: schedule, builder: (_, _) => screen),
  );
}

void main() {
  setUp(mockSecureStorage);

  for (final missingIdentity in [true, false]) {
    testWidgets(
      'unavailable account mounts without notifying an ancestor during build: missingIdentity=$missingIdentity',
      (tester) async {
        final user = _user(accountId: missingIdentity ? null : _account);
        final api = _ScheduleApi()..restoredProfile = user;
        final schedule = _Schedule(user, api);
        addTearDown(schedule.dispose);
        await schedule.initialize();

        await tester.pumpWidget(_host(user, api, schedule: schedule));
        await tester.pumpAndSettle();

        expect(schedule.refreshes, 1);
        expect(schedule.loading, isFalse);
        expect(schedule.canEdit, isFalse);
        expect(schedule.error, contains('signed-in account identity'));
        expect(api.reads, 0);
        expect(api.writes, 0);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'authenticated mount refreshes once and rebuilds keep saved days',
    (tester) async {
      final user = _user();
      final api = _ScheduleApi()
        ..authenticated = true
        ..restoredProfile = user
        ..workoutSchedules[_account] = [1, 3];
      final schedule = _Schedule(user, api);
      addTearDown(schedule.dispose);
      await schedule.initialize();
      api.workoutSchedules[_account] = [0, 2, 4];

      await tester.pumpWidget(_host(user, api, schedule: schedule));
      await tester.pumpAndSettle();
      expect(schedule.workoutDays, {0, 2, 4});
      expect(schedule.canEdit, isTrue);
      expect(schedule.refreshes, 1);
      expect(api.reads, 2); // Initial cache plus one mount refresh.

      await tester.pumpWidget(_host(user, api, schedule: schedule));
      await tester.pumpAndSettle();
      expect(schedule.refreshes, 1);
      expect(api.reads, 2);
      expect(api.writes, 0);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('owned controller initialization does not add a second refresh', (
    tester,
  ) async {
    final user = _user();
    final api = _ScheduleApi()
      ..authenticated = true
      ..restoredProfile = user
      ..workoutSchedules[_account] = [1, 5];

    await tester.pumpWidget(_host(user, api));
    await tester.pumpAndSettle();
    await tester.pumpWidget(_host(user, api));
    await tester.pumpAndSettle();

    expect(api.reads, 1);
    expect(api.writes, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('mount coalesces with an in-flight shared schedule load', (
    tester,
  ) async {
    final gate = Completer<void>();
    final user = _user();
    final api = _ScheduleApi()
      ..authenticated = true
      ..restoredProfile = user
      ..scheduleReadWait = gate.future
      ..workoutSchedules[_account] = [2, 6];
    final schedule = _Schedule(user, api);
    addTearDown(schedule.dispose);
    final loading = schedule.initialize();

    await tester.pumpWidget(_host(user, api, schedule: schedule));
    expect(schedule.loading, isTrue);
    expect(api.reads, 1);
    gate.complete();
    await loading;
    await tester.pumpAndSettle();

    expect(schedule.workoutDays, {2, 6});
    expect(schedule.refreshes, 1);
    expect(api.reads, 1);
    expect(api.writes, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a changed account key cancels the deferred mount refresh', (
    tester,
  ) async {
    final user = _user(accountId: null);
    final api = _ScheduleApi()..restoredProfile = user;
    final schedule = _Schedule(user, api);
    addTearDown(schedule.dispose);
    await schedule.initialize();
    // Runs before the callback registered by the mounting Workout child.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      user.email = 'different-fixture@example.test';
    });

    await tester.pumpWidget(_host(user, api, schedule: schedule));
    await tester.pumpAndSettle();

    expect(schedule.refreshes, 0);
    expect(api.reads, 0);
    expect(api.writes, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a controller for another account is not refreshed', (
    tester,
  ) async {
    final owner = _user();
    final api = _ScheduleApi()
      ..authenticated = true
      ..restoredProfile = owner
      ..workoutSchedules[_account] = [1];
    final schedule = _Schedule(owner, api);
    addTearDown(schedule.dispose);
    await schedule.initialize();
    final other = _user(accountId: '123e4567-e89b-12d3-a456-426614174001');

    await tester.pumpWidget(_host(other, api, schedule: schedule));
    await tester.pumpAndSettle();

    expect(schedule.refreshes, 0);
    expect(api.reads, 1);
    expect(api.writes, 0);
    expect(api.workoutSchedules, {
      _account: [1],
    });
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'disposing an owned view during its load does not notify widgets',
    (tester) async {
      final gate = Completer<void>();
      final user = _user();
      final api = _ScheduleApi()
        ..authenticated = true
        ..restoredProfile = user
        ..scheduleReadWait = gate.future
        ..workoutSchedules[_account] = [3];

      await tester.pumpWidget(_host(user, api));
      expect(api.reads, 1);
      await tester.pumpWidget(const SizedBox());
      gate.complete();
      await tester.pumpAndSettle();

      expect(api.reads, 1);
      expect(api.writes, 0);
      expect(tester.takeException(), isNull);
    },
  );
}

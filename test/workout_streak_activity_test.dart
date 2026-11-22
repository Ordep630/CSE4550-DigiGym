import 'package:digigym/models/workout_streak_activity.dart';
import 'package:digigym_backend_client/digigym_backend_client.dart';
import 'package:flutter_test/flutter_test.dart';

const owner = '123e4567-e89b-12d3-a456-426614174000';
const other = '123e4567-e89b-12d3-a456-426614174001';
final now = DateTime(2026, 11, 22, 12);
CompletedWorkout row(
  int day, {
  WorkoutOutcome? outcome,
  bool? activity,
  bool? completion,
  String account = owner,
}) => CompletedWorkout(
  id: day,
  authUserId: UuidValue.fromString(account),
  workoutName: 'Saved workout',
  durationMinutes: 30,
  details: '[]',
  completedAt: DateTime(2026, 11, day, 8).toUtc(),
  outcome: outcome,
  completionPolicyVersion: outcome == null ? null : 1,
  activityEligible: activity,
  planCompletionEligible: completion,
);
WorkoutStreakActivity state(
  List<CompletedWorkout> rows,
  int day, {
  bool neutral = false,
}) => workoutStreakActivity(
  rows: rows,
  accountId: owner,
  date: DateTime(2026, 11, day),
  today: now,
  neutralToday: neutral,
);
void main() {
  test('observed three saved days distinguish two completion days from partial activity', () {
    final rows = [
      row(
        20,
        outcome: WorkoutOutcome.partiallyCompleted,
        activity: true,
        completion: false,
      ),
      row(21),
      row(22),
      row(22),
    ];
    expect(state(rows, 20), WorkoutStreakActivity.activityOnly);
    expect(state(rows, 21), WorkoutStreakActivity.completion);
    expect(state(rows, 22), WorkoutStreakActivity.completion);
  });
  test('detailed eligibility describes saved evidence without issuing streak credit', () {
    expect(
      state([
        row(
          21,
          outcome: WorkoutOutcome.completedAsPlanned,
          activity: true,
          completion: true,
        ),
      ], 21),
      WorkoutStreakActivity.completion,
    );
    expect(
      state([
        row(
          21,
          outcome: WorkoutOutcome.activityRecorded,
          activity: true,
          completion: false,
        ),
      ], 21),
      WorkoutStreakActivity.activityOnly,
    );
    for (final record in [
      row(21, activity: false),
      row(21, completion: false),
      row(
        21,
        outcome: WorkoutOutcome.endedWithoutActivity,
        activity: false,
        completion: false,
      ),
      row(
        21,
        outcome: WorkoutOutcome.endedWithoutActivity,
        activity: true,
        completion: true,
      ),
      row(
        21,
        outcome: WorkoutOutcome.completedAsPlanned,
        activity: false,
        completion: true,
      ),
      row(21, outcome: WorkoutOutcome.completedAsPlanned),
    ]) {
      expect(state([record], 21), WorkoutStreakActivity.noCredit);
    }
  });
  test(
    'rest and recovery today are neutral; the open day is never marked missed',
    () {
      expect(state([], 22, neutral: true), WorkoutStreakActivity.rest);
      expect(state([], 22), WorkoutStreakActivity.open);
      expect(state([], 23), WorkoutStreakActivity.open);
      // A current schedule edit cannot turn historical unknown days into misses
      // or rest days. Existing saved evidence also survives a schedule edit.
      expect(state([], 21, neutral: true), WorkoutStreakActivity.unknown);
      expect(
        state([row(22)], 22, neutral: true),
        WorkoutStreakActivity.completion,
      );
    },
  );
  test('ignore another account, unconfirmed IDs, future timestamps and local-only marks', () {
    final unconfirmed = row(22)..id = null;
    final future = row(22)
      ..completedAt = now.add(const Duration(hours: 1)).toUtc();
    expect(
      state([row(22, account: other), unconfirmed, future], 22),
      WorkoutStreakActivity.open,
    );
    expect(state([], 21), WorkoutStreakActivity.unknown);
  });
}

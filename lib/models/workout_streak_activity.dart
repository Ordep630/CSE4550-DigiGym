import 'package:digigym_backend_client/digigym_backend_client.dart';

import 'daily_overview.dart';
import 'workout_record_details.dart';

enum WorkoutStreakActivity {
  completion,
  activityOnly,
  noCredit,
  rest,
  open,
  unknown,
}

/// Presentation of saved evidence, never a second streak counter. Neither
/// finalization eligibility nor the current repeating schedule proves that a
/// historical day received streak credit from the legacy endpoint.
WorkoutStreakActivity workoutStreakActivity({
  required Iterable<CompletedWorkout> rows,
  required String accountId,
  required DateTime date,
  required DateTime today,
  bool neutralToday = false,
}) {
  final day = workoutLocalDate(date);
  final currentDay = workoutLocalDate(today);
  final saved = rows.where(
    (row) =>
        (row.id ?? 0) > 0 &&
        row.authUserId.toString() == accountId &&
        workoutLocalDate(row.completedAt) == day &&
        !row.completedAt.isAfter(today),
  );
  if (saved.any(
    (row) =>
        row.activityEligible != false &&
        row.outcome != WorkoutOutcome.endedWithoutActivity &&
        ((DailyOverviewData.isLegacyLog(row) &&
                row.planCompletionEligible != false) ||
            (row.completionPolicyVersion == 1 &&
                row.outcome == WorkoutOutcome.completedAsPlanned &&
                row.activityEligible == true &&
                row.planCompletionEligible == true)),
  )) {
    return WorkoutStreakActivity.completion;
  }
  if (saved.any(
    (row) =>
        row.activityEligible == true &&
        row.outcome != WorkoutOutcome.endedWithoutActivity,
  )) {
    return WorkoutStreakActivity.activityOnly;
  }
  if (saved.isNotEmpty) return WorkoutStreakActivity.noCredit;
  if (day == currentDay && neutralToday) return WorkoutStreakActivity.rest;
  if (!day.isBefore(currentDay)) return WorkoutStreakActivity.open;
  // No historical assignment snapshots are provided by the schedule API.
  // An absent row cannot reliably distinguish a rest day from a missed workout.
  return WorkoutStreakActivity.unknown;
}

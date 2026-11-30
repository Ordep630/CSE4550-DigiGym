import 'package:flutter/foundation.dart' show listEquals;
import 'package:digigym_backend_client/digigym_backend_client.dart';

import '../services/workout_scheduling.dart';
import 'workout_record_details.dart';
import 'workout_checklist.dart';
import 'workout_plan.dart';

enum OverviewHistoryStatus { loading, ready, unavailable }

/// A display state, never a saved completion or a workout percentage.
enum OverviewWorkoutDay { training, rest, recovery }

enum OverviewWorkoutStatus {
  loading,
  unavailable,
  none,
  logged,
  partial,
  completed,
  noQualifyingActivity,
  marked,
}

/// Read-only Home projection of persisted history and the shared diary total.
/// No timer, plan duration, schedule assignment, or streak implies completion.
class DailyOverviewData {
  final OverviewWorkoutStatus workout;
  final int? activeDays;
  final int? calories;
  final int target;
  final bool caloriesLoading;
  final OverviewHistoryStatus historyStatus;
  final double? partialPlanProgress;
  final bool confirmedLegacyLog;
  final WorkoutChecklistProgress? checklist;
  final OverviewWorkoutDay workoutDay;
  final bool recoveryCompletionEnabled;

  const DailyOverviewData._({
    required this.workout,
    required this.activeDays,
    required this.calories,
    required this.target,
    required this.caloriesLoading,
    required this.historyStatus,
    required this.partialPlanProgress,
    required this.confirmedLegacyLog,
    required this.checklist,
    required this.workoutDay,
    required this.recoveryCompletionEnabled,
  });

  factory DailyOverviewData.read({
    required String? accountId,
    required DateTime now,
    required Iterable<CompletedWorkout> history,
    required OverviewHistoryStatus historyStatus,
    required int? calories,
    required int target,
    bool caloriesLoading = false,
    WorkoutChecklistProgress? checklist,
    AssignedWorkoutDay? assignment,
    bool preferLocalSetProgress = false,
    bool allowRecoveryCompletion = false,
  }) {
    final status = accountId == null
        ? OverviewHistoryStatus.unavailable
        : historyStatus;
    var workout = status == OverviewHistoryStatus.loading
        ? OverviewWorkoutStatus.loading
        : OverviewWorkoutStatus.unavailable;
    int? activeDays;
    double? partialPlanProgress;
    var confirmedLegacyLog = false;
    final today = workoutLocalDate(now);
    final reliableAssignment =
        accountId != null &&
        assignment?.configured == true &&
        assignment!.date == today;
    final supportedChecklist =
        !reliableAssignment ||
        (assignment.isWorkout &&
            assignment.plan != null &&
            !assignment.plan!.isRecovery &&
            checklist?.planId == workoutChecklistPlanId(assignment.plan!));
    final local =
        supportedChecklist &&
            checklist?.appliesTo(
                  accountId,
                  now,
                  allowEmpty: preferLocalSetProgress && reliableAssignment,
                ) ==
                true
        ? checklist
        : null;
    var workoutDay = OverviewWorkoutDay.training;
    if (status == OverviewHistoryStatus.ready) {
      // Same Sunday–Saturday calendar boundaries as Your Week. Calendar
      // construction (rather than 24-hour arithmetic) also handles DST.
      final weekStart = WorkoutScheduling.weekDates(today).first;
      final active = <DateTime>{};
      final todayRows = <CompletedWorkout>[];
      for (final row in history) {
        if (row.authUserId.toString() != accountId || (row.id ?? 0) <= 0) {
          continue;
        }
        final day = workoutLocalDate(row.completedAt);
        if (day == today) todayRows.add(row);
        final hasActivity =
            row.outcome != WorkoutOutcome.endedWithoutActivity &&
            row.activityEligible != false;
        if (hasActivity && !day.isBefore(weekStart) && !day.isAfter(today)) {
          active.add(day);
        }
      }
      activeDays = active.length;
      final savedActivity = todayRows.any(
        (row) =>
            row.outcome != WorkoutOutcome.endedWithoutActivity &&
            row.activityEligible != false,
      );
      if (!savedActivity && reliableAssignment) {
        if (!assignment.isWorkout) {
          workoutDay = OverviewWorkoutDay.rest;
        } else if (assignment.plan?.isRecovery == true) {
          workoutDay = OverviewWorkoutDay.recovery;
        }
      }
      if (todayRows.any(
        (r) =>
            r.outcome == WorkoutOutcome.completedAsPlanned &&
            r.planCompletionEligible != false &&
            r.activityEligible != false,
      )) {
        workout = OverviewWorkoutStatus.completed;
      } else if (todayRows.any(isLegacyLog)) {
        // A confirmed legacy save fills the daily logging indicator. It does
        // not assert set adherence or independently verified physical activity.
        workout = OverviewWorkoutStatus.logged;
        confirmedLegacyLog = true;
      } else if (todayRows.any(
        (r) => r.outcome == WorkoutOutcome.partiallyCompleted,
      )) {
        workout = OverviewWorkoutStatus.partial;
        // Report one saved session's original prescription, never add fractions
        // from different plans. The newest partial session is the relevant one.
        final partials =
            todayRows
                .where((r) => r.outcome == WorkoutOutcome.partiallyCompleted)
                .toList()
              ..sort((a, b) {
                final date = b.completedAt.compareTo(a.completedAt);
                return date != 0 ? date : b.id!.compareTo(a.id!);
              });
        partialPlanProgress = _savedPartialProgress(partials.first);
      } else if (todayRows.any(
        (r) => r.outcome != WorkoutOutcome.endedWithoutActivity,
      )) {
        // Unstructured/ambiguous detailed history has no usable plan ratio.
        workout = OverviewWorkoutStatus.logged;
      } else {
        workout = todayRows.isEmpty
            ? OverviewWorkoutStatus.none
            : OverviewWorkoutStatus.noQualifyingActivity;
      }
    }
    if (allowRecoveryCompletion &&
        reliableAssignment &&
        assignment.plan?.isRecovery == true) {
      final receipt = recoveryReceipt(
        accountId: accountId,
        plan: assignment.plan,
        date: today,
        history: history,
      );
      workoutDay = OverviewWorkoutDay.recovery;
      confirmedLegacyLog = receipt != null;
      partialPlanProgress = null;
      if (receipt != null) {
        workout = OverviewWorkoutStatus.completed;
      } else if (status == OverviewHistoryStatus.ready) {
        // Other saved activity still counts in history/consistency, but cannot
        // complete this recovery prescription merely by sharing its date.
        workout = OverviewWorkoutStatus.none;
      }
    }
    // Never add local marks to a saved percentage or to a different plan.
    // The iOS set-progress view can show current marks (including zero) while
    // saved partial sessions stay unchanged in History. Recorded completion wins.
    // A local checklist remains usable when history is unavailable, without
    // contributing a saved date to weekly or monthly activity.
    if (local != null &&
        !confirmedLegacyLog &&
        workout != OverviewWorkoutStatus.completed &&
        (preferLocalSetProgress || partialPlanProgress == null)) {
      workout = OverviewWorkoutStatus.marked;
    }
    return DailyOverviewData._(
      workout: workout,
      activeDays: activeDays,
      calories: calories != null && calories >= 0 ? calories : null,
      target: target,
      caloriesLoading: caloriesLoading,
      historyStatus: status,
      partialPlanProgress: partialPlanProgress,
      confirmedLegacyLog: confirmedLegacyLog,
      checklist: local,
      workoutDay: workoutDay,
      recoveryCompletionEnabled: allowRecoveryCompletion,
    );
  }

  /// The existing explicit recovery save is identified by owner, local day,
  /// routine, and its frozen prescription. Checklist size never implies credit.
  static CompletedWorkout? recoveryReceipt({
    required String? accountId,
    required WorkoutPlan? plan,
    required DateTime date,
    required Iterable<CompletedWorkout> history,
  }) {
    if (accountId == null ||
        plan == null ||
        !plan.isRecovery ||
        plan.customPlanId != null) {
      return null;
    }
    final day = workoutLocalDate(date);
    for (final row in history) {
      if ((row.id ?? 0) <= 0 ||
          row.authUserId.toString() != accountId ||
          workoutLocalDate(row.completedAt) != day ||
          row.workoutName != plan.title ||
          !isLegacyLog(row)) {
        continue;
      }
      final saved = WorkoutRecordDetails.decode(row.details);
      if (saved.sessionId != null &&
          saved.plannedSeconds == plan.estimatedSeconds &&
          listEquals(saved.exercises, WorkoutRecordDetails.snapshot(plan))) {
        return row;
      }
    }
    return null;
  }

  static bool isLegacyLog(CompletedWorkout row) =>
      row.outcome == null &&
      row.clientSessionId == null &&
      row.completionPolicyVersion == null &&
      row.recordedCompletion == null &&
      row.activityEligible != false;

  /// Policy 1 stores normalized original-prescription credit. Strength slots
  /// and timed/cardio targets can contribute differently, so do not substitute
  /// fulfilled-unit counts or elapsed time for the server's saved fraction.
  /// Unstructured sessions can have counts while their overall ratio is unknown.
  static double? _savedPartialProgress(CompletedWorkout row) {
    final progress = row.recordedCompletion;
    final prescribed = row.prescribedWorkUnits;
    final completed = row.completedPrescribedWorkUnits;
    if (row.completionPolicyVersion != 1 ||
        row.clientSessionId == null ||
        row.activityEligible != true ||
        row.planCompletionEligible == true ||
        progress == null ||
        !progress.isFinite ||
        progress < 0 ||
        progress >= 1 ||
        prescribed == null ||
        prescribed <= 0 ||
        completed == null ||
        completed < 0 ||
        completed >= prescribed ||
        progress + 1e-9 < completed / prescribed) {
      return null;
    }
    return progress;
  }

  double? get workoutProgress => switch (workout) {
    OverviewWorkoutStatus.loading || OverviewWorkoutStatus.unavailable => null,
    OverviewWorkoutStatus.completed => 1,
    OverviewWorkoutStatus.partial => partialPlanProgress ?? 0,
    OverviewWorkoutStatus.logged => confirmedLegacyLog ? 1 : 0,
    OverviewWorkoutStatus.marked => checklist!.fraction,
    _ => 0,
  };

  // Rest retains its neutral schedule ring. Native Duo recovery alone uses
  // confirmed completion; legacy/Android presentation remains unchanged.
  double? get workoutIndicatorProgress => switch (workoutDay) {
    OverviewWorkoutDay.rest => 1,
    OverviewWorkoutDay.recovery =>
      recoveryCompletionEnabled
          ? (workout == OverviewWorkoutStatus.completed && confirmedLegacyLog
                ? 1
                : 0)
          : 1,
    OverviewWorkoutDay.training => workoutProgress,
  };

  double? get calorieProgress => calories == null || target <= 0
      ? null
      : (calories! / target).clamp(0.0, 1.0);

  // No explicit weekly adherence target exists. This is activity out of seven
  // calendar days, not completion of the current (possibly edited) schedule.
  double? get consistencyProgress =>
      activeDays == null ? null : activeDays! / 7;

  String get workoutLabel => switch (workout) {
    OverviewWorkoutStatus.loading => 'Loading history…',
    OverviewWorkoutStatus.unavailable => 'History unavailable',
    OverviewWorkoutStatus.none => 'No workout logged',
    OverviewWorkoutStatus.logged => 'Workout logged',
    OverviewWorkoutStatus.marked => checklist!.label,
    OverviewWorkoutStatus.partial =>
      partialPlanProgress == null
          ? 'Partial workout recorded'
          : '${(partialPlanProgress! * 100).clamp(0.0, 99.9).toStringAsFixed(1).replaceFirst(RegExp(r'\.0$'), '')}% of plan recorded',
    OverviewWorkoutStatus.completed => 'Workout completed',
    OverviewWorkoutStatus.noQualifyingActivity => 'No qualifying work recorded',
  };

  String get consistencyLabel => activeDays == null
      ? historyStatus == OverviewHistoryStatus.loading
            ? 'Loading history…'
            : 'History unavailable'
      : '$activeDays active ${activeDays == 1 ? 'day' : 'days'} this week';
}

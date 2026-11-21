import 'package:serverpod/serverpod.dart';
import 'package:serverpod_auth_idp_server/core.dart';

import '../generated/protocol.dart';
import 'workout_finalization_service.dart';

class WorkoutHistoryEndpoint extends Endpoint {
  @override
  bool get requireLogin => true;

  /// Workout 2.0: immutable atomic finalization, with eligibility only. No
  /// streak/XP rewards are issued here or inferred from legacy streak counts.
  Future<WorkoutFinalizationReceipt> finalizeWorkout(
    Session session,
    WorkoutFinalizationRequest request,
  ) => WorkoutFinalizationService.finalize(session, request);

  Future<WorkoutFinalizationReceipt?> getFinalizationReceipt(
    Session session,
    UuidValue clientSessionId,
  ) => WorkoutFinalizationService.receipt(session, clientSessionId);

  Future<WorkoutActivityDetails?> getWorkoutActivity(
    Session session,
    int historyId,
  ) => WorkoutFinalizationService.details(session, historyId);

  Future<CompletedWorkout> completeWorkout(
    Session session,
    String workoutName,
    int durationMinutes,
    String details,
  ) async {
    final authUserId = session.authenticated?.authUserId;

    if (authUserId == null) {
      throw StateError('User is not authenticated.');
    }

    if (workoutName.trim().isEmpty) {
      throw ArgumentError.value(workoutName, 'workoutName');
    }

    if (durationMinutes < 0) {
      throw ArgumentError.value(durationMinutes, 'durationMinutes');
    }

    return CompletedWorkout.db.insertRow(
      session,
      CompletedWorkout(
        authUserId: authUserId,
        workoutName: workoutName.trim(),
        durationMinutes: durationMinutes,
        details: details,
        completedAt: DateTime.now().toUtc(),
      ),
    );
  }

  Future<List<CompletedWorkout>> getMyWorkoutHistory(
    Session session,
  ) async {
    final authUserId = session.authenticated?.authUserId;

    if (authUserId == null) {
      throw StateError('User is not authenticated.');
    }

    return CompletedWorkout.db.find(
      session,
      where: (t) => t.authUserId.equals(authUserId),
      orderBy: (t) => t.completedAt.desc(),
    );
  }

  Future<int> deleteMyWorkoutHistory(
    Session session,
    List<int> workoutIds,
  ) async {
    final authUserId = session.authenticated?.authUserId;

    if (authUserId == null) {
      throw StateError('User is not authenticated.');
    }

    if (workoutIds.isEmpty) return 0;
    final deleted = await CompletedWorkout.db.deleteWhere(
      session,
      where: (t) =>
          t.id.inSet(workoutIds.toSet()) & t.authUserId.equals(authUserId),
    );
    return deleted.length;
  }
}

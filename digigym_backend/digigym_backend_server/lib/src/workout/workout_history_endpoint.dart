import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:serverpod/serverpod.dart';
import 'package:serverpod_auth_idp_server/core.dart';
import 'package:serverpod_auth_core_server/serverpod_auth_core_server.dart';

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

    String? identity;
    try {
      identity = (jsonDecode(details) as Map)['sessionId'] as String?;
    } catch (_) {}
    if (identity == null || identity.isEmpty) {
      // Preserve older unstructured callers; current app submissions carry IDs.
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
    final operation = UuidValue.fromString(
      const Uuid().v5(
        Namespace.url.value,
        'digigym:legacy-workout:$authUserId:$identity',
      ),
    );
    final digest = sha256
        .convert(
          utf8.encode(
            jsonEncode([
              workoutName.trim(),
              durationMinutes,
              jsonDecode(details),
            ]),
          ),
        )
        .toString();
    return session.db.transaction((transaction) async {
      await AuthUser.db.findById(
        session,
        authUserId,
        transaction: transaction,
        lockMode: LockMode.forUpdate,
      );
      final prior = await AccountMutation.db.findFirstRow(
        session,
        where: (t) =>
            t.authUserId.equals(authUserId) & t.operationId.equals(operation),
        transaction: transaction,
      );
      if (prior != null) {
        if (prior.namespace != 'workout-completion' || prior.digest != digest) {
          throw StateError(
            'Workout session conflicts with a saved completion.',
          );
        }
        final receipt = await CompletedWorkout.db.findById(
          session,
          prior.revision,
          transaction: transaction,
        );
        if (receipt == null || receipt.authUserId != authUserId) {
          throw StateError('Completion was removed; it cannot be replayed.');
        }
        return receipt;
      }
      // Recognize matching records created before receipt-based idempotency.
      final rows = await CompletedWorkout.db.find(
        session,
        where: (t) => t.authUserId.equals(authUserId),
        transaction: transaction,
      );
      CompletedWorkout? receipt;
      for (final row in rows) {
        try {
          if ((jsonDecode(row.details) as Map)['sessionId'] == identity) {
            final oldDigest = sha256
                .convert(
                  utf8.encode(
                    jsonEncode([
                      row.workoutName,
                      row.durationMinutes,
                      jsonDecode(row.details),
                    ]),
                  ),
                )
                .toString();
            if (oldDigest != digest) {
              throw const FormatException('Conflicting completion snapshot');
            }
            receipt = row;
            break;
          }
        } on FormatException catch (e) {
          if (e.message == 'Conflicting completion snapshot') rethrow;
        } catch (_) {}
      }
      receipt ??= await CompletedWorkout.db.insertRow(
        session,
        CompletedWorkout(
          authUserId: authUserId,
          workoutName: workoutName.trim(),
          durationMinutes: durationMinutes,
          details: details,
          completedAt: DateTime.now().toUtc(),
        ),
        transaction: transaction,
      );
      await AccountMutation.db.insertRow(
        session,
        AccountMutation(
          authUserId: authUserId,
          namespace: 'workout-completion',
          operationId: operation,
          expectedRevision: 0,
          digest: digest,
          revision: receipt.id!,
        ),
        transaction: transaction,
      );
      return receipt;
    });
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

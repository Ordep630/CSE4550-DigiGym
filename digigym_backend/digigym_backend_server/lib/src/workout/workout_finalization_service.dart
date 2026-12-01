import 'dart:convert';

import 'package:serverpod/serverpod.dart';
import 'package:serverpod_auth_idp_server/core.dart';

import '../generated/protocol.dart';
import 'workout_finalization_rules.dart';

/// The only writer of Workout 2.0 eligibility. Legacy streak writes never
/// create or change these records; Stage 1A does not issue any rewards.
abstract final class WorkoutFinalizationService {
  static UuidValue owner(Session session) {
    final id = session.authenticated?.authUserId;
    if (id == null) throw StateError('Sign in to finalize a workout.');
    return id;
  }

  static Future<WorkoutFinalizationReceipt> finalize(
    Session session,
    WorkoutFinalizationRequest request,
  ) async {
    final user = owner(session);
    final digest = WorkoutFinalizationRules.digest(request);
    return session.db.transaction((transaction) async {
      // READ COMMITTED + this existing-row lock serializes even the first
      // request for an owner. Unique DB indexes independently protect identity.
      final account = await AuthUser.db.findById(
        session,
        user,
        transaction: transaction,
        lockMode: LockMode.forUpdate,
      );
      if (account == null) throw StateError('Account no longer exists.');
      final prior = await WorkoutFinalizationKey.db.findFirstRow(
        session,
        where: (t) =>
            t.authUserId.equals(user) &
            t.clientSessionId.equals(request.clientSessionId),
        transaction: transaction,
      );
      if (prior != null) {
        if (prior.requestDigest != digest) {
          throw WorkoutFinalizationException(
            code: 'conflict',
            message:
                'This session was already finalized with different activity.',
          );
        }
        return prior.receipt;
      }
      final assessment = WorkoutFinalizationRules.assess(request);
      final finalizedAt = DateTime.now().toUtc();
      final exercises = [...request.exercises]
        ..sort((a, b) => a.exerciseOrder.compareTo(b.exerciseOrder));
      final history = await CompletedWorkout.db.insertRow(
        session,
        CompletedWorkout(
          authUserId: user,
          workoutName: request.workoutName.trim(),
          durationMinutes: ((request.plannedSeconds ?? 0) / 60).ceil(),
          // Retain the exact v1 reader shape, but never put a full plan estimate
          // in the legacy "burned" aggregate for a newly finalized session.
          details: jsonEncode({
            'version': 1,
            'sessionId': request.clientSessionId.toString(),
            'activeMilliseconds': request.activeMilliseconds,
            'plannedSeconds': request.plannedSeconds,
            'caloriesBurned': null,
            'exercises': [
              for (final e in exercises)
                {
                  'name': e.name,
                  'sets': _prescription(e),
                  'description': null,
                },
            ],
          }),
          completedAt: request.endedAt.toUtc(),
          clientSessionId: request.clientSessionId,
          activeMilliseconds: request.activeMilliseconds,
          plannedSeconds: request.plannedSeconds,
          outcome: assessment.outcome,
          completionPolicyVersion: WorkoutFinalizationRules.policyVersion,
          planProvenance: 'clientSubmitted',
          startedAt: request.startedAt.toUtc(),
          endedAt: request.endedAt.toUtc(),
          completionLocalDay: request.completionLocalDay,
          completionUtcOffsetMinutes: request.completionUtcOffsetMinutes,
          prescribedWorkUnits: assessment.prescribed,
          completedPrescribedWorkUnits: assessment.completed,
          recordedCompletion: assessment.progress,
          activityEligible: assessment.activityEligible,
          planCompletionEligible: assessment.planCompletionEligible,
          planCalorieEstimate: request.planCalorieEstimate,
          estimateMethod: request.planCalorieEstimate == null
              ? null
              : 'clientPlanEstimateUnverified',
        ),
        transaction: transaction,
      );
      final exerciseIds = <UuidValue, int>{};
      for (final e in exercises) {
        final row = await WorkoutExerciseRecord.db.insertRow(
          session,
          WorkoutExerciseRecord(
            workoutId: history.id!,
            clientExerciseId: e.clientExerciseId,
            exerciseKey: e.exerciseKey,
            name: e.name,
            exerciseOrder: e.exerciseOrder,
            kind: e.kind,
            originalPrescription: e.originalPrescription,
            plannedSetCount: e.plannedSetCount,
            targetRepetitions: e.targetRepetitions,
            targetDurationSeconds: e.targetDurationSeconds,
            targetDistanceMeters: e.targetDistanceMeters,
            restSeconds: e.restSeconds,
            loadKind: e.loadKind,
            equipment: e.equipment,
          ),
          transaction: transaction,
        );
        exerciseIds[e.clientExerciseId] = row.id!;
      }
      for (final s in request.sets) {
        await WorkoutSetRecord.db.insertRow(
          session,
          WorkoutSetRecord(
            workoutId: history.id!,
            exerciseId: exerciseIds[s.clientExerciseId]!,
            clientSetId: s.clientSetId,
            setOrder: s.setOrder,
            setType: s.setType,
            prescribedSlot: s.prescribedSlot,
            repetitions: s.repetitions,
            durationSeconds: s.durationSeconds,
            distanceMeters: s.distanceMeters,
            weight: s.weight,
            weightUnit: s.weightUnit,
            completedAt: s.completedAt.toUtc(),
            notes: s.notes,
            effort: s.effort,
          ),
          transaction: transaction,
        );
      }
      final receipt = WorkoutFinalizationReceipt(
        clientSessionId: request.clientSessionId,
        historyId: history.id!,
        finalizedAt: finalizedAt,
        outcome: assessment.outcome,
        completionPolicyVersion: WorkoutFinalizationRules.policyVersion,
        prescribedWorkUnits: assessment.prescribed,
        completedPrescribedWorkUnits: assessment.completed,
        recordedCompletion: assessment.progress,
        activityEligible: assessment.activityEligible,
        planCompletionEligible: assessment.planCompletionEligible,
      );
      await WorkoutFinalizationKey.db.insertRow(
        session,
        WorkoutFinalizationKey(
          authUserId: user,
          clientSessionId: request.clientSessionId,
          requestDigest: digest,
          receipt: receipt,
        ),
        transaction: transaction,
      );
      return receipt;
    });
  }

  static String? _prescription(WorkoutExercisePlan e) {
    final count = e.plannedSetCount;
    if (count == null) return null;
    if (e.targetRepetitions != null) return '$count x ${e.targetRepetitions}';
    final targets = [
      if (e.targetDurationSeconds != null) '${e.targetDurationSeconds} seconds',
      if (e.targetDistanceMeters != null) '${e.targetDistanceMeters} metres',
    ];
    return '$count x ${targets.isEmpty ? 'work set' : targets.join(' / ')}';
  }

  static Future<WorkoutFinalizationReceipt?> receipt(
    Session session,
    UuidValue clientSessionId,
  ) async {
    final user = owner(session);
    final row = await WorkoutFinalizationKey.db.findFirstRow(
      session,
      where: (t) =>
          t.authUserId.equals(user) & t.clientSessionId.equals(clientSessionId),
    );
    return row?.receipt;
  }

  static Future<WorkoutActivityDetails?> details(
    Session session,
    int historyId,
  ) async {
    final user = owner(session);
    final history = await CompletedWorkout.db.findFirstRow(
      session,
      where: (t) => t.id.equals(historyId) & t.authUserId.equals(user),
    );
    if (history == null) return null;
    return WorkoutActivityDetails(
      workout: history,
      exercises: await WorkoutExerciseRecord.db.find(
        session,
        where: (t) => t.workoutId.equals(historyId),
        orderBy: (t) => t.exerciseOrder,
      ),
      sets: await WorkoutSetRecord.db.find(
        session,
        where: (t) => t.workoutId.equals(historyId),
        orderBy: (t) => t.setOrder,
      ),
    );
  }
}

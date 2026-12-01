import 'dart:convert';

import 'package:digigym_backend_server/src/generated/protocol.dart';
import 'package:serverpod_auth_core_server/serverpod_auth_core_server.dart';
import 'package:test/test.dart';

import '../support/disposable_workout_server.dart';
import '../support/workout_requests.dart';
import 'test_tools/serverpod_test_tools.dart';

void main() {
  final isolated = DisposableWorkoutServer();
  withServerpod(
    'Workout 2.0 finalization',
    (builder, endpoints) {
      Future<TestSessionBuilder> account() async {
        final session = builder.build();
        addTearDown(session.close);
        final row = await AuthUser.db.insertRow(
          session,
          AuthUser(scopeNames: {}),
        );
        return builder.copyWith(
          authentication: AuthenticationOverride.authenticationInfo(
            row.id!.toString(),
            {},
          ),
        );
      }

      test('all new entry points require authentication', () async {
        final r = strengthRequest();
        for (final call in <Future<dynamic> Function()>[
          () => endpoints.workoutHistory.finalizeWorkout(builder, r),
          () => endpoints.workoutHistory.getFinalizationReceipt(
            builder,
            r.clientSessionId,
          ),
          () => endpoints.workoutHistory.getWorkoutActivity(builder, 1),
        ]) {
          await expectLater(
            call(),
            throwsA(isA<ServerpodUnauthenticatedException>()),
          );
        }
      });
      test(
        'full strength persists typed data and a v1-compatible summary',
        () async {
          final owner = await account();
          final r = strengthRequest();
          final receipt = await endpoints.workoutHistory.finalizeWorkout(
            owner,
            r,
          );
          expect(receipt.outcome, WorkoutOutcome.completedAsPlanned);
          expect(receipt.recordedCompletion, 1);
          expect(receipt.planCompletionEligible, isTrue);
          final activity = (await endpoints.workoutHistory.getWorkoutActivity(
            owner,
            receipt.historyId,
          ))!;
          expect(
            activity.exercises.single.exerciseKey,
            r.exercises.single.exerciseKey,
          );
          expect(activity.exercises.single.plannedSetCount, 3);
          expect(activity.sets.length, 3);
          expect(activity.sets.first.weight, 40);
          expect(activity.sets.first.weightUnit, WorkoutWeightUnit.kg);
          expect(
            activity.workout.authUserId.toString(),
            owner.build().authenticated!.userIdentifier,
          );
          expect(activity.workout.planProvenance, 'clientSubmitted');
          expect(activity.workout.activeMilliseconds, r.activeMilliseconds);
          expect(activity.workout.planCalorieEstimate, 250);
          expect(
            activity.workout.estimateMethod,
            'clientPlanEstimateUnverified',
          );
          final summary = jsonDecode(activity.workout.details) as Map;
          expect(summary['version'], 1);
          expect(summary['caloriesBurned'], isNull);
          expect((summary['exercises'] as List).single['sets'], '3 x 10');
          expect(activity.workout.completedAt, r.endedAt);
          final read = await endpoints.workoutHistory.getFinalizationReceipt(
            owner,
            r.clientSessionId,
          );
          expect(read!.toJson(), receipt.toJson());
        },
      );
      test(
        'owner isolation applies to details, receipts, and session uniqueness',
        () async {
          final owner = await account(), other = await account();
          final r = strengthRequest();
          final a = await endpoints.workoutHistory.finalizeWorkout(owner, r);
          expect(
            await endpoints.workoutHistory.getWorkoutActivity(
              other,
              a.historyId,
            ),
            isNull,
          );
          expect(
            await endpoints.workoutHistory.getFinalizationReceipt(
              other,
              r.clientSessionId,
            ),
            isNull,
          );
          expect(
            await endpoints.workoutHistory.deleteMyWorkoutHistory(other, [
              a.historyId,
            ]),
            0,
          );
          final b = await endpoints.workoutHistory.finalizeWorkout(other, r);
          expect(b.historyId, isNot(a.historyId));
        },
      );
      test(
        'identical and concurrent retries return one stable receipt',
        () async {
          final owner = await account();
          final r = strengthRequest();
          final results = await Future.wait(
            List.generate(
              6,
              (_) => endpoints.workoutHistory.finalizeWorkout(owner, r),
            ),
          );
          expect(results.map((e) => e.historyId).toSet().length, 1);
          for (final result in results) {
            expect(result.toJson(), results.first.toJson());
          }
          final history = await endpoints.workoutHistory.getMyWorkoutHistory(
            owner,
          );
          expect(history.length, 1);
          final details = (await endpoints.workoutHistory.getWorkoutActivity(
            owner,
            history.single.id!,
          ))!;
          expect(details.exercises.length, 1);
          expect(details.sets.length, 3);
          final canonicalRetry = r.copyWith(sets: r.sets.reversed.toList());
          expect(
            (await endpoints.workoutHistory.finalizeWorkout(
              owner,
              canonicalRetry,
            )).toJson(),
            results.first.toJson(),
          );
        },
      );
      test(
        'concurrent conflicting payloads choose one immutable winner',
        () async {
          final owner = await account();
          final r = strengthRequest();
          Future<Object> submit(WorkoutFinalizationRequest request) async {
            try {
              return await endpoints.workoutHistory.finalizeWorkout(
                owner,
                request,
              );
            } on WorkoutFinalizationException catch (e) {
              return e;
            }
          }

          final results = await Future.wait([
            submit(r),
            submit(r.copyWith(workoutName: 'Conflicting name')),
          ]);
          expect(results.whereType<WorkoutFinalizationReceipt>().length, 1);
          expect(
            results.whereType<WorkoutFinalizationException>().single.code,
            'conflict',
          );
          expect(
            (await endpoints.workoutHistory.getMyWorkoutHistory(owner)).length,
            1,
          );
        },
      );
      test(
        'warmups and extras are persisted but cannot inflate original progress',
        () async {
          final owner = await account();
          final r = strengthRequest(planned: 3, completed: 1);
          final request = r.copyWith(
            sets: [
              ...r.sets,
              r.sets.single.copyWith(
                clientSetId: workoutUuid(),
                setOrder: 1,
                prescribedSlot: null,
                setType: WorkoutSetType.warmUp,
                notes: 'Warm-up',
                effort: 3,
              ),
              r.sets.single.copyWith(
                clientSetId: workoutUuid(),
                setOrder: 2,
                prescribedSlot: null,
              ),
            ],
          );
          final receipt = await endpoints.workoutHistory.finalizeWorkout(
            owner,
            request,
          );
          expect(receipt.recordedCompletion, closeTo(1 / 3, .000001));
          expect(receipt.completedPrescribedWorkUnits, 1);
          expect(receipt.planCompletionEligible, isFalse);
          final details = (await endpoints.workoutHistory.getWorkoutActivity(
            owner,
            receipt.historyId,
          ))!;
          expect(details.sets.length, 3);
          expect(details.sets[1].notes, 'Warm-up');
          expect(details.sets[1].effort, 3);
        },
      );
      test(
        'conflicting finalization cannot overwrite a terminal session',
        () async {
          final owner = await account();
          final r = strengthRequest();
          final saved = await endpoints.workoutHistory.finalizeWorkout(
            owner,
            r,
          );
          for (final changed in [
            r.copyWith(workoutName: 'Different'),
            r.copyWith(sets: []),
            r.copyWith(planCalorieEstimate: 251),
          ]) {
            await expectLater(
              endpoints.workoutHistory.finalizeWorkout(owner, changed),
              throwsA(
                isA<WorkoutFinalizationException>().having(
                  (e) => e.code,
                  'code',
                  'conflict',
                ),
              ),
            );
          }
          expect(
            (await endpoints.workoutHistory.getFinalizationReceipt(
              owner,
              r.clientSessionId,
            ))!.toJson(),
            saved.toJson(),
          );
        },
      );
      test(
        'partial, empty, timed and unstructured outcomes are honest',
        () async {
          final owner = await account();
          final partial = await endpoints.workoutHistory.finalizeWorkout(
            owner,
            strengthRequest(planned: 12, completed: 8),
          );
          expect(partial.recordedCompletion, closeTo(2 / 3, .000001));
          expect(partial.planCompletionEligible, isFalse);
          final empty = await endpoints.workoutHistory.finalizeWorkout(
            owner,
            strengthRequest(completed: 0),
          );
          expect(empty.outcome, WorkoutOutcome.endedWithoutActivity);
          expect(empty.activityEligible, isFalse);
          final timed = await endpoints.workoutHistory.finalizeWorkout(
            owner,
            timedRequest(seconds: 180),
          );
          expect(timed.recordedCompletion, .6);
          final cardio = await endpoints.workoutHistory.finalizeWorkout(
            owner,
            timedRequest(distance: true),
          );
          expect(cardio.outcome, WorkoutOutcome.completedAsPlanned);
          final r = strengthRequest(planned: 1, completed: 1);
          final free = await endpoints.workoutHistory.finalizeWorkout(
            owner,
            r.copyWith(
              exercises: [
                r.exercises.single.copyWith(
                  plannedSetCount: null,
                  targetRepetitions: null,
                ),
              ],
              sets: [r.sets.single.copyWith(prescribedSlot: null)],
            ),
          );
          expect(free.outcome, WorkoutOutcome.activityRecorded);
          expect(free.recordedCompletion, isNull);
        },
      );
      test(
        'duplicate IDs/slots and invalid numbers fail without partial data',
        () async {
          final owner = await account();
          final r = strengthRequest(planned: 1, completed: 1);
          for (final bad in [
            r.copyWith(
              sets: [
                ...r.sets,
                r.sets.single.copyWith(setOrder: 1, prescribedSlot: null),
              ],
            ),
            r.copyWith(
              sets: [
                ...r.sets,
                r.sets.single.copyWith(clientSetId: workoutUuid(), setOrder: 1),
              ],
            ),
            r.copyWith(sets: [r.sets.single.copyWith(weight: -2)]),
            r.copyWith(
              sets: [r.sets.single.copyWith(clientExerciseId: workoutUuid())],
            ),
          ]) {
            await expectLater(
              endpoints.workoutHistory.finalizeWorkout(owner, bad),
              throwsA(isA<WorkoutFinalizationException>()),
            );
          }
          expect(
            await endpoints.workoutHistory.getMyWorkoutHistory(owner),
            isEmpty,
          );
          expect(
            await endpoints.workoutHistory.getFinalizationReceipt(
              owner,
              r.clientSessionId,
            ),
            isNull,
          );
        },
      );
      test(
        'mid-transaction database failure rolls back parent, children and receipt',
        () async {
          final owner = await account();
          final session = owner.build();
          addTearDown(session.close);
          await session.db.unsafeExecute(
            '''CREATE FUNCTION workout_test_reject_set() RETURNS trigger LANGUAGE plpgsql AS \$\$ BEGIN IF NEW.notes = 'rollback-fixture' THEN RAISE EXCEPTION 'synthetic failure'; END IF; RETURN NEW; END \$\$''',
          );
          await session.db.unsafeExecute(
            '''CREATE TRIGGER workout_test_reject_set BEFORE INSERT ON workout_set_record FOR EACH ROW EXECUTE FUNCTION workout_test_reject_set()''',
          );
          addTearDown(() async {
            await session.db.unsafeExecute(
              'DROP TRIGGER workout_test_reject_set ON workout_set_record',
            );
            await session.db.unsafeExecute(
              'DROP FUNCTION workout_test_reject_set()',
            );
          });
          final r = strengthRequest();
          final failing = r.copyWith(
            sets: [
              r.sets.first,
              r.sets[1].copyWith(notes: 'rollback-fixture'),
              r.sets.last,
            ],
          );
          await expectLater(
            endpoints.workoutHistory.finalizeWorkout(owner, failing),
            throwsA(anything),
          );
          expect(
            await endpoints.workoutHistory.getMyWorkoutHistory(owner),
            isEmpty,
          );
          expect(
            await endpoints.workoutHistory.getFinalizationReceipt(
              owner,
              r.clientSessionId,
            ),
            isNull,
          );
          expect(
            await WorkoutExerciseRecord.db.count(
              session,
              where: (t) => t.clientExerciseId.equals(
                r.exercises.single.clientExerciseId,
              ),
            ),
            0,
          );
          final receipt = await endpoints.workoutHistory.finalizeWorkout(
            owner,
            r,
          );
          expect(
            (await endpoints.workoutHistory.getWorkoutActivity(
              owner,
              receipt.historyId,
            ))!.sets.length,
            3,
          );
        },
      );
      test(
        'database uniqueness protects set identity and prescribed slots',
        () async {
          final owner = await account();
          final r = strengthRequest();
          final receipt = await endpoints.workoutHistory.finalizeWorkout(
            owner,
            r,
          );
          final details = (await endpoints.workoutHistory.getWorkoutActivity(
            owner,
            receipt.historyId,
          ))!;
          final session = owner.build();
          addTearDown(session.close);
          final row = details.sets.first;
          await expectLater(
            WorkoutSetRecord.db.insertRow(
              session,
              row.copyWith(id: null, setOrder: 8, prescribedSlot: null),
            ),
            throwsA(anything),
          );
          await expectLater(
            WorkoutSetRecord.db.insertRow(
              session,
              row.copyWith(id: null, clientSetId: workoutUuid(), setOrder: 8),
            ),
            throwsA(anything),
          );
          expect(
            (await endpoints.workoutHistory.getWorkoutActivity(
              owner,
              receipt.historyId,
            ))!.sets.length,
            3,
          );
        },
      );
      test(
        'deleted history cascades activity; retry tombstone prevents resurrection',
        () async {
          final owner = await account();
          final r = strengthRequest();
          final receipt = await endpoints.workoutHistory.finalizeWorkout(
            owner,
            r,
          );
          expect(
            await endpoints.workoutHistory.deleteMyWorkoutHistory(owner, [
              receipt.historyId,
            ]),
            1,
          );
          expect(
            await endpoints.workoutHistory.getWorkoutActivity(
              owner,
              receipt.historyId,
            ),
            isNull,
          );
          final retry = await endpoints.workoutHistory.finalizeWorkout(
            owner,
            r,
          );
          expect(retry.toJson(), receipt.toJson());
          expect(
            await endpoints.workoutHistory.getMyWorkoutHistory(owner),
            isEmpty,
          );
          final session = owner.build();
          addTearDown(session.close);
          expect(
            await WorkoutSetRecord.db.count(
              session,
              where: (t) => t.workoutId.equals(receipt.historyId),
            ),
            0,
          );
          expect(
            await WorkoutExerciseRecord.db.count(
              session,
              where: (t) => t.workoutId.equals(receipt.historyId),
            ),
            0,
          );
        },
      );
      test(
        'legacy history and calorie snapshots retain their exact meaning',
        () async {
          final owner = await account();
          for (final details in [
            '[{"name":"Squat","sets":"2 x 10"}]',
            jsonEncode({
              'version': 1,
              'sessionId': 'old-id',
              'plannedSeconds': 1800,
              'activeMilliseconds': 5000,
              'caloriesBurned': 123.5,
              'exercises': [],
            }),
          ]) {
            final saved = await endpoints.workoutHistory.completeWorkout(
              owner,
              'Legacy',
              30,
              details,
            );
            expect(saved.details, details);
            expect(saved.clientSessionId, isNull);
            expect(saved.outcome, isNull);
            expect(saved.recordedCompletion, isNull);
            final read = (await endpoints.workoutHistory.getWorkoutActivity(
              owner,
              saved.id!,
            ))!;
            expect(read.exercises, isEmpty);
            expect(read.sets, isEmpty);
          }
          expect(
            (await endpoints.workoutHistory.getMyWorkoutHistory(owner)).length,
            2,
          );
        },
      );
      test(
        'eligibility-only boundary cannot be bypassed via legacy streak writes',
        () async {
          final owner = await account();
          final day = DateTime.now().toUtc().toIso8601String().substring(0, 10);
          final r = strengthRequest(completed: 0);
          final empty = await endpoints.workoutHistory.finalizeWorkout(
            owner,
            r,
          );
          expect(empty.activityEligible, isFalse);
          expect(await endpoints.workoutStreak.getMyStreak(owner, day), 0);
          // Compatibility path remains legacy-only; it cannot manufacture V2 eligibility.
          expect(await endpoints.workoutStreak.recordCompletion(owner, day), 1);
          expect(await endpoints.workoutStreak.recordCompletion(owner, day), 1);
          final read = await endpoints.workoutHistory.getFinalizationReceipt(
            owner,
            r.clientSessionId,
          );
          expect(read!.activityEligible, isFalse);
          expect(read.planCompletionEligible, isFalse);
          final full = strengthRequest();
          final receipt = await endpoints.workoutHistory.finalizeWorkout(
            owner,
            full,
          );
          expect(receipt.planCompletionEligible, isTrue);
          expect(await endpoints.workoutStreak.getMyStreak(owner, day), 1);
        },
      );
    },
    serverDirectory: isolated.server,
    configOverride: isolated.configure,
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

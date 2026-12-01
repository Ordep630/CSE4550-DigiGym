import 'dart:convert';
import 'package:serverpod/serverpod.dart';
import '../generated/protocol.dart';

/// Call only while holding the authenticated AuthUser row lock.
Future<AccountDocument?> scheduleDocument(
  Session session,
  UuidValue owner,
  Transaction transaction,
) async {
  final doc = await AccountDocument.db.findFirstRow(
    session,
    where: (t) =>
        t.authUserId.equals(owner) & t.namespace.equals('workout-schedule'),
    transaction: transaction,
  );
  if (doc != null) return doc;
  final legacy = await WorkoutSchedule.db.findFirstRow(
    session,
    where: (t) => t.authUserId.equals(owner),
    transaction: transaction,
  );
  if (legacy == null) return null;
  return AccountDocument.db.insertRow(
    session,
    AccountDocument(
      authUserId: owner,
      namespace: 'workout-schedule',
      revision: 1,
      updatedAt: DateTime.now().toUtc(),
      payload: schedulePayload(owner, legacy.workoutDays),
    ),
    transaction: transaction,
  );
}

String schedulePayload(UuidValue owner, List<int> days) => jsonEncode({
  'version': 1,
  'account': owner.toString(),
  'workoutDays': [...days]..sort(),
});
Future<void> saveScheduleRows(
  Session session,
  UuidValue owner,
  List<int> days,
  Transaction transaction,
) async {
  final old = await WorkoutSchedule.db.findFirstRow(
    session,
    where: (t) => t.authUserId.equals(owner),
    transaction: transaction,
  );
  if (old == null) {
    await WorkoutSchedule.db.insertRow(
      session,
      WorkoutSchedule(authUserId: owner, workoutDays: days),
      transaction: transaction,
    );
  } else {
    await WorkoutSchedule.db.updateRow(
      session,
      old.copyWith(workoutDays: days),
      transaction: transaction,
    );
  }
}

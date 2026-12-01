import 'dart:convert';

import 'package:digigym/models/workout_record_details.dart';
import 'package:digigym_backend_client/digigym_backend_client.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final owner = UuidValue.fromString('00000000-0000-4000-8000-000000000120');
  test(
    'new generated client reads old history without fabricating activity',
    () {
      final legacy = CompletedWorkout.fromJson({
        'id': 1,
        'authUserId': owner.toString(),
        'workoutName': 'Legacy',
        'durationMinutes': 30,
        'details': '[{"name":"Squat","sets":"2 x 10"}]',
        'completedAt': '2026-11-20T12:00:00.000Z',
      });
      expect(legacy.outcome, isNull);
      expect(legacy.recordedCompletion, isNull);
      expect(legacy.activityEligible, isNull);
      final details = WorkoutRecordDetails.decode(legacy.details);
      expect(details.exercises.single.name, 'Squat');
      expect(details.activeTime, isNull);
    },
  );
  test('legacy v1 saved calorie snapshots retain their exact meaning', () {
    final raw = jsonEncode({
      'version': 1,
      'sessionId': 'old-id',
      'activeMilliseconds': 5000,
      'plannedSeconds': 1800,
      'caloriesBurned': 123.5,
      'exercises': [
        {
          'name': 'Squat',
          'sets': '2 x 10',
          'description': 'Legacy instructions',
        },
      ],
    });
    final details = WorkoutRecordDetails.decode(raw);
    expect(details.caloriesBurned, 123.5);
    expect(details.activeTime, const Duration(seconds: 5));
    expect(details.exercises.single.description, 'Legacy instructions');
  });
  test('new typed receipt round trip retains honest partial eligibility', () {
    final receipt = WorkoutFinalizationReceipt(
      clientSessionId: owner,
      historyId: 42,
      finalizedAt: DateTime.utc(2026, 11, 20),
      outcome: WorkoutOutcome.partiallyCompleted,
      completionPolicyVersion: 1,
      prescribedWorkUnits: 12,
      completedPrescribedWorkUnits: 8,
      recordedCompletion: 2 / 3,
      activityEligible: true,
      planCompletionEligible: false,
    );
    final read = WorkoutFinalizationReceipt.fromJson(
      jsonDecode(jsonEncode(receipt.toJson())) as Map<String, dynamic>,
    );
    expect(read.toJson(), receipt.toJson());
    expect(read.planCompletionEligible, isFalse);
  });
  test('v1 projection can expose active time without awarding a plan calorie total', () {
    final details = WorkoutRecordDetails.decode(
      jsonEncode({
        'version': 1,
        'sessionId': owner.toString(),
        'activeMilliseconds': 120000,
        'plannedSeconds': 3600,
        'caloriesBurned': null,
        'exercises': [
          {'name': 'Squat', 'sets': '3 x 10', 'description': null},
        ],
      }),
    );
    expect(details.activeTime, const Duration(minutes: 2));
    expect(details.exercises.single.sets, '3 x 10');
    expect(details.caloriesBurned, isNull);
  });
}

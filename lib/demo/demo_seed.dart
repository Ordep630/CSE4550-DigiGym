import 'dart:convert';

import 'package:digigym_backend_client/digigym_backend_client.dart'
    show CompletedWorkout, UuidValue;

import '../models/user_profile.dart';
import '../models/workout_plan.dart';
import '../models/workout_record_details.dart';

abstract final class DemoSeed {
  // UUIDv5(DNS, 'demo.digigym.test/offline/v1'). This is never an auth token.
  static const ownerId = '1e668043-af44-503e-8ece-397f731cf1f3';
  static const avatarInitials = 'DU';
  static const workoutDays = [0, 2, 4];
  static const historyDayOffsets = [1, 2, 3, 6, 8, 10, 13, 15, 17, 20, 22, 24];

  static UserProfile profile() => UserProfile(
    accountId: ownerId,
    name: 'Demo User',
    email: 'demo@digigym.test',
    age: 31,
    height: 180,
    weight: 80,
    fitnessLevel: 'Intermediate',
    fitnessGoal: 'Build Muscle',
    workoutTime: 45,
    isDemo: true,
  );

  static List<CompletedWorkout> history(DateTime referenceDay) => [
    for (var index = 0; index < historyDayOffsets.length; index++)
      _completion(referenceDay, index),
  ];

  static CompletedWorkout _completion(DateTime referenceDay, int index) {
    final user = profile()..workoutTime = [45, 30, 35, 25][index % 4];
    final plans = [
      WorkoutPlan.forUser(user),
      ...WorkoutPlan.alternativesForUser(user)
          .where((plan) => !plan.isRecovery),
    ];
    final plan = plans[index % plans.length];
    final id = historyDayOffsets.length - index;
    final day = referenceDay.toLocal();
    return CompletedWorkout(
      id: id,
      authUserId: UuidValue.fromString(ownerId),
      workoutName: plan.title,
      durationMinutes: plan.durationMinutes,
      details: jsonEncode(
        WorkoutRecordDetails(
          sessionId: 'demo-v1-seed-$id',
          plannedSeconds: plan.estimatedSeconds,
          activeTime: Duration(seconds: plan.estimatedSeconds - index % 4 * 35),
          exercises: WorkoutRecordDetails.snapshot(plan),
        ).toJson(),
      ),
      completedAt: DateTime(
        day.year,
        day.month,
        day.day - historyDayOffsets[index],
        index.isEven ? 18 : 8,
        index % 3 * 15,
      ).toUtc(),
    );
  }
}

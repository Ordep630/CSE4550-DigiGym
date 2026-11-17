import 'package:digigym_backend_client/digigym_backend_client.dart'
    show CompletedWorkout;

import '../models/user_profile.dart';
import '../models/workout_record_details.dart';
import 'digigym_api.dart';
import 'digigym_data_source.dart';

/// Delegates to the existing authenticated API without changing its requests,
/// authorization, completion receipts, or server-managed streak semantics.
class ServerpodDigiGymDataSource implements DigiGymDataSource {
  final DigiGymApi api;
  const ServerpodDigiGymDataSource({this.api = digiGymApi});

  @override
  String? get ownerId => api.authenticatedAccountId;

  @override
  bool ownsProfile(UserProfile profile) =>
      !profile.isDemo &&
      profile.accountId != null &&
      ownerId == profile.accountId;

  // Retain the existing schedule controller's signed-in gate. The endpoint
  // determines the authenticated owner, never a caller-supplied account ID.
  @override
  bool canManageSchedule(String accountId) => api.isAuthenticated;

  @override
  bool get historyDeletionAffectsStreak => false;

  @override
  bool get isSessionLocal => false;

  @override
  Future<UserProfile?> loadProfile() => api.restoreProfile();

  @override
  Future<List<int>?> getMyWorkoutSchedule() => api.getMyWorkoutSchedule();

  @override
  Future<List<int>> updateMyWorkoutSchedule(List<int> workoutDays) =>
      api.updateMyWorkoutSchedule(workoutDays);

  @override
  Future<CompletedWorkout> completeWorkout({
    required String workoutName,
    required int durationMinutes,
    required String details,
  }) => api.completeWorkout(
    workoutName: workoutName,
    durationMinutes: durationMinutes,
    details: details,
  );

  @override
  Future<List<CompletedWorkout>> getWorkoutHistory() => api.getWorkoutHistory();

  @override
  Future<WorkoutRecordDetails?> getWorkoutCompletionDetails(int id) async {
    for (final row in await getWorkoutHistory()) {
      if (row.id == id) return WorkoutRecordDetails.decode(row.details);
    }
    return null;
  }

  @override
  Future<int> deleteWorkoutHistory(List<int> workoutIds) =>
      api.deleteWorkoutHistory(workoutIds);

  @override
  Future<int> recordWorkoutCompletion(DateTime now) =>
      api.recordWorkoutCompletion(now);

  @override
  Future<int> getWorkoutStreak(DateTime now) => api.getWorkoutStreak(now);
}

import 'package:digigym_backend_client/digigym_backend_client.dart'
    show CompletedWorkout;

import '../models/user_profile.dart';
import '../models/workout_record_details.dart';

/// Account-scoped fitness data. Authentication belongs to the application root,
/// not this contract. Implementations must never fall back to another source.
abstract interface class DigiGymDataSource {
  String? get ownerId;
  bool ownsProfile(UserProfile profile);
  bool canManageSchedule(String accountId);
  bool get historyDeletionAffectsStreak;
  bool get isSessionLocal;

  Future<UserProfile?> loadProfile();
  Future<List<int>?> getMyWorkoutSchedule();
  Future<List<int>> updateMyWorkoutSchedule(List<int> workoutDays);
  Future<CompletedWorkout> completeWorkout({
    required String workoutName,
    required int durationMinutes,
    required String details,
  });
  Future<List<CompletedWorkout>> getWorkoutHistory();
  Future<WorkoutRecordDetails?> getWorkoutCompletionDetails(int id);
  Future<int> deleteWorkoutHistory(List<int> workoutIds);
  Future<int> recordWorkoutCompletion(DateTime now);
  Future<int> getWorkoutStreak(DateTime now);
}

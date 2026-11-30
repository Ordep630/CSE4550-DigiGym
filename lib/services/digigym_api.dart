import 'account_document_storage.dart';

import 'package:serverpod_auth_idp_flutter/serverpod_auth_idp_flutter.dart'
    hide UserProfile;
import 'package:serverpod_auth_idp_client/serverpod_auth_idp_client.dart'
    show
        EmailAccountLoginException,
        EmailAccountLoginExceptionReason,
        EmailAccountPasswordResetException,
        EmailAccountPasswordResetExceptionReason;
import 'package:digigym_backend_client/digigym_backend_client.dart'
    show
        Client,
        AccountDocument,
        AccountWriteResult,
        CompletedWorkout,
        WorkoutFinalizationRequest,
        WorkoutFinalizationReceipt,
        WorkoutActivityDetails,
        UuidValue,
        FoodEntry,
        MealOption,
        FoodPortion,
        MealPlan,
        MealPlanItem,
        FoodSearchResult,
        NutritionResult;

import '../client.dart' as connection;
import '../data/meal_data.dart';
import '../models/meal.dart';
import '../models/meal_option_mapping.dart';
import '../models/profile_mapping.dart';
import '../models/user_profile.dart';
import '../models/nutrition.dart';
import '../utils/food_entry_day.dart';
import 'nutrition_data_source.dart';

class ProfileSetupRequiredException implements Exception {
  final String email;
  final UserProfile? profile;

  const ProfileSetupRequiredException(this.email, {this.profile});
}

/// An authenticated account has no row that updateMyProfile can update.
/// Recovery requires backend support; never treat this as a writable draft.
class MissingFitnessProfileException implements Exception {
  const MissingFitnessProfileException();

  static const message =
      'Your account is missing its fitness profile. Try again, or contact '
      'the DigiGym team if the problem continues.';
}

enum PasswordRecoveryFailure {
  invalid,
  expired,
  policyViolation,
  tooManyAttempts,
  unavailable,
}

/// Safe recovery errors; never carries server messages, passwords or tokens.
class PasswordRecoveryException implements Exception {
  final PasswordRecoveryFailure reason;
  const PasswordRecoveryException(this.reason);
}

enum PasswordChangeFailure {
  incorrectCurrentPassword,
  policyViolation,
  tooManyAttempts,
  signInRequired,
  unavailable,
}

class PasswordChangeException implements Exception {
  final PasswordChangeFailure reason;

  const PasswordChangeException(this.reason);
}

/// Frontend-facing wrapper around DigiGym's Serverpod API.
///
/// Keeping the API boundary here makes the screens testable without a live
/// backend while preserving the generated client as the source of truth.
class DigiGymApi implements NutritionDataSource, AccountDocumentRemote {
  final Client? _injectedClient;
  const DigiGymApi({Client? client}) : _injectedClient = client;
  Client get client => _injectedClient ?? connection.client;

  @override
  String? get documentOwnerId => authenticatedAccountId;
  void _documentAccount(String owner) {
    if (!isAuthenticated || authenticatedAccountId != owner) {
      throw StateError('The signed-in account changed.');
    }
  }

  @override
  Future<AccountDocument?> readAccountDocument(
    String owner,
    String namespace,
  ) async {
    _documentAccount(owner);
    final result = await client.accountData.read(
      namespace,
      UuidValue.fromString(owner),
    );
    _documentAccount(owner);
    return result;
  }

  @override
  Future<AccountWriteResult> writeAccountDocument(
    String owner,
    String namespace,
    String payload,
    int revision,
    String operation,
  ) async {
    _documentAccount(owner);
    final result = await client.accountData.write(
      namespace,
      payload,
      revision,
      UuidValue.fromString(operation),
      UuidValue.fromString(owner),
    );
    _documentAccount(owner);
    return result;
  }

  bool get isAuthenticated => client.auth.isAuthenticated;

  String? get authenticatedAccountId =>
      client.auth.authInfo?.authUserId.toString();

  void _requireNutritionAccount() {
    if (!isAuthenticated) throw StateError('Sign in to use nutrition data.');
  }

  @override
  Future<List<MealOption>> getMyMealOptions() {
    _requireNutritionAccount();
    return client.mealRecommendation.getMyMealOptions();
  }

  @override
  Future<FoodEntry> addFoodEntry(
    String name,
    int calories,
    DateTime consumedAt,
  ) {
    _requireNutritionAccount();
    return client.foodEntry.addFoodEntry(name, calories, consumedAt);
  }

  @override
  Future<List<FoodEntry>> findFoodEntries(DateTime day) {
    _requireNutritionAccount();
    final range = foodEntryDayRange(day);
    return client.foodEntry.findFoodEntries(
      range.start,
      endExclusive: range.endExclusive,
    );
  }

  Future<List<FoodEntry>> foodHistory() {
    _requireNutritionAccount();
    // Keep UTC bounds within four-digit ISO years: PostgreSQL rejects Dart's
    // signed six-digit year 10000. This covers the food editor's supported
    // calendar without the 100-entry Recent Foods cap.
    return client.foodEntry.findFoodEntries(
      DateTime.utc(1),
      endExclusive: DateTime.utc(9999, 12, 31, 23, 59, 59, 999, 999),
    );
  }

  @override
  Future<FoodEntry?> updateFoodEntry(
    int id,
    String name,
    int calories,
    DateTime consumedAt,
  ) {
    _requireNutritionAccount();
    return client.foodEntry.updateFoodEntry(id, name, calories, consumedAt);
  }

  @override
  Future<bool> deleteFoodEntry(int id) {
    _requireNutritionAccount();
    return client.foodEntry.deleteFoodEntry(id);
  }

  Future<FoodEntry> saveFood({
    int? id,
    required String name,
    required FoodPortion portion,
    required DateTime consumedAt,
    required String category,
    required String requestId,
  }) async {
    _requireNutritionAccount();
    final calories = portionTotals(portion).calories;
    if (id == null) {
      return client.foodEntry.addFoodEntry(
        name,
        calories,
        consumedAt,
        portion: portion,
        mealCategory: category,
        requestId: requestId,
      );
    }
    final saved = await client.foodEntry.updateFoodEntry(
      id,
      name,
      calories,
      consumedAt,
      portion: portion,
      mealCategory: category,
    );
    if (saved == null) {
      throw StateError('The food entry is no longer available.');
    }
    return saved;
  }

  Future<List<FoodEntry>> recentFoods() {
    _requireNutritionAccount();
    return client.foodEntry.recentFoods();
  }

  Future<FoodSearchResult> searchCatalog(String query) {
    _requireNutritionAccount();
    return client.foodSearch.search(query);
  }

  Future<List<MealPlan>> listPlans() {
    _requireNutritionAccount();
    return client.mealPlan.listPlans();
  }

  Future<MealPlan> createPlan(String name, {String? requestId}) {
    _requireNutritionAccount();
    return client.mealPlan.createPlan(name, requestId: requestId);
  }

  Future<MealPlan> renamePlan(int id, String name) {
    _requireNutritionAccount();
    return client.mealPlan.renamePlan(id, name);
  }

  Future<bool> deletePlan(int id) {
    _requireNutritionAccount();
    return client.mealPlan.deletePlan(id);
  }

  Future<MealPlan> duplicatePlan(int id, String name, {String? requestId}) {
    _requireNutritionAccount();
    return client.mealPlan.duplicatePlan(id, name, requestId: requestId);
  }

  Future<List<MealPlanItem>> planItems(int id) {
    _requireNutritionAccount();
    return client.mealPlan.items(id);
  }

  Future<MealPlanItem> savePlanItem({
    int? id,
    required int planId,
    required int day,
    required String category,
    required String name,
    required FoodPortion portion,
    String? recipeSnapshot,
    String? requestId,
  }) {
    _requireNutritionAccount();
    return id == null
        ? client.mealPlan.addItem(
            planId,
            day,
            category,
            name,
            portion,
            recipeSnapshot: recipeSnapshot,
            requestId: requestId,
          )
        : client.mealPlan.updateItem(
            id,
            day,
            category,
            name,
            portion,
            recipeSnapshot: recipeSnapshot,
          );
  }

  Future<FoodEntry> logPlanItem(
    int itemId,
    DateTime consumedAt,
    String requestId,
  ) {
    _requireNutritionAccount();
    return client.mealPlan.logItem(itemId, consumedAt, requestId);
  }

  Future<bool> deletePlanItem(int id) {
    _requireNutritionAccount();
    return client.mealPlan.deleteItem(id);
  }

  Future<String> startPasswordReset(String email) => _recover(() async {
    final id = await client.emailIdp.startPasswordReset(email: email);
    return id.toString();
  });

  Future<String> verifyPasswordResetCode({
    required String passwordResetRequestId,
    required String verificationCode,
  }) => _recover(
    () => client.emailIdp.verifyPasswordResetCode(
      passwordResetRequestId: UuidValue.withValidation(passwordResetRequestId),
      verificationCode: verificationCode,
    ),
  );

  Future<void> finishPasswordReset({
    required String finishPasswordResetToken,
    required String newPassword,
  }) => _recover(
    () => client.emailIdp.finishPasswordReset(
      finishPasswordResetToken: finishPasswordResetToken,
      newPassword: newPassword,
    ),
  );

  // Recovery never signs in, signs out, or updates stored authentication tokens.
  Future<T> _recover<T>(Future<T> Function() request) async {
    try {
      return await request();
    } on EmailAccountPasswordResetException catch (error) {
      throw PasswordRecoveryException(switch (error.reason) {
        EmailAccountPasswordResetExceptionReason.invalid =>
          PasswordRecoveryFailure.invalid,
        EmailAccountPasswordResetExceptionReason.expired =>
          PasswordRecoveryFailure.expired,
        EmailAccountPasswordResetExceptionReason.policyViolation =>
          PasswordRecoveryFailure.policyViolation,
        EmailAccountPasswordResetExceptionReason.tooManyAttempts =>
          PasswordRecoveryFailure.tooManyAttempts,
        EmailAccountPasswordResetExceptionReason.unknown =>
          PasswordRecoveryFailure.unavailable,
      });
    } on FormatException {
      throw const PasswordRecoveryException(PasswordRecoveryFailure.invalid);
    } on ServerpodClientHttpException catch (error) {
      throw PasswordRecoveryException(
        error.statusCode == 429
            ? PasswordRecoveryFailure.tooManyAttempts
            : PasswordRecoveryFailure.unavailable,
      );
    } catch (_) {
      throw const PasswordRecoveryException(
        PasswordRecoveryFailure.unavailable,
      );
    }
  }

  Future<String> startRegistration(String email) async {
    final requestId = await client.emailIdp.startRegistration(email: email);
    return requestId.toString();
  }

  Future<void> finishRegistration({
    required String requestId,
    required String verificationCode,
    required String password,
  }) async {
    final registrationToken = await client.emailIdp.verifyRegistrationCode(
      accountRequestId: UuidValue.fromString(requestId),
      verificationCode: verificationCode,
    );
    final authSuccess = await client.emailIdp.finishRegistration(
      registrationToken: registrationToken,
      password: password,
    );
    await client.auth.updateSignedInUser(authSuccess);
  }

  Future<UserProfile> login({
    required String email,
    required String password,
  }) async {
    try {
      final authSuccess = await client.emailIdp.login(
        email: email,
        password: password,
      );
      await client.auth.updateSignedInUser(authSuccess);
      return await _loadProfile(fallbackEmail: email);
    } on ProfileSetupRequiredException {
      rethrow;
    } catch (_) {
      await signOut();
      rethrow;
    }
  }

  Future<UserProfile?> restoreProfile() async {
    if (!isAuthenticated) return null;
    return _loadProfile();
  }

  // Login and persisted-session restoration must use the same completion gate.
  Future<UserProfile> _loadProfile({String fallbackEmail = ''}) async {
    final profile = await client.profile.getMyProfile();
    if (profile == null) throw const MissingFitnessProfileException();
    final accountProfile = await client
        .modules
        .serverpod_auth_core
        .userProfileInfo
        .get();
    final user = userProfileFromBackend(
      profile,
      email: accountProfile.email ?? fallbackEmail,
    );
    if (!user.hasCompletedAssessment) {
      throw ProfileSetupRequiredException(user.email, profile: user);
    }
    return user;
  }

  Future<UserProfile> updateProfile(UserProfile profile) async {
    final updatedProfile = await client.profile.updateMyProfile(
      profile.name,
      profile.age,
      profile.height,
      profile.weight,
      fitnessLevelToBackend(profile.fitnessLevel),
      fitnessGoalToBackend(profile.fitnessGoal),
      profile.workoutTime,
      profile.dietaryPreference,
      profile.bodyType,
    );
    return userProfileFromBackend(updatedProfile, email: profile.email);
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    if (!isAuthenticated) {
      throw const PasswordChangeException(PasswordChangeFailure.signInRequired);
    }
    try {
      await client.profile.changePassword(currentPassword, newPassword);
    } on EmailAccountLoginException catch (error) {
      throw PasswordChangeException(switch (error.reason) {
        EmailAccountLoginExceptionReason.invalidCredentials =>
          PasswordChangeFailure.incorrectCurrentPassword,
        EmailAccountLoginExceptionReason.tooManyAttempts =>
          PasswordChangeFailure.tooManyAttempts,
        EmailAccountLoginExceptionReason.unknown =>
          PasswordChangeFailure.unavailable,
      });
    } on EmailAccountPasswordResetException catch (error) {
      throw PasswordChangeException(
        error.reason == EmailAccountPasswordResetExceptionReason.policyViolation
            ? PasswordChangeFailure.policyViolation
            : PasswordChangeFailure.unavailable,
      );
    } on ServerpodClientHttpException catch (error) {
      throw PasswordChangeException(switch (error.statusCode) {
        401 || 403 => PasswordChangeFailure.signInRequired,
        429 => PasswordChangeFailure.tooManyAttempts,
        _ => PasswordChangeFailure.unavailable,
      });
    } catch (_) {
      throw const PasswordChangeException(PasswordChangeFailure.unavailable);
    }
  }

  Future<List<int>?> getMyWorkoutSchedule() {
    return client.workoutSchedule.getMyWorkoutSchedule();
  }

  Future<List<int>> updateMyWorkoutSchedule(List<int> workoutDays) {
    return client.workoutSchedule.updateMyWorkoutSchedule(workoutDays);
  }

  Future<WorkoutFinalizationReceipt> finalizeWorkout(
    WorkoutFinalizationRequest request,
  ) async {
    if (!isAuthenticated) throw StateError('Sign in to use workout data.');
    return client.workoutHistory.finalizeWorkout(request);
  }

  Future<WorkoutFinalizationReceipt?> getFinalizationReceipt(
    UuidValue clientSessionId,
  ) async {
    if (!isAuthenticated) throw StateError('Sign in to use workout data.');
    return client.workoutHistory.getFinalizationReceipt(clientSessionId);
  }

  Future<WorkoutActivityDetails?> getWorkoutActivity(int historyId) async {
    if (!isAuthenticated) throw StateError('Sign in to use workout data.');
    return client.workoutHistory.getWorkoutActivity(historyId);
  }

  Future<CompletedWorkout> completeWorkout({
    required String workoutName,
    required int durationMinutes,
    required String details,
  }) async {
    if (!isAuthenticated) {
      throw StateError('Sign in to save completed workouts.');
    }

    return client.workoutHistory.completeWorkout(
      workoutName,
      durationMinutes,
      details,
    );
  }

  /// Maps recommendations with existing ingredient metadata, never invented
  /// categories or zero nutrients. Unknown ingredients remain explicit errors.
  Future<List<Meal>> getMealOptions() async {
    final options = await getMyMealOptions();
    final ingredients = {
      for (final meal in mealCatalog)
        for (final item in meal.ingredients)
          item.ingredient.id: item.ingredient,
    };
    return List<Meal>.unmodifiable(
      options.map(
        (option) => mealFromOption(option, ingredientCatalog: ingredients),
      ),
    );
  }

  /// Returns USDA reference values per 100 g without scaling or filling nulls.
  Future<List<NutritionResult>> searchNutrition(String query) async {
    final normalized = query.trim();

    if (normalized.isEmpty) {
      throw ArgumentError.value(query, 'query', 'Food search cannot be empty.');
    }

    if (!isAuthenticated) {
      throw StateError('Sign in to search nutrition information.');
    }

    return client.nutrition.searchFoods(normalized);
  }

  /// Local calendar day as yyyy-MM-dd; the streak is counted in this day.
  static String localDay(DateTime now) {
    final local = now.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${local.year.toString().padLeft(4, '0')}-${two(local.month)}-${two(local.day)}';
  }

  /// Creates or updates the streak for a completed workout; returns it.
  Future<int> recordWorkoutCompletion(DateTime now) async {
    if (!isAuthenticated) {
      throw StateError('Sign in to track workout streaks.');
    }

    return client.workoutStreak.recordCompletion(localDay(now));
  }

  /// Current streak (0 when none or broken by a missed day).
  Future<int> getWorkoutStreak(DateTime now) async {
    if (!isAuthenticated) {
      throw StateError('Sign in to view workout streaks.');
    }

    return client.workoutStreak.getMyStreak(localDay(now));
  }

  Future<List<CompletedWorkout>> getWorkoutHistory() async {
    if (!isAuthenticated) {
      throw StateError('Sign in to view workout history.');
    }

    return client.workoutHistory.getMyWorkoutHistory();
  }

  Future<int> deleteWorkoutHistory(List<int> workoutIds) async {
    if (!isAuthenticated) {
      throw StateError('Sign in to delete workout history.');
    }

    if (workoutIds.isEmpty) {
      return 0;
    }

    return client.workoutHistory.deleteMyWorkoutHistory(workoutIds);
  }

  Future<void> signOut() async {
    if (isAuthenticated) {
      await client.auth.signOutDevice();
    }
  }
}

const digiGymApi = DigiGymApi();

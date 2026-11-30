/* AUTOMATICALLY GENERATED CODE DO NOT MODIFY */
/*   To generate run: "serverpod generate"    */

// ignore_for_file: implementation_imports
// ignore_for_file: library_private_types_in_public_api
// ignore_for_file: non_constant_identifier_names
// ignore_for_file: public_member_api_docs
// ignore_for_file: type_literal_in_constant_pattern
// ignore_for_file: use_super_parameters
// ignore_for_file: invalid_use_of_internal_member

// ignore_for_file: no_leading_underscores_for_library_prefixes
import 'dart:async' as _ida;
import 'package:digigym_backend_client/src/protocol/account_data/account_document.dart'
    as _iy7zob1x;
import 'package:digigym_backend_client/src/protocol/account_data/account_write_result.dart'
    as _ihp0ai0s;
import 'package:digigym_backend_client/src/protocol/fitness/fitness_data.dart'
    as _i7ssfes1;
import 'package:digigym_backend_client/src/protocol/greetings/greeting.dart'
    as _isjug9ek;
import 'package:digigym_backend_client/src/protocol/meal/meal_options.dart'
    as _iuclxmna;
import 'package:digigym_backend_client/src/protocol/meal/meal_recommendation.dart'
    as _iolhdjxc;
import 'package:digigym_backend_client/src/protocol/nutrition/food_entry.dart'
    as _iztfsiw8;
import 'package:digigym_backend_client/src/protocol/nutrition/food_portion.dart'
    as _iopqqnyr;
import 'package:digigym_backend_client/src/protocol/nutrition/food_search_result.dart'
    as _i4zmt1pu;
import 'package:digigym_backend_client/src/protocol/nutrition/meal_plan.dart'
    as _i6nmifq0;
import 'package:digigym_backend_client/src/protocol/nutrition/meal_plan_item.dart'
    as _i7hb87o1;
import 'package:digigym_backend_client/src/protocol/nutrition/nutrition_result.dart'
    as _iqh4w41s;
import 'package:digigym_backend_client/src/protocol/user/fitness_goal.dart'
    as _i1zhugzl;
import 'package:digigym_backend_client/src/protocol/user/fitness_level.dart'
    as _ir29g2zq;
import 'package:digigym_backend_client/src/protocol/user/user.dart'
    as _iz9pf62b;
import 'package:digigym_backend_client/src/protocol/workout/completed_workout.dart'
    as _iwms7kgh;
import 'package:digigym_backend_client/src/protocol/workout/workout_activity_details.dart'
    as _i3xevwuo;
import 'package:digigym_backend_client/src/protocol/workout/workout_finalization_receipt.dart'
    as _i15ea23w;
import 'package:digigym_backend_client/src/protocol/workout/workout_finalization_request.dart'
    as _i24yqw0d;
import 'package:digigym_backend_client/src/protocol/workout/workout_recommendation.dart'
    as _ir4uol1t;
import 'package:http/http.dart' as _i85jenna;
import 'package:serverpod_auth_core_client/serverpod_auth_core_client.dart'
    as _iacc;
import 'package:serverpod_auth_idp_client/serverpod_auth_idp_client.dart'
    as _iaic;
import 'package:serverpod_client/serverpod_client.dart' as _isc;
import 'protocol.dart' as _il2as5qe;

/// Existing controller snapshots with authenticated ownership and CAS writes.
/// {@category Endpoint}
class EndpointAccountData extends _isc.EndpointRef {
  EndpointAccountData(_isc.EndpointCaller caller) : super(caller);

  @override
  String get name => 'accountData';

  _ida.Future<_iy7zob1x.AccountDocument?> read(
    String namespace,
    _isc.UuidValue expectedOwner,
  ) => caller.callServerEndpoint<_iy7zob1x.AccountDocument?>(
    'accountData',
    'read',
    {
      'namespace': namespace,
      'expectedOwner': expectedOwner,
    },
  );

  _ida.Future<_ihp0ai0s.AccountWriteResult> write(
    String namespace,
    String payload,
    int expectedRevision,
    _isc.UuidValue operationId,
    _isc.UuidValue expectedOwner,
  ) => caller.callServerEndpoint<_ihp0ai0s.AccountWriteResult>(
    'accountData',
    'write',
    {
      'namespace': namespace,
      'payload': payload,
      'expectedRevision': expectedRevision,
      'operationId': operationId,
      'expectedOwner': expectedOwner,
    },
  );
}

/// By extending [EmailIdpBaseEndpoint], the email identity provider endpoints
/// are made available on the server and enable the corresponding sign-in widget
/// on the client.
/// {@category Endpoint}
class EndpointEmailIdp extends _iaic.EndpointEmailIdpBase {
  EndpointEmailIdp(_isc.EndpointCaller caller) : super(caller);

  @override
  String get name => 'emailIdp';

  /// Logs in the user and returns a new session.
  ///
  /// Throws an [EmailAccountLoginException] in case of errors, with reason:
  /// - [EmailAccountLoginExceptionReason.invalidCredentials] if the email or
  ///   password is incorrect.
  /// - [EmailAccountLoginExceptionReason.tooManyAttempts] if there have been
  ///   too many failed login attempts.
  ///
  /// Throws an [AuthUserBlockedException] if the auth user is blocked.
  @override
  _ida.Future<_iacc.AuthSuccess> login({
    required String email,
    required String password,
  }) => caller.callServerEndpoint<_iacc.AuthSuccess>(
    'emailIdp',
    'login',
    {
      'email': email,
      'password': password,
    },
  );

  /// Starts the registration for a new user account with an email-based login
  /// associated to it.
  ///
  /// Upon successful completion of this method, an email will have been
  /// sent to [email] with a verification link, which the user must open to
  /// complete the registration.
  ///
  /// Always returns a account request ID, which can be used to complete the
  /// registration. If the email is already registered, the returned ID will not
  /// be valid.
  @override
  _ida.Future<_isc.UuidValue> startRegistration({required String email}) =>
      caller.callServerEndpoint<_isc.UuidValue>(
        'emailIdp',
        'startRegistration',
        {'email': email},
      );

  /// Verifies an account request code and returns a token
  /// that can be used to complete the account creation.
  ///
  /// Throws an [EmailAccountRequestException] in case of errors, with reason:
  /// - [EmailAccountRequestExceptionReason.expired] if the account request has
  ///   already expired.
  /// - [EmailAccountRequestExceptionReason.policyViolation] if the password
  ///   does not comply with the password policy.
  /// - [EmailAccountRequestExceptionReason.invalid] if no request exists
  ///   for the given [accountRequestId] or [verificationCode] is invalid.
  @override
  _ida.Future<String> verifyRegistrationCode({
    required _isc.UuidValue accountRequestId,
    required String verificationCode,
  }) => caller.callServerEndpoint<String>(
    'emailIdp',
    'verifyRegistrationCode',
    {
      'accountRequestId': accountRequestId,
      'verificationCode': verificationCode,
    },
  );

  /// Completes a new account registration, creating a new auth user with a
  /// profile and attaching the given email account to it.
  ///
  /// Throws an [EmailAccountRequestException] in case of errors, with reason:
  /// - [EmailAccountRequestExceptionReason.expired] if the account request has
  ///   already expired.
  /// - [EmailAccountRequestExceptionReason.policyViolation] if the password
  ///   does not comply with the password policy.
  /// - [EmailAccountRequestExceptionReason.invalid] if the [registrationToken]
  ///   is invalid.
  ///
  /// Throws an [AuthUserBlockedException] if the auth user is blocked.
  ///
  /// Returns a session for the newly created user.
  @override
  _ida.Future<_iacc.AuthSuccess> finishRegistration({
    required String registrationToken,
    required String password,
  }) => caller.callServerEndpoint<_iacc.AuthSuccess>(
    'emailIdp',
    'finishRegistration',
    {
      'registrationToken': registrationToken,
      'password': password,
    },
  );

  /// Requests a password reset for [email].
  ///
  /// If the email address is registered, an email with reset instructions will
  /// be send out. If the email is unknown, this method will have no effect.
  ///
  /// Always returns a password reset request ID, which can be used to complete
  /// the reset. If the email is not registered, the returned ID will not be
  /// valid.
  ///
  /// Throws an [EmailAccountPasswordResetException] in case of errors, with reason:
  /// - [EmailAccountPasswordResetExceptionReason.tooManyAttempts] if the user has
  ///   made too many attempts trying to request a password reset.
  ///
  @override
  _ida.Future<_isc.UuidValue> startPasswordReset({required String email}) =>
      caller.callServerEndpoint<_isc.UuidValue>(
        'emailIdp',
        'startPasswordReset',
        {'email': email},
      );

  /// Verifies a password reset code and returns a finishPasswordResetToken
  /// that can be used to finish the password reset.
  ///
  /// Throws an [EmailAccountPasswordResetException] in case of errors, with reason:
  /// - [EmailAccountPasswordResetExceptionReason.expired] if the password reset
  ///   request has already expired.
  /// - [EmailAccountPasswordResetExceptionReason.tooManyAttempts] if the user has
  ///   made too many attempts trying to verify the password reset.
  /// - [EmailAccountPasswordResetExceptionReason.invalid] if no request exists
  ///   for the given [passwordResetRequestId] or [verificationCode] is invalid.
  ///
  /// If multiple steps are required to complete the password reset, this endpoint
  /// should be overridden to return credentials for the next step instead
  /// of the credentials for setting the password.
  @override
  _ida.Future<String> verifyPasswordResetCode({
    required _isc.UuidValue passwordResetRequestId,
    required String verificationCode,
  }) => caller.callServerEndpoint<String>(
    'emailIdp',
    'verifyPasswordResetCode',
    {
      'passwordResetRequestId': passwordResetRequestId,
      'verificationCode': verificationCode,
    },
  );

  /// Completes a password reset request by setting a new password.
  ///
  /// The [verificationCode] returned from [verifyPasswordResetCode] is used to
  /// validate the password reset request.
  ///
  /// Throws an [EmailAccountPasswordResetException] in case of errors, with reason:
  /// - [EmailAccountPasswordResetExceptionReason.expired] if the password reset
  ///   request has already expired.
  /// - [EmailAccountPasswordResetExceptionReason.policyViolation] if the new
  ///   password does not comply with the password policy.
  /// - [EmailAccountPasswordResetExceptionReason.invalid] if no request exists
  ///   for the given [passwordResetRequestId] or [verificationCode] is invalid.
  ///
  /// Throws an [AuthUserBlockedException] if the auth user is blocked.
  @override
  _ida.Future<void> finishPasswordReset({
    required String finishPasswordResetToken,
    required String newPassword,
  }) => caller.callServerEndpoint<void>(
    'emailIdp',
    'finishPasswordReset',
    {
      'finishPasswordResetToken': finishPasswordResetToken,
      'newPassword': newPassword,
    },
  );

  @override
  _ida.Future<bool> hasAccount() => caller.callServerEndpoint<bool>(
    'emailIdp',
    'hasAccount',
    {},
  );
}

/// By extending [RefreshJwtTokensEndpoint], the JWT token refresh endpoint
/// is made available on the server and enables automatic token refresh on the client.
/// {@category Endpoint}
class EndpointJwtRefresh extends _iacc.EndpointRefreshJwtTokens {
  EndpointJwtRefresh(_isc.EndpointCaller caller) : super(caller);

  @override
  String get name => 'jwtRefresh';

  /// Creates a new token pair for the given [refreshToken].
  ///
  /// If [refreshToken] is omitted, cookie-mode web clients fall back to the
  /// configured HttpOnly refresh cookie. When neither source is present this
  /// throws [RefreshTokenNotFoundException], the same public "no usable refresh
  /// credential" exception used for unknown refresh tokens.
  ///
  /// Can throw the following exceptions:
  /// -[RefreshTokenMalformedException]: refresh token is malformed and could
  ///   not be parsed. Not expected to happen for tokens issued by the server.
  /// -[RefreshTokenNotFoundException]: refresh token is unknown to the server.
  ///   Either the token was deleted or generated by a different server.
  /// -[RefreshTokenExpiredException]: refresh token has expired. Will happen
  ///   only if it has not been used within configured `refreshTokenLifetime`.
  /// -[RefreshTokenInvalidSecretException]: refresh token is incorrect, meaning
  ///   it does not refer to the current secret refresh token. This indicates
  ///   either a malfunctioning client or a malicious attempt by someone who has
  ///   obtained the refresh token. In this case the underlying refresh token
  ///   will be deleted, and access to it will expire fully when the last access
  ///   token is elapsed.
  ///
  /// This endpoint is unauthenticated, meaning the client won't include any
  /// authentication information with the call.
  @override
  _ida.Future<_iacc.AuthSuccess> refreshAccessToken({String? refreshToken}) =>
      caller.callServerEndpoint<_iacc.AuthSuccess>(
        'jwtRefresh',
        'refreshAccessToken',
        {'refreshToken': refreshToken},
        authenticated: false,
      );
}

/// This is an example endpoint that returns a greeting message through
/// its [hello] method.
/// {@category Endpoint}
class EndpointGreeting extends _isc.EndpointRef {
  EndpointGreeting(_isc.EndpointCaller caller) : super(caller);

  @override
  String get name => 'greeting';

  /// Returns a personalized greeting message: "Hello {name}".
  _ida.Future<_isjug9ek.Greeting> hello(String name) =>
      caller.callServerEndpoint<_isjug9ek.Greeting>(
        'greeting',
        'hello',
        {'name': name},
      );
}

/// {@category Endpoint}
class EndpointMealRecommendation extends _isc.EndpointRef {
  EndpointMealRecommendation(_isc.EndpointCaller caller) : super(caller);

  @override
  String get name => 'mealRecommendation';

  _ida.Future<_iolhdjxc.MealRecommendation?> getMyMealRecommendation() =>
      caller.callServerEndpoint<_iolhdjxc.MealRecommendation?>(
        'mealRecommendation',
        'getMyMealRecommendation',
        {},
      );

  _ida.Future<List<_iuclxmna.MealOption>> getMyMealOptions() =>
      caller.callServerEndpoint<List<_iuclxmna.MealOption>>(
        'mealRecommendation',
        'getMyMealOptions',
        {},
      );
}

/// {@category Endpoint}
class EndpointFoodEntry extends _isc.EndpointRef {
  EndpointFoodEntry(_isc.EndpointCaller caller) : super(caller);

  @override
  String get name => 'foodEntry';

  _ida.Future<_iztfsiw8.FoodEntry> addFoodEntry(
    String name,
    int calories,
    DateTime consumedAt, {
    _iopqqnyr.FoodPortion? portion,
    String? mealCategory,
    String? requestId,
    int? fdcId,
    double? proteinGrams,
    double? carbohydrateGrams,
    double? fatGrams,
  }) => caller.callServerEndpoint<_iztfsiw8.FoodEntry>(
    'foodEntry',
    'addFoodEntry',
    {
      'name': name,
      'calories': calories,
      'consumedAt': consumedAt,
      'portion': portion,
      'mealCategory': mealCategory,
      'requestId': requestId,
      'fdcId': fdcId,
      'proteinGrams': proteinGrams,
      'carbohydrateGrams': carbohydrateGrams,
      'fatGrams': fatGrams,
    },
  );

  /// Fetch the authenticated user's entries in [day, endExclusive).
  /// The device resolves both local calendar boundaries to UTC, including DST.
  /// Omitting [endExclusive] preserves the UTC-day query for legacy clients.
  _ida.Future<List<_iztfsiw8.FoodEntry>> findFoodEntries(
    DateTime day, {
    DateTime? endExclusive,
  }) => caller.callServerEndpoint<List<_iztfsiw8.FoodEntry>>(
    'foodEntry',
    'findFoodEntries',
    {
      'day': day,
      'endExclusive': endExclusive,
    },
  );

  _ida.Future<_iztfsiw8.FoodEntry?> updateFoodEntry(
    int entryId,
    String name,
    int calories,
    DateTime consumedAt, {
    _iopqqnyr.FoodPortion? portion,
    String? mealCategory,
    int? fdcId,
    double? proteinGrams,
    double? carbohydrateGrams,
    double? fatGrams,
  }) => caller.callServerEndpoint<_iztfsiw8.FoodEntry?>(
    'foodEntry',
    'updateFoodEntry',
    {
      'entryId': entryId,
      'name': name,
      'calories': calories,
      'consumedAt': consumedAt,
      'portion': portion,
      'mealCategory': mealCategory,
      'fdcId': fdcId,
      'proteinGrams': proteinGrams,
      'carbohydrateGrams': carbohydrateGrams,
      'fatGrams': fatGrams,
    },
  );

  _ida.Future<bool> deleteFoodEntry(int entryId) =>
      caller.callServerEndpoint<bool>(
        'foodEntry',
        'deleteFoodEntry',
        {'entryId': entryId},
      );

  _ida.Future<List<_iztfsiw8.FoodEntry>> recentFoods() =>
      caller.callServerEndpoint<List<_iztfsiw8.FoodEntry>>(
        'foodEntry',
        'recentFoods',
        {},
      );
}

/// {@category Endpoint}
class EndpointFoodSearch extends _isc.EndpointRef {
  EndpointFoodSearch(_isc.EndpointCaller caller) : super(caller);

  @override
  String get name => 'foodSearch';

  _ida.Future<_i4zmt1pu.FoodSearchResult> search(String query) =>
      caller.callServerEndpoint<_i4zmt1pu.FoodSearchResult>(
        'foodSearch',
        'search',
        {'query': query},
      );
}

/// {@category Endpoint}
class EndpointMealPlan extends _isc.EndpointRef {
  EndpointMealPlan(_isc.EndpointCaller caller) : super(caller);

  @override
  String get name => 'mealPlan';

  _ida.Future<List<_i6nmifq0.MealPlan>> listPlans() =>
      caller.callServerEndpoint<List<_i6nmifq0.MealPlan>>(
        'mealPlan',
        'listPlans',
        {},
      );

  _ida.Future<_i6nmifq0.MealPlan> createPlan(
    String name, {
    String? requestId,
  }) => caller.callServerEndpoint<_i6nmifq0.MealPlan>(
    'mealPlan',
    'createPlan',
    {
      'name': name,
      'requestId': requestId,
    },
  );

  _ida.Future<_i6nmifq0.MealPlan> renamePlan(
    int planId,
    String name,
  ) => caller.callServerEndpoint<_i6nmifq0.MealPlan>(
    'mealPlan',
    'renamePlan',
    {
      'planId': planId,
      'name': name,
    },
  );

  _ida.Future<bool> deletePlan(int planId) => caller.callServerEndpoint<bool>(
    'mealPlan',
    'deletePlan',
    {'planId': planId},
  );

  _ida.Future<List<_i7hb87o1.MealPlanItem>> items(int planId) =>
      caller.callServerEndpoint<List<_i7hb87o1.MealPlanItem>>(
        'mealPlan',
        'items',
        {'planId': planId},
      );

  _ida.Future<_i6nmifq0.MealPlan> duplicatePlan(
    int planId,
    String name, {
    String? requestId,
  }) => caller.callServerEndpoint<_i6nmifq0.MealPlan>(
    'mealPlan',
    'duplicatePlan',
    {
      'planId': planId,
      'name': name,
      'requestId': requestId,
    },
  );

  _ida.Future<_i7hb87o1.MealPlanItem> addItem(
    int planId,
    int dayOfWeek,
    String mealCategory,
    String name,
    _iopqqnyr.FoodPortion portion, {
    String? recipeSnapshot,
    String? requestId,
  }) => caller.callServerEndpoint<_i7hb87o1.MealPlanItem>(
    'mealPlan',
    'addItem',
    {
      'planId': planId,
      'dayOfWeek': dayOfWeek,
      'mealCategory': mealCategory,
      'name': name,
      'portion': portion,
      'recipeSnapshot': recipeSnapshot,
      'requestId': requestId,
    },
  );

  _ida.Future<_i7hb87o1.MealPlanItem> updateItem(
    int itemId,
    int dayOfWeek,
    String mealCategory,
    String name,
    _iopqqnyr.FoodPortion portion, {
    String? recipeSnapshot,
  }) => caller.callServerEndpoint<_i7hb87o1.MealPlanItem>(
    'mealPlan',
    'updateItem',
    {
      'itemId': itemId,
      'dayOfWeek': dayOfWeek,
      'mealCategory': mealCategory,
      'name': name,
      'portion': portion,
      'recipeSnapshot': recipeSnapshot,
    },
  );

  _ida.Future<bool> deleteItem(int itemId) => caller.callServerEndpoint<bool>(
    'mealPlan',
    'deleteItem',
    {'itemId': itemId},
  );

  _ida.Future<_iztfsiw8.FoodEntry> logItem(
    int itemId,
    DateTime consumedAt,
    String requestId,
  ) => caller.callServerEndpoint<_iztfsiw8.FoodEntry>(
    'mealPlan',
    'logItem',
    {
      'itemId': itemId,
      'consumedAt': consumedAt,
      'requestId': requestId,
    },
  );
}

/// {@category Endpoint}
class EndpointNutrition extends _isc.EndpointRef {
  EndpointNutrition(_isc.EndpointCaller caller) : super(caller);

  @override
  String get name => 'nutrition';

  _ida.Future<List<_iqh4w41s.NutritionResult>> searchFoods(String query) =>
      caller.callServerEndpoint<List<_iqh4w41s.NutritionResult>>(
        'nutrition',
        'searchFoods',
        {'query': query},
      );
}

/// Lets the currently logged-in user manage their DigiGym fitness profile.
/// {@category Endpoint}
class EndpointProfile extends _isc.EndpointRef {
  EndpointProfile(_isc.EndpointCaller caller) : super(caller);

  @override
  String get name => 'profile';

  /// Returns the DigiGym profile for the currently authenticated user.
  _ida.Future<_iz9pf62b.DigiGymUser?> getMyProfile() =>
      caller.callServerEndpoint<_iz9pf62b.DigiGymUser?>(
        'profile',
        'getMyProfile',
        {},
      );

  /// Updates the DigiGym profile of the currently authenticated user.
  _ida.Future<_iz9pf62b.DigiGymUser> updateMyProfile(
    String name,
    int age,
    double height,
    double weight,
    _ir29g2zq.FitnessLevel fitnessLevel,
    _i1zhugzl.FitnessGoal fitnessGoal,
    int workoutTime,
    String dietaryPreference,
    String bodyType,
  ) => caller.callServerEndpoint<_iz9pf62b.DigiGymUser>(
    'profile',
    'updateMyProfile',
    {
      'name': name,
      'age': age,
      'height': height,
      'weight': weight,
      'fitnessLevel': fitnessLevel,
      'fitnessGoal': fitnessGoal,
      'workoutTime': workoutTime,
      'dietaryPreference': dietaryPreference,
      'bodyType': bodyType,
    },
  );

  _ida.Future<_i7ssfes1.FitnessData?> getMyFitnessData() =>
      caller.callServerEndpoint<_i7ssfes1.FitnessData?>(
        'profile',
        'getMyFitnessData',
        {},
      );

  /// Updates the fitness data for the currently authenticated user.
  _ida.Future<_i7ssfes1.FitnessData> updateMyFitnessData(
    _ir29g2zq.FitnessLevel fitnessLevel,
    _i1zhugzl.FitnessGoal fitnessGoal,
  ) => caller.callServerEndpoint<_i7ssfes1.FitnessData>(
    'profile',
    'updateMyFitnessData',
    {
      'fitnessLevel': fitnessLevel,
      'fitnessGoal': fitnessGoal,
    },
  );

  /// Changes the password for the currently authenticated email account.
  _ida.Future<void> changePassword(
    String currentPassword,
    String newPassword,
  ) => caller.callServerEndpoint<void>(
    'profile',
    'changePassword',
    {
      'currentPassword': currentPassword,
      'newPassword': newPassword,
    },
  );
}

/// {@category Endpoint}
class EndpointWorkoutHistory extends _isc.EndpointRef {
  EndpointWorkoutHistory(_isc.EndpointCaller caller) : super(caller);

  @override
  String get name => 'workoutHistory';

  /// Workout 2.0: immutable atomic finalization, with eligibility only. No
  /// streak/XP rewards are issued here or inferred from legacy streak counts.
  _ida.Future<_i15ea23w.WorkoutFinalizationReceipt> finalizeWorkout(
    _i24yqw0d.WorkoutFinalizationRequest request,
  ) => caller.callServerEndpoint<_i15ea23w.WorkoutFinalizationReceipt>(
    'workoutHistory',
    'finalizeWorkout',
    {'request': request},
  );

  _ida.Future<_i15ea23w.WorkoutFinalizationReceipt?> getFinalizationReceipt(
    _isc.UuidValue clientSessionId,
  ) => caller.callServerEndpoint<_i15ea23w.WorkoutFinalizationReceipt?>(
    'workoutHistory',
    'getFinalizationReceipt',
    {'clientSessionId': clientSessionId},
  );

  _ida.Future<_i3xevwuo.WorkoutActivityDetails?> getWorkoutActivity(
    int historyId,
  ) => caller.callServerEndpoint<_i3xevwuo.WorkoutActivityDetails?>(
    'workoutHistory',
    'getWorkoutActivity',
    {'historyId': historyId},
  );

  _ida.Future<_iwms7kgh.CompletedWorkout> completeWorkout(
    String workoutName,
    int durationMinutes,
    String details,
  ) => caller.callServerEndpoint<_iwms7kgh.CompletedWorkout>(
    'workoutHistory',
    'completeWorkout',
    {
      'workoutName': workoutName,
      'durationMinutes': durationMinutes,
      'details': details,
    },
  );

  _ida.Future<List<_iwms7kgh.CompletedWorkout>> getMyWorkoutHistory() =>
      caller.callServerEndpoint<List<_iwms7kgh.CompletedWorkout>>(
        'workoutHistory',
        'getMyWorkoutHistory',
        {},
      );

  _ida.Future<int> deleteMyWorkoutHistory(List<int> workoutIds) =>
      caller.callServerEndpoint<int>(
        'workoutHistory',
        'deleteMyWorkoutHistory',
        {'workoutIds': workoutIds},
      );
}

/// Provides workout recommendations for the authenticated user.
/// {@category Endpoint}
class EndpointWorkoutRecommendation extends _isc.EndpointRef {
  EndpointWorkoutRecommendation(_isc.EndpointCaller caller) : super(caller);

  @override
  String get name => 'workoutRecommendation';

  _ida.Future<_ir4uol1t.WorkoutRecommendation?> getMyWorkoutRecommendation() =>
      caller.callServerEndpoint<_ir4uol1t.WorkoutRecommendation?>(
        'workoutRecommendation',
        'getMyWorkoutRecommendation',
        {},
      );
}

/// Manages the authenticated user's weekly workout schedule.
/// {@category Endpoint}
class EndpointWorkoutSchedule extends _isc.EndpointRef {
  EndpointWorkoutSchedule(_isc.EndpointCaller caller) : super(caller);

  @override
  String get name => 'workoutSchedule';

  /// Returns the saved weekdays, or null if no schedule exists.
  _ida.Future<List<int>?> getMyWorkoutSchedule() =>
      caller.callServerEndpoint<List<int>?>(
        'workoutSchedule',
        'getMyWorkoutSchedule',
        {},
      );

  /// Saves or updates the authenticated user's selected weekdays.
  _ida.Future<List<int>> updateMyWorkoutSchedule(List<int> workoutDays) =>
      caller.callServerEndpoint<List<int>>(
        'workoutSchedule',
        'updateMyWorkoutSchedule',
        {'workoutDays': workoutDays},
      );
}

/// Tracks the authenticated user's consecutive-day workout streak.
/// {@category Endpoint}
class EndpointWorkoutStreak extends _isc.EndpointRef {
  EndpointWorkoutStreak(_isc.EndpointCaller caller) : super(caller);

  @override
  String get name => 'workoutStreak';

  /// Creates or updates the streak for a completed workout and returns it.
  /// Safe to call repeatedly: extra completions on one day change nothing.
  /// Legacy compatibility counter only: this is not evidence of validated
  /// activity. Workout 2.0 eligibility is written exclusively by finalization;
  /// do not issue new rewards from this method or from this counter.
  _ida.Future<int> recordCompletion(String localDay) =>
      caller.callServerEndpoint<int>(
        'workoutStreak',
        'recordCompletion',
        {'localDay': localDay},
      );

  /// Current streak as of [localDay]; 0 if none or a day was missed.
  _ida.Future<int> getMyStreak(String localDay) =>
      caller.callServerEndpoint<int>(
        'workoutStreak',
        'getMyStreak',
        {'localDay': localDay},
      );
}

class Modules {
  Modules(Client client) {
    serverpod_auth_core = _iacc.Caller(client);
    serverpod_auth_idp = _iaic.Caller(client);
  }

  late final _iacc.Caller serverpod_auth_core;

  late final _iaic.Caller serverpod_auth_idp;
}

class Client extends _isc.ServerpodClientShared {
  Client(
    String host, {
    dynamic securityContext,
    Duration? streamingConnectionTimeout,
    Duration? connectionTimeout,
    Function(
      _isc.MethodCallContext,
      Object,
      StackTrace,
    )?
    onFailedCall,
    Function(_isc.MethodCallContext)? onSucceededCall,
    bool? disconnectStreamsOnLostInternetConnection,
    _i85jenna.Client? httpClientOverride,
  }) : super(
         host,
         _il2as5qe.Protocol(),
         securityContext: securityContext,
         streamingConnectionTimeout: streamingConnectionTimeout,
         connectionTimeout: connectionTimeout,
         onFailedCall: onFailedCall,
         onSucceededCall: onSucceededCall,
         disconnectStreamsOnLostInternetConnection:
             disconnectStreamsOnLostInternetConnection,
         httpClientOverride: httpClientOverride,
       ) {
    accountData = EndpointAccountData(this);
    emailIdp = EndpointEmailIdp(this);
    jwtRefresh = EndpointJwtRefresh(this);
    greeting = EndpointGreeting(this);
    mealRecommendation = EndpointMealRecommendation(this);
    foodEntry = EndpointFoodEntry(this);
    foodSearch = EndpointFoodSearch(this);
    mealPlan = EndpointMealPlan(this);
    nutrition = EndpointNutrition(this);
    profile = EndpointProfile(this);
    workoutHistory = EndpointWorkoutHistory(this);
    workoutRecommendation = EndpointWorkoutRecommendation(this);
    workoutSchedule = EndpointWorkoutSchedule(this);
    workoutStreak = EndpointWorkoutStreak(this);
    modules = Modules(this);
  }

  late final EndpointAccountData accountData;

  late final EndpointEmailIdp emailIdp;

  late final EndpointJwtRefresh jwtRefresh;

  late final EndpointGreeting greeting;

  late final EndpointMealRecommendation mealRecommendation;

  late final EndpointFoodEntry foodEntry;

  late final EndpointFoodSearch foodSearch;

  late final EndpointMealPlan mealPlan;

  late final EndpointNutrition nutrition;

  late final EndpointProfile profile;

  late final EndpointWorkoutHistory workoutHistory;

  late final EndpointWorkoutRecommendation workoutRecommendation;

  late final EndpointWorkoutSchedule workoutSchedule;

  late final EndpointWorkoutStreak workoutStreak;

  late final Modules modules;

  @override
  Map<String, _isc.EndpointRef> get endpointRefLookup => {
    'accountData': accountData,
    'emailIdp': emailIdp,
    'jwtRefresh': jwtRefresh,
    'greeting': greeting,
    'mealRecommendation': mealRecommendation,
    'foodEntry': foodEntry,
    'foodSearch': foodSearch,
    'mealPlan': mealPlan,
    'nutrition': nutrition,
    'profile': profile,
    'workoutHistory': workoutHistory,
    'workoutRecommendation': workoutRecommendation,
    'workoutSchedule': workoutSchedule,
    'workoutStreak': workoutStreak,
  };

  @override
  Map<String, _isc.ModuleEndpointCaller> get moduleLookup => {
    'serverpod_auth_core': modules.serverpod_auth_core,
    'serverpod_auth_idp': modules.serverpod_auth_idp,
  };
}

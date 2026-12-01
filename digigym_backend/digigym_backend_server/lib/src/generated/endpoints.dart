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
import 'package:digigym_backend_server/src/generated/nutrition/food_portion.dart'
    as _i8ie6qdw;
import 'package:digigym_backend_server/src/generated/user/fitness_goal.dart'
    as _i4runcty;
import 'package:digigym_backend_server/src/generated/user/fitness_level.dart'
    as _i0de4bt5;
import 'package:digigym_backend_server/src/generated/workout/workout_finalization_request.dart'
    as _immyo6lx;
import 'package:serverpod/serverpod.dart' as _is;
import 'package:serverpod_auth_core_server/serverpod_auth_core_server.dart'
    as _iacs;
import 'package:serverpod_auth_idp_server/serverpod_auth_idp_server.dart'
    as _iais;
import '../account_data/account_data_endpoint.dart' as _i92s9d3n;
import '../auth/email_idp_endpoint.dart' as _iuc1hd5t;
import '../auth/jwt_refresh_endpoint.dart' as _inwq3ztq;
import '../greetings/greeting_endpoint.dart' as _il624ik7;
import '../meal/meal_recommendation_endpoint.dart' as _ix7sbnmc;
import '../nutrition/food_entry_endpoint.dart' as _iou2di2v;
import '../nutrition/food_search_endpoint.dart' as _izzfz23k;
import '../nutrition/meal_plan_endpoint.dart' as _in7d52yt;
import '../nutrition/nutrition_endpoint.dart' as _ixydsl40;
import '../user/profile_endpoint.dart' as _i6a309j1;
import '../workout/workout_history_endpoint.dart' as _i8pjsjqh;
import '../workout/workout_recommendation_endpoint.dart' as _if4v7cf2;
import '../workout/workout_schedule_endpoint.dart' as _ivtspexx;
import '../workout/workout_streak_endpoint.dart' as _i6o0kqpz;

class Endpoints extends _is.EndpointDispatch {
  @override
  void initializeEndpoints(_is.Server server) {
    var endpoints = <String, _is.Endpoint>{
      'accountData': _i92s9d3n.AccountDataEndpoint()
        ..initialize(
          server,
          'accountData',
          null,
        ),
      'emailIdp': _iuc1hd5t.EmailIdpEndpoint()
        ..initialize(
          server,
          'emailIdp',
          null,
        ),
      'jwtRefresh': _inwq3ztq.JwtRefreshEndpoint()
        ..initialize(
          server,
          'jwtRefresh',
          null,
        ),
      'greeting': _il624ik7.GreetingEndpoint()
        ..initialize(
          server,
          'greeting',
          null,
        ),
      'mealRecommendation': _ix7sbnmc.MealRecommendationEndpoint()
        ..initialize(
          server,
          'mealRecommendation',
          null,
        ),
      'foodEntry': _iou2di2v.FoodEntryEndpoint()
        ..initialize(
          server,
          'foodEntry',
          null,
        ),
      'foodSearch': _izzfz23k.FoodSearchEndpoint()
        ..initialize(
          server,
          'foodSearch',
          null,
        ),
      'mealPlan': _in7d52yt.MealPlanEndpoint()
        ..initialize(
          server,
          'mealPlan',
          null,
        ),
      'nutrition': _ixydsl40.NutritionEndpoint()
        ..initialize(
          server,
          'nutrition',
          null,
        ),
      'profile': _i6a309j1.ProfileEndpoint()
        ..initialize(
          server,
          'profile',
          null,
        ),
      'workoutHistory': _i8pjsjqh.WorkoutHistoryEndpoint()
        ..initialize(
          server,
          'workoutHistory',
          null,
        ),
      'workoutRecommendation': _if4v7cf2.WorkoutRecommendationEndpoint()
        ..initialize(
          server,
          'workoutRecommendation',
          null,
        ),
      'workoutSchedule': _ivtspexx.WorkoutScheduleEndpoint()
        ..initialize(
          server,
          'workoutSchedule',
          null,
        ),
      'workoutStreak': _i6o0kqpz.WorkoutStreakEndpoint()
        ..initialize(
          server,
          'workoutStreak',
          null,
        ),
    };
    connectors['accountData'] = _is.EndpointConnector(
      name: 'accountData',
      endpoint: endpoints['accountData']!,
      methodConnectors: {
        'read': _is.MethodConnector(
          name: 'read',
          params: {
            'namespace': _is.ParameterDescription(
              name: 'namespace',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'expectedOwner': _is.ParameterDescription(
              name: 'expectedOwner',
              type: _is.getType<_is.UuidValue>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['accountData'] as _i92s9d3n.AccountDataEndpoint)
                      .read(
                        session,
                        params['namespace'],
                        params['expectedOwner'],
                      ),
        ),
        'write': _is.MethodConnector(
          name: 'write',
          params: {
            'namespace': _is.ParameterDescription(
              name: 'namespace',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'payload': _is.ParameterDescription(
              name: 'payload',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'expectedRevision': _is.ParameterDescription(
              name: 'expectedRevision',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'operationId': _is.ParameterDescription(
              name: 'operationId',
              type: _is.getType<_is.UuidValue>(),
              nullable: false,
            ),
            'expectedOwner': _is.ParameterDescription(
              name: 'expectedOwner',
              type: _is.getType<_is.UuidValue>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['accountData'] as _i92s9d3n.AccountDataEndpoint)
                      .write(
                        session,
                        params['namespace'],
                        params['payload'],
                        params['expectedRevision'],
                        params['operationId'],
                        params['expectedOwner'],
                      ),
        ),
      },
    );
    connectors['emailIdp'] = _is.EndpointConnector(
      name: 'emailIdp',
      endpoint: endpoints['emailIdp']!,
      methodConnectors: {
        'login': _is.MethodConnector(
          name: 'login',
          params: {
            'email': _is.ParameterDescription(
              name: 'email',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'password': _is.ParameterDescription(
              name: 'password',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['emailIdp'] as _iuc1hd5t.EmailIdpEndpoint).login(
                    session,
                    email: params['email'],
                    password: params['password'],
                  ),
        ),
        'startRegistration': _is.MethodConnector(
          name: 'startRegistration',
          params: {
            'email': _is.ParameterDescription(
              name: 'email',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['emailIdp'] as _iuc1hd5t.EmailIdpEndpoint)
                  .startRegistration(
                    session,
                    email: params['email'],
                  ),
        ),
        'verifyRegistrationCode': _is.MethodConnector(
          name: 'verifyRegistrationCode',
          params: {
            'accountRequestId': _is.ParameterDescription(
              name: 'accountRequestId',
              type: _is.getType<_is.UuidValue>(),
              nullable: false,
            ),
            'verificationCode': _is.ParameterDescription(
              name: 'verificationCode',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['emailIdp'] as _iuc1hd5t.EmailIdpEndpoint)
                  .verifyRegistrationCode(
                    session,
                    accountRequestId: params['accountRequestId'],
                    verificationCode: params['verificationCode'],
                  ),
        ),
        'finishRegistration': _is.MethodConnector(
          name: 'finishRegistration',
          params: {
            'registrationToken': _is.ParameterDescription(
              name: 'registrationToken',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'password': _is.ParameterDescription(
              name: 'password',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['emailIdp'] as _iuc1hd5t.EmailIdpEndpoint)
                  .finishRegistration(
                    session,
                    registrationToken: params['registrationToken'],
                    password: params['password'],
                  ),
        ),
        'startPasswordReset': _is.MethodConnector(
          name: 'startPasswordReset',
          params: {
            'email': _is.ParameterDescription(
              name: 'email',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['emailIdp'] as _iuc1hd5t.EmailIdpEndpoint)
                  .startPasswordReset(
                    session,
                    email: params['email'],
                  ),
        ),
        'verifyPasswordResetCode': _is.MethodConnector(
          name: 'verifyPasswordResetCode',
          params: {
            'passwordResetRequestId': _is.ParameterDescription(
              name: 'passwordResetRequestId',
              type: _is.getType<_is.UuidValue>(),
              nullable: false,
            ),
            'verificationCode': _is.ParameterDescription(
              name: 'verificationCode',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['emailIdp'] as _iuc1hd5t.EmailIdpEndpoint)
                  .verifyPasswordResetCode(
                    session,
                    passwordResetRequestId: params['passwordResetRequestId'],
                    verificationCode: params['verificationCode'],
                  ),
        ),
        'finishPasswordReset': _is.MethodConnector(
          name: 'finishPasswordReset',
          params: {
            'finishPasswordResetToken': _is.ParameterDescription(
              name: 'finishPasswordResetToken',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'newPassword': _is.ParameterDescription(
              name: 'newPassword',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['emailIdp'] as _iuc1hd5t.EmailIdpEndpoint)
                  .finishPasswordReset(
                    session,
                    finishPasswordResetToken:
                        params['finishPasswordResetToken'],
                    newPassword: params['newPassword'],
                  ),
        ),
        'hasAccount': _is.MethodConnector(
          name: 'hasAccount',
          params: {},
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['emailIdp'] as _iuc1hd5t.EmailIdpEndpoint)
                  .hasAccount(session),
        ),
      },
    );
    connectors['jwtRefresh'] = _is.EndpointConnector(
      name: 'jwtRefresh',
      endpoint: endpoints['jwtRefresh']!,
      methodConnectors: {
        'refreshAccessToken': _is.MethodConnector(
          name: 'refreshAccessToken',
          params: {
            'refreshToken': _is.ParameterDescription(
              name: 'refreshToken',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['jwtRefresh'] as _inwq3ztq.JwtRefreshEndpoint)
                      .refreshAccessToken(
                        session,
                        refreshToken: params['refreshToken'],
                      ),
        ),
      },
    );
    connectors['greeting'] = _is.EndpointConnector(
      name: 'greeting',
      endpoint: endpoints['greeting']!,
      methodConnectors: {
        'hello': _is.MethodConnector(
          name: 'hello',
          params: {
            'name': _is.ParameterDescription(
              name: 'name',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['greeting'] as _il624ik7.GreetingEndpoint).hello(
                    session,
                    params['name'],
                  ),
        ),
      },
    );
    connectors['mealRecommendation'] = _is.EndpointConnector(
      name: 'mealRecommendation',
      endpoint: endpoints['mealRecommendation']!,
      methodConnectors: {
        'getMyMealRecommendation': _is.MethodConnector(
          name: 'getMyMealRecommendation',
          params: {},
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['mealRecommendation']
                          as _ix7sbnmc.MealRecommendationEndpoint)
                      .getMyMealRecommendation(session),
        ),
        'getMyMealOptions': _is.MethodConnector(
          name: 'getMyMealOptions',
          params: {},
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['mealRecommendation']
                          as _ix7sbnmc.MealRecommendationEndpoint)
                      .getMyMealOptions(session),
        ),
      },
    );
    connectors['foodEntry'] = _is.EndpointConnector(
      name: 'foodEntry',
      endpoint: endpoints['foodEntry']!,
      methodConnectors: {
        'addFoodEntry': _is.MethodConnector(
          name: 'addFoodEntry',
          params: {
            'name': _is.ParameterDescription(
              name: 'name',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'calories': _is.ParameterDescription(
              name: 'calories',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'consumedAt': _is.ParameterDescription(
              name: 'consumedAt',
              type: _is.getType<DateTime>(),
              nullable: false,
            ),
            'portion': _is.ParameterDescription(
              name: 'portion',
              type: _is.getType<_i8ie6qdw.FoodPortion?>(),
              nullable: true,
            ),
            'mealCategory': _is.ParameterDescription(
              name: 'mealCategory',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'requestId': _is.ParameterDescription(
              name: 'requestId',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'fdcId': _is.ParameterDescription(
              name: 'fdcId',
              type: _is.getType<int?>(),
              nullable: true,
            ),
            'proteinGrams': _is.ParameterDescription(
              name: 'proteinGrams',
              type: _is.getType<double?>(),
              nullable: true,
            ),
            'carbohydrateGrams': _is.ParameterDescription(
              name: 'carbohydrateGrams',
              type: _is.getType<double?>(),
              nullable: true,
            ),
            'fatGrams': _is.ParameterDescription(
              name: 'fatGrams',
              type: _is.getType<double?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['foodEntry'] as _iou2di2v.FoodEntryEndpoint)
                  .addFoodEntry(
                    session,
                    params['name'],
                    params['calories'],
                    params['consumedAt'],
                    portion: params['portion'],
                    mealCategory: params['mealCategory'],
                    requestId: params['requestId'],
                    fdcId: params['fdcId'],
                    proteinGrams: params['proteinGrams'],
                    carbohydrateGrams: params['carbohydrateGrams'],
                    fatGrams: params['fatGrams'],
                  ),
        ),
        'findFoodEntries': _is.MethodConnector(
          name: 'findFoodEntries',
          params: {
            'day': _is.ParameterDescription(
              name: 'day',
              type: _is.getType<DateTime>(),
              nullable: false,
            ),
            'endExclusive': _is.ParameterDescription(
              name: 'endExclusive',
              type: _is.getType<DateTime?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['foodEntry'] as _iou2di2v.FoodEntryEndpoint)
                  .findFoodEntries(
                    session,
                    params['day'],
                    endExclusive: params['endExclusive'],
                  ),
        ),
        'updateFoodEntry': _is.MethodConnector(
          name: 'updateFoodEntry',
          params: {
            'entryId': _is.ParameterDescription(
              name: 'entryId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'name': _is.ParameterDescription(
              name: 'name',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'calories': _is.ParameterDescription(
              name: 'calories',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'consumedAt': _is.ParameterDescription(
              name: 'consumedAt',
              type: _is.getType<DateTime>(),
              nullable: false,
            ),
            'portion': _is.ParameterDescription(
              name: 'portion',
              type: _is.getType<_i8ie6qdw.FoodPortion?>(),
              nullable: true,
            ),
            'mealCategory': _is.ParameterDescription(
              name: 'mealCategory',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'fdcId': _is.ParameterDescription(
              name: 'fdcId',
              type: _is.getType<int?>(),
              nullable: true,
            ),
            'proteinGrams': _is.ParameterDescription(
              name: 'proteinGrams',
              type: _is.getType<double?>(),
              nullable: true,
            ),
            'carbohydrateGrams': _is.ParameterDescription(
              name: 'carbohydrateGrams',
              type: _is.getType<double?>(),
              nullable: true,
            ),
            'fatGrams': _is.ParameterDescription(
              name: 'fatGrams',
              type: _is.getType<double?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['foodEntry'] as _iou2di2v.FoodEntryEndpoint)
                  .updateFoodEntry(
                    session,
                    params['entryId'],
                    params['name'],
                    params['calories'],
                    params['consumedAt'],
                    portion: params['portion'],
                    mealCategory: params['mealCategory'],
                    fdcId: params['fdcId'],
                    proteinGrams: params['proteinGrams'],
                    carbohydrateGrams: params['carbohydrateGrams'],
                    fatGrams: params['fatGrams'],
                  ),
        ),
        'deleteFoodEntry': _is.MethodConnector(
          name: 'deleteFoodEntry',
          params: {
            'entryId': _is.ParameterDescription(
              name: 'entryId',
              type: _is.getType<int>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['foodEntry'] as _iou2di2v.FoodEntryEndpoint)
                  .deleteFoodEntry(
                    session,
                    params['entryId'],
                  ),
        ),
        'recentFoods': _is.MethodConnector(
          name: 'recentFoods',
          params: {},
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['foodEntry'] as _iou2di2v.FoodEntryEndpoint)
                  .recentFoods(session),
        ),
      },
    );
    connectors['foodSearch'] = _is.EndpointConnector(
      name: 'foodSearch',
      endpoint: endpoints['foodSearch']!,
      methodConnectors: {
        'search': _is.MethodConnector(
          name: 'search',
          params: {
            'query': _is.ParameterDescription(
              name: 'query',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['foodSearch'] as _izzfz23k.FoodSearchEndpoint)
                      .search(
                        session,
                        params['query'],
                      ),
        ),
      },
    );
    connectors['mealPlan'] = _is.EndpointConnector(
      name: 'mealPlan',
      endpoint: endpoints['mealPlan']!,
      methodConnectors: {
        'listPlans': _is.MethodConnector(
          name: 'listPlans',
          params: {},
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['mealPlan'] as _in7d52yt.MealPlanEndpoint)
                  .listPlans(session),
        ),
        'createPlan': _is.MethodConnector(
          name: 'createPlan',
          params: {
            'name': _is.ParameterDescription(
              name: 'name',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'requestId': _is.ParameterDescription(
              name: 'requestId',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['mealPlan'] as _in7d52yt.MealPlanEndpoint)
                  .createPlan(
                    session,
                    params['name'],
                    requestId: params['requestId'],
                  ),
        ),
        'renamePlan': _is.MethodConnector(
          name: 'renamePlan',
          params: {
            'planId': _is.ParameterDescription(
              name: 'planId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'name': _is.ParameterDescription(
              name: 'name',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['mealPlan'] as _in7d52yt.MealPlanEndpoint)
                  .renamePlan(
                    session,
                    params['planId'],
                    params['name'],
                  ),
        ),
        'deletePlan': _is.MethodConnector(
          name: 'deletePlan',
          params: {
            'planId': _is.ParameterDescription(
              name: 'planId',
              type: _is.getType<int>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['mealPlan'] as _in7d52yt.MealPlanEndpoint)
                  .deletePlan(
                    session,
                    params['planId'],
                  ),
        ),
        'items': _is.MethodConnector(
          name: 'items',
          params: {
            'planId': _is.ParameterDescription(
              name: 'planId',
              type: _is.getType<int>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['mealPlan'] as _in7d52yt.MealPlanEndpoint).items(
                    session,
                    params['planId'],
                  ),
        ),
        'duplicatePlan': _is.MethodConnector(
          name: 'duplicatePlan',
          params: {
            'planId': _is.ParameterDescription(
              name: 'planId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'name': _is.ParameterDescription(
              name: 'name',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'requestId': _is.ParameterDescription(
              name: 'requestId',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['mealPlan'] as _in7d52yt.MealPlanEndpoint)
                  .duplicatePlan(
                    session,
                    params['planId'],
                    params['name'],
                    requestId: params['requestId'],
                  ),
        ),
        'addItem': _is.MethodConnector(
          name: 'addItem',
          params: {
            'planId': _is.ParameterDescription(
              name: 'planId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'dayOfWeek': _is.ParameterDescription(
              name: 'dayOfWeek',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'mealCategory': _is.ParameterDescription(
              name: 'mealCategory',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'name': _is.ParameterDescription(
              name: 'name',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'portion': _is.ParameterDescription(
              name: 'portion',
              type: _is.getType<_i8ie6qdw.FoodPortion>(),
              nullable: false,
            ),
            'recipeSnapshot': _is.ParameterDescription(
              name: 'recipeSnapshot',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'requestId': _is.ParameterDescription(
              name: 'requestId',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['mealPlan'] as _in7d52yt.MealPlanEndpoint).addItem(
                    session,
                    params['planId'],
                    params['dayOfWeek'],
                    params['mealCategory'],
                    params['name'],
                    params['portion'],
                    recipeSnapshot: params['recipeSnapshot'],
                    requestId: params['requestId'],
                  ),
        ),
        'updateItem': _is.MethodConnector(
          name: 'updateItem',
          params: {
            'itemId': _is.ParameterDescription(
              name: 'itemId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'dayOfWeek': _is.ParameterDescription(
              name: 'dayOfWeek',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'mealCategory': _is.ParameterDescription(
              name: 'mealCategory',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'name': _is.ParameterDescription(
              name: 'name',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'portion': _is.ParameterDescription(
              name: 'portion',
              type: _is.getType<_i8ie6qdw.FoodPortion>(),
              nullable: false,
            ),
            'recipeSnapshot': _is.ParameterDescription(
              name: 'recipeSnapshot',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['mealPlan'] as _in7d52yt.MealPlanEndpoint)
                  .updateItem(
                    session,
                    params['itemId'],
                    params['dayOfWeek'],
                    params['mealCategory'],
                    params['name'],
                    params['portion'],
                    recipeSnapshot: params['recipeSnapshot'],
                  ),
        ),
        'deleteItem': _is.MethodConnector(
          name: 'deleteItem',
          params: {
            'itemId': _is.ParameterDescription(
              name: 'itemId',
              type: _is.getType<int>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['mealPlan'] as _in7d52yt.MealPlanEndpoint)
                  .deleteItem(
                    session,
                    params['itemId'],
                  ),
        ),
        'logItem': _is.MethodConnector(
          name: 'logItem',
          params: {
            'itemId': _is.ParameterDescription(
              name: 'itemId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'consumedAt': _is.ParameterDescription(
              name: 'consumedAt',
              type: _is.getType<DateTime>(),
              nullable: false,
            ),
            'requestId': _is.ParameterDescription(
              name: 'requestId',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['mealPlan'] as _in7d52yt.MealPlanEndpoint).logItem(
                    session,
                    params['itemId'],
                    params['consumedAt'],
                    params['requestId'],
                  ),
        ),
      },
    );
    connectors['nutrition'] = _is.EndpointConnector(
      name: 'nutrition',
      endpoint: endpoints['nutrition']!,
      methodConnectors: {
        'searchFoods': _is.MethodConnector(
          name: 'searchFoods',
          params: {
            'query': _is.ParameterDescription(
              name: 'query',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['nutrition'] as _ixydsl40.NutritionEndpoint)
                  .searchFoods(
                    session,
                    params['query'],
                  ),
        ),
      },
    );
    connectors['profile'] = _is.EndpointConnector(
      name: 'profile',
      endpoint: endpoints['profile']!,
      methodConnectors: {
        'getMyProfile': _is.MethodConnector(
          name: 'getMyProfile',
          params: {},
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['profile'] as _i6a309j1.ProfileEndpoint)
                  .getMyProfile(session),
        ),
        'updateMyProfile': _is.MethodConnector(
          name: 'updateMyProfile',
          params: {
            'name': _is.ParameterDescription(
              name: 'name',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'age': _is.ParameterDescription(
              name: 'age',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'height': _is.ParameterDescription(
              name: 'height',
              type: _is.getType<double>(),
              nullable: false,
            ),
            'weight': _is.ParameterDescription(
              name: 'weight',
              type: _is.getType<double>(),
              nullable: false,
            ),
            'fitnessLevel': _is.ParameterDescription(
              name: 'fitnessLevel',
              type: _is.getType<_i0de4bt5.FitnessLevel>(),
              nullable: false,
            ),
            'fitnessGoal': _is.ParameterDescription(
              name: 'fitnessGoal',
              type: _is.getType<_i4runcty.FitnessGoal>(),
              nullable: false,
            ),
            'workoutTime': _is.ParameterDescription(
              name: 'workoutTime',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'dietaryPreference': _is.ParameterDescription(
              name: 'dietaryPreference',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'bodyType': _is.ParameterDescription(
              name: 'bodyType',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['profile'] as _i6a309j1.ProfileEndpoint)
                  .updateMyProfile(
                    session,
                    params['name'],
                    params['age'],
                    params['height'],
                    params['weight'],
                    params['fitnessLevel'],
                    params['fitnessGoal'],
                    params['workoutTime'],
                    params['dietaryPreference'],
                    params['bodyType'],
                  ),
        ),
        'getMyFitnessData': _is.MethodConnector(
          name: 'getMyFitnessData',
          params: {},
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['profile'] as _i6a309j1.ProfileEndpoint)
                  .getMyFitnessData(session),
        ),
        'updateMyFitnessData': _is.MethodConnector(
          name: 'updateMyFitnessData',
          params: {
            'fitnessLevel': _is.ParameterDescription(
              name: 'fitnessLevel',
              type: _is.getType<_i0de4bt5.FitnessLevel>(),
              nullable: false,
            ),
            'fitnessGoal': _is.ParameterDescription(
              name: 'fitnessGoal',
              type: _is.getType<_i4runcty.FitnessGoal>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['profile'] as _i6a309j1.ProfileEndpoint)
                  .updateMyFitnessData(
                    session,
                    params['fitnessLevel'],
                    params['fitnessGoal'],
                  ),
        ),
        'changePassword': _is.MethodConnector(
          name: 'changePassword',
          params: {
            'currentPassword': _is.ParameterDescription(
              name: 'currentPassword',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'newPassword': _is.ParameterDescription(
              name: 'newPassword',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['profile'] as _i6a309j1.ProfileEndpoint)
                  .changePassword(
                    session,
                    params['currentPassword'],
                    params['newPassword'],
                  ),
        ),
      },
    );
    connectors['workoutHistory'] = _is.EndpointConnector(
      name: 'workoutHistory',
      endpoint: endpoints['workoutHistory']!,
      methodConnectors: {
        'finalizeWorkout': _is.MethodConnector(
          name: 'finalizeWorkout',
          params: {
            'request': _is.ParameterDescription(
              name: 'request',
              type: _is.getType<_immyo6lx.WorkoutFinalizationRequest>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['workoutHistory']
                          as _i8pjsjqh.WorkoutHistoryEndpoint)
                      .finalizeWorkout(
                        session,
                        params['request'],
                      ),
        ),
        'getFinalizationReceipt': _is.MethodConnector(
          name: 'getFinalizationReceipt',
          params: {
            'clientSessionId': _is.ParameterDescription(
              name: 'clientSessionId',
              type: _is.getType<_is.UuidValue>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['workoutHistory']
                          as _i8pjsjqh.WorkoutHistoryEndpoint)
                      .getFinalizationReceipt(
                        session,
                        params['clientSessionId'],
                      ),
        ),
        'getWorkoutActivity': _is.MethodConnector(
          name: 'getWorkoutActivity',
          params: {
            'historyId': _is.ParameterDescription(
              name: 'historyId',
              type: _is.getType<int>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['workoutHistory']
                          as _i8pjsjqh.WorkoutHistoryEndpoint)
                      .getWorkoutActivity(
                        session,
                        params['historyId'],
                      ),
        ),
        'completeWorkout': _is.MethodConnector(
          name: 'completeWorkout',
          params: {
            'workoutName': _is.ParameterDescription(
              name: 'workoutName',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'durationMinutes': _is.ParameterDescription(
              name: 'durationMinutes',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'details': _is.ParameterDescription(
              name: 'details',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['workoutHistory']
                          as _i8pjsjqh.WorkoutHistoryEndpoint)
                      .completeWorkout(
                        session,
                        params['workoutName'],
                        params['durationMinutes'],
                        params['details'],
                      ),
        ),
        'getMyWorkoutHistory': _is.MethodConnector(
          name: 'getMyWorkoutHistory',
          params: {},
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['workoutHistory']
                          as _i8pjsjqh.WorkoutHistoryEndpoint)
                      .getMyWorkoutHistory(session),
        ),
        'deleteMyWorkoutHistory': _is.MethodConnector(
          name: 'deleteMyWorkoutHistory',
          params: {
            'workoutIds': _is.ParameterDescription(
              name: 'workoutIds',
              type: _is.getType<List<int>>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['workoutHistory']
                          as _i8pjsjqh.WorkoutHistoryEndpoint)
                      .deleteMyWorkoutHistory(
                        session,
                        params['workoutIds'],
                      ),
        ),
      },
    );
    connectors['workoutRecommendation'] = _is.EndpointConnector(
      name: 'workoutRecommendation',
      endpoint: endpoints['workoutRecommendation']!,
      methodConnectors: {
        'getMyWorkoutRecommendation': _is.MethodConnector(
          name: 'getMyWorkoutRecommendation',
          params: {},
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['workoutRecommendation']
                          as _if4v7cf2.WorkoutRecommendationEndpoint)
                      .getMyWorkoutRecommendation(session),
        ),
      },
    );
    connectors['workoutSchedule'] = _is.EndpointConnector(
      name: 'workoutSchedule',
      endpoint: endpoints['workoutSchedule']!,
      methodConnectors: {
        'getMyWorkoutSchedule': _is.MethodConnector(
          name: 'getMyWorkoutSchedule',
          params: {},
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['workoutSchedule']
                          as _ivtspexx.WorkoutScheduleEndpoint)
                      .getMyWorkoutSchedule(session),
        ),
        'updateMyWorkoutSchedule': _is.MethodConnector(
          name: 'updateMyWorkoutSchedule',
          params: {
            'workoutDays': _is.ParameterDescription(
              name: 'workoutDays',
              type: _is.getType<List<int>>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['workoutSchedule']
                          as _ivtspexx.WorkoutScheduleEndpoint)
                      .updateMyWorkoutSchedule(
                        session,
                        params['workoutDays'],
                      ),
        ),
      },
    );
    connectors['workoutStreak'] = _is.EndpointConnector(
      name: 'workoutStreak',
      endpoint: endpoints['workoutStreak']!,
      methodConnectors: {
        'recordCompletion': _is.MethodConnector(
          name: 'recordCompletion',
          params: {
            'localDay': _is.ParameterDescription(
              name: 'localDay',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['workoutStreak']
                          as _i6o0kqpz.WorkoutStreakEndpoint)
                      .recordCompletion(
                        session,
                        params['localDay'],
                      ),
        ),
        'getMyStreak': _is.MethodConnector(
          name: 'getMyStreak',
          params: {
            'localDay': _is.ParameterDescription(
              name: 'localDay',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['workoutStreak']
                          as _i6o0kqpz.WorkoutStreakEndpoint)
                      .getMyStreak(
                        session,
                        params['localDay'],
                      ),
        ),
      },
    );
    modules['serverpod_auth_core'] = _iacs.Endpoints()
      ..initializeEndpoints(server);
    modules['serverpod_auth_idp'] = _iais.Endpoints()
      ..initializeEndpoints(server);
  }
}

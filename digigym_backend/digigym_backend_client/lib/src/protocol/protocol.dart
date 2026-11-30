/* AUTOMATICALLY GENERATED CODE DO NOT MODIFY */
/*   To generate run: "serverpod generate"    */

// ignore_for_file: implementation_imports
// ignore_for_file: library_private_types_in_public_api
// ignore_for_file: non_constant_identifier_names
// ignore_for_file: public_member_api_docs
// ignore_for_file: type_literal_in_constant_pattern
// ignore_for_file: use_super_parameters
// ignore_for_file: invalid_use_of_internal_member
// ignore_for_file: dead_code, unnecessary_type_check

// ignore_for_file: no_leading_underscores_for_library_prefixes
import 'package:digigym_backend_client/src/protocol/meal/meal_options.dart'
    as _iuclxmna;
import 'package:digigym_backend_client/src/protocol/nutrition/food_entry.dart'
    as _iztfsiw8;
import 'package:digigym_backend_client/src/protocol/nutrition/meal_plan.dart'
    as _i6nmifq0;
import 'package:digigym_backend_client/src/protocol/nutrition/meal_plan_item.dart'
    as _i7hb87o1;
import 'package:digigym_backend_client/src/protocol/nutrition/nutrition_result.dart'
    as _iqh4w41s;
import 'package:digigym_backend_client/src/protocol/workout/completed_workout.dart'
    as _iwms7kgh;
import 'package:serverpod_auth_core_client/serverpod_auth_core_client.dart'
    as _iacc;
import 'package:serverpod_auth_idp_client/serverpod_auth_idp_client.dart'
    as _iaic;
import 'package:serverpod_client/serverpod_client.dart' as _isc;
import 'account_data/account_document.dart' as _ieas39te;
import 'account_data/account_write_result.dart' as _i6mf28vw;
import 'fitness/fitness_data.dart' as _isdrmxyn;
import 'greetings/greeting.dart' as _izw8z7ou;
import 'meal/ingredient_unit.dart' as _ija8s0hd;
import 'meal/meal_ingredient_opt.dart' as _iy37bkub;
import 'meal/meal_options.dart' as _ia9a4p3p;
import 'meal/meal_recommendation.dart' as _icj2h90j;
import 'nutrition/food_entry.dart' as _iyluxuq6;
import 'nutrition/food_portion.dart' as _i9kz13us;
import 'nutrition/food_search_food.dart' as _iz9zfb9z;
import 'nutrition/food_search_result.dart' as _i1morkk7;
import 'nutrition/meal_plan.dart' as _ikszzehe;
import 'nutrition/meal_plan_item.dart' as _i8kk9y0v;
import 'nutrition/nutrition_result.dart' as _iypwz1bo;
import 'user/fitness_goal.dart' as _ifss0aho;
import 'user/fitness_level.dart' as _ifclzg6e;
import 'user/user.dart' as _izvcgnx4;
import 'workout/completed_workout.dart' as _ikkxl43r;
import 'workout/workout_activity_details.dart' as _iszyrx8l;
import 'workout/workout_exercise_kind.dart' as _im560oab;
import 'workout/workout_exercise_plan.dart' as _ie0bu7gk;
import 'workout/workout_exercise_record.dart' as _i0zlyobz;
import 'workout/workout_finalization_exception.dart' as _iaseiu0a;
import 'workout/workout_finalization_receipt.dart' as _icom2u6k;
import 'workout/workout_finalization_request.dart' as _ieifwue3;
import 'workout/workout_load_kind.dart' as _ic5in80v;
import 'workout/workout_outcome.dart' as _imufbol6;
import 'workout/workout_recommendation.dart' as _izdon4ck;
import 'workout/workout_schedule.dart' as _ikxcc35h;
import 'workout/workout_set_input.dart' as _ie2t6c3a;
import 'workout/workout_set_record.dart' as _i06au71p;
import 'workout/workout_set_type.dart' as _iluy1y96;
import 'workout/workout_streak.dart' as _iext2gyt;
import 'workout/workout_weight_unit.dart' as _ik746a0h;
export 'account_data/account_document.dart';
export 'account_data/account_write_result.dart';
export 'fitness/fitness_data.dart';
export 'greetings/greeting.dart';
export 'meal/ingredient_unit.dart';
export 'meal/meal_ingredient_opt.dart';
export 'meal/meal_options.dart';
export 'meal/meal_recommendation.dart';
export 'nutrition/food_entry.dart';
export 'nutrition/food_portion.dart';
export 'nutrition/food_search_food.dart';
export 'nutrition/food_search_result.dart';
export 'nutrition/meal_plan.dart';
export 'nutrition/meal_plan_item.dart';
export 'nutrition/nutrition_result.dart';
export 'user/fitness_goal.dart';
export 'user/fitness_level.dart';
export 'user/user.dart';
export 'workout/completed_workout.dart';
export 'workout/workout_activity_details.dart';
export 'workout/workout_exercise_kind.dart';
export 'workout/workout_exercise_plan.dart';
export 'workout/workout_exercise_record.dart';
export 'workout/workout_finalization_exception.dart';
export 'workout/workout_finalization_receipt.dart';
export 'workout/workout_finalization_request.dart';
export 'workout/workout_load_kind.dart';
export 'workout/workout_outcome.dart';
export 'workout/workout_recommendation.dart';
export 'workout/workout_schedule.dart';
export 'workout/workout_set_input.dart';
export 'workout/workout_set_record.dart';
export 'workout/workout_set_type.dart';
export 'workout/workout_streak.dart';
export 'workout/workout_weight_unit.dart';
export 'client.dart';

class Protocol extends _isc.SerializationManager {
  Protocol._();

  factory Protocol() => _instance;

  static final Protocol _instance = Protocol._().._registerHostProtocols();

  static String? getClassNameFromObjectJson(dynamic data) {
    if (data is! Map) return null;
    final className = data['__className__'] as String?;
    return className;
  }

  @override
  T deserialize<T>(
    dynamic data, [
    Type? t,
  ]) {
    t ??= T;

    final dataClassName = getClassNameFromObjectJson(data);
    if (dataClassName != null && dataClassName != getClassNameForType(t)) {
      try {
        return deserializeByClassName({
          'className': dataClassName,
          'data': data,
        });
      } on _isc.DeserializationClassNameNotFoundException catch (_) {
        // If the className is not recognized (e.g., older client receiving
        // data with a new subtype), fall back to deserializing without the
        // className, using the expected type T.
      }
    }

    if (t == _ieas39te.AccountDocument) {
      return _ieas39te.AccountDocument.fromJson(data) as T;
    }
    if (t == _i6mf28vw.AccountWriteResult) {
      return _i6mf28vw.AccountWriteResult.fromJson(data) as T;
    }
    if (t == _isdrmxyn.FitnessData) {
      return _isdrmxyn.FitnessData.fromJson(data) as T;
    }
    if (t == _izw8z7ou.Greeting) {
      return _izw8z7ou.Greeting.fromJson(data) as T;
    }
    if (t == _ija8s0hd.IngredientUnit) {
      return _ija8s0hd.IngredientUnit.fromJson(data) as T;
    }
    if (t == _iy37bkub.MealIngredientOption) {
      return _iy37bkub.MealIngredientOption.fromJson(data) as T;
    }
    if (t == _ia9a4p3p.MealOption) {
      return _ia9a4p3p.MealOption.fromJson(data) as T;
    }
    if (t == _icj2h90j.MealRecommendation) {
      return _icj2h90j.MealRecommendation.fromJson(data) as T;
    }
    if (t == _iyluxuq6.FoodEntry) {
      return _iyluxuq6.FoodEntry.fromJson(data) as T;
    }
    if (t == _i9kz13us.FoodPortion) {
      return _i9kz13us.FoodPortion.fromJson(data) as T;
    }
    if (t == _iz9zfb9z.FoodSearchFood) {
      return _iz9zfb9z.FoodSearchFood.fromJson(data) as T;
    }
    if (t == _i1morkk7.FoodSearchResult) {
      return _i1morkk7.FoodSearchResult.fromJson(data) as T;
    }
    if (t == _ikszzehe.MealPlan) {
      return _ikszzehe.MealPlan.fromJson(data) as T;
    }
    if (t == _i8kk9y0v.MealPlanItem) {
      return _i8kk9y0v.MealPlanItem.fromJson(data) as T;
    }
    if (t == _iypwz1bo.NutritionResult) {
      return _iypwz1bo.NutritionResult.fromJson(data) as T;
    }
    if (t == _ifss0aho.FitnessGoal) {
      return _ifss0aho.FitnessGoal.fromJson(data) as T;
    }
    if (t == _ifclzg6e.FitnessLevel) {
      return _ifclzg6e.FitnessLevel.fromJson(data) as T;
    }
    if (t == _izvcgnx4.DigiGymUser) {
      return _izvcgnx4.DigiGymUser.fromJson(data) as T;
    }
    if (t == _ikkxl43r.CompletedWorkout) {
      return _ikkxl43r.CompletedWorkout.fromJson(data) as T;
    }
    if (t == _iszyrx8l.WorkoutActivityDetails) {
      return _iszyrx8l.WorkoutActivityDetails.fromJson(data) as T;
    }
    if (t == _im560oab.WorkoutExerciseKind) {
      return _im560oab.WorkoutExerciseKind.fromJson(data) as T;
    }
    if (t == _ie0bu7gk.WorkoutExercisePlan) {
      return _ie0bu7gk.WorkoutExercisePlan.fromJson(data) as T;
    }
    if (t == _i0zlyobz.WorkoutExerciseRecord) {
      return _i0zlyobz.WorkoutExerciseRecord.fromJson(data) as T;
    }
    if (t == _iaseiu0a.WorkoutFinalizationException) {
      return _iaseiu0a.WorkoutFinalizationException.fromJson(data) as T;
    }
    if (t == _icom2u6k.WorkoutFinalizationReceipt) {
      return _icom2u6k.WorkoutFinalizationReceipt.fromJson(data) as T;
    }
    if (t == _ieifwue3.WorkoutFinalizationRequest) {
      return _ieifwue3.WorkoutFinalizationRequest.fromJson(data) as T;
    }
    if (t == _ic5in80v.WorkoutLoadKind) {
      return _ic5in80v.WorkoutLoadKind.fromJson(data) as T;
    }
    if (t == _imufbol6.WorkoutOutcome) {
      return _imufbol6.WorkoutOutcome.fromJson(data) as T;
    }
    if (t == _izdon4ck.WorkoutRecommendation) {
      return _izdon4ck.WorkoutRecommendation.fromJson(data) as T;
    }
    if (t == _ikxcc35h.WorkoutSchedule) {
      return _ikxcc35h.WorkoutSchedule.fromJson(data) as T;
    }
    if (t == _ie2t6c3a.WorkoutSetInput) {
      return _ie2t6c3a.WorkoutSetInput.fromJson(data) as T;
    }
    if (t == _i06au71p.WorkoutSetRecord) {
      return _i06au71p.WorkoutSetRecord.fromJson(data) as T;
    }
    if (t == _iluy1y96.WorkoutSetType) {
      return _iluy1y96.WorkoutSetType.fromJson(data) as T;
    }
    if (t == _iext2gyt.WorkoutStreak) {
      return _iext2gyt.WorkoutStreak.fromJson(data) as T;
    }
    if (t == _ik746a0h.WorkoutWeightUnit) {
      return _ik746a0h.WorkoutWeightUnit.fromJson(data) as T;
    }
    if (t == _isc.getType<_ieas39te.AccountDocument?>()) {
      return (data != null ? _ieas39te.AccountDocument.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_i6mf28vw.AccountWriteResult?>()) {
      return (data != null ? _i6mf28vw.AccountWriteResult.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_isdrmxyn.FitnessData?>()) {
      return (data != null ? _isdrmxyn.FitnessData.fromJson(data) : null) as T;
    }
    if (t == _isc.getType<_izw8z7ou.Greeting?>()) {
      return (data != null ? _izw8z7ou.Greeting.fromJson(data) : null) as T;
    }
    if (t == _isc.getType<_ija8s0hd.IngredientUnit?>()) {
      return (data != null ? _ija8s0hd.IngredientUnit.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_iy37bkub.MealIngredientOption?>()) {
      return (data != null
              ? _iy37bkub.MealIngredientOption.fromJson(data)
              : null)
          as T;
    }
    if (t == _isc.getType<_ia9a4p3p.MealOption?>()) {
      return (data != null ? _ia9a4p3p.MealOption.fromJson(data) : null) as T;
    }
    if (t == _isc.getType<_icj2h90j.MealRecommendation?>()) {
      return (data != null ? _icj2h90j.MealRecommendation.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_iyluxuq6.FoodEntry?>()) {
      return (data != null ? _iyluxuq6.FoodEntry.fromJson(data) : null) as T;
    }
    if (t == _isc.getType<_i9kz13us.FoodPortion?>()) {
      return (data != null ? _i9kz13us.FoodPortion.fromJson(data) : null) as T;
    }
    if (t == _isc.getType<_iz9zfb9z.FoodSearchFood?>()) {
      return (data != null ? _iz9zfb9z.FoodSearchFood.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_i1morkk7.FoodSearchResult?>()) {
      return (data != null ? _i1morkk7.FoodSearchResult.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_ikszzehe.MealPlan?>()) {
      return (data != null ? _ikszzehe.MealPlan.fromJson(data) : null) as T;
    }
    if (t == _isc.getType<_i8kk9y0v.MealPlanItem?>()) {
      return (data != null ? _i8kk9y0v.MealPlanItem.fromJson(data) : null) as T;
    }
    if (t == _isc.getType<_iypwz1bo.NutritionResult?>()) {
      return (data != null ? _iypwz1bo.NutritionResult.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_ifss0aho.FitnessGoal?>()) {
      return (data != null ? _ifss0aho.FitnessGoal.fromJson(data) : null) as T;
    }
    if (t == _isc.getType<_ifclzg6e.FitnessLevel?>()) {
      return (data != null ? _ifclzg6e.FitnessLevel.fromJson(data) : null) as T;
    }
    if (t == _isc.getType<_izvcgnx4.DigiGymUser?>()) {
      return (data != null ? _izvcgnx4.DigiGymUser.fromJson(data) : null) as T;
    }
    if (t == _isc.getType<_ikkxl43r.CompletedWorkout?>()) {
      return (data != null ? _ikkxl43r.CompletedWorkout.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_iszyrx8l.WorkoutActivityDetails?>()) {
      return (data != null
              ? _iszyrx8l.WorkoutActivityDetails.fromJson(data)
              : null)
          as T;
    }
    if (t == _isc.getType<_im560oab.WorkoutExerciseKind?>()) {
      return (data != null
              ? _im560oab.WorkoutExerciseKind.fromJson(data)
              : null)
          as T;
    }
    if (t == _isc.getType<_ie0bu7gk.WorkoutExercisePlan?>()) {
      return (data != null
              ? _ie0bu7gk.WorkoutExercisePlan.fromJson(data)
              : null)
          as T;
    }
    if (t == _isc.getType<_i0zlyobz.WorkoutExerciseRecord?>()) {
      return (data != null
              ? _i0zlyobz.WorkoutExerciseRecord.fromJson(data)
              : null)
          as T;
    }
    if (t == _isc.getType<_iaseiu0a.WorkoutFinalizationException?>()) {
      return (data != null
              ? _iaseiu0a.WorkoutFinalizationException.fromJson(data)
              : null)
          as T;
    }
    if (t == _isc.getType<_icom2u6k.WorkoutFinalizationReceipt?>()) {
      return (data != null
              ? _icom2u6k.WorkoutFinalizationReceipt.fromJson(data)
              : null)
          as T;
    }
    if (t == _isc.getType<_ieifwue3.WorkoutFinalizationRequest?>()) {
      return (data != null
              ? _ieifwue3.WorkoutFinalizationRequest.fromJson(data)
              : null)
          as T;
    }
    if (t == _isc.getType<_ic5in80v.WorkoutLoadKind?>()) {
      return (data != null ? _ic5in80v.WorkoutLoadKind.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_imufbol6.WorkoutOutcome?>()) {
      return (data != null ? _imufbol6.WorkoutOutcome.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_izdon4ck.WorkoutRecommendation?>()) {
      return (data != null
              ? _izdon4ck.WorkoutRecommendation.fromJson(data)
              : null)
          as T;
    }
    if (t == _isc.getType<_ikxcc35h.WorkoutSchedule?>()) {
      return (data != null ? _ikxcc35h.WorkoutSchedule.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_ie2t6c3a.WorkoutSetInput?>()) {
      return (data != null ? _ie2t6c3a.WorkoutSetInput.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_i06au71p.WorkoutSetRecord?>()) {
      return (data != null ? _i06au71p.WorkoutSetRecord.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_iluy1y96.WorkoutSetType?>()) {
      return (data != null ? _iluy1y96.WorkoutSetType.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_iext2gyt.WorkoutStreak?>()) {
      return (data != null ? _iext2gyt.WorkoutStreak.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_ik746a0h.WorkoutWeightUnit?>()) {
      return (data != null ? _ik746a0h.WorkoutWeightUnit.fromJson(data) : null)
          as T;
    }
    if (t == List<_ifss0aho.FitnessGoal>) {
      return (data as List)
              .map((e) => deserialize<_ifss0aho.FitnessGoal>(e))
              .toList()
          as T;
    }
    if (t == List<String>) {
      return (data as List).map((e) => deserialize<String>(e)).toList() as T;
    }
    if (t == List<_iy37bkub.MealIngredientOption>) {
      return (data as List)
              .map((e) => deserialize<_iy37bkub.MealIngredientOption>(e))
              .toList()
          as T;
    }
    if (t == List<_iz9zfb9z.FoodSearchFood>) {
      return (data as List)
              .map((e) => deserialize<_iz9zfb9z.FoodSearchFood>(e))
              .toList()
          as T;
    }
    if (t == List<_i0zlyobz.WorkoutExerciseRecord>) {
      return (data as List)
              .map((e) => deserialize<_i0zlyobz.WorkoutExerciseRecord>(e))
              .toList()
          as T;
    }
    if (t == List<_i06au71p.WorkoutSetRecord>) {
      return (data as List)
              .map((e) => deserialize<_i06au71p.WorkoutSetRecord>(e))
              .toList()
          as T;
    }
    if (t == List<_ie0bu7gk.WorkoutExercisePlan>) {
      return (data as List)
              .map((e) => deserialize<_ie0bu7gk.WorkoutExercisePlan>(e))
              .toList()
          as T;
    }
    if (t == List<_ie2t6c3a.WorkoutSetInput>) {
      return (data as List)
              .map((e) => deserialize<_ie2t6c3a.WorkoutSetInput>(e))
              .toList()
          as T;
    }
    if (t == List<int>) {
      return (data as List).map((e) => deserialize<int>(e)).toList() as T;
    }
    if (t == List<_iuclxmna.MealOption>) {
      return (data as List)
              .map((e) => deserialize<_iuclxmna.MealOption>(e))
              .toList()
          as T;
    }
    if (t == List<_iztfsiw8.FoodEntry>) {
      return (data as List)
              .map((e) => deserialize<_iztfsiw8.FoodEntry>(e))
              .toList()
          as T;
    }
    if (t == List<_i6nmifq0.MealPlan>) {
      return (data as List)
              .map((e) => deserialize<_i6nmifq0.MealPlan>(e))
              .toList()
          as T;
    }
    if (t == List<_i7hb87o1.MealPlanItem>) {
      return (data as List)
              .map((e) => deserialize<_i7hb87o1.MealPlanItem>(e))
              .toList()
          as T;
    }
    if (t == List<_iqh4w41s.NutritionResult>) {
      return (data as List)
              .map((e) => deserialize<_iqh4w41s.NutritionResult>(e))
              .toList()
          as T;
    }
    if (t == List<_iwms7kgh.CompletedWorkout>) {
      return (data as List)
              .map((e) => deserialize<_iwms7kgh.CompletedWorkout>(e))
              .toList()
          as T;
    }
    if (t == List<int>) {
      return (data as List).map((e) => deserialize<int>(e)).toList() as T;
    }
    if (t == _isc.getType<List<int>?>()) {
      return (data != null
              ? (data as List).map((e) => deserialize<int>(e)).toList()
              : null)
          as T;
    }
    try {
      return _iacc.Protocol().deserialize<T>(data, t);
    } on _isc.DeserializationTypeNotFoundException catch (_) {}
    try {
      return _iaic.Protocol().deserialize<T>(data, t);
    } on _isc.DeserializationTypeNotFoundException catch (_) {}
    return super.deserialize<T>(data, t);
  }

  static String? getClassNameForType(Type type) {
    return switch (type) {
      _ieas39te.AccountDocument => 'AccountDocument',
      _i6mf28vw.AccountWriteResult => 'AccountWriteResult',
      _isdrmxyn.FitnessData => 'FitnessData',
      _izw8z7ou.Greeting => 'Greeting',
      _ija8s0hd.IngredientUnit => 'IngredientUnit',
      _iy37bkub.MealIngredientOption => 'MealIngredientOption',
      _ia9a4p3p.MealOption => 'MealOption',
      _icj2h90j.MealRecommendation => 'MealRecommendation',
      _iyluxuq6.FoodEntry => 'FoodEntry',
      _i9kz13us.FoodPortion => 'FoodPortion',
      _iz9zfb9z.FoodSearchFood => 'FoodSearchFood',
      _i1morkk7.FoodSearchResult => 'FoodSearchResult',
      _ikszzehe.MealPlan => 'MealPlan',
      _i8kk9y0v.MealPlanItem => 'MealPlanItem',
      _iypwz1bo.NutritionResult => 'NutritionResult',
      _ifss0aho.FitnessGoal => 'FitnessGoal',
      _ifclzg6e.FitnessLevel => 'FitnessLevel',
      _izvcgnx4.DigiGymUser => 'DigiGymUser',
      _ikkxl43r.CompletedWorkout => 'CompletedWorkout',
      _iszyrx8l.WorkoutActivityDetails => 'WorkoutActivityDetails',
      _im560oab.WorkoutExerciseKind => 'WorkoutExerciseKind',
      _ie0bu7gk.WorkoutExercisePlan => 'WorkoutExercisePlan',
      _i0zlyobz.WorkoutExerciseRecord => 'WorkoutExerciseRecord',
      _iaseiu0a.WorkoutFinalizationException => 'WorkoutFinalizationException',
      _icom2u6k.WorkoutFinalizationReceipt => 'WorkoutFinalizationReceipt',
      _ieifwue3.WorkoutFinalizationRequest => 'WorkoutFinalizationRequest',
      _ic5in80v.WorkoutLoadKind => 'WorkoutLoadKind',
      _imufbol6.WorkoutOutcome => 'WorkoutOutcome',
      _izdon4ck.WorkoutRecommendation => 'WorkoutRecommendation',
      _ikxcc35h.WorkoutSchedule => 'WorkoutSchedule',
      _ie2t6c3a.WorkoutSetInput => 'WorkoutSetInput',
      _i06au71p.WorkoutSetRecord => 'WorkoutSetRecord',
      _iluy1y96.WorkoutSetType => 'WorkoutSetType',
      _iext2gyt.WorkoutStreak => 'WorkoutStreak',
      _ik746a0h.WorkoutWeightUnit => 'WorkoutWeightUnit',
      _ => null,
    };
  }

  @override
  String? getClassNameForObject(Object? data) {
    String? className = super.getClassNameForObject(data);
    if (className != null) return className;

    if (data is Map<String, dynamic> && data['__className__'] is String) {
      return (data['__className__'] as String).replaceFirst(
        'digigym_backend.',
        '',
      );
    }

    switch (data) {
      case _ieas39te.AccountDocument():
        return 'AccountDocument';
      case _i6mf28vw.AccountWriteResult():
        return 'AccountWriteResult';
      case _isdrmxyn.FitnessData():
        return 'FitnessData';
      case _izw8z7ou.Greeting():
        return 'Greeting';
      case _ija8s0hd.IngredientUnit():
        return 'IngredientUnit';
      case _iy37bkub.MealIngredientOption():
        return 'MealIngredientOption';
      case _ia9a4p3p.MealOption():
        return 'MealOption';
      case _icj2h90j.MealRecommendation():
        return 'MealRecommendation';
      case _iyluxuq6.FoodEntry():
        return 'FoodEntry';
      case _i9kz13us.FoodPortion():
        return 'FoodPortion';
      case _iz9zfb9z.FoodSearchFood():
        return 'FoodSearchFood';
      case _i1morkk7.FoodSearchResult():
        return 'FoodSearchResult';
      case _ikszzehe.MealPlan():
        return 'MealPlan';
      case _i8kk9y0v.MealPlanItem():
        return 'MealPlanItem';
      case _iypwz1bo.NutritionResult():
        return 'NutritionResult';
      case _ifss0aho.FitnessGoal():
        return 'FitnessGoal';
      case _ifclzg6e.FitnessLevel():
        return 'FitnessLevel';
      case _izvcgnx4.DigiGymUser():
        return 'DigiGymUser';
      case _ikkxl43r.CompletedWorkout():
        return 'CompletedWorkout';
      case _iszyrx8l.WorkoutActivityDetails():
        return 'WorkoutActivityDetails';
      case _im560oab.WorkoutExerciseKind():
        return 'WorkoutExerciseKind';
      case _ie0bu7gk.WorkoutExercisePlan():
        return 'WorkoutExercisePlan';
      case _i0zlyobz.WorkoutExerciseRecord():
        return 'WorkoutExerciseRecord';
      case _iaseiu0a.WorkoutFinalizationException():
        return 'WorkoutFinalizationException';
      case _icom2u6k.WorkoutFinalizationReceipt():
        return 'WorkoutFinalizationReceipt';
      case _ieifwue3.WorkoutFinalizationRequest():
        return 'WorkoutFinalizationRequest';
      case _ic5in80v.WorkoutLoadKind():
        return 'WorkoutLoadKind';
      case _imufbol6.WorkoutOutcome():
        return 'WorkoutOutcome';
      case _izdon4ck.WorkoutRecommendation():
        return 'WorkoutRecommendation';
      case _ikxcc35h.WorkoutSchedule():
        return 'WorkoutSchedule';
      case _ie2t6c3a.WorkoutSetInput():
        return 'WorkoutSetInput';
      case _i06au71p.WorkoutSetRecord():
        return 'WorkoutSetRecord';
      case _iluy1y96.WorkoutSetType():
        return 'WorkoutSetType';
      case _iext2gyt.WorkoutStreak():
        return 'WorkoutStreak';
      case _ik746a0h.WorkoutWeightUnit():
        return 'WorkoutWeightUnit';
    }
    className = _iacc.Protocol().getClassNameForObject(data);
    if (className != null) {
      return className.contains('.')
          ? className
          : 'serverpod_auth_core.$className';
    }
    className = _iaic.Protocol().getClassNameForObject(data);
    if (className != null) {
      return className.contains('.')
          ? className
          : 'serverpod_auth_idp.$className';
    }
    return null;
  }

  @override
  dynamic deserializeByClassName(Map<String, dynamic> data) {
    var dataClassName = data['className'];
    if (dataClassName is! String) {
      return super.deserializeByClassName(data);
    }
    if (dataClassName == 'AccountDocument') {
      return deserialize<_ieas39te.AccountDocument>(data['data']);
    }
    if (dataClassName == 'AccountWriteResult') {
      return deserialize<_i6mf28vw.AccountWriteResult>(data['data']);
    }
    if (dataClassName == 'FitnessData') {
      return deserialize<_isdrmxyn.FitnessData>(data['data']);
    }
    if (dataClassName == 'Greeting') {
      return deserialize<_izw8z7ou.Greeting>(data['data']);
    }
    if (dataClassName == 'IngredientUnit') {
      return deserialize<_ija8s0hd.IngredientUnit>(data['data']);
    }
    if (dataClassName == 'MealIngredientOption') {
      return deserialize<_iy37bkub.MealIngredientOption>(data['data']);
    }
    if (dataClassName == 'MealOption') {
      return deserialize<_ia9a4p3p.MealOption>(data['data']);
    }
    if (dataClassName == 'MealRecommendation') {
      return deserialize<_icj2h90j.MealRecommendation>(data['data']);
    }
    if (dataClassName == 'FoodEntry') {
      return deserialize<_iyluxuq6.FoodEntry>(data['data']);
    }
    if (dataClassName == 'FoodPortion') {
      return deserialize<_i9kz13us.FoodPortion>(data['data']);
    }
    if (dataClassName == 'FoodSearchFood') {
      return deserialize<_iz9zfb9z.FoodSearchFood>(data['data']);
    }
    if (dataClassName == 'FoodSearchResult') {
      return deserialize<_i1morkk7.FoodSearchResult>(data['data']);
    }
    if (dataClassName == 'MealPlan') {
      return deserialize<_ikszzehe.MealPlan>(data['data']);
    }
    if (dataClassName == 'MealPlanItem') {
      return deserialize<_i8kk9y0v.MealPlanItem>(data['data']);
    }
    if (dataClassName == 'NutritionResult') {
      return deserialize<_iypwz1bo.NutritionResult>(data['data']);
    }
    if (dataClassName == 'FitnessGoal') {
      return deserialize<_ifss0aho.FitnessGoal>(data['data']);
    }
    if (dataClassName == 'FitnessLevel') {
      return deserialize<_ifclzg6e.FitnessLevel>(data['data']);
    }
    if (dataClassName == 'DigiGymUser') {
      return deserialize<_izvcgnx4.DigiGymUser>(data['data']);
    }
    if (dataClassName == 'CompletedWorkout') {
      return deserialize<_ikkxl43r.CompletedWorkout>(data['data']);
    }
    if (dataClassName == 'WorkoutActivityDetails') {
      return deserialize<_iszyrx8l.WorkoutActivityDetails>(data['data']);
    }
    if (dataClassName == 'WorkoutExerciseKind') {
      return deserialize<_im560oab.WorkoutExerciseKind>(data['data']);
    }
    if (dataClassName == 'WorkoutExercisePlan') {
      return deserialize<_ie0bu7gk.WorkoutExercisePlan>(data['data']);
    }
    if (dataClassName == 'WorkoutExerciseRecord') {
      return deserialize<_i0zlyobz.WorkoutExerciseRecord>(data['data']);
    }
    if (dataClassName == 'WorkoutFinalizationException') {
      return deserialize<_iaseiu0a.WorkoutFinalizationException>(data['data']);
    }
    if (dataClassName == 'WorkoutFinalizationReceipt') {
      return deserialize<_icom2u6k.WorkoutFinalizationReceipt>(data['data']);
    }
    if (dataClassName == 'WorkoutFinalizationRequest') {
      return deserialize<_ieifwue3.WorkoutFinalizationRequest>(data['data']);
    }
    if (dataClassName == 'WorkoutLoadKind') {
      return deserialize<_ic5in80v.WorkoutLoadKind>(data['data']);
    }
    if (dataClassName == 'WorkoutOutcome') {
      return deserialize<_imufbol6.WorkoutOutcome>(data['data']);
    }
    if (dataClassName == 'WorkoutRecommendation') {
      return deserialize<_izdon4ck.WorkoutRecommendation>(data['data']);
    }
    if (dataClassName == 'WorkoutSchedule') {
      return deserialize<_ikxcc35h.WorkoutSchedule>(data['data']);
    }
    if (dataClassName == 'WorkoutSetInput') {
      return deserialize<_ie2t6c3a.WorkoutSetInput>(data['data']);
    }
    if (dataClassName == 'WorkoutSetRecord') {
      return deserialize<_i06au71p.WorkoutSetRecord>(data['data']);
    }
    if (dataClassName == 'WorkoutSetType') {
      return deserialize<_iluy1y96.WorkoutSetType>(data['data']);
    }
    if (dataClassName == 'WorkoutStreak') {
      return deserialize<_iext2gyt.WorkoutStreak>(data['data']);
    }
    if (dataClassName == 'WorkoutWeightUnit') {
      return deserialize<_ik746a0h.WorkoutWeightUnit>(data['data']);
    }
    if (dataClassName.startsWith('serverpod_auth_core.')) {
      data['className'] = dataClassName.substring(20);
      return _iacc.Protocol().deserializeByClassName(data);
    }
    if (dataClassName.startsWith('serverpod_auth_idp.')) {
      data['className'] = dataClassName.substring(19);
      return _iaic.Protocol().deserializeByClassName(data);
    }
    return super.deserializeByClassName(data);
  }

  void _registerHostProtocols() {
    _iacc.Protocol().registerHostProtocol('digigym_backend', this);
    _iaic.Protocol().registerHostProtocol('digigym_backend', this);
  }

  @override
  String getModuleName() => 'digigym_backend';

  /// Maps any `Record`s known to this [Protocol] to their JSON representation
  ///
  /// Throws in case the record type is not known.
  ///
  /// This method will return `null` (only) for `null` inputs.
  Map<String, dynamic>? mapRecordToJson(Record? record) {
    if (record == null) {
      return null;
    }
    try {
      return _iacc.Protocol().mapRecordToJson(record);
    } catch (_) {}
    try {
      return _iaic.Protocol().mapRecordToJson(record);
    } catch (_) {}
    throw Exception('Unsupported record type ${record.runtimeType}');
  }
}

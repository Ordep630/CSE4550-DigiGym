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
import 'package:digigym_backend_client/src/protocol/protocol.dart' as _ikjknwtv;
import 'package:serverpod_client/serverpod_client.dart' as _isc;
import '../nutrition/food_portion.dart' as _ine0b2id;
import '../nutrition/meal_plan.dart' as _i4om4avz;

abstract class MealPlanItem
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  MealPlanItem._({
    this.id,
    required this.planId,
    this.plan,
    required this.dayOfWeek,
    required this.mealCategory,
    required this.name,
    required this.portion,
    this.recipeSnapshot,
    this.requestId,
  });

  factory MealPlanItem({
    int? id,
    required int planId,
    _i4om4avz.MealPlan? plan,
    required int dayOfWeek,
    required String mealCategory,
    required String name,
    required _ine0b2id.FoodPortion portion,
    String? recipeSnapshot,
    String? requestId,
  }) = _MealPlanItemImpl;

  factory MealPlanItem.fromJson(Map<String, dynamic> jsonSerialization) {
    return MealPlanItem(
      id: jsonSerialization['id'] as int?,
      planId: jsonSerialization['planId'] as int,
      plan: jsonSerialization['plan'] == null
          ? null
          : _ikjknwtv.Protocol().deserialize<_i4om4avz.MealPlan>(
              jsonSerialization['plan'],
            ),
      dayOfWeek: jsonSerialization['dayOfWeek'] as int,
      mealCategory: jsonSerialization['mealCategory'] as String,
      name: jsonSerialization['name'] as String,
      portion: _ikjknwtv.Protocol().deserialize<_ine0b2id.FoodPortion>(
        jsonSerialization['portion'],
      ),
      recipeSnapshot: jsonSerialization['recipeSnapshot'] as String?,
      requestId: jsonSerialization['requestId'] as String?,
    );
  }

  /// The database id, set if the object has been inserted into the
  /// database or if it has been fetched from the database. Otherwise,
  /// the id will be null.
  int? id;

  int planId;

  _i4om4avz.MealPlan? plan;

  int dayOfWeek;

  String mealCategory;

  String name;

  _ine0b2id.FoodPortion portion;

  String? recipeSnapshot;

  String? requestId;

  /// Returns a shallow copy of this [MealPlanItem]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  MealPlanItem copyWith({
    int? id,
    int? planId,
    _i4om4avz.MealPlan? plan,
    int? dayOfWeek,
    String? mealCategory,
    String? name,
    _ine0b2id.FoodPortion? portion,
    String? recipeSnapshot,
    String? requestId,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'MealPlanItem',
      if (id != null) 'id': id,
      'planId': planId,
      if (plan != null) 'plan': plan?.toJson(),
      'dayOfWeek': dayOfWeek,
      'mealCategory': mealCategory,
      'name': name,
      'portion': portion.toJson(),
      if (recipeSnapshot != null) 'recipeSnapshot': recipeSnapshot,
      if (requestId != null) 'requestId': requestId,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'MealPlanItem',
      if (id != null) 'id': id,
      'planId': planId,
      if (plan != null) 'plan': plan?.toJsonForProtocol(),
      'dayOfWeek': dayOfWeek,
      'mealCategory': mealCategory,
      'name': name,
      'portion': portion.toJsonForProtocol(),
      if (recipeSnapshot != null) 'recipeSnapshot': recipeSnapshot,
      if (requestId != null) 'requestId': requestId,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _MealPlanItemImpl extends MealPlanItem {
  _MealPlanItemImpl({
    int? id,
    required int planId,
    _i4om4avz.MealPlan? plan,
    required int dayOfWeek,
    required String mealCategory,
    required String name,
    required _ine0b2id.FoodPortion portion,
    String? recipeSnapshot,
    String? requestId,
  }) : super._(
         id: id,
         planId: planId,
         plan: plan,
         dayOfWeek: dayOfWeek,
         mealCategory: mealCategory,
         name: name,
         portion: portion,
         recipeSnapshot: recipeSnapshot,
         requestId: requestId,
       );

  /// Returns a shallow copy of this [MealPlanItem]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  MealPlanItem copyWith({
    Object? id = _Undefined,
    int? planId,
    Object? plan = _Undefined,
    int? dayOfWeek,
    String? mealCategory,
    String? name,
    _ine0b2id.FoodPortion? portion,
    Object? recipeSnapshot = _Undefined,
    Object? requestId = _Undefined,
  }) {
    return MealPlanItem(
      id: id is int? ? id : this.id,
      planId: planId ?? this.planId,
      plan: plan is _i4om4avz.MealPlan? ? plan : this.plan?.copyWith(),
      dayOfWeek: dayOfWeek ?? this.dayOfWeek,
      mealCategory: mealCategory ?? this.mealCategory,
      name: name ?? this.name,
      portion: portion ?? this.portion.copyWith(),
      recipeSnapshot: recipeSnapshot is String?
          ? recipeSnapshot
          : this.recipeSnapshot,
      requestId: requestId is String? ? requestId : this.requestId,
    );
  }
}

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
import 'package:serverpod_auth_core_client/serverpod_auth_core_client.dart'
    as _iacc;
import 'package:serverpod_client/serverpod_client.dart' as _isc;
import '../nutrition/food_portion.dart' as _ine0b2id;

abstract class FoodEntry
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  FoodEntry._({
    this.id,
    required this.authUserId,
    this.authUser,
    this.foodId,
    required this.name,
    required this.calories,
    required this.consumedAt,
    this.proteinGrams,
    this.carbohydrateGrams,
    this.fatGrams,
    this.portion,
    this.mealCategory,
    this.requestId,
  });

  factory FoodEntry({
    int? id,
    required _isc.UuidValue authUserId,
    _iacc.AuthUser? authUser,
    int? foodId,
    required String name,
    required int calories,
    required DateTime consumedAt,
    double? proteinGrams,
    double? carbohydrateGrams,
    double? fatGrams,
    _ine0b2id.FoodPortion? portion,
    String? mealCategory,
    String? requestId,
  }) = _FoodEntryImpl;

  factory FoodEntry.fromJson(Map<String, dynamic> jsonSerialization) {
    return FoodEntry(
      id: jsonSerialization['id'] as int?,
      authUserId: _isc.UuidValueJsonExtension.fromJson(
        jsonSerialization['authUserId'],
      ),
      authUser: jsonSerialization['authUser'] == null
          ? null
          : _ikjknwtv.Protocol().deserialize<_iacc.AuthUser>(
              jsonSerialization['authUser'],
            ),
      foodId: jsonSerialization['foodId'] as int?,
      name: jsonSerialization['name'] as String,
      calories: jsonSerialization['calories'] as int,
      consumedAt: _isc.DateTimeJsonExtension.fromJson(
        jsonSerialization['consumedAt'],
      ),
      proteinGrams: (jsonSerialization['proteinGrams'] as num?)?.toDouble(),
      carbohydrateGrams: (jsonSerialization['carbohydrateGrams'] as num?)
          ?.toDouble(),
      fatGrams: (jsonSerialization['fatGrams'] as num?)?.toDouble(),
      portion: jsonSerialization['portion'] == null
          ? null
          : _ikjknwtv.Protocol().deserialize<_ine0b2id.FoodPortion>(
              jsonSerialization['portion'],
            ),
      mealCategory: jsonSerialization['mealCategory'] as String?,
      requestId: jsonSerialization['requestId'] as String?,
    );
  }

  /// The database id, set if the object has been inserted into the
  /// database or if it has been fetched from the database. Otherwise,
  /// the id will be null.
  int? id;

  _isc.UuidValue authUserId;

  _iacc.AuthUser? authUser;

  int? foodId;

  String name;

  int calories;

  DateTime consumedAt;

  double? proteinGrams;

  double? carbohydrateGrams;

  double? fatGrams;

  _ine0b2id.FoodPortion? portion;

  String? mealCategory;

  String? requestId;

  /// Returns a shallow copy of this [FoodEntry]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  FoodEntry copyWith({
    int? id,
    _isc.UuidValue? authUserId,
    _iacc.AuthUser? authUser,
    int? foodId,
    String? name,
    int? calories,
    DateTime? consumedAt,
    double? proteinGrams,
    double? carbohydrateGrams,
    double? fatGrams,
    _ine0b2id.FoodPortion? portion,
    String? mealCategory,
    String? requestId,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'FoodEntry',
      if (id != null) 'id': id,
      'authUserId': authUserId.toJson(),
      if (authUser != null) 'authUser': authUser?.toJson(),
      if (foodId != null) 'foodId': foodId,
      'name': name,
      'calories': calories,
      'consumedAt': consumedAt.toJson(),
      if (proteinGrams != null) 'proteinGrams': proteinGrams,
      if (carbohydrateGrams != null) 'carbohydrateGrams': carbohydrateGrams,
      if (fatGrams != null) 'fatGrams': fatGrams,
      if (portion != null) 'portion': portion?.toJson(),
      if (mealCategory != null) 'mealCategory': mealCategory,
      if (requestId != null) 'requestId': requestId,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'FoodEntry',
      if (id != null) 'id': id,
      'authUserId': authUserId.toJson(),
      if (authUser != null) 'authUser': authUser?.toJson(),
      if (foodId != null) 'foodId': foodId,
      'name': name,
      'calories': calories,
      'consumedAt': consumedAt.toJson(),
      if (proteinGrams != null) 'proteinGrams': proteinGrams,
      if (carbohydrateGrams != null) 'carbohydrateGrams': carbohydrateGrams,
      if (fatGrams != null) 'fatGrams': fatGrams,
      if (portion != null) 'portion': portion?.toJsonForProtocol(),
      if (mealCategory != null) 'mealCategory': mealCategory,
      if (requestId != null) 'requestId': requestId,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _FoodEntryImpl extends FoodEntry {
  _FoodEntryImpl({
    int? id,
    required _isc.UuidValue authUserId,
    _iacc.AuthUser? authUser,
    int? foodId,
    required String name,
    required int calories,
    required DateTime consumedAt,
    double? proteinGrams,
    double? carbohydrateGrams,
    double? fatGrams,
    _ine0b2id.FoodPortion? portion,
    String? mealCategory,
    String? requestId,
  }) : super._(
         id: id,
         authUserId: authUserId,
         authUser: authUser,
         foodId: foodId,
         name: name,
         calories: calories,
         consumedAt: consumedAt,
         proteinGrams: proteinGrams,
         carbohydrateGrams: carbohydrateGrams,
         fatGrams: fatGrams,
         portion: portion,
         mealCategory: mealCategory,
         requestId: requestId,
       );

  /// Returns a shallow copy of this [FoodEntry]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  FoodEntry copyWith({
    Object? id = _Undefined,
    _isc.UuidValue? authUserId,
    Object? authUser = _Undefined,
    Object? foodId = _Undefined,
    String? name,
    int? calories,
    DateTime? consumedAt,
    Object? proteinGrams = _Undefined,
    Object? carbohydrateGrams = _Undefined,
    Object? fatGrams = _Undefined,
    Object? portion = _Undefined,
    Object? mealCategory = _Undefined,
    Object? requestId = _Undefined,
  }) {
    return FoodEntry(
      id: id is int? ? id : this.id,
      authUserId: authUserId ?? this.authUserId,
      authUser: authUser is _iacc.AuthUser?
          ? authUser
          : this.authUser?.copyWith(),
      foodId: foodId is int? ? foodId : this.foodId,
      name: name ?? this.name,
      calories: calories ?? this.calories,
      consumedAt: consumedAt ?? this.consumedAt,
      proteinGrams: proteinGrams is double? ? proteinGrams : this.proteinGrams,
      carbohydrateGrams: carbohydrateGrams is double?
          ? carbohydrateGrams
          : this.carbohydrateGrams,
      fatGrams: fatGrams is double? ? fatGrams : this.fatGrams,
      portion: portion is _ine0b2id.FoodPortion?
          ? portion
          : this.portion?.copyWith(),
      mealCategory: mealCategory is String? ? mealCategory : this.mealCategory,
      requestId: requestId is String? ? requestId : this.requestId,
    );
  }
}

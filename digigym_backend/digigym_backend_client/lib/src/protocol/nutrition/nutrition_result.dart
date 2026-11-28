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
import 'package:serverpod_client/serverpod_client.dart' as _isc;

abstract class NutritionResult
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  NutritionResult._({
    required this.foodId,
    required this.name,
    this.calories,
    this.proteinGrams,
    this.carbohydrateGrams,
    this.fatGrams,
  });

  factory NutritionResult({
    required int foodId,
    required String name,
    double? calories,
    double? proteinGrams,
    double? carbohydrateGrams,
    double? fatGrams,
  }) = _NutritionResultImpl;

  factory NutritionResult.fromJson(Map<String, dynamic> jsonSerialization) {
    return NutritionResult(
      foodId: jsonSerialization['foodId'] as int,
      name: jsonSerialization['name'] as String,
      calories: (jsonSerialization['calories'] as num?)?.toDouble(),
      proteinGrams: (jsonSerialization['proteinGrams'] as num?)?.toDouble(),
      carbohydrateGrams: (jsonSerialization['carbohydrateGrams'] as num?)
          ?.toDouble(),
      fatGrams: (jsonSerialization['fatGrams'] as num?)?.toDouble(),
    );
  }

  int foodId;

  String name;

  double? calories;

  double? proteinGrams;

  double? carbohydrateGrams;

  double? fatGrams;

  /// Returns a shallow copy of this [NutritionResult]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  NutritionResult copyWith({
    int? foodId,
    String? name,
    double? calories,
    double? proteinGrams,
    double? carbohydrateGrams,
    double? fatGrams,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'NutritionResult',
      'foodId': foodId,
      'name': name,
      if (calories != null) 'calories': calories,
      if (proteinGrams != null) 'proteinGrams': proteinGrams,
      if (carbohydrateGrams != null) 'carbohydrateGrams': carbohydrateGrams,
      if (fatGrams != null) 'fatGrams': fatGrams,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'NutritionResult',
      'foodId': foodId,
      'name': name,
      if (calories != null) 'calories': calories,
      if (proteinGrams != null) 'proteinGrams': proteinGrams,
      if (carbohydrateGrams != null) 'carbohydrateGrams': carbohydrateGrams,
      if (fatGrams != null) 'fatGrams': fatGrams,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _NutritionResultImpl extends NutritionResult {
  _NutritionResultImpl({
    required int foodId,
    required String name,
    double? calories,
    double? proteinGrams,
    double? carbohydrateGrams,
    double? fatGrams,
  }) : super._(
         foodId: foodId,
         name: name,
         calories: calories,
         proteinGrams: proteinGrams,
         carbohydrateGrams: carbohydrateGrams,
         fatGrams: fatGrams,
       );

  /// Returns a shallow copy of this [NutritionResult]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  NutritionResult copyWith({
    int? foodId,
    String? name,
    Object? calories = _Undefined,
    Object? proteinGrams = _Undefined,
    Object? carbohydrateGrams = _Undefined,
    Object? fatGrams = _Undefined,
  }) {
    return NutritionResult(
      foodId: foodId ?? this.foodId,
      name: name ?? this.name,
      calories: calories is double? ? calories : this.calories,
      proteinGrams: proteinGrams is double? ? proteinGrams : this.proteinGrams,
      carbohydrateGrams: carbohydrateGrams is double?
          ? carbohydrateGrams
          : this.carbohydrateGrams,
      fatGrams: fatGrams is double? ? fatGrams : this.fatGrams,
    );
  }
}

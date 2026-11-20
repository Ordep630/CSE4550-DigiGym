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

/// Immutable reference-serving snapshot and selected portion. Macros may be unknown.
abstract class FoodPortion
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  FoodPortion._({
    required this.quantity,
    required this.unit,
    required this.referenceQuantity,
    required this.referenceUnit,
    required this.referenceCalories,
    this.referenceProtein,
    this.referenceCarbs,
    this.referenceFat,
    this.description,
    this.sourceId,
    this.sourceType,
  });

  factory FoodPortion({
    required double quantity,
    required String unit,
    required double referenceQuantity,
    required String referenceUnit,
    required double referenceCalories,
    double? referenceProtein,
    double? referenceCarbs,
    double? referenceFat,
    String? description,
    String? sourceId,
    String? sourceType,
  }) = _FoodPortionImpl;

  factory FoodPortion.fromJson(Map<String, dynamic> jsonSerialization) {
    return FoodPortion(
      quantity: (jsonSerialization['quantity'] as num).toDouble(),
      unit: jsonSerialization['unit'] as String,
      referenceQuantity: (jsonSerialization['referenceQuantity'] as num)
          .toDouble(),
      referenceUnit: jsonSerialization['referenceUnit'] as String,
      referenceCalories: (jsonSerialization['referenceCalories'] as num)
          .toDouble(),
      referenceProtein: (jsonSerialization['referenceProtein'] as num?)
          ?.toDouble(),
      referenceCarbs: (jsonSerialization['referenceCarbs'] as num?)?.toDouble(),
      referenceFat: (jsonSerialization['referenceFat'] as num?)?.toDouble(),
      description: jsonSerialization['description'] as String?,
      sourceId: jsonSerialization['sourceId'] as String?,
      sourceType: jsonSerialization['sourceType'] as String?,
    );
  }

  double quantity;

  String unit;

  double referenceQuantity;

  String referenceUnit;

  double referenceCalories;

  double? referenceProtein;

  double? referenceCarbs;

  double? referenceFat;

  String? description;

  String? sourceId;

  String? sourceType;

  /// Returns a shallow copy of this [FoodPortion]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  FoodPortion copyWith({
    double? quantity,
    String? unit,
    double? referenceQuantity,
    String? referenceUnit,
    double? referenceCalories,
    double? referenceProtein,
    double? referenceCarbs,
    double? referenceFat,
    String? description,
    String? sourceId,
    String? sourceType,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'FoodPortion',
      'quantity': quantity,
      'unit': unit,
      'referenceQuantity': referenceQuantity,
      'referenceUnit': referenceUnit,
      'referenceCalories': referenceCalories,
      if (referenceProtein != null) 'referenceProtein': referenceProtein,
      if (referenceCarbs != null) 'referenceCarbs': referenceCarbs,
      if (referenceFat != null) 'referenceFat': referenceFat,
      if (description != null) 'description': description,
      if (sourceId != null) 'sourceId': sourceId,
      if (sourceType != null) 'sourceType': sourceType,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'FoodPortion',
      'quantity': quantity,
      'unit': unit,
      'referenceQuantity': referenceQuantity,
      'referenceUnit': referenceUnit,
      'referenceCalories': referenceCalories,
      if (referenceProtein != null) 'referenceProtein': referenceProtein,
      if (referenceCarbs != null) 'referenceCarbs': referenceCarbs,
      if (referenceFat != null) 'referenceFat': referenceFat,
      if (description != null) 'description': description,
      if (sourceId != null) 'sourceId': sourceId,
      if (sourceType != null) 'sourceType': sourceType,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _FoodPortionImpl extends FoodPortion {
  _FoodPortionImpl({
    required double quantity,
    required String unit,
    required double referenceQuantity,
    required String referenceUnit,
    required double referenceCalories,
    double? referenceProtein,
    double? referenceCarbs,
    double? referenceFat,
    String? description,
    String? sourceId,
    String? sourceType,
  }) : super._(
         quantity: quantity,
         unit: unit,
         referenceQuantity: referenceQuantity,
         referenceUnit: referenceUnit,
         referenceCalories: referenceCalories,
         referenceProtein: referenceProtein,
         referenceCarbs: referenceCarbs,
         referenceFat: referenceFat,
         description: description,
         sourceId: sourceId,
         sourceType: sourceType,
       );

  /// Returns a shallow copy of this [FoodPortion]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  FoodPortion copyWith({
    double? quantity,
    String? unit,
    double? referenceQuantity,
    String? referenceUnit,
    double? referenceCalories,
    Object? referenceProtein = _Undefined,
    Object? referenceCarbs = _Undefined,
    Object? referenceFat = _Undefined,
    Object? description = _Undefined,
    Object? sourceId = _Undefined,
    Object? sourceType = _Undefined,
  }) {
    return FoodPortion(
      quantity: quantity ?? this.quantity,
      unit: unit ?? this.unit,
      referenceQuantity: referenceQuantity ?? this.referenceQuantity,
      referenceUnit: referenceUnit ?? this.referenceUnit,
      referenceCalories: referenceCalories ?? this.referenceCalories,
      referenceProtein: referenceProtein is double?
          ? referenceProtein
          : this.referenceProtein,
      referenceCarbs: referenceCarbs is double?
          ? referenceCarbs
          : this.referenceCarbs,
      referenceFat: referenceFat is double? ? referenceFat : this.referenceFat,
      description: description is String? ? description : this.description,
      sourceId: sourceId is String? ? sourceId : this.sourceId,
      sourceType: sourceType is String? ? sourceType : this.sourceType,
    );
  }
}

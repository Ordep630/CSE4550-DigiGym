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
import 'package:digigym_backend_server/src/generated/protocol.dart'
    as _iy52kuyx;
import 'package:serverpod/serverpod.dart' as _is;
import '../nutrition/food_search_food.dart' as _i6j2udu9;

abstract class FoodSearchResult
    implements _is.SerializableModel, _is.ProtocolSerialization {
  FoodSearchResult._({
    required this.foods,
    required this.status,
    this.message,
  });

  factory FoodSearchResult({
    required List<_i6j2udu9.FoodSearchFood> foods,
    required String status,
    String? message,
  }) = _FoodSearchResultImpl;

  factory FoodSearchResult.fromJson(Map<String, dynamic> jsonSerialization) {
    return FoodSearchResult(
      foods: _iy52kuyx.Protocol().deserialize<List<_i6j2udu9.FoodSearchFood>>(
        jsonSerialization['foods'],
      ),
      status: jsonSerialization['status'] as String,
      message: jsonSerialization['message'] as String?,
    );
  }

  List<_i6j2udu9.FoodSearchFood> foods;

  String status;

  String? message;

  /// Returns a shallow copy of this [FoodSearchResult]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  FoodSearchResult copyWith({
    List<_i6j2udu9.FoodSearchFood>? foods,
    String? status,
    String? message,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'FoodSearchResult',
      'foods': foods.toJson(valueToJson: (v) => v.toJson()),
      'status': status,
      if (message != null) 'message': message,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'FoodSearchResult',
      'foods': foods.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      'status': status,
      if (message != null) 'message': message,
    };
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _FoodSearchResultImpl extends FoodSearchResult {
  _FoodSearchResultImpl({
    required List<_i6j2udu9.FoodSearchFood> foods,
    required String status,
    String? message,
  }) : super._(
         foods: foods,
         status: status,
         message: message,
       );

  /// Returns a shallow copy of this [FoodSearchResult]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  FoodSearchResult copyWith({
    List<_i6j2udu9.FoodSearchFood>? foods,
    String? status,
    Object? message = _Undefined,
  }) {
    return FoodSearchResult(
      foods: foods ?? this.foods.map((e0) => e0.copyWith()).toList(),
      status: status ?? this.status,
      message: message is String? ? message : this.message,
    );
  }
}

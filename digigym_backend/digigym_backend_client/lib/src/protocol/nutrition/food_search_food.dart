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

abstract class FoodSearchFood
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  FoodSearchFood._({
    required this.name,
    required this.portion,
  });

  factory FoodSearchFood({
    required String name,
    required _ine0b2id.FoodPortion portion,
  }) = _FoodSearchFoodImpl;

  factory FoodSearchFood.fromJson(Map<String, dynamic> jsonSerialization) {
    return FoodSearchFood(
      name: jsonSerialization['name'] as String,
      portion: _ikjknwtv.Protocol().deserialize<_ine0b2id.FoodPortion>(
        jsonSerialization['portion'],
      ),
    );
  }

  String name;

  _ine0b2id.FoodPortion portion;

  /// Returns a shallow copy of this [FoodSearchFood]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  FoodSearchFood copyWith({
    String? name,
    _ine0b2id.FoodPortion? portion,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'FoodSearchFood',
      'name': name,
      'portion': portion.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'FoodSearchFood',
      'name': name,
      'portion': portion.toJsonForProtocol(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _FoodSearchFoodImpl extends FoodSearchFood {
  _FoodSearchFoodImpl({
    required String name,
    required _ine0b2id.FoodPortion portion,
  }) : super._(
         name: name,
         portion: portion,
       );

  /// Returns a shallow copy of this [FoodSearchFood]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  FoodSearchFood copyWith({
    String? name,
    _ine0b2id.FoodPortion? portion,
  }) {
    return FoodSearchFood(
      name: name ?? this.name,
      portion: portion ?? this.portion.copyWith(),
    );
  }
}

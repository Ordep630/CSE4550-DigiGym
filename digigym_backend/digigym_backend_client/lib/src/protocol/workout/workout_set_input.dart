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
import '../workout/workout_set_type.dart' as _ixsszsam;
import '../workout/workout_weight_unit.dart' as _ilcxj7c7;

abstract class WorkoutSetInput
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  WorkoutSetInput._({
    required this.clientExerciseId,
    required this.clientSetId,
    required this.setOrder,
    required this.setType,
    this.prescribedSlot,
    this.repetitions,
    this.durationSeconds,
    this.distanceMeters,
    this.weight,
    this.weightUnit,
    required this.completedAt,
    this.notes,
    this.effort,
  });

  factory WorkoutSetInput({
    required _isc.UuidValue clientExerciseId,
    required _isc.UuidValue clientSetId,
    required int setOrder,
    required _ixsszsam.WorkoutSetType setType,
    int? prescribedSlot,
    int? repetitions,
    int? durationSeconds,
    double? distanceMeters,
    double? weight,
    _ilcxj7c7.WorkoutWeightUnit? weightUnit,
    required DateTime completedAt,
    String? notes,
    double? effort,
  }) = _WorkoutSetInputImpl;

  factory WorkoutSetInput.fromJson(Map<String, dynamic> jsonSerialization) {
    return WorkoutSetInput(
      clientExerciseId: _isc.UuidValueJsonExtension.fromJson(
        jsonSerialization['clientExerciseId'],
      ),
      clientSetId: _isc.UuidValueJsonExtension.fromJson(
        jsonSerialization['clientSetId'],
      ),
      setOrder: jsonSerialization['setOrder'] as int,
      setType: _ixsszsam.WorkoutSetType.fromJson(
        (jsonSerialization['setType'] as String),
      ),
      prescribedSlot: jsonSerialization['prescribedSlot'] as int?,
      repetitions: jsonSerialization['repetitions'] as int?,
      durationSeconds: jsonSerialization['durationSeconds'] as int?,
      distanceMeters: (jsonSerialization['distanceMeters'] as num?)?.toDouble(),
      weight: (jsonSerialization['weight'] as num?)?.toDouble(),
      weightUnit: jsonSerialization['weightUnit'] == null
          ? null
          : _ilcxj7c7.WorkoutWeightUnit.fromJson(
              (jsonSerialization['weightUnit'] as String),
            ),
      completedAt: _isc.DateTimeJsonExtension.fromJson(
        jsonSerialization['completedAt'],
      ),
      notes: jsonSerialization['notes'] as String?,
      effort: (jsonSerialization['effort'] as num?)?.toDouble(),
    );
  }

  _isc.UuidValue clientExerciseId;

  _isc.UuidValue clientSetId;

  int setOrder;

  _ixsszsam.WorkoutSetType setType;

  int? prescribedSlot;

  int? repetitions;

  int? durationSeconds;

  double? distanceMeters;

  double? weight;

  _ilcxj7c7.WorkoutWeightUnit? weightUnit;

  DateTime completedAt;

  String? notes;

  double? effort;

  /// Returns a shallow copy of this [WorkoutSetInput]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  WorkoutSetInput copyWith({
    _isc.UuidValue? clientExerciseId,
    _isc.UuidValue? clientSetId,
    int? setOrder,
    _ixsszsam.WorkoutSetType? setType,
    int? prescribedSlot,
    int? repetitions,
    int? durationSeconds,
    double? distanceMeters,
    double? weight,
    _ilcxj7c7.WorkoutWeightUnit? weightUnit,
    DateTime? completedAt,
    String? notes,
    double? effort,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'WorkoutSetInput',
      'clientExerciseId': clientExerciseId.toJson(),
      'clientSetId': clientSetId.toJson(),
      'setOrder': setOrder,
      'setType': setType.toJson(),
      if (prescribedSlot != null) 'prescribedSlot': prescribedSlot,
      if (repetitions != null) 'repetitions': repetitions,
      if (durationSeconds != null) 'durationSeconds': durationSeconds,
      if (distanceMeters != null) 'distanceMeters': distanceMeters,
      if (weight != null) 'weight': weight,
      if (weightUnit != null) 'weightUnit': weightUnit?.toJson(),
      'completedAt': completedAt.toJson(),
      if (notes != null) 'notes': notes,
      if (effort != null) 'effort': effort,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'WorkoutSetInput',
      'clientExerciseId': clientExerciseId.toJson(),
      'clientSetId': clientSetId.toJson(),
      'setOrder': setOrder,
      'setType': setType.toJson(),
      if (prescribedSlot != null) 'prescribedSlot': prescribedSlot,
      if (repetitions != null) 'repetitions': repetitions,
      if (durationSeconds != null) 'durationSeconds': durationSeconds,
      if (distanceMeters != null) 'distanceMeters': distanceMeters,
      if (weight != null) 'weight': weight,
      if (weightUnit != null) 'weightUnit': weightUnit?.toJson(),
      'completedAt': completedAt.toJson(),
      if (notes != null) 'notes': notes,
      if (effort != null) 'effort': effort,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _WorkoutSetInputImpl extends WorkoutSetInput {
  _WorkoutSetInputImpl({
    required _isc.UuidValue clientExerciseId,
    required _isc.UuidValue clientSetId,
    required int setOrder,
    required _ixsszsam.WorkoutSetType setType,
    int? prescribedSlot,
    int? repetitions,
    int? durationSeconds,
    double? distanceMeters,
    double? weight,
    _ilcxj7c7.WorkoutWeightUnit? weightUnit,
    required DateTime completedAt,
    String? notes,
    double? effort,
  }) : super._(
         clientExerciseId: clientExerciseId,
         clientSetId: clientSetId,
         setOrder: setOrder,
         setType: setType,
         prescribedSlot: prescribedSlot,
         repetitions: repetitions,
         durationSeconds: durationSeconds,
         distanceMeters: distanceMeters,
         weight: weight,
         weightUnit: weightUnit,
         completedAt: completedAt,
         notes: notes,
         effort: effort,
       );

  /// Returns a shallow copy of this [WorkoutSetInput]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  WorkoutSetInput copyWith({
    _isc.UuidValue? clientExerciseId,
    _isc.UuidValue? clientSetId,
    int? setOrder,
    _ixsszsam.WorkoutSetType? setType,
    Object? prescribedSlot = _Undefined,
    Object? repetitions = _Undefined,
    Object? durationSeconds = _Undefined,
    Object? distanceMeters = _Undefined,
    Object? weight = _Undefined,
    Object? weightUnit = _Undefined,
    DateTime? completedAt,
    Object? notes = _Undefined,
    Object? effort = _Undefined,
  }) {
    return WorkoutSetInput(
      clientExerciseId: clientExerciseId ?? this.clientExerciseId,
      clientSetId: clientSetId ?? this.clientSetId,
      setOrder: setOrder ?? this.setOrder,
      setType: setType ?? this.setType,
      prescribedSlot: prescribedSlot is int?
          ? prescribedSlot
          : this.prescribedSlot,
      repetitions: repetitions is int? ? repetitions : this.repetitions,
      durationSeconds: durationSeconds is int?
          ? durationSeconds
          : this.durationSeconds,
      distanceMeters: distanceMeters is double?
          ? distanceMeters
          : this.distanceMeters,
      weight: weight is double? ? weight : this.weight,
      weightUnit: weightUnit is _ilcxj7c7.WorkoutWeightUnit?
          ? weightUnit
          : this.weightUnit,
      completedAt: completedAt ?? this.completedAt,
      notes: notes is String? ? notes : this.notes,
      effort: effort is double? ? effort : this.effort,
    );
  }
}

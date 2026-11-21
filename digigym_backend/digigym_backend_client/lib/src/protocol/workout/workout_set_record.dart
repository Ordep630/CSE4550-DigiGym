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
import '../workout/completed_workout.dart' as _ijptn9p6;
import '../workout/workout_exercise_record.dart' as _iehie1ky;
import '../workout/workout_set_type.dart' as _ixsszsam;
import '../workout/workout_weight_unit.dart' as _ilcxj7c7;

abstract class WorkoutSetRecord
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  WorkoutSetRecord._({
    this.id,
    required this.workoutId,
    this.workout,
    required this.exerciseId,
    this.exercise,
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

  factory WorkoutSetRecord({
    int? id,
    required int workoutId,
    _ijptn9p6.CompletedWorkout? workout,
    required int exerciseId,
    _iehie1ky.WorkoutExerciseRecord? exercise,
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
  }) = _WorkoutSetRecordImpl;

  factory WorkoutSetRecord.fromJson(Map<String, dynamic> jsonSerialization) {
    return WorkoutSetRecord(
      id: jsonSerialization['id'] as int?,
      workoutId: jsonSerialization['workoutId'] as int,
      workout: jsonSerialization['workout'] == null
          ? null
          : _ikjknwtv.Protocol().deserialize<_ijptn9p6.CompletedWorkout>(
              jsonSerialization['workout'],
            ),
      exerciseId: jsonSerialization['exerciseId'] as int,
      exercise: jsonSerialization['exercise'] == null
          ? null
          : _ikjknwtv.Protocol().deserialize<_iehie1ky.WorkoutExerciseRecord>(
              jsonSerialization['exercise'],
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

  /// The database id, set if the object has been inserted into the
  /// database or if it has been fetched from the database. Otherwise,
  /// the id will be null.
  int? id;

  int workoutId;

  _ijptn9p6.CompletedWorkout? workout;

  int exerciseId;

  _iehie1ky.WorkoutExerciseRecord? exercise;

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

  /// Returns a shallow copy of this [WorkoutSetRecord]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  WorkoutSetRecord copyWith({
    int? id,
    int? workoutId,
    _ijptn9p6.CompletedWorkout? workout,
    int? exerciseId,
    _iehie1ky.WorkoutExerciseRecord? exercise,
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
      '__className__': 'WorkoutSetRecord',
      if (id != null) 'id': id,
      'workoutId': workoutId,
      if (workout != null) 'workout': workout?.toJson(),
      'exerciseId': exerciseId,
      if (exercise != null) 'exercise': exercise?.toJson(),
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
      '__className__': 'WorkoutSetRecord',
      if (id != null) 'id': id,
      'workoutId': workoutId,
      if (workout != null) 'workout': workout?.toJsonForProtocol(),
      'exerciseId': exerciseId,
      if (exercise != null) 'exercise': exercise?.toJsonForProtocol(),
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

class _WorkoutSetRecordImpl extends WorkoutSetRecord {
  _WorkoutSetRecordImpl({
    int? id,
    required int workoutId,
    _ijptn9p6.CompletedWorkout? workout,
    required int exerciseId,
    _iehie1ky.WorkoutExerciseRecord? exercise,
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
         id: id,
         workoutId: workoutId,
         workout: workout,
         exerciseId: exerciseId,
         exercise: exercise,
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

  /// Returns a shallow copy of this [WorkoutSetRecord]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  WorkoutSetRecord copyWith({
    Object? id = _Undefined,
    int? workoutId,
    Object? workout = _Undefined,
    int? exerciseId,
    Object? exercise = _Undefined,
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
    return WorkoutSetRecord(
      id: id is int? ? id : this.id,
      workoutId: workoutId ?? this.workoutId,
      workout: workout is _ijptn9p6.CompletedWorkout?
          ? workout
          : this.workout?.copyWith(),
      exerciseId: exerciseId ?? this.exerciseId,
      exercise: exercise is _iehie1ky.WorkoutExerciseRecord?
          ? exercise
          : this.exercise?.copyWith(),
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

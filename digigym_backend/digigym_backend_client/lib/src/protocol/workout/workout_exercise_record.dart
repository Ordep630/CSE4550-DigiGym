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
import '../workout/workout_exercise_kind.dart' as _iacwrmdo;
import '../workout/workout_load_kind.dart' as _ivjyyexs;

abstract class WorkoutExerciseRecord
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  WorkoutExerciseRecord._({
    this.id,
    required this.workoutId,
    this.workout,
    required this.clientExerciseId,
    this.exerciseKey,
    required this.name,
    required this.exerciseOrder,
    required this.kind,
    required this.originalPrescription,
    this.plannedSetCount,
    this.targetRepetitions,
    this.targetDurationSeconds,
    this.targetDistanceMeters,
    this.restSeconds,
    this.loadKind,
    this.equipment,
  });

  factory WorkoutExerciseRecord({
    int? id,
    required int workoutId,
    _ijptn9p6.CompletedWorkout? workout,
    required _isc.UuidValue clientExerciseId,
    String? exerciseKey,
    required String name,
    required int exerciseOrder,
    required _iacwrmdo.WorkoutExerciseKind kind,
    required bool originalPrescription,
    int? plannedSetCount,
    int? targetRepetitions,
    int? targetDurationSeconds,
    double? targetDistanceMeters,
    int? restSeconds,
    _ivjyyexs.WorkoutLoadKind? loadKind,
    String? equipment,
  }) = _WorkoutExerciseRecordImpl;

  factory WorkoutExerciseRecord.fromJson(
    Map<String, dynamic> jsonSerialization,
  ) {
    return WorkoutExerciseRecord(
      id: jsonSerialization['id'] as int?,
      workoutId: jsonSerialization['workoutId'] as int,
      workout: jsonSerialization['workout'] == null
          ? null
          : _ikjknwtv.Protocol().deserialize<_ijptn9p6.CompletedWorkout>(
              jsonSerialization['workout'],
            ),
      clientExerciseId: _isc.UuidValueJsonExtension.fromJson(
        jsonSerialization['clientExerciseId'],
      ),
      exerciseKey: jsonSerialization['exerciseKey'] as String?,
      name: jsonSerialization['name'] as String,
      exerciseOrder: jsonSerialization['exerciseOrder'] as int,
      kind: _iacwrmdo.WorkoutExerciseKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      originalPrescription: _isc.BoolJsonExtension.fromJson(
        jsonSerialization['originalPrescription'],
      ),
      plannedSetCount: jsonSerialization['plannedSetCount'] as int?,
      targetRepetitions: jsonSerialization['targetRepetitions'] as int?,
      targetDurationSeconds: jsonSerialization['targetDurationSeconds'] as int?,
      targetDistanceMeters: (jsonSerialization['targetDistanceMeters'] as num?)
          ?.toDouble(),
      restSeconds: jsonSerialization['restSeconds'] as int?,
      loadKind: jsonSerialization['loadKind'] == null
          ? null
          : _ivjyyexs.WorkoutLoadKind.fromJson(
              (jsonSerialization['loadKind'] as String),
            ),
      equipment: jsonSerialization['equipment'] as String?,
    );
  }

  /// The database id, set if the object has been inserted into the
  /// database or if it has been fetched from the database. Otherwise,
  /// the id will be null.
  int? id;

  int workoutId;

  _ijptn9p6.CompletedWorkout? workout;

  _isc.UuidValue clientExerciseId;

  String? exerciseKey;

  String name;

  int exerciseOrder;

  _iacwrmdo.WorkoutExerciseKind kind;

  bool originalPrescription;

  int? plannedSetCount;

  int? targetRepetitions;

  int? targetDurationSeconds;

  double? targetDistanceMeters;

  int? restSeconds;

  _ivjyyexs.WorkoutLoadKind? loadKind;

  String? equipment;

  /// Returns a shallow copy of this [WorkoutExerciseRecord]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  WorkoutExerciseRecord copyWith({
    int? id,
    int? workoutId,
    _ijptn9p6.CompletedWorkout? workout,
    _isc.UuidValue? clientExerciseId,
    String? exerciseKey,
    String? name,
    int? exerciseOrder,
    _iacwrmdo.WorkoutExerciseKind? kind,
    bool? originalPrescription,
    int? plannedSetCount,
    int? targetRepetitions,
    int? targetDurationSeconds,
    double? targetDistanceMeters,
    int? restSeconds,
    _ivjyyexs.WorkoutLoadKind? loadKind,
    String? equipment,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'WorkoutExerciseRecord',
      if (id != null) 'id': id,
      'workoutId': workoutId,
      if (workout != null) 'workout': workout?.toJson(),
      'clientExerciseId': clientExerciseId.toJson(),
      if (exerciseKey != null) 'exerciseKey': exerciseKey,
      'name': name,
      'exerciseOrder': exerciseOrder,
      'kind': kind.toJson(),
      'originalPrescription': originalPrescription,
      if (plannedSetCount != null) 'plannedSetCount': plannedSetCount,
      if (targetRepetitions != null) 'targetRepetitions': targetRepetitions,
      if (targetDurationSeconds != null)
        'targetDurationSeconds': targetDurationSeconds,
      if (targetDistanceMeters != null)
        'targetDistanceMeters': targetDistanceMeters,
      if (restSeconds != null) 'restSeconds': restSeconds,
      if (loadKind != null) 'loadKind': loadKind?.toJson(),
      if (equipment != null) 'equipment': equipment,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'WorkoutExerciseRecord',
      if (id != null) 'id': id,
      'workoutId': workoutId,
      if (workout != null) 'workout': workout?.toJsonForProtocol(),
      'clientExerciseId': clientExerciseId.toJson(),
      if (exerciseKey != null) 'exerciseKey': exerciseKey,
      'name': name,
      'exerciseOrder': exerciseOrder,
      'kind': kind.toJson(),
      'originalPrescription': originalPrescription,
      if (plannedSetCount != null) 'plannedSetCount': plannedSetCount,
      if (targetRepetitions != null) 'targetRepetitions': targetRepetitions,
      if (targetDurationSeconds != null)
        'targetDurationSeconds': targetDurationSeconds,
      if (targetDistanceMeters != null)
        'targetDistanceMeters': targetDistanceMeters,
      if (restSeconds != null) 'restSeconds': restSeconds,
      if (loadKind != null) 'loadKind': loadKind?.toJson(),
      if (equipment != null) 'equipment': equipment,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _WorkoutExerciseRecordImpl extends WorkoutExerciseRecord {
  _WorkoutExerciseRecordImpl({
    int? id,
    required int workoutId,
    _ijptn9p6.CompletedWorkout? workout,
    required _isc.UuidValue clientExerciseId,
    String? exerciseKey,
    required String name,
    required int exerciseOrder,
    required _iacwrmdo.WorkoutExerciseKind kind,
    required bool originalPrescription,
    int? plannedSetCount,
    int? targetRepetitions,
    int? targetDurationSeconds,
    double? targetDistanceMeters,
    int? restSeconds,
    _ivjyyexs.WorkoutLoadKind? loadKind,
    String? equipment,
  }) : super._(
         id: id,
         workoutId: workoutId,
         workout: workout,
         clientExerciseId: clientExerciseId,
         exerciseKey: exerciseKey,
         name: name,
         exerciseOrder: exerciseOrder,
         kind: kind,
         originalPrescription: originalPrescription,
         plannedSetCount: plannedSetCount,
         targetRepetitions: targetRepetitions,
         targetDurationSeconds: targetDurationSeconds,
         targetDistanceMeters: targetDistanceMeters,
         restSeconds: restSeconds,
         loadKind: loadKind,
         equipment: equipment,
       );

  /// Returns a shallow copy of this [WorkoutExerciseRecord]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  WorkoutExerciseRecord copyWith({
    Object? id = _Undefined,
    int? workoutId,
    Object? workout = _Undefined,
    _isc.UuidValue? clientExerciseId,
    Object? exerciseKey = _Undefined,
    String? name,
    int? exerciseOrder,
    _iacwrmdo.WorkoutExerciseKind? kind,
    bool? originalPrescription,
    Object? plannedSetCount = _Undefined,
    Object? targetRepetitions = _Undefined,
    Object? targetDurationSeconds = _Undefined,
    Object? targetDistanceMeters = _Undefined,
    Object? restSeconds = _Undefined,
    Object? loadKind = _Undefined,
    Object? equipment = _Undefined,
  }) {
    return WorkoutExerciseRecord(
      id: id is int? ? id : this.id,
      workoutId: workoutId ?? this.workoutId,
      workout: workout is _ijptn9p6.CompletedWorkout?
          ? workout
          : this.workout?.copyWith(),
      clientExerciseId: clientExerciseId ?? this.clientExerciseId,
      exerciseKey: exerciseKey is String? ? exerciseKey : this.exerciseKey,
      name: name ?? this.name,
      exerciseOrder: exerciseOrder ?? this.exerciseOrder,
      kind: kind ?? this.kind,
      originalPrescription: originalPrescription ?? this.originalPrescription,
      plannedSetCount: plannedSetCount is int?
          ? plannedSetCount
          : this.plannedSetCount,
      targetRepetitions: targetRepetitions is int?
          ? targetRepetitions
          : this.targetRepetitions,
      targetDurationSeconds: targetDurationSeconds is int?
          ? targetDurationSeconds
          : this.targetDurationSeconds,
      targetDistanceMeters: targetDistanceMeters is double?
          ? targetDistanceMeters
          : this.targetDistanceMeters,
      restSeconds: restSeconds is int? ? restSeconds : this.restSeconds,
      loadKind: loadKind is _ivjyyexs.WorkoutLoadKind?
          ? loadKind
          : this.loadKind,
      equipment: equipment is String? ? equipment : this.equipment,
    );
  }
}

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
import '../workout/workout_exercise_plan.dart' as _i6e3doae;
import '../workout/workout_set_input.dart' as _i1nycfmo;

abstract class WorkoutFinalizationRequest
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  WorkoutFinalizationRequest._({
    required this.clientSessionId,
    required this.workoutName,
    required this.startedAt,
    required this.endedAt,
    required this.activeMilliseconds,
    this.plannedSeconds,
    required this.completionLocalDay,
    required this.completionUtcOffsetMinutes,
    required this.exercises,
    required this.sets,
    this.planCalorieEstimate,
  });

  factory WorkoutFinalizationRequest({
    required _isc.UuidValue clientSessionId,
    required String workoutName,
    required DateTime startedAt,
    required DateTime endedAt,
    required int activeMilliseconds,
    int? plannedSeconds,
    required String completionLocalDay,
    required int completionUtcOffsetMinutes,
    required List<_i6e3doae.WorkoutExercisePlan> exercises,
    required List<_i1nycfmo.WorkoutSetInput> sets,
    double? planCalorieEstimate,
  }) = _WorkoutFinalizationRequestImpl;

  factory WorkoutFinalizationRequest.fromJson(
    Map<String, dynamic> jsonSerialization,
  ) {
    return WorkoutFinalizationRequest(
      clientSessionId: _isc.UuidValueJsonExtension.fromJson(
        jsonSerialization['clientSessionId'],
      ),
      workoutName: jsonSerialization['workoutName'] as String,
      startedAt: _isc.DateTimeJsonExtension.fromJson(
        jsonSerialization['startedAt'],
      ),
      endedAt: _isc.DateTimeJsonExtension.fromJson(
        jsonSerialization['endedAt'],
      ),
      activeMilliseconds: jsonSerialization['activeMilliseconds'] as int,
      plannedSeconds: jsonSerialization['plannedSeconds'] as int?,
      completionLocalDay: jsonSerialization['completionLocalDay'] as String,
      completionUtcOffsetMinutes:
          jsonSerialization['completionUtcOffsetMinutes'] as int,
      exercises: _ikjknwtv.Protocol()
          .deserialize<List<_i6e3doae.WorkoutExercisePlan>>(
            jsonSerialization['exercises'],
          ),
      sets: _ikjknwtv.Protocol().deserialize<List<_i1nycfmo.WorkoutSetInput>>(
        jsonSerialization['sets'],
      ),
      planCalorieEstimate: (jsonSerialization['planCalorieEstimate'] as num?)
          ?.toDouble(),
    );
  }

  _isc.UuidValue clientSessionId;

  String workoutName;

  DateTime startedAt;

  DateTime endedAt;

  int activeMilliseconds;

  int? plannedSeconds;

  String completionLocalDay;

  int completionUtcOffsetMinutes;

  List<_i6e3doae.WorkoutExercisePlan> exercises;

  List<_i1nycfmo.WorkoutSetInput> sets;

  double? planCalorieEstimate;

  /// Returns a shallow copy of this [WorkoutFinalizationRequest]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  WorkoutFinalizationRequest copyWith({
    _isc.UuidValue? clientSessionId,
    String? workoutName,
    DateTime? startedAt,
    DateTime? endedAt,
    int? activeMilliseconds,
    int? plannedSeconds,
    String? completionLocalDay,
    int? completionUtcOffsetMinutes,
    List<_i6e3doae.WorkoutExercisePlan>? exercises,
    List<_i1nycfmo.WorkoutSetInput>? sets,
    double? planCalorieEstimate,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'WorkoutFinalizationRequest',
      'clientSessionId': clientSessionId.toJson(),
      'workoutName': workoutName,
      'startedAt': startedAt.toJson(),
      'endedAt': endedAt.toJson(),
      'activeMilliseconds': activeMilliseconds,
      if (plannedSeconds != null) 'plannedSeconds': plannedSeconds,
      'completionLocalDay': completionLocalDay,
      'completionUtcOffsetMinutes': completionUtcOffsetMinutes,
      'exercises': exercises.toJson(valueToJson: (v) => v.toJson()),
      'sets': sets.toJson(valueToJson: (v) => v.toJson()),
      if (planCalorieEstimate != null)
        'planCalorieEstimate': planCalorieEstimate,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'WorkoutFinalizationRequest',
      'clientSessionId': clientSessionId.toJson(),
      'workoutName': workoutName,
      'startedAt': startedAt.toJson(),
      'endedAt': endedAt.toJson(),
      'activeMilliseconds': activeMilliseconds,
      if (plannedSeconds != null) 'plannedSeconds': plannedSeconds,
      'completionLocalDay': completionLocalDay,
      'completionUtcOffsetMinutes': completionUtcOffsetMinutes,
      'exercises': exercises.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      'sets': sets.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (planCalorieEstimate != null)
        'planCalorieEstimate': planCalorieEstimate,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _WorkoutFinalizationRequestImpl extends WorkoutFinalizationRequest {
  _WorkoutFinalizationRequestImpl({
    required _isc.UuidValue clientSessionId,
    required String workoutName,
    required DateTime startedAt,
    required DateTime endedAt,
    required int activeMilliseconds,
    int? plannedSeconds,
    required String completionLocalDay,
    required int completionUtcOffsetMinutes,
    required List<_i6e3doae.WorkoutExercisePlan> exercises,
    required List<_i1nycfmo.WorkoutSetInput> sets,
    double? planCalorieEstimate,
  }) : super._(
         clientSessionId: clientSessionId,
         workoutName: workoutName,
         startedAt: startedAt,
         endedAt: endedAt,
         activeMilliseconds: activeMilliseconds,
         plannedSeconds: plannedSeconds,
         completionLocalDay: completionLocalDay,
         completionUtcOffsetMinutes: completionUtcOffsetMinutes,
         exercises: exercises,
         sets: sets,
         planCalorieEstimate: planCalorieEstimate,
       );

  /// Returns a shallow copy of this [WorkoutFinalizationRequest]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  WorkoutFinalizationRequest copyWith({
    _isc.UuidValue? clientSessionId,
    String? workoutName,
    DateTime? startedAt,
    DateTime? endedAt,
    int? activeMilliseconds,
    Object? plannedSeconds = _Undefined,
    String? completionLocalDay,
    int? completionUtcOffsetMinutes,
    List<_i6e3doae.WorkoutExercisePlan>? exercises,
    List<_i1nycfmo.WorkoutSetInput>? sets,
    Object? planCalorieEstimate = _Undefined,
  }) {
    return WorkoutFinalizationRequest(
      clientSessionId: clientSessionId ?? this.clientSessionId,
      workoutName: workoutName ?? this.workoutName,
      startedAt: startedAt ?? this.startedAt,
      endedAt: endedAt ?? this.endedAt,
      activeMilliseconds: activeMilliseconds ?? this.activeMilliseconds,
      plannedSeconds: plannedSeconds is int?
          ? plannedSeconds
          : this.plannedSeconds,
      completionLocalDay: completionLocalDay ?? this.completionLocalDay,
      completionUtcOffsetMinutes:
          completionUtcOffsetMinutes ?? this.completionUtcOffsetMinutes,
      exercises:
          exercises ?? this.exercises.map((e0) => e0.copyWith()).toList(),
      sets: sets ?? this.sets.map((e0) => e0.copyWith()).toList(),
      planCalorieEstimate: planCalorieEstimate is double?
          ? planCalorieEstimate
          : this.planCalorieEstimate,
    );
  }
}

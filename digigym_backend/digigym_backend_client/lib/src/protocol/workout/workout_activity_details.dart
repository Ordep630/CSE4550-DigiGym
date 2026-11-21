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
import '../workout/workout_set_record.dart' as _imddvc3v;

abstract class WorkoutActivityDetails
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  WorkoutActivityDetails._({
    required this.workout,
    required this.exercises,
    required this.sets,
  });

  factory WorkoutActivityDetails({
    required _ijptn9p6.CompletedWorkout workout,
    required List<_iehie1ky.WorkoutExerciseRecord> exercises,
    required List<_imddvc3v.WorkoutSetRecord> sets,
  }) = _WorkoutActivityDetailsImpl;

  factory WorkoutActivityDetails.fromJson(
    Map<String, dynamic> jsonSerialization,
  ) {
    return WorkoutActivityDetails(
      workout: _ikjknwtv.Protocol().deserialize<_ijptn9p6.CompletedWorkout>(
        jsonSerialization['workout'],
      ),
      exercises: _ikjknwtv.Protocol()
          .deserialize<List<_iehie1ky.WorkoutExerciseRecord>>(
            jsonSerialization['exercises'],
          ),
      sets: _ikjknwtv.Protocol().deserialize<List<_imddvc3v.WorkoutSetRecord>>(
        jsonSerialization['sets'],
      ),
    );
  }

  _ijptn9p6.CompletedWorkout workout;

  List<_iehie1ky.WorkoutExerciseRecord> exercises;

  List<_imddvc3v.WorkoutSetRecord> sets;

  /// Returns a shallow copy of this [WorkoutActivityDetails]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  WorkoutActivityDetails copyWith({
    _ijptn9p6.CompletedWorkout? workout,
    List<_iehie1ky.WorkoutExerciseRecord>? exercises,
    List<_imddvc3v.WorkoutSetRecord>? sets,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'WorkoutActivityDetails',
      'workout': workout.toJson(),
      'exercises': exercises.toJson(valueToJson: (v) => v.toJson()),
      'sets': sets.toJson(valueToJson: (v) => v.toJson()),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'WorkoutActivityDetails',
      'workout': workout.toJsonForProtocol(),
      'exercises': exercises.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      'sets': sets.toJson(valueToJson: (v) => v.toJsonForProtocol()),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _WorkoutActivityDetailsImpl extends WorkoutActivityDetails {
  _WorkoutActivityDetailsImpl({
    required _ijptn9p6.CompletedWorkout workout,
    required List<_iehie1ky.WorkoutExerciseRecord> exercises,
    required List<_imddvc3v.WorkoutSetRecord> sets,
  }) : super._(
         workout: workout,
         exercises: exercises,
         sets: sets,
       );

  /// Returns a shallow copy of this [WorkoutActivityDetails]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  WorkoutActivityDetails copyWith({
    _ijptn9p6.CompletedWorkout? workout,
    List<_iehie1ky.WorkoutExerciseRecord>? exercises,
    List<_imddvc3v.WorkoutSetRecord>? sets,
  }) {
    return WorkoutActivityDetails(
      workout: workout ?? this.workout.copyWith(),
      exercises:
          exercises ?? this.exercises.map((e0) => e0.copyWith()).toList(),
      sets: sets ?? this.sets.map((e0) => e0.copyWith()).toList(),
    );
  }
}

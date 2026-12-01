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
import '../workout/workout_outcome.dart' as _i87gvl2i;

abstract class CompletedWorkout
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  CompletedWorkout._({
    this.id,
    required this.authUserId,
    this.authUser,
    required this.workoutName,
    required this.durationMinutes,
    required this.details,
    required this.completedAt,
    this.clientSessionId,
    this.activeMilliseconds,
    this.plannedSeconds,
    this.outcome,
    this.completionPolicyVersion,
    this.planProvenance,
    this.startedAt,
    this.endedAt,
    this.completionLocalDay,
    this.completionUtcOffsetMinutes,
    this.prescribedWorkUnits,
    this.completedPrescribedWorkUnits,
    this.recordedCompletion,
    this.activityEligible,
    this.planCompletionEligible,
    this.planCalorieEstimate,
    this.estimateMethod,
  });

  factory CompletedWorkout({
    int? id,
    required _isc.UuidValue authUserId,
    _iacc.AuthUser? authUser,
    required String workoutName,
    required int durationMinutes,
    required String details,
    required DateTime completedAt,
    _isc.UuidValue? clientSessionId,
    int? activeMilliseconds,
    int? plannedSeconds,
    _i87gvl2i.WorkoutOutcome? outcome,
    int? completionPolicyVersion,
    String? planProvenance,
    DateTime? startedAt,
    DateTime? endedAt,
    String? completionLocalDay,
    int? completionUtcOffsetMinutes,
    int? prescribedWorkUnits,
    int? completedPrescribedWorkUnits,
    double? recordedCompletion,
    bool? activityEligible,
    bool? planCompletionEligible,
    double? planCalorieEstimate,
    String? estimateMethod,
  }) = _CompletedWorkoutImpl;

  factory CompletedWorkout.fromJson(Map<String, dynamic> jsonSerialization) {
    return CompletedWorkout(
      id: jsonSerialization['id'] as int?,
      authUserId: _isc.UuidValueJsonExtension.fromJson(
        jsonSerialization['authUserId'],
      ),
      authUser: jsonSerialization['authUser'] == null
          ? null
          : _ikjknwtv.Protocol().deserialize<_iacc.AuthUser>(
              jsonSerialization['authUser'],
            ),
      workoutName: jsonSerialization['workoutName'] as String,
      durationMinutes: jsonSerialization['durationMinutes'] as int,
      details: jsonSerialization['details'] as String,
      completedAt: _isc.DateTimeJsonExtension.fromJson(
        jsonSerialization['completedAt'],
      ),
      clientSessionId: jsonSerialization['clientSessionId'] == null
          ? null
          : _isc.UuidValueJsonExtension.fromJson(
              jsonSerialization['clientSessionId'],
            ),
      activeMilliseconds: jsonSerialization['activeMilliseconds'] as int?,
      plannedSeconds: jsonSerialization['plannedSeconds'] as int?,
      outcome: jsonSerialization['outcome'] == null
          ? null
          : _i87gvl2i.WorkoutOutcome.fromJson(
              (jsonSerialization['outcome'] as String),
            ),
      completionPolicyVersion:
          jsonSerialization['completionPolicyVersion'] as int?,
      planProvenance: jsonSerialization['planProvenance'] as String?,
      startedAt: jsonSerialization['startedAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['startedAt']),
      endedAt: jsonSerialization['endedAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['endedAt']),
      completionLocalDay: jsonSerialization['completionLocalDay'] as String?,
      completionUtcOffsetMinutes:
          jsonSerialization['completionUtcOffsetMinutes'] as int?,
      prescribedWorkUnits: jsonSerialization['prescribedWorkUnits'] as int?,
      completedPrescribedWorkUnits:
          jsonSerialization['completedPrescribedWorkUnits'] as int?,
      recordedCompletion: (jsonSerialization['recordedCompletion'] as num?)
          ?.toDouble(),
      activityEligible: jsonSerialization['activityEligible'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(
              jsonSerialization['activityEligible'],
            ),
      planCompletionEligible:
          jsonSerialization['planCompletionEligible'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(
              jsonSerialization['planCompletionEligible'],
            ),
      planCalorieEstimate: (jsonSerialization['planCalorieEstimate'] as num?)
          ?.toDouble(),
      estimateMethod: jsonSerialization['estimateMethod'] as String?,
    );
  }

  /// The database id, set if the object has been inserted into the
  /// database or if it has been fetched from the database. Otherwise,
  /// the id will be null.
  int? id;

  _isc.UuidValue authUserId;

  _iacc.AuthUser? authUser;

  String workoutName;

  int durationMinutes;

  String details;

  DateTime completedAt;

  _isc.UuidValue? clientSessionId;

  int? activeMilliseconds;

  int? plannedSeconds;

  _i87gvl2i.WorkoutOutcome? outcome;

  int? completionPolicyVersion;

  String? planProvenance;

  DateTime? startedAt;

  DateTime? endedAt;

  String? completionLocalDay;

  int? completionUtcOffsetMinutes;

  int? prescribedWorkUnits;

  int? completedPrescribedWorkUnits;

  double? recordedCompletion;

  bool? activityEligible;

  bool? planCompletionEligible;

  double? planCalorieEstimate;

  String? estimateMethod;

  /// Returns a shallow copy of this [CompletedWorkout]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  CompletedWorkout copyWith({
    int? id,
    _isc.UuidValue? authUserId,
    _iacc.AuthUser? authUser,
    String? workoutName,
    int? durationMinutes,
    String? details,
    DateTime? completedAt,
    _isc.UuidValue? clientSessionId,
    int? activeMilliseconds,
    int? plannedSeconds,
    _i87gvl2i.WorkoutOutcome? outcome,
    int? completionPolicyVersion,
    String? planProvenance,
    DateTime? startedAt,
    DateTime? endedAt,
    String? completionLocalDay,
    int? completionUtcOffsetMinutes,
    int? prescribedWorkUnits,
    int? completedPrescribedWorkUnits,
    double? recordedCompletion,
    bool? activityEligible,
    bool? planCompletionEligible,
    double? planCalorieEstimate,
    String? estimateMethod,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'CompletedWorkout',
      if (id != null) 'id': id,
      'authUserId': authUserId.toJson(),
      if (authUser != null) 'authUser': authUser?.toJson(),
      'workoutName': workoutName,
      'durationMinutes': durationMinutes,
      'details': details,
      'completedAt': completedAt.toJson(),
      if (clientSessionId != null) 'clientSessionId': clientSessionId?.toJson(),
      if (activeMilliseconds != null) 'activeMilliseconds': activeMilliseconds,
      if (plannedSeconds != null) 'plannedSeconds': plannedSeconds,
      if (outcome != null) 'outcome': outcome?.toJson(),
      if (completionPolicyVersion != null)
        'completionPolicyVersion': completionPolicyVersion,
      if (planProvenance != null) 'planProvenance': planProvenance,
      if (startedAt != null) 'startedAt': startedAt?.toJson(),
      if (endedAt != null) 'endedAt': endedAt?.toJson(),
      if (completionLocalDay != null) 'completionLocalDay': completionLocalDay,
      if (completionUtcOffsetMinutes != null)
        'completionUtcOffsetMinutes': completionUtcOffsetMinutes,
      if (prescribedWorkUnits != null)
        'prescribedWorkUnits': prescribedWorkUnits,
      if (completedPrescribedWorkUnits != null)
        'completedPrescribedWorkUnits': completedPrescribedWorkUnits,
      if (recordedCompletion != null) 'recordedCompletion': recordedCompletion,
      if (activityEligible != null) 'activityEligible': activityEligible,
      if (planCompletionEligible != null)
        'planCompletionEligible': planCompletionEligible,
      if (planCalorieEstimate != null)
        'planCalorieEstimate': planCalorieEstimate,
      if (estimateMethod != null) 'estimateMethod': estimateMethod,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'CompletedWorkout',
      if (id != null) 'id': id,
      'authUserId': authUserId.toJson(),
      if (authUser != null) 'authUser': authUser?.toJson(),
      'workoutName': workoutName,
      'durationMinutes': durationMinutes,
      'details': details,
      'completedAt': completedAt.toJson(),
      if (clientSessionId != null) 'clientSessionId': clientSessionId?.toJson(),
      if (activeMilliseconds != null) 'activeMilliseconds': activeMilliseconds,
      if (plannedSeconds != null) 'plannedSeconds': plannedSeconds,
      if (outcome != null) 'outcome': outcome?.toJson(),
      if (completionPolicyVersion != null)
        'completionPolicyVersion': completionPolicyVersion,
      if (planProvenance != null) 'planProvenance': planProvenance,
      if (startedAt != null) 'startedAt': startedAt?.toJson(),
      if (endedAt != null) 'endedAt': endedAt?.toJson(),
      if (completionLocalDay != null) 'completionLocalDay': completionLocalDay,
      if (completionUtcOffsetMinutes != null)
        'completionUtcOffsetMinutes': completionUtcOffsetMinutes,
      if (prescribedWorkUnits != null)
        'prescribedWorkUnits': prescribedWorkUnits,
      if (completedPrescribedWorkUnits != null)
        'completedPrescribedWorkUnits': completedPrescribedWorkUnits,
      if (recordedCompletion != null) 'recordedCompletion': recordedCompletion,
      if (activityEligible != null) 'activityEligible': activityEligible,
      if (planCompletionEligible != null)
        'planCompletionEligible': planCompletionEligible,
      if (planCalorieEstimate != null)
        'planCalorieEstimate': planCalorieEstimate,
      if (estimateMethod != null) 'estimateMethod': estimateMethod,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _CompletedWorkoutImpl extends CompletedWorkout {
  _CompletedWorkoutImpl({
    int? id,
    required _isc.UuidValue authUserId,
    _iacc.AuthUser? authUser,
    required String workoutName,
    required int durationMinutes,
    required String details,
    required DateTime completedAt,
    _isc.UuidValue? clientSessionId,
    int? activeMilliseconds,
    int? plannedSeconds,
    _i87gvl2i.WorkoutOutcome? outcome,
    int? completionPolicyVersion,
    String? planProvenance,
    DateTime? startedAt,
    DateTime? endedAt,
    String? completionLocalDay,
    int? completionUtcOffsetMinutes,
    int? prescribedWorkUnits,
    int? completedPrescribedWorkUnits,
    double? recordedCompletion,
    bool? activityEligible,
    bool? planCompletionEligible,
    double? planCalorieEstimate,
    String? estimateMethod,
  }) : super._(
         id: id,
         authUserId: authUserId,
         authUser: authUser,
         workoutName: workoutName,
         durationMinutes: durationMinutes,
         details: details,
         completedAt: completedAt,
         clientSessionId: clientSessionId,
         activeMilliseconds: activeMilliseconds,
         plannedSeconds: plannedSeconds,
         outcome: outcome,
         completionPolicyVersion: completionPolicyVersion,
         planProvenance: planProvenance,
         startedAt: startedAt,
         endedAt: endedAt,
         completionLocalDay: completionLocalDay,
         completionUtcOffsetMinutes: completionUtcOffsetMinutes,
         prescribedWorkUnits: prescribedWorkUnits,
         completedPrescribedWorkUnits: completedPrescribedWorkUnits,
         recordedCompletion: recordedCompletion,
         activityEligible: activityEligible,
         planCompletionEligible: planCompletionEligible,
         planCalorieEstimate: planCalorieEstimate,
         estimateMethod: estimateMethod,
       );

  /// Returns a shallow copy of this [CompletedWorkout]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  CompletedWorkout copyWith({
    Object? id = _Undefined,
    _isc.UuidValue? authUserId,
    Object? authUser = _Undefined,
    String? workoutName,
    int? durationMinutes,
    String? details,
    DateTime? completedAt,
    Object? clientSessionId = _Undefined,
    Object? activeMilliseconds = _Undefined,
    Object? plannedSeconds = _Undefined,
    Object? outcome = _Undefined,
    Object? completionPolicyVersion = _Undefined,
    Object? planProvenance = _Undefined,
    Object? startedAt = _Undefined,
    Object? endedAt = _Undefined,
    Object? completionLocalDay = _Undefined,
    Object? completionUtcOffsetMinutes = _Undefined,
    Object? prescribedWorkUnits = _Undefined,
    Object? completedPrescribedWorkUnits = _Undefined,
    Object? recordedCompletion = _Undefined,
    Object? activityEligible = _Undefined,
    Object? planCompletionEligible = _Undefined,
    Object? planCalorieEstimate = _Undefined,
    Object? estimateMethod = _Undefined,
  }) {
    return CompletedWorkout(
      id: id is int? ? id : this.id,
      authUserId: authUserId ?? this.authUserId,
      authUser: authUser is _iacc.AuthUser?
          ? authUser
          : this.authUser?.copyWith(),
      workoutName: workoutName ?? this.workoutName,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      details: details ?? this.details,
      completedAt: completedAt ?? this.completedAt,
      clientSessionId: clientSessionId is _isc.UuidValue?
          ? clientSessionId
          : this.clientSessionId,
      activeMilliseconds: activeMilliseconds is int?
          ? activeMilliseconds
          : this.activeMilliseconds,
      plannedSeconds: plannedSeconds is int?
          ? plannedSeconds
          : this.plannedSeconds,
      outcome: outcome is _i87gvl2i.WorkoutOutcome? ? outcome : this.outcome,
      completionPolicyVersion: completionPolicyVersion is int?
          ? completionPolicyVersion
          : this.completionPolicyVersion,
      planProvenance: planProvenance is String?
          ? planProvenance
          : this.planProvenance,
      startedAt: startedAt is DateTime? ? startedAt : this.startedAt,
      endedAt: endedAt is DateTime? ? endedAt : this.endedAt,
      completionLocalDay: completionLocalDay is String?
          ? completionLocalDay
          : this.completionLocalDay,
      completionUtcOffsetMinutes: completionUtcOffsetMinutes is int?
          ? completionUtcOffsetMinutes
          : this.completionUtcOffsetMinutes,
      prescribedWorkUnits: prescribedWorkUnits is int?
          ? prescribedWorkUnits
          : this.prescribedWorkUnits,
      completedPrescribedWorkUnits: completedPrescribedWorkUnits is int?
          ? completedPrescribedWorkUnits
          : this.completedPrescribedWorkUnits,
      recordedCompletion: recordedCompletion is double?
          ? recordedCompletion
          : this.recordedCompletion,
      activityEligible: activityEligible is bool?
          ? activityEligible
          : this.activityEligible,
      planCompletionEligible: planCompletionEligible is bool?
          ? planCompletionEligible
          : this.planCompletionEligible,
      planCalorieEstimate: planCalorieEstimate is double?
          ? planCalorieEstimate
          : this.planCalorieEstimate,
      estimateMethod: estimateMethod is String?
          ? estimateMethod
          : this.estimateMethod,
    );
  }
}

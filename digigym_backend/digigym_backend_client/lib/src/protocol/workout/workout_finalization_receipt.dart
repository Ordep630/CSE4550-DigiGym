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
import '../workout/workout_outcome.dart' as _i87gvl2i;

abstract class WorkoutFinalizationReceipt
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  WorkoutFinalizationReceipt._({
    required this.clientSessionId,
    required this.historyId,
    required this.finalizedAt,
    required this.outcome,
    required this.completionPolicyVersion,
    this.prescribedWorkUnits,
    this.completedPrescribedWorkUnits,
    this.recordedCompletion,
    required this.activityEligible,
    required this.planCompletionEligible,
  });

  factory WorkoutFinalizationReceipt({
    required _isc.UuidValue clientSessionId,
    required int historyId,
    required DateTime finalizedAt,
    required _i87gvl2i.WorkoutOutcome outcome,
    required int completionPolicyVersion,
    int? prescribedWorkUnits,
    int? completedPrescribedWorkUnits,
    double? recordedCompletion,
    required bool activityEligible,
    required bool planCompletionEligible,
  }) = _WorkoutFinalizationReceiptImpl;

  factory WorkoutFinalizationReceipt.fromJson(
    Map<String, dynamic> jsonSerialization,
  ) {
    return WorkoutFinalizationReceipt(
      clientSessionId: _isc.UuidValueJsonExtension.fromJson(
        jsonSerialization['clientSessionId'],
      ),
      historyId: jsonSerialization['historyId'] as int,
      finalizedAt: _isc.DateTimeJsonExtension.fromJson(
        jsonSerialization['finalizedAt'],
      ),
      outcome: _i87gvl2i.WorkoutOutcome.fromJson(
        (jsonSerialization['outcome'] as String),
      ),
      completionPolicyVersion:
          jsonSerialization['completionPolicyVersion'] as int,
      prescribedWorkUnits: jsonSerialization['prescribedWorkUnits'] as int?,
      completedPrescribedWorkUnits:
          jsonSerialization['completedPrescribedWorkUnits'] as int?,
      recordedCompletion: (jsonSerialization['recordedCompletion'] as num?)
          ?.toDouble(),
      activityEligible: _isc.BoolJsonExtension.fromJson(
        jsonSerialization['activityEligible'],
      ),
      planCompletionEligible: _isc.BoolJsonExtension.fromJson(
        jsonSerialization['planCompletionEligible'],
      ),
    );
  }

  _isc.UuidValue clientSessionId;

  int historyId;

  DateTime finalizedAt;

  _i87gvl2i.WorkoutOutcome outcome;

  int completionPolicyVersion;

  int? prescribedWorkUnits;

  int? completedPrescribedWorkUnits;

  double? recordedCompletion;

  bool activityEligible;

  bool planCompletionEligible;

  /// Returns a shallow copy of this [WorkoutFinalizationReceipt]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  WorkoutFinalizationReceipt copyWith({
    _isc.UuidValue? clientSessionId,
    int? historyId,
    DateTime? finalizedAt,
    _i87gvl2i.WorkoutOutcome? outcome,
    int? completionPolicyVersion,
    int? prescribedWorkUnits,
    int? completedPrescribedWorkUnits,
    double? recordedCompletion,
    bool? activityEligible,
    bool? planCompletionEligible,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'WorkoutFinalizationReceipt',
      'clientSessionId': clientSessionId.toJson(),
      'historyId': historyId,
      'finalizedAt': finalizedAt.toJson(),
      'outcome': outcome.toJson(),
      'completionPolicyVersion': completionPolicyVersion,
      if (prescribedWorkUnits != null)
        'prescribedWorkUnits': prescribedWorkUnits,
      if (completedPrescribedWorkUnits != null)
        'completedPrescribedWorkUnits': completedPrescribedWorkUnits,
      if (recordedCompletion != null) 'recordedCompletion': recordedCompletion,
      'activityEligible': activityEligible,
      'planCompletionEligible': planCompletionEligible,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'WorkoutFinalizationReceipt',
      'clientSessionId': clientSessionId.toJson(),
      'historyId': historyId,
      'finalizedAt': finalizedAt.toJson(),
      'outcome': outcome.toJson(),
      'completionPolicyVersion': completionPolicyVersion,
      if (prescribedWorkUnits != null)
        'prescribedWorkUnits': prescribedWorkUnits,
      if (completedPrescribedWorkUnits != null)
        'completedPrescribedWorkUnits': completedPrescribedWorkUnits,
      if (recordedCompletion != null) 'recordedCompletion': recordedCompletion,
      'activityEligible': activityEligible,
      'planCompletionEligible': planCompletionEligible,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _WorkoutFinalizationReceiptImpl extends WorkoutFinalizationReceipt {
  _WorkoutFinalizationReceiptImpl({
    required _isc.UuidValue clientSessionId,
    required int historyId,
    required DateTime finalizedAt,
    required _i87gvl2i.WorkoutOutcome outcome,
    required int completionPolicyVersion,
    int? prescribedWorkUnits,
    int? completedPrescribedWorkUnits,
    double? recordedCompletion,
    required bool activityEligible,
    required bool planCompletionEligible,
  }) : super._(
         clientSessionId: clientSessionId,
         historyId: historyId,
         finalizedAt: finalizedAt,
         outcome: outcome,
         completionPolicyVersion: completionPolicyVersion,
         prescribedWorkUnits: prescribedWorkUnits,
         completedPrescribedWorkUnits: completedPrescribedWorkUnits,
         recordedCompletion: recordedCompletion,
         activityEligible: activityEligible,
         planCompletionEligible: planCompletionEligible,
       );

  /// Returns a shallow copy of this [WorkoutFinalizationReceipt]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  WorkoutFinalizationReceipt copyWith({
    _isc.UuidValue? clientSessionId,
    int? historyId,
    DateTime? finalizedAt,
    _i87gvl2i.WorkoutOutcome? outcome,
    int? completionPolicyVersion,
    Object? prescribedWorkUnits = _Undefined,
    Object? completedPrescribedWorkUnits = _Undefined,
    Object? recordedCompletion = _Undefined,
    bool? activityEligible,
    bool? planCompletionEligible,
  }) {
    return WorkoutFinalizationReceipt(
      clientSessionId: clientSessionId ?? this.clientSessionId,
      historyId: historyId ?? this.historyId,
      finalizedAt: finalizedAt ?? this.finalizedAt,
      outcome: outcome ?? this.outcome,
      completionPolicyVersion:
          completionPolicyVersion ?? this.completionPolicyVersion,
      prescribedWorkUnits: prescribedWorkUnits is int?
          ? prescribedWorkUnits
          : this.prescribedWorkUnits,
      completedPrescribedWorkUnits: completedPrescribedWorkUnits is int?
          ? completedPrescribedWorkUnits
          : this.completedPrescribedWorkUnits,
      recordedCompletion: recordedCompletion is double?
          ? recordedCompletion
          : this.recordedCompletion,
      activityEligible: activityEligible ?? this.activityEligible,
      planCompletionEligible:
          planCompletionEligible ?? this.planCompletionEligible,
    );
  }
}

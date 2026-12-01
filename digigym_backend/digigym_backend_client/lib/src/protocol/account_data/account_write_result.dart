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
import '../account_data/account_document.dart' as _if4dl2ow;

abstract class AccountWriteResult
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  AccountWriteResult._({
    required this.accepted,
    required this.replayed,
    this.mutationRevision,
    this.document,
  });

  factory AccountWriteResult({
    required bool accepted,
    required bool replayed,
    int? mutationRevision,
    _if4dl2ow.AccountDocument? document,
  }) = _AccountWriteResultImpl;

  factory AccountWriteResult.fromJson(Map<String, dynamic> jsonSerialization) {
    return AccountWriteResult(
      accepted: _isc.BoolJsonExtension.fromJson(jsonSerialization['accepted']),
      replayed: _isc.BoolJsonExtension.fromJson(jsonSerialization['replayed']),
      mutationRevision: jsonSerialization['mutationRevision'] as int?,
      document: jsonSerialization['document'] == null
          ? null
          : _ikjknwtv.Protocol().deserialize<_if4dl2ow.AccountDocument>(
              jsonSerialization['document'],
            ),
    );
  }

  bool accepted;

  bool replayed;

  int? mutationRevision;

  _if4dl2ow.AccountDocument? document;

  /// Returns a shallow copy of this [AccountWriteResult]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  AccountWriteResult copyWith({
    bool? accepted,
    bool? replayed,
    int? mutationRevision,
    _if4dl2ow.AccountDocument? document,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'AccountWriteResult',
      'accepted': accepted,
      'replayed': replayed,
      if (mutationRevision != null) 'mutationRevision': mutationRevision,
      if (document != null) 'document': document?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'AccountWriteResult',
      'accepted': accepted,
      'replayed': replayed,
      if (mutationRevision != null) 'mutationRevision': mutationRevision,
      if (document != null) 'document': document?.toJsonForProtocol(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _AccountWriteResultImpl extends AccountWriteResult {
  _AccountWriteResultImpl({
    required bool accepted,
    required bool replayed,
    int? mutationRevision,
    _if4dl2ow.AccountDocument? document,
  }) : super._(
         accepted: accepted,
         replayed: replayed,
         mutationRevision: mutationRevision,
         document: document,
       );

  /// Returns a shallow copy of this [AccountWriteResult]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  AccountWriteResult copyWith({
    bool? accepted,
    bool? replayed,
    Object? mutationRevision = _Undefined,
    Object? document = _Undefined,
  }) {
    return AccountWriteResult(
      accepted: accepted ?? this.accepted,
      replayed: replayed ?? this.replayed,
      mutationRevision: mutationRevision is int?
          ? mutationRevision
          : this.mutationRevision,
      document: document is _if4dl2ow.AccountDocument?
          ? document
          : this.document?.copyWith(),
    );
  }
}

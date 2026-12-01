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

abstract class AccountDocument
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  AccountDocument._({
    this.id,
    required this.authUserId,
    this.authUser,
    required this.namespace,
    required this.payload,
    required this.revision,
    required this.updatedAt,
  });

  factory AccountDocument({
    int? id,
    required _isc.UuidValue authUserId,
    _iacc.AuthUser? authUser,
    required String namespace,
    required String payload,
    required int revision,
    required DateTime updatedAt,
  }) = _AccountDocumentImpl;

  factory AccountDocument.fromJson(Map<String, dynamic> jsonSerialization) {
    return AccountDocument(
      id: jsonSerialization['id'] as int?,
      authUserId: _isc.UuidValueJsonExtension.fromJson(
        jsonSerialization['authUserId'],
      ),
      authUser: jsonSerialization['authUser'] == null
          ? null
          : _ikjknwtv.Protocol().deserialize<_iacc.AuthUser>(
              jsonSerialization['authUser'],
            ),
      namespace: jsonSerialization['namespace'] as String,
      payload: jsonSerialization['payload'] as String,
      revision: jsonSerialization['revision'] as int,
      updatedAt: _isc.DateTimeJsonExtension.fromJson(
        jsonSerialization['updatedAt'],
      ),
    );
  }

  /// The database id, set if the object has been inserted into the
  /// database or if it has been fetched from the database. Otherwise,
  /// the id will be null.
  int? id;

  _isc.UuidValue authUserId;

  _iacc.AuthUser? authUser;

  String namespace;

  String payload;

  int revision;

  DateTime updatedAt;

  /// Returns a shallow copy of this [AccountDocument]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  AccountDocument copyWith({
    int? id,
    _isc.UuidValue? authUserId,
    _iacc.AuthUser? authUser,
    String? namespace,
    String? payload,
    int? revision,
    DateTime? updatedAt,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'AccountDocument',
      if (id != null) 'id': id,
      'authUserId': authUserId.toJson(),
      if (authUser != null) 'authUser': authUser?.toJson(),
      'namespace': namespace,
      'payload': payload,
      'revision': revision,
      'updatedAt': updatedAt.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'AccountDocument',
      if (id != null) 'id': id,
      'authUserId': authUserId.toJson(),
      if (authUser != null) 'authUser': authUser?.toJson(),
      'namespace': namespace,
      'payload': payload,
      'revision': revision,
      'updatedAt': updatedAt.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _AccountDocumentImpl extends AccountDocument {
  _AccountDocumentImpl({
    int? id,
    required _isc.UuidValue authUserId,
    _iacc.AuthUser? authUser,
    required String namespace,
    required String payload,
    required int revision,
    required DateTime updatedAt,
  }) : super._(
         id: id,
         authUserId: authUserId,
         authUser: authUser,
         namespace: namespace,
         payload: payload,
         revision: revision,
         updatedAt: updatedAt,
       );

  /// Returns a shallow copy of this [AccountDocument]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  AccountDocument copyWith({
    Object? id = _Undefined,
    _isc.UuidValue? authUserId,
    Object? authUser = _Undefined,
    String? namespace,
    String? payload,
    int? revision,
    DateTime? updatedAt,
  }) {
    return AccountDocument(
      id: id is int? ? id : this.id,
      authUserId: authUserId ?? this.authUserId,
      authUser: authUser is _iacc.AuthUser?
          ? authUser
          : this.authUser?.copyWith(),
      namespace: namespace ?? this.namespace,
      payload: payload ?? this.payload,
      revision: revision ?? this.revision,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

/* AUTOMATICALLY GENERATED CODE DO NOT MODIFY */
/*   To generate run: "serverpod generate"    */

// ignore_for_file: implementation_imports
// ignore_for_file: library_private_types_in_public_api
// ignore_for_file: non_constant_identifier_names
// ignore_for_file: public_member_api_docs
// ignore_for_file: type_literal_in_constant_pattern
// ignore_for_file: use_super_parameters
// ignore_for_file: invalid_use_of_internal_member
// ignore_for_file: dead_code, unnecessary_null_comparison

// ignore_for_file: no_leading_underscores_for_library_prefixes
import 'package:digigym_backend_server/src/generated/protocol.dart'
    as _iy52kuyx;
import 'package:serverpod/serverpod.dart' as _is;
import 'package:serverpod_auth_core_server/serverpod_auth_core_server.dart'
    as _iacs;
import '../workout/workout_finalization_receipt.dart' as _ixygvomu;

abstract class WorkoutFinalizationKey
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  WorkoutFinalizationKey._({
    this.id,
    required this.authUserId,
    this.authUser,
    required this.clientSessionId,
    required this.requestDigest,
    required this.receipt,
  });

  factory WorkoutFinalizationKey({
    int? id,
    required _is.UuidValue authUserId,
    _iacs.AuthUser? authUser,
    required _is.UuidValue clientSessionId,
    required String requestDigest,
    required _ixygvomu.WorkoutFinalizationReceipt receipt,
  }) = _WorkoutFinalizationKeyImpl;

  factory WorkoutFinalizationKey.fromJson(
    Map<String, dynamic> jsonSerialization,
  ) {
    return WorkoutFinalizationKey(
      id: jsonSerialization['id'] as int?,
      authUserId: _is.UuidValueJsonExtension.fromJson(
        jsonSerialization['authUserId'],
      ),
      authUser: jsonSerialization['authUser'] == null
          ? null
          : _iy52kuyx.Protocol().deserialize<_iacs.AuthUser>(
              jsonSerialization['authUser'],
            ),
      clientSessionId: _is.UuidValueJsonExtension.fromJson(
        jsonSerialization['clientSessionId'],
      ),
      requestDigest: jsonSerialization['requestDigest'] as String,
      receipt: _iy52kuyx.Protocol()
          .deserialize<_ixygvomu.WorkoutFinalizationReceipt>(
            jsonSerialization['receipt'],
          ),
    );
  }

  static final t = WorkoutFinalizationKeyTable();

  static const db = WorkoutFinalizationKeyRepository._();

  @override
  int? id;

  _is.UuidValue authUserId;

  _iacs.AuthUser? authUser;

  _is.UuidValue clientSessionId;

  String requestDigest;

  _ixygvomu.WorkoutFinalizationReceipt receipt;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [WorkoutFinalizationKey]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  WorkoutFinalizationKey copyWith({
    int? id,
    _is.UuidValue? authUserId,
    _iacs.AuthUser? authUser,
    _is.UuidValue? clientSessionId,
    String? requestDigest,
    _ixygvomu.WorkoutFinalizationReceipt? receipt,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'WorkoutFinalizationKey',
      if (id != null) 'id': id,
      'authUserId': authUserId.toJson(),
      if (authUser != null) 'authUser': authUser?.toJson(),
      'clientSessionId': clientSessionId.toJson(),
      'requestDigest': requestDigest,
      'receipt': receipt.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  static WorkoutFinalizationKeyInclude include({
    _iacs.AuthUserInclude? authUser,
  }) {
    return WorkoutFinalizationKeyInclude._(authUser: authUser);
  }

  static WorkoutFinalizationKeyIncludeList includeList({
    _is.WhereExpressionBuilder<WorkoutFinalizationKeyTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<WorkoutFinalizationKeyTable>? orderBy,
    _is.OrderByListBuilder<WorkoutFinalizationKeyTable>? orderByList,
    WorkoutFinalizationKeyInclude? include,
  }) {
    return WorkoutFinalizationKeyIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(WorkoutFinalizationKey.t),
      orderByList: orderByList?.call(WorkoutFinalizationKey.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _WorkoutFinalizationKeyImpl extends WorkoutFinalizationKey {
  _WorkoutFinalizationKeyImpl({
    int? id,
    required _is.UuidValue authUserId,
    _iacs.AuthUser? authUser,
    required _is.UuidValue clientSessionId,
    required String requestDigest,
    required _ixygvomu.WorkoutFinalizationReceipt receipt,
  }) : super._(
         id: id,
         authUserId: authUserId,
         authUser: authUser,
         clientSessionId: clientSessionId,
         requestDigest: requestDigest,
         receipt: receipt,
       );

  /// Returns a shallow copy of this [WorkoutFinalizationKey]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  WorkoutFinalizationKey copyWith({
    Object? id = _Undefined,
    _is.UuidValue? authUserId,
    Object? authUser = _Undefined,
    _is.UuidValue? clientSessionId,
    String? requestDigest,
    _ixygvomu.WorkoutFinalizationReceipt? receipt,
  }) {
    return WorkoutFinalizationKey(
      id: id is int? ? id : this.id,
      authUserId: authUserId ?? this.authUserId,
      authUser: authUser is _iacs.AuthUser?
          ? authUser
          : this.authUser?.copyWith(),
      clientSessionId: clientSessionId ?? this.clientSessionId,
      requestDigest: requestDigest ?? this.requestDigest,
      receipt: receipt ?? this.receipt.copyWith(),
    );
  }
}

class WorkoutFinalizationKeyUpdateTable
    extends _is.UpdateTable<WorkoutFinalizationKeyTable> {
  WorkoutFinalizationKeyUpdateTable(super.table);

  _is.ColumnValue<_is.UuidValue, _is.UuidValue> authUserId(
    _is.UuidValue value,
  ) => _is.ColumnValue(
    table.authUserId,
    value,
  );

  _is.ColumnValue<_is.UuidValue, _is.UuidValue> clientSessionId(
    _is.UuidValue value,
  ) => _is.ColumnValue(
    table.clientSessionId,
    value,
  );

  _is.ColumnValue<String, String> requestDigest(String value) =>
      _is.ColumnValue(
        table.requestDigest,
        value,
      );

  _is.ColumnValue<
    _ixygvomu.WorkoutFinalizationReceipt,
    _ixygvomu.WorkoutFinalizationReceipt
  >
  receipt(_ixygvomu.WorkoutFinalizationReceipt value) => _is.ColumnValue(
    table.receipt,
    value,
  );
}

class WorkoutFinalizationKeyTable extends _is.Table<int?> {
  WorkoutFinalizationKeyTable({super.tableRelation})
    : super(tableName: 'workout_finalization_key') {
    updateTable = WorkoutFinalizationKeyUpdateTable(this);
    authUserId = _is.ColumnUuid(
      'authUserId',
      this,
    );
    clientSessionId = _is.ColumnUuid(
      'clientSessionId',
      this,
    );
    requestDigest = _is.ColumnString(
      'requestDigest',
      this,
    );
    receipt = _is.ColumnSerializable<_ixygvomu.WorkoutFinalizationReceipt>(
      'receipt',
      this,
    );
  }

  late final WorkoutFinalizationKeyUpdateTable updateTable;

  late final _is.ColumnUuid authUserId;

  _iacs.AuthUserTable? _authUser;

  late final _is.ColumnUuid clientSessionId;

  late final _is.ColumnString requestDigest;

  late final _is.ColumnSerializable<_ixygvomu.WorkoutFinalizationReceipt>
  receipt;

  _iacs.AuthUserTable get authUser {
    if (_authUser != null) return _authUser!;
    _authUser = _is.createRelationTable(
      relationFieldName: 'authUser',
      field: WorkoutFinalizationKey.t.authUserId,
      foreignField: _iacs.AuthUser.t.id,
      tableRelation: tableRelation,
      createTable: (foreignTableRelation) =>
          _iacs.AuthUserTable(tableRelation: foreignTableRelation),
    );
    return _authUser!;
  }

  @override
  List<_is.Column> get columns => [
    id,
    authUserId,
    clientSessionId,
    requestDigest,
    receipt,
  ];

  @override
  _is.Table? getRelationTable(String relationField) {
    if (relationField == 'authUser') {
      return authUser;
    }
    return null;
  }
}

class WorkoutFinalizationKeyInclude extends _is.IncludeObject {
  WorkoutFinalizationKeyInclude._({_iacs.AuthUserInclude? authUser}) {
    _authUser = authUser;
  }

  _iacs.AuthUserInclude? _authUser;

  @override
  Map<String, _is.Include?> get includes => {'authUser': _authUser};

  @override
  _is.Table<int?> get table => WorkoutFinalizationKey.t;
}

class WorkoutFinalizationKeyIncludeList extends _is.IncludeList {
  WorkoutFinalizationKeyIncludeList._({
    _is.WhereExpressionBuilder<WorkoutFinalizationKeyTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(WorkoutFinalizationKey.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => WorkoutFinalizationKey.t;
}

class WorkoutFinalizationKeyRepository {
  const WorkoutFinalizationKeyRepository._();

  final attachRow = const WorkoutFinalizationKeyAttachRowRepository._();

  /// Returns a list of [WorkoutFinalizationKey]s matching the given query parameters.
  ///
  /// Use [where] to specify which items to include in the return value.
  /// If none is specified, all items will be returned.
  ///
  /// To specify the order of the items use [orderBy] or [orderByList]
  /// when sorting by multiple columns.
  ///
  /// The maximum number of items can be set by [limit]. If no limit is set,
  /// all items matching the query will be returned.
  ///
  /// [offset] defines how many items to skip, after which [limit] (or all)
  /// items are read from the database.
  ///
  /// ```dart
  /// var persons = await Persons.db.find(
  ///   session,
  ///   where: (t) => t.lastName.equals('Jones'),
  ///   orderBy: (t) => t.firstName,
  ///   limit: 100,
  /// );
  /// ```
  Future<List<WorkoutFinalizationKey>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<WorkoutFinalizationKeyTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<WorkoutFinalizationKeyTable>? orderBy,
    _is.OrderByListBuilder<WorkoutFinalizationKeyTable>? orderByList,
    _is.Transaction? transaction,
    WorkoutFinalizationKeyInclude? include,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<WorkoutFinalizationKey>(
      where: where?.call(WorkoutFinalizationKey.t),
      orderBy: orderBy?.call(WorkoutFinalizationKey.t),
      orderByList: orderByList?.call(WorkoutFinalizationKey.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      include: include,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Returns the first matching [WorkoutFinalizationKey] matching the given query parameters.
  ///
  /// Use [where] to specify which items to include in the return value.
  /// If none is specified, all items will be returned.
  ///
  /// To specify the order use [orderBy] or [orderByList]
  /// when sorting by multiple columns.
  ///
  /// [offset] defines how many items to skip, after which the next one will be picked.
  ///
  /// ```dart
  /// var youngestPerson = await Persons.db.findFirstRow(
  ///   session,
  ///   where: (t) => t.lastName.equals('Jones'),
  ///   orderBy: (t) => t.age,
  /// );
  /// ```
  Future<WorkoutFinalizationKey?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<WorkoutFinalizationKeyTable>? where,
    int? offset,
    _is.OrderByBuilder<WorkoutFinalizationKeyTable>? orderBy,
    _is.OrderByListBuilder<WorkoutFinalizationKeyTable>? orderByList,
    _is.Transaction? transaction,
    WorkoutFinalizationKeyInclude? include,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<WorkoutFinalizationKey>(
      where: where?.call(WorkoutFinalizationKey.t),
      orderBy: orderBy?.call(WorkoutFinalizationKey.t),
      orderByList: orderByList?.call(WorkoutFinalizationKey.t),
      offset: offset,
      transaction: transaction,
      include: include,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [WorkoutFinalizationKey] by its [id] or null if no such row exists.
  Future<WorkoutFinalizationKey?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    WorkoutFinalizationKeyInclude? include,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<WorkoutFinalizationKey>(
      id,
      transaction: transaction,
      include: include,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [WorkoutFinalizationKey]s in the list and returns the inserted rows.
  ///
  /// The returned [WorkoutFinalizationKey]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// insert, none of the rows will be inserted.
  ///
  /// If [ignoreConflicts] is set to `true`, rows that conflict with existing
  /// rows are silently skipped, and only the successfully inserted rows are
  /// returned.
  ///
  /// If [noReturn] is set to `true`, the inserted rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<WorkoutFinalizationKey>> insert(
    _is.DatabaseSession session,
    List<WorkoutFinalizationKey> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<WorkoutFinalizationKey>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [WorkoutFinalizationKey] and returns the inserted row.
  ///
  /// The returned [WorkoutFinalizationKey] will have its `id` field set.
  Future<WorkoutFinalizationKey> insertRow(
    _is.DatabaseSession session,
    WorkoutFinalizationKey row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<WorkoutFinalizationKey>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [WorkoutFinalizationKey]s in the list and returns the resulting rows.
  ///
  /// If a row conflicts on the given [conflictColumns], the existing row is
  /// updated with the new values. Otherwise, a new row is inserted.
  ///
  /// If [updateColumns] is provided, only those columns will be updated on
  /// conflict. If null, all non-conflict, non-id columns are updated.
  ///
  /// If [updateWhere] is provided, the update only applies to rows matching the
  /// given expression. Conflicting rows that don't match are skipped and not
  /// returned, so the resulting list may be shorter than [rows].
  ///
  /// The returned [WorkoutFinalizationKey]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<WorkoutFinalizationKey>> upsert(
    _is.DatabaseSession session,
    List<WorkoutFinalizationKey> rows, {
    required _is.ColumnSelections<WorkoutFinalizationKeyTable> conflictColumns,
    _is.ColumnSelections<WorkoutFinalizationKeyTable>? updateColumns,
    _is.WhereExpressionBuilder<WorkoutFinalizationKeyTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<WorkoutFinalizationKey>(
      rows,
      conflictColumns: conflictColumns(WorkoutFinalizationKey.t),
      updateColumns: updateColumns?.call(WorkoutFinalizationKey.t),
      updateWhere: updateWhere?.call(WorkoutFinalizationKey.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [WorkoutFinalizationKey] and returns the resulting row.
  ///
  /// If the row conflicts on the given [conflictColumns], the existing row is
  /// updated. Otherwise, a new row is inserted.
  ///
  /// If [updateColumns] is provided, only those columns will be updated on
  /// conflict. If null, all non-conflict, non-id columns are updated.
  ///
  /// If [updateWhere] is provided, the update only applies when the existing
  /// row matches the expression. Returns `null` if no row was affected — for
  /// example when [updateWhere] does not match the conflicting row.
  ///
  /// The returned [WorkoutFinalizationKey] will have its `id` field set.
  Future<WorkoutFinalizationKey?> upsertRow(
    _is.DatabaseSession session,
    WorkoutFinalizationKey row, {
    required _is.ColumnSelections<WorkoutFinalizationKeyTable> conflictColumns,
    _is.ColumnSelections<WorkoutFinalizationKeyTable>? updateColumns,
    _is.WhereExpressionBuilder<WorkoutFinalizationKeyTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<WorkoutFinalizationKey>(
      row,
      conflictColumns: conflictColumns(WorkoutFinalizationKey.t),
      updateColumns: updateColumns?.call(WorkoutFinalizationKey.t),
      updateWhere: updateWhere?.call(WorkoutFinalizationKey.t),
      transaction: transaction,
    );
  }

  /// Updates all [WorkoutFinalizationKey]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<WorkoutFinalizationKey>> update(
    _is.DatabaseSession session,
    List<WorkoutFinalizationKey> rows, {
    _is.ColumnSelections<WorkoutFinalizationKeyTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<WorkoutFinalizationKey>(
      rows,
      columns: columns?.call(WorkoutFinalizationKey.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [WorkoutFinalizationKey]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<WorkoutFinalizationKey> updateRow(
    _is.DatabaseSession session,
    WorkoutFinalizationKey row, {
    _is.ColumnSelections<WorkoutFinalizationKeyTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<WorkoutFinalizationKey>(
      row,
      columns: columns?.call(WorkoutFinalizationKey.t),
      transaction: transaction,
    );
  }

  /// Updates a single [WorkoutFinalizationKey] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<WorkoutFinalizationKey?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<WorkoutFinalizationKeyUpdateTable>
    columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<WorkoutFinalizationKey>(
      id,
      columnValues: columnValues(WorkoutFinalizationKey.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [WorkoutFinalizationKey]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<WorkoutFinalizationKey>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<WorkoutFinalizationKeyUpdateTable>
    columnValues,
    required _is.WhereExpressionBuilder<WorkoutFinalizationKeyTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<WorkoutFinalizationKeyTable>? orderBy,
    _is.OrderByListBuilder<WorkoutFinalizationKeyTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<WorkoutFinalizationKey>(
      columnValues: columnValues(WorkoutFinalizationKey.t.updateTable),
      where: where(WorkoutFinalizationKey.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(WorkoutFinalizationKey.t),
      orderByList: orderByList?.call(WorkoutFinalizationKey.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [WorkoutFinalizationKey]s in the list and returns the deleted rows.
  ///
  /// To specify the order of the returned rows use [orderBy] or [orderByList]
  /// when sorting by multiple columns.
  ///
  /// This is an atomic operation, meaning that if one of the rows fail to
  /// be deleted, none of the rows will be deleted.
  ///
  /// If [noReturn] is set to `true`, the deleted rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<WorkoutFinalizationKey>> delete(
    _is.DatabaseSession session,
    List<WorkoutFinalizationKey> rows, {
    _is.OrderByBuilder<WorkoutFinalizationKeyTable>? orderBy,
    _is.OrderByListBuilder<WorkoutFinalizationKeyTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<WorkoutFinalizationKey>(
      rows,
      orderBy: orderBy?.call(WorkoutFinalizationKey.t),
      orderByList: orderByList?.call(WorkoutFinalizationKey.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [WorkoutFinalizationKey].
  Future<WorkoutFinalizationKey> deleteRow(
    _is.DatabaseSession session,
    WorkoutFinalizationKey row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<WorkoutFinalizationKey>(
      row,
      transaction: transaction,
    );
  }

  /// Deletes all rows matching the [where] expression.
  ///
  /// To specify the order of the returned rows use [orderBy] or [orderByList]
  /// when sorting by multiple columns.
  ///
  /// If [noReturn] is set to `true`, the deleted rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<WorkoutFinalizationKey>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<WorkoutFinalizationKeyTable> where,
    _is.OrderByBuilder<WorkoutFinalizationKeyTable>? orderBy,
    _is.OrderByListBuilder<WorkoutFinalizationKeyTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<WorkoutFinalizationKey>(
      where: where(WorkoutFinalizationKey.t),
      orderBy: orderBy?.call(WorkoutFinalizationKey.t),
      orderByList: orderByList?.call(WorkoutFinalizationKey.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<WorkoutFinalizationKeyTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<WorkoutFinalizationKey>(
      where: where?.call(WorkoutFinalizationKey.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [WorkoutFinalizationKey] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<WorkoutFinalizationKeyTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<WorkoutFinalizationKey>(
      where: where(WorkoutFinalizationKey.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}

class WorkoutFinalizationKeyAttachRowRepository {
  const WorkoutFinalizationKeyAttachRowRepository._();

  /// Creates a relation between the given [WorkoutFinalizationKey] and [AuthUser]
  /// by setting the [WorkoutFinalizationKey]'s foreign key `authUserId` to refer to the [AuthUser].
  Future<void> authUser(
    _is.DatabaseSession session,
    WorkoutFinalizationKey workoutFinalizationKey,
    _iacs.AuthUser authUser, {
    _is.Transaction? transaction,
  }) async {
    if (workoutFinalizationKey.id == null) {
      throw ArgumentError.notNull('workoutFinalizationKey.id');
    }
    if (authUser.id == null) {
      throw ArgumentError.notNull('authUser.id');
    }

    var $workoutFinalizationKey = workoutFinalizationKey.copyWith(
      authUserId: authUser.id,
    );
    await session.db.updateRow<WorkoutFinalizationKey>(
      $workoutFinalizationKey,
      columns: [WorkoutFinalizationKey.t.authUserId],
      transaction: transaction,
    );
  }
}

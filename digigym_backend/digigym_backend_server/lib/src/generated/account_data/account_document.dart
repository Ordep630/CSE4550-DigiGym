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

abstract class AccountDocument
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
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
    required _is.UuidValue authUserId,
    _iacs.AuthUser? authUser,
    required String namespace,
    required String payload,
    required int revision,
    required DateTime updatedAt,
  }) = _AccountDocumentImpl;

  factory AccountDocument.fromJson(Map<String, dynamic> jsonSerialization) {
    return AccountDocument(
      id: jsonSerialization['id'] as int?,
      authUserId: _is.UuidValueJsonExtension.fromJson(
        jsonSerialization['authUserId'],
      ),
      authUser: jsonSerialization['authUser'] == null
          ? null
          : _iy52kuyx.Protocol().deserialize<_iacs.AuthUser>(
              jsonSerialization['authUser'],
            ),
      namespace: jsonSerialization['namespace'] as String,
      payload: jsonSerialization['payload'] as String,
      revision: jsonSerialization['revision'] as int,
      updatedAt: _is.DateTimeJsonExtension.fromJson(
        jsonSerialization['updatedAt'],
      ),
    );
  }

  static final t = AccountDocumentTable();

  static const db = AccountDocumentRepository._();

  @override
  int? id;

  _is.UuidValue authUserId;

  _iacs.AuthUser? authUser;

  String namespace;

  String payload;

  int revision;

  DateTime updatedAt;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [AccountDocument]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  AccountDocument copyWith({
    int? id,
    _is.UuidValue? authUserId,
    _iacs.AuthUser? authUser,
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

  static AccountDocumentInclude include({_iacs.AuthUserInclude? authUser}) {
    return AccountDocumentInclude._(authUser: authUser);
  }

  static AccountDocumentIncludeList includeList({
    _is.WhereExpressionBuilder<AccountDocumentTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<AccountDocumentTable>? orderBy,
    _is.OrderByListBuilder<AccountDocumentTable>? orderByList,
    AccountDocumentInclude? include,
  }) {
    return AccountDocumentIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(AccountDocument.t),
      orderByList: orderByList?.call(AccountDocument.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _AccountDocumentImpl extends AccountDocument {
  _AccountDocumentImpl({
    int? id,
    required _is.UuidValue authUserId,
    _iacs.AuthUser? authUser,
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
  @_is.useResult
  @override
  AccountDocument copyWith({
    Object? id = _Undefined,
    _is.UuidValue? authUserId,
    Object? authUser = _Undefined,
    String? namespace,
    String? payload,
    int? revision,
    DateTime? updatedAt,
  }) {
    return AccountDocument(
      id: id is int? ? id : this.id,
      authUserId: authUserId ?? this.authUserId,
      authUser: authUser is _iacs.AuthUser?
          ? authUser
          : this.authUser?.copyWith(),
      namespace: namespace ?? this.namespace,
      payload: payload ?? this.payload,
      revision: revision ?? this.revision,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

class AccountDocumentUpdateTable extends _is.UpdateTable<AccountDocumentTable> {
  AccountDocumentUpdateTable(super.table);

  _is.ColumnValue<_is.UuidValue, _is.UuidValue> authUserId(
    _is.UuidValue value,
  ) => _is.ColumnValue(
    table.authUserId,
    value,
  );

  _is.ColumnValue<String, String> namespace(String value) => _is.ColumnValue(
    table.namespace,
    value,
  );

  _is.ColumnValue<String, String> payload(String value) => _is.ColumnValue(
    table.payload,
    value,
  );

  _is.ColumnValue<int, int> revision(int value) => _is.ColumnValue(
    table.revision,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> updatedAt(DateTime value) =>
      _is.ColumnValue(
        table.updatedAt,
        value,
      );
}

class AccountDocumentTable extends _is.Table<int?> {
  AccountDocumentTable({super.tableRelation})
    : super(tableName: 'account_document') {
    updateTable = AccountDocumentUpdateTable(this);
    authUserId = _is.ColumnUuid(
      'authUserId',
      this,
    );
    namespace = _is.ColumnString(
      'namespace',
      this,
    );
    payload = _is.ColumnString(
      'payload',
      this,
    );
    revision = _is.ColumnInt(
      'revision',
      this,
    );
    updatedAt = _is.ColumnDateTime(
      'updatedAt',
      this,
    );
  }

  late final AccountDocumentUpdateTable updateTable;

  late final _is.ColumnUuid authUserId;

  _iacs.AuthUserTable? _authUser;

  late final _is.ColumnString namespace;

  late final _is.ColumnString payload;

  late final _is.ColumnInt revision;

  late final _is.ColumnDateTime updatedAt;

  _iacs.AuthUserTable get authUser {
    if (_authUser != null) return _authUser!;
    _authUser = _is.createRelationTable(
      relationFieldName: 'authUser',
      field: AccountDocument.t.authUserId,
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
    namespace,
    payload,
    revision,
    updatedAt,
  ];

  @override
  _is.Table? getRelationTable(String relationField) {
    if (relationField == 'authUser') {
      return authUser;
    }
    return null;
  }
}

class AccountDocumentInclude extends _is.IncludeObject {
  AccountDocumentInclude._({_iacs.AuthUserInclude? authUser}) {
    _authUser = authUser;
  }

  _iacs.AuthUserInclude? _authUser;

  @override
  Map<String, _is.Include?> get includes => {'authUser': _authUser};

  @override
  _is.Table<int?> get table => AccountDocument.t;
}

class AccountDocumentIncludeList extends _is.IncludeList {
  AccountDocumentIncludeList._({
    _is.WhereExpressionBuilder<AccountDocumentTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(AccountDocument.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => AccountDocument.t;
}

class AccountDocumentRepository {
  const AccountDocumentRepository._();

  final attachRow = const AccountDocumentAttachRowRepository._();

  /// Returns a list of [AccountDocument]s matching the given query parameters.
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
  Future<List<AccountDocument>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<AccountDocumentTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<AccountDocumentTable>? orderBy,
    _is.OrderByListBuilder<AccountDocumentTable>? orderByList,
    _is.Transaction? transaction,
    AccountDocumentInclude? include,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<AccountDocument>(
      where: where?.call(AccountDocument.t),
      orderBy: orderBy?.call(AccountDocument.t),
      orderByList: orderByList?.call(AccountDocument.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      include: include,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Returns the first matching [AccountDocument] matching the given query parameters.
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
  Future<AccountDocument?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<AccountDocumentTable>? where,
    int? offset,
    _is.OrderByBuilder<AccountDocumentTable>? orderBy,
    _is.OrderByListBuilder<AccountDocumentTable>? orderByList,
    _is.Transaction? transaction,
    AccountDocumentInclude? include,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<AccountDocument>(
      where: where?.call(AccountDocument.t),
      orderBy: orderBy?.call(AccountDocument.t),
      orderByList: orderByList?.call(AccountDocument.t),
      offset: offset,
      transaction: transaction,
      include: include,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [AccountDocument] by its [id] or null if no such row exists.
  Future<AccountDocument?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    AccountDocumentInclude? include,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<AccountDocument>(
      id,
      transaction: transaction,
      include: include,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [AccountDocument]s in the list and returns the inserted rows.
  ///
  /// The returned [AccountDocument]s will have their `id` fields set.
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
  Future<List<AccountDocument>> insert(
    _is.DatabaseSession session,
    List<AccountDocument> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<AccountDocument>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [AccountDocument] and returns the inserted row.
  ///
  /// The returned [AccountDocument] will have its `id` field set.
  Future<AccountDocument> insertRow(
    _is.DatabaseSession session,
    AccountDocument row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<AccountDocument>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [AccountDocument]s in the list and returns the resulting rows.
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
  /// The returned [AccountDocument]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<AccountDocument>> upsert(
    _is.DatabaseSession session,
    List<AccountDocument> rows, {
    required _is.ColumnSelections<AccountDocumentTable> conflictColumns,
    _is.ColumnSelections<AccountDocumentTable>? updateColumns,
    _is.WhereExpressionBuilder<AccountDocumentTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<AccountDocument>(
      rows,
      conflictColumns: conflictColumns(AccountDocument.t),
      updateColumns: updateColumns?.call(AccountDocument.t),
      updateWhere: updateWhere?.call(AccountDocument.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [AccountDocument] and returns the resulting row.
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
  /// The returned [AccountDocument] will have its `id` field set.
  Future<AccountDocument?> upsertRow(
    _is.DatabaseSession session,
    AccountDocument row, {
    required _is.ColumnSelections<AccountDocumentTable> conflictColumns,
    _is.ColumnSelections<AccountDocumentTable>? updateColumns,
    _is.WhereExpressionBuilder<AccountDocumentTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<AccountDocument>(
      row,
      conflictColumns: conflictColumns(AccountDocument.t),
      updateColumns: updateColumns?.call(AccountDocument.t),
      updateWhere: updateWhere?.call(AccountDocument.t),
      transaction: transaction,
    );
  }

  /// Updates all [AccountDocument]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<AccountDocument>> update(
    _is.DatabaseSession session,
    List<AccountDocument> rows, {
    _is.ColumnSelections<AccountDocumentTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<AccountDocument>(
      rows,
      columns: columns?.call(AccountDocument.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [AccountDocument]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<AccountDocument> updateRow(
    _is.DatabaseSession session,
    AccountDocument row, {
    _is.ColumnSelections<AccountDocumentTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<AccountDocument>(
      row,
      columns: columns?.call(AccountDocument.t),
      transaction: transaction,
    );
  }

  /// Updates a single [AccountDocument] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<AccountDocument?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<AccountDocumentUpdateTable>
    columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<AccountDocument>(
      id,
      columnValues: columnValues(AccountDocument.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [AccountDocument]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<AccountDocument>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<AccountDocumentUpdateTable>
    columnValues,
    required _is.WhereExpressionBuilder<AccountDocumentTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<AccountDocumentTable>? orderBy,
    _is.OrderByListBuilder<AccountDocumentTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<AccountDocument>(
      columnValues: columnValues(AccountDocument.t.updateTable),
      where: where(AccountDocument.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(AccountDocument.t),
      orderByList: orderByList?.call(AccountDocument.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [AccountDocument]s in the list and returns the deleted rows.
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
  Future<List<AccountDocument>> delete(
    _is.DatabaseSession session,
    List<AccountDocument> rows, {
    _is.OrderByBuilder<AccountDocumentTable>? orderBy,
    _is.OrderByListBuilder<AccountDocumentTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<AccountDocument>(
      rows,
      orderBy: orderBy?.call(AccountDocument.t),
      orderByList: orderByList?.call(AccountDocument.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [AccountDocument].
  Future<AccountDocument> deleteRow(
    _is.DatabaseSession session,
    AccountDocument row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<AccountDocument>(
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
  Future<List<AccountDocument>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<AccountDocumentTable> where,
    _is.OrderByBuilder<AccountDocumentTable>? orderBy,
    _is.OrderByListBuilder<AccountDocumentTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<AccountDocument>(
      where: where(AccountDocument.t),
      orderBy: orderBy?.call(AccountDocument.t),
      orderByList: orderByList?.call(AccountDocument.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<AccountDocumentTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<AccountDocument>(
      where: where?.call(AccountDocument.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [AccountDocument] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<AccountDocumentTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<AccountDocument>(
      where: where(AccountDocument.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}

class AccountDocumentAttachRowRepository {
  const AccountDocumentAttachRowRepository._();

  /// Creates a relation between the given [AccountDocument] and [AuthUser]
  /// by setting the [AccountDocument]'s foreign key `authUserId` to refer to the [AuthUser].
  Future<void> authUser(
    _is.DatabaseSession session,
    AccountDocument accountDocument,
    _iacs.AuthUser authUser, {
    _is.Transaction? transaction,
  }) async {
    if (accountDocument.id == null) {
      throw ArgumentError.notNull('accountDocument.id');
    }
    if (authUser.id == null) {
      throw ArgumentError.notNull('authUser.id');
    }

    var $accountDocument = accountDocument.copyWith(authUserId: authUser.id);
    await session.db.updateRow<AccountDocument>(
      $accountDocument,
      columns: [AccountDocument.t.authUserId],
      transaction: transaction,
    );
  }
}

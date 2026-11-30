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
import '../nutrition/food_portion.dart' as _ine0b2id;
import '../nutrition/meal_plan.dart' as _i4om4avz;

abstract class MealPlanItem
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  MealPlanItem._({
    this.id,
    required this.planId,
    this.plan,
    required this.dayOfWeek,
    required this.mealCategory,
    required this.name,
    required this.portion,
    this.recipeSnapshot,
    this.requestId,
  });

  factory MealPlanItem({
    int? id,
    required int planId,
    _i4om4avz.MealPlan? plan,
    required int dayOfWeek,
    required String mealCategory,
    required String name,
    required _ine0b2id.FoodPortion portion,
    String? recipeSnapshot,
    String? requestId,
  }) = _MealPlanItemImpl;

  factory MealPlanItem.fromJson(Map<String, dynamic> jsonSerialization) {
    return MealPlanItem(
      id: jsonSerialization['id'] as int?,
      planId: jsonSerialization['planId'] as int,
      plan: jsonSerialization['plan'] == null
          ? null
          : _iy52kuyx.Protocol().deserialize<_i4om4avz.MealPlan>(
              jsonSerialization['plan'],
            ),
      dayOfWeek: jsonSerialization['dayOfWeek'] as int,
      mealCategory: jsonSerialization['mealCategory'] as String,
      name: jsonSerialization['name'] as String,
      portion: _iy52kuyx.Protocol().deserialize<_ine0b2id.FoodPortion>(
        jsonSerialization['portion'],
      ),
      recipeSnapshot: jsonSerialization['recipeSnapshot'] as String?,
      requestId: jsonSerialization['requestId'] as String?,
    );
  }

  static final t = MealPlanItemTable();

  static const db = MealPlanItemRepository._();

  @override
  int? id;

  int planId;

  _i4om4avz.MealPlan? plan;

  int dayOfWeek;

  String mealCategory;

  String name;

  _ine0b2id.FoodPortion portion;

  String? recipeSnapshot;

  String? requestId;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [MealPlanItem]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  MealPlanItem copyWith({
    int? id,
    int? planId,
    _i4om4avz.MealPlan? plan,
    int? dayOfWeek,
    String? mealCategory,
    String? name,
    _ine0b2id.FoodPortion? portion,
    String? recipeSnapshot,
    String? requestId,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'MealPlanItem',
      if (id != null) 'id': id,
      'planId': planId,
      if (plan != null) 'plan': plan?.toJson(),
      'dayOfWeek': dayOfWeek,
      'mealCategory': mealCategory,
      'name': name,
      'portion': portion.toJson(),
      if (recipeSnapshot != null) 'recipeSnapshot': recipeSnapshot,
      if (requestId != null) 'requestId': requestId,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'MealPlanItem',
      if (id != null) 'id': id,
      'planId': planId,
      if (plan != null) 'plan': plan?.toJsonForProtocol(),
      'dayOfWeek': dayOfWeek,
      'mealCategory': mealCategory,
      'name': name,
      'portion': portion.toJsonForProtocol(),
      if (recipeSnapshot != null) 'recipeSnapshot': recipeSnapshot,
      if (requestId != null) 'requestId': requestId,
    };
  }

  static MealPlanItemInclude include({_i4om4avz.MealPlanInclude? plan}) {
    return MealPlanItemInclude._(plan: plan);
  }

  static MealPlanItemIncludeList includeList({
    _is.WhereExpressionBuilder<MealPlanItemTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<MealPlanItemTable>? orderBy,
    _is.OrderByListBuilder<MealPlanItemTable>? orderByList,
    MealPlanItemInclude? include,
  }) {
    return MealPlanItemIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(MealPlanItem.t),
      orderByList: orderByList?.call(MealPlanItem.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _MealPlanItemImpl extends MealPlanItem {
  _MealPlanItemImpl({
    int? id,
    required int planId,
    _i4om4avz.MealPlan? plan,
    required int dayOfWeek,
    required String mealCategory,
    required String name,
    required _ine0b2id.FoodPortion portion,
    String? recipeSnapshot,
    String? requestId,
  }) : super._(
         id: id,
         planId: planId,
         plan: plan,
         dayOfWeek: dayOfWeek,
         mealCategory: mealCategory,
         name: name,
         portion: portion,
         recipeSnapshot: recipeSnapshot,
         requestId: requestId,
       );

  /// Returns a shallow copy of this [MealPlanItem]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  MealPlanItem copyWith({
    Object? id = _Undefined,
    int? planId,
    Object? plan = _Undefined,
    int? dayOfWeek,
    String? mealCategory,
    String? name,
    _ine0b2id.FoodPortion? portion,
    Object? recipeSnapshot = _Undefined,
    Object? requestId = _Undefined,
  }) {
    return MealPlanItem(
      id: id is int? ? id : this.id,
      planId: planId ?? this.planId,
      plan: plan is _i4om4avz.MealPlan? ? plan : this.plan?.copyWith(),
      dayOfWeek: dayOfWeek ?? this.dayOfWeek,
      mealCategory: mealCategory ?? this.mealCategory,
      name: name ?? this.name,
      portion: portion ?? this.portion.copyWith(),
      recipeSnapshot: recipeSnapshot is String?
          ? recipeSnapshot
          : this.recipeSnapshot,
      requestId: requestId is String? ? requestId : this.requestId,
    );
  }
}

class MealPlanItemUpdateTable extends _is.UpdateTable<MealPlanItemTable> {
  MealPlanItemUpdateTable(super.table);

  _is.ColumnValue<int, int> planId(int value) => _is.ColumnValue(
    table.planId,
    value,
  );

  _is.ColumnValue<int, int> dayOfWeek(int value) => _is.ColumnValue(
    table.dayOfWeek,
    value,
  );

  _is.ColumnValue<String, String> mealCategory(String value) => _is.ColumnValue(
    table.mealCategory,
    value,
  );

  _is.ColumnValue<String, String> name(String value) => _is.ColumnValue(
    table.name,
    value,
  );

  _is.ColumnValue<_ine0b2id.FoodPortion, _ine0b2id.FoodPortion> portion(
    _ine0b2id.FoodPortion value,
  ) => _is.ColumnValue(
    table.portion,
    value,
  );

  _is.ColumnValue<String, String> recipeSnapshot(String? value) =>
      _is.ColumnValue(
        table.recipeSnapshot,
        value,
      );

  _is.ColumnValue<String, String> requestId(String? value) => _is.ColumnValue(
    table.requestId,
    value,
  );
}

class MealPlanItemTable extends _is.Table<int?> {
  MealPlanItemTable({super.tableRelation})
    : super(tableName: 'meal_plan_item') {
    updateTable = MealPlanItemUpdateTable(this);
    planId = _is.ColumnInt(
      'planId',
      this,
    );
    dayOfWeek = _is.ColumnInt(
      'dayOfWeek',
      this,
    );
    mealCategory = _is.ColumnString(
      'mealCategory',
      this,
    );
    name = _is.ColumnString(
      'name',
      this,
    );
    portion = _is.ColumnSerializable<_ine0b2id.FoodPortion>(
      'portion',
      this,
    );
    recipeSnapshot = _is.ColumnString(
      'recipeSnapshot',
      this,
    );
    requestId = _is.ColumnString(
      'requestId',
      this,
    );
  }

  late final MealPlanItemUpdateTable updateTable;

  late final _is.ColumnInt planId;

  _i4om4avz.MealPlanTable? _plan;

  late final _is.ColumnInt dayOfWeek;

  late final _is.ColumnString mealCategory;

  late final _is.ColumnString name;

  late final _is.ColumnSerializable<_ine0b2id.FoodPortion> portion;

  late final _is.ColumnString recipeSnapshot;

  late final _is.ColumnString requestId;

  _i4om4avz.MealPlanTable get plan {
    if (_plan != null) return _plan!;
    _plan = _is.createRelationTable(
      relationFieldName: 'plan',
      field: MealPlanItem.t.planId,
      foreignField: _i4om4avz.MealPlan.t.id,
      tableRelation: tableRelation,
      createTable: (foreignTableRelation) =>
          _i4om4avz.MealPlanTable(tableRelation: foreignTableRelation),
    );
    return _plan!;
  }

  @override
  List<_is.Column> get columns => [
    id,
    planId,
    dayOfWeek,
    mealCategory,
    name,
    portion,
    recipeSnapshot,
    requestId,
  ];

  @override
  _is.Table? getRelationTable(String relationField) {
    if (relationField == 'plan') {
      return plan;
    }
    return null;
  }
}

class MealPlanItemInclude extends _is.IncludeObject {
  MealPlanItemInclude._({_i4om4avz.MealPlanInclude? plan}) {
    _plan = plan;
  }

  _i4om4avz.MealPlanInclude? _plan;

  @override
  Map<String, _is.Include?> get includes => {'plan': _plan};

  @override
  _is.Table<int?> get table => MealPlanItem.t;
}

class MealPlanItemIncludeList extends _is.IncludeList {
  MealPlanItemIncludeList._({
    _is.WhereExpressionBuilder<MealPlanItemTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(MealPlanItem.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => MealPlanItem.t;
}

class MealPlanItemRepository {
  const MealPlanItemRepository._();

  final attachRow = const MealPlanItemAttachRowRepository._();

  /// Returns a list of [MealPlanItem]s matching the given query parameters.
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
  Future<List<MealPlanItem>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<MealPlanItemTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<MealPlanItemTable>? orderBy,
    _is.OrderByListBuilder<MealPlanItemTable>? orderByList,
    _is.Transaction? transaction,
    MealPlanItemInclude? include,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<MealPlanItem>(
      where: where?.call(MealPlanItem.t),
      orderBy: orderBy?.call(MealPlanItem.t),
      orderByList: orderByList?.call(MealPlanItem.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      include: include,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Returns the first matching [MealPlanItem] matching the given query parameters.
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
  Future<MealPlanItem?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<MealPlanItemTable>? where,
    int? offset,
    _is.OrderByBuilder<MealPlanItemTable>? orderBy,
    _is.OrderByListBuilder<MealPlanItemTable>? orderByList,
    _is.Transaction? transaction,
    MealPlanItemInclude? include,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<MealPlanItem>(
      where: where?.call(MealPlanItem.t),
      orderBy: orderBy?.call(MealPlanItem.t),
      orderByList: orderByList?.call(MealPlanItem.t),
      offset: offset,
      transaction: transaction,
      include: include,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [MealPlanItem] by its [id] or null if no such row exists.
  Future<MealPlanItem?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    MealPlanItemInclude? include,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<MealPlanItem>(
      id,
      transaction: transaction,
      include: include,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [MealPlanItem]s in the list and returns the inserted rows.
  ///
  /// The returned [MealPlanItem]s will have their `id` fields set.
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
  Future<List<MealPlanItem>> insert(
    _is.DatabaseSession session,
    List<MealPlanItem> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<MealPlanItem>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [MealPlanItem] and returns the inserted row.
  ///
  /// The returned [MealPlanItem] will have its `id` field set.
  Future<MealPlanItem> insertRow(
    _is.DatabaseSession session,
    MealPlanItem row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<MealPlanItem>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [MealPlanItem]s in the list and returns the resulting rows.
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
  /// The returned [MealPlanItem]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<MealPlanItem>> upsert(
    _is.DatabaseSession session,
    List<MealPlanItem> rows, {
    required _is.ColumnSelections<MealPlanItemTable> conflictColumns,
    _is.ColumnSelections<MealPlanItemTable>? updateColumns,
    _is.WhereExpressionBuilder<MealPlanItemTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<MealPlanItem>(
      rows,
      conflictColumns: conflictColumns(MealPlanItem.t),
      updateColumns: updateColumns?.call(MealPlanItem.t),
      updateWhere: updateWhere?.call(MealPlanItem.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [MealPlanItem] and returns the resulting row.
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
  /// The returned [MealPlanItem] will have its `id` field set.
  Future<MealPlanItem?> upsertRow(
    _is.DatabaseSession session,
    MealPlanItem row, {
    required _is.ColumnSelections<MealPlanItemTable> conflictColumns,
    _is.ColumnSelections<MealPlanItemTable>? updateColumns,
    _is.WhereExpressionBuilder<MealPlanItemTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<MealPlanItem>(
      row,
      conflictColumns: conflictColumns(MealPlanItem.t),
      updateColumns: updateColumns?.call(MealPlanItem.t),
      updateWhere: updateWhere?.call(MealPlanItem.t),
      transaction: transaction,
    );
  }

  /// Updates all [MealPlanItem]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<MealPlanItem>> update(
    _is.DatabaseSession session,
    List<MealPlanItem> rows, {
    _is.ColumnSelections<MealPlanItemTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<MealPlanItem>(
      rows,
      columns: columns?.call(MealPlanItem.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [MealPlanItem]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<MealPlanItem> updateRow(
    _is.DatabaseSession session,
    MealPlanItem row, {
    _is.ColumnSelections<MealPlanItemTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<MealPlanItem>(
      row,
      columns: columns?.call(MealPlanItem.t),
      transaction: transaction,
    );
  }

  /// Updates a single [MealPlanItem] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<MealPlanItem?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<MealPlanItemUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<MealPlanItem>(
      id,
      columnValues: columnValues(MealPlanItem.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [MealPlanItem]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<MealPlanItem>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<MealPlanItemUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<MealPlanItemTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<MealPlanItemTable>? orderBy,
    _is.OrderByListBuilder<MealPlanItemTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<MealPlanItem>(
      columnValues: columnValues(MealPlanItem.t.updateTable),
      where: where(MealPlanItem.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(MealPlanItem.t),
      orderByList: orderByList?.call(MealPlanItem.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [MealPlanItem]s in the list and returns the deleted rows.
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
  Future<List<MealPlanItem>> delete(
    _is.DatabaseSession session,
    List<MealPlanItem> rows, {
    _is.OrderByBuilder<MealPlanItemTable>? orderBy,
    _is.OrderByListBuilder<MealPlanItemTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<MealPlanItem>(
      rows,
      orderBy: orderBy?.call(MealPlanItem.t),
      orderByList: orderByList?.call(MealPlanItem.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [MealPlanItem].
  Future<MealPlanItem> deleteRow(
    _is.DatabaseSession session,
    MealPlanItem row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<MealPlanItem>(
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
  Future<List<MealPlanItem>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<MealPlanItemTable> where,
    _is.OrderByBuilder<MealPlanItemTable>? orderBy,
    _is.OrderByListBuilder<MealPlanItemTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<MealPlanItem>(
      where: where(MealPlanItem.t),
      orderBy: orderBy?.call(MealPlanItem.t),
      orderByList: orderByList?.call(MealPlanItem.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<MealPlanItemTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<MealPlanItem>(
      where: where?.call(MealPlanItem.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [MealPlanItem] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<MealPlanItemTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<MealPlanItem>(
      where: where(MealPlanItem.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}

class MealPlanItemAttachRowRepository {
  const MealPlanItemAttachRowRepository._();

  /// Creates a relation between the given [MealPlanItem] and [MealPlan]
  /// by setting the [MealPlanItem]'s foreign key `planId` to refer to the [MealPlan].
  Future<void> plan(
    _is.DatabaseSession session,
    MealPlanItem mealPlanItem,
    _i4om4avz.MealPlan plan, {
    _is.Transaction? transaction,
  }) async {
    if (mealPlanItem.id == null) {
      throw ArgumentError.notNull('mealPlanItem.id');
    }
    if (plan.id == null) {
      throw ArgumentError.notNull('plan.id');
    }

    var $mealPlanItem = mealPlanItem.copyWith(planId: plan.id);
    await session.db.updateRow<MealPlanItem>(
      $mealPlanItem,
      columns: [MealPlanItem.t.planId],
      transaction: transaction,
    );
  }
}

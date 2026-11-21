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
import '../workout/completed_workout.dart' as _ijptn9p6;
import '../workout/workout_exercise_kind.dart' as _iacwrmdo;
import '../workout/workout_load_kind.dart' as _ivjyyexs;

abstract class WorkoutExerciseRecord
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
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
    required _is.UuidValue clientExerciseId,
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
          : _iy52kuyx.Protocol().deserialize<_ijptn9p6.CompletedWorkout>(
              jsonSerialization['workout'],
            ),
      clientExerciseId: _is.UuidValueJsonExtension.fromJson(
        jsonSerialization['clientExerciseId'],
      ),
      exerciseKey: jsonSerialization['exerciseKey'] as String?,
      name: jsonSerialization['name'] as String,
      exerciseOrder: jsonSerialization['exerciseOrder'] as int,
      kind: _iacwrmdo.WorkoutExerciseKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      originalPrescription: _is.BoolJsonExtension.fromJson(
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

  static final t = WorkoutExerciseRecordTable();

  static const db = WorkoutExerciseRecordRepository._();

  @override
  int? id;

  int workoutId;

  _ijptn9p6.CompletedWorkout? workout;

  _is.UuidValue clientExerciseId;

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

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [WorkoutExerciseRecord]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  WorkoutExerciseRecord copyWith({
    int? id,
    int? workoutId,
    _ijptn9p6.CompletedWorkout? workout,
    _is.UuidValue? clientExerciseId,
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

  static WorkoutExerciseRecordInclude include({
    _ijptn9p6.CompletedWorkoutInclude? workout,
  }) {
    return WorkoutExerciseRecordInclude._(workout: workout);
  }

  static WorkoutExerciseRecordIncludeList includeList({
    _is.WhereExpressionBuilder<WorkoutExerciseRecordTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<WorkoutExerciseRecordTable>? orderBy,
    _is.OrderByListBuilder<WorkoutExerciseRecordTable>? orderByList,
    WorkoutExerciseRecordInclude? include,
  }) {
    return WorkoutExerciseRecordIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(WorkoutExerciseRecord.t),
      orderByList: orderByList?.call(WorkoutExerciseRecord.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _WorkoutExerciseRecordImpl extends WorkoutExerciseRecord {
  _WorkoutExerciseRecordImpl({
    int? id,
    required int workoutId,
    _ijptn9p6.CompletedWorkout? workout,
    required _is.UuidValue clientExerciseId,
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
  @_is.useResult
  @override
  WorkoutExerciseRecord copyWith({
    Object? id = _Undefined,
    int? workoutId,
    Object? workout = _Undefined,
    _is.UuidValue? clientExerciseId,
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

class WorkoutExerciseRecordUpdateTable
    extends _is.UpdateTable<WorkoutExerciseRecordTable> {
  WorkoutExerciseRecordUpdateTable(super.table);

  _is.ColumnValue<int, int> workoutId(int value) => _is.ColumnValue(
    table.workoutId,
    value,
  );

  _is.ColumnValue<_is.UuidValue, _is.UuidValue> clientExerciseId(
    _is.UuidValue value,
  ) => _is.ColumnValue(
    table.clientExerciseId,
    value,
  );

  _is.ColumnValue<String, String> exerciseKey(String? value) => _is.ColumnValue(
    table.exerciseKey,
    value,
  );

  _is.ColumnValue<String, String> name(String value) => _is.ColumnValue(
    table.name,
    value,
  );

  _is.ColumnValue<int, int> exerciseOrder(int value) => _is.ColumnValue(
    table.exerciseOrder,
    value,
  );

  _is.ColumnValue<_iacwrmdo.WorkoutExerciseKind, _iacwrmdo.WorkoutExerciseKind>
  kind(_iacwrmdo.WorkoutExerciseKind value) => _is.ColumnValue(
    table.kind,
    value,
  );

  _is.ColumnValue<bool, bool> originalPrescription(bool value) =>
      _is.ColumnValue(
        table.originalPrescription,
        value,
      );

  _is.ColumnValue<int, int> plannedSetCount(int? value) => _is.ColumnValue(
    table.plannedSetCount,
    value,
  );

  _is.ColumnValue<int, int> targetRepetitions(int? value) => _is.ColumnValue(
    table.targetRepetitions,
    value,
  );

  _is.ColumnValue<int, int> targetDurationSeconds(int? value) =>
      _is.ColumnValue(
        table.targetDurationSeconds,
        value,
      );

  _is.ColumnValue<double, double> targetDistanceMeters(double? value) =>
      _is.ColumnValue(
        table.targetDistanceMeters,
        value,
      );

  _is.ColumnValue<int, int> restSeconds(int? value) => _is.ColumnValue(
    table.restSeconds,
    value,
  );

  _is.ColumnValue<_ivjyyexs.WorkoutLoadKind, _ivjyyexs.WorkoutLoadKind>
  loadKind(_ivjyyexs.WorkoutLoadKind? value) => _is.ColumnValue(
    table.loadKind,
    value,
  );

  _is.ColumnValue<String, String> equipment(String? value) => _is.ColumnValue(
    table.equipment,
    value,
  );
}

class WorkoutExerciseRecordTable extends _is.Table<int?> {
  WorkoutExerciseRecordTable({super.tableRelation})
    : super(tableName: 'workout_exercise_record') {
    updateTable = WorkoutExerciseRecordUpdateTable(this);
    workoutId = _is.ColumnInt(
      'workoutId',
      this,
    );
    clientExerciseId = _is.ColumnUuid(
      'clientExerciseId',
      this,
    );
    exerciseKey = _is.ColumnString(
      'exerciseKey',
      this,
    );
    name = _is.ColumnString(
      'name',
      this,
    );
    exerciseOrder = _is.ColumnInt(
      'exerciseOrder',
      this,
    );
    kind = _is.ColumnEnum(
      'kind',
      this,
      _is.EnumSerialization.byName,
    );
    originalPrescription = _is.ColumnBool(
      'originalPrescription',
      this,
    );
    plannedSetCount = _is.ColumnInt(
      'plannedSetCount',
      this,
    );
    targetRepetitions = _is.ColumnInt(
      'targetRepetitions',
      this,
    );
    targetDurationSeconds = _is.ColumnInt(
      'targetDurationSeconds',
      this,
    );
    targetDistanceMeters = _is.ColumnDouble(
      'targetDistanceMeters',
      this,
    );
    restSeconds = _is.ColumnInt(
      'restSeconds',
      this,
    );
    loadKind = _is.ColumnEnum(
      'loadKind',
      this,
      _is.EnumSerialization.byName,
    );
    equipment = _is.ColumnString(
      'equipment',
      this,
    );
  }

  late final WorkoutExerciseRecordUpdateTable updateTable;

  late final _is.ColumnInt workoutId;

  _ijptn9p6.CompletedWorkoutTable? _workout;

  late final _is.ColumnUuid clientExerciseId;

  late final _is.ColumnString exerciseKey;

  late final _is.ColumnString name;

  late final _is.ColumnInt exerciseOrder;

  late final _is.ColumnEnum<_iacwrmdo.WorkoutExerciseKind> kind;

  late final _is.ColumnBool originalPrescription;

  late final _is.ColumnInt plannedSetCount;

  late final _is.ColumnInt targetRepetitions;

  late final _is.ColumnInt targetDurationSeconds;

  late final _is.ColumnDouble targetDistanceMeters;

  late final _is.ColumnInt restSeconds;

  late final _is.ColumnEnum<_ivjyyexs.WorkoutLoadKind> loadKind;

  late final _is.ColumnString equipment;

  _ijptn9p6.CompletedWorkoutTable get workout {
    if (_workout != null) return _workout!;
    _workout = _is.createRelationTable(
      relationFieldName: 'workout',
      field: WorkoutExerciseRecord.t.workoutId,
      foreignField: _ijptn9p6.CompletedWorkout.t.id,
      tableRelation: tableRelation,
      createTable: (foreignTableRelation) =>
          _ijptn9p6.CompletedWorkoutTable(tableRelation: foreignTableRelation),
    );
    return _workout!;
  }

  @override
  List<_is.Column> get columns => [
    id,
    workoutId,
    clientExerciseId,
    exerciseKey,
    name,
    exerciseOrder,
    kind,
    originalPrescription,
    plannedSetCount,
    targetRepetitions,
    targetDurationSeconds,
    targetDistanceMeters,
    restSeconds,
    loadKind,
    equipment,
  ];

  @override
  _is.Table? getRelationTable(String relationField) {
    if (relationField == 'workout') {
      return workout;
    }
    return null;
  }
}

class WorkoutExerciseRecordInclude extends _is.IncludeObject {
  WorkoutExerciseRecordInclude._({_ijptn9p6.CompletedWorkoutInclude? workout}) {
    _workout = workout;
  }

  _ijptn9p6.CompletedWorkoutInclude? _workout;

  @override
  Map<String, _is.Include?> get includes => {'workout': _workout};

  @override
  _is.Table<int?> get table => WorkoutExerciseRecord.t;
}

class WorkoutExerciseRecordIncludeList extends _is.IncludeList {
  WorkoutExerciseRecordIncludeList._({
    _is.WhereExpressionBuilder<WorkoutExerciseRecordTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(WorkoutExerciseRecord.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => WorkoutExerciseRecord.t;
}

class WorkoutExerciseRecordRepository {
  const WorkoutExerciseRecordRepository._();

  final attachRow = const WorkoutExerciseRecordAttachRowRepository._();

  /// Returns a list of [WorkoutExerciseRecord]s matching the given query parameters.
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
  Future<List<WorkoutExerciseRecord>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<WorkoutExerciseRecordTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<WorkoutExerciseRecordTable>? orderBy,
    _is.OrderByListBuilder<WorkoutExerciseRecordTable>? orderByList,
    _is.Transaction? transaction,
    WorkoutExerciseRecordInclude? include,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<WorkoutExerciseRecord>(
      where: where?.call(WorkoutExerciseRecord.t),
      orderBy: orderBy?.call(WorkoutExerciseRecord.t),
      orderByList: orderByList?.call(WorkoutExerciseRecord.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      include: include,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Returns the first matching [WorkoutExerciseRecord] matching the given query parameters.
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
  Future<WorkoutExerciseRecord?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<WorkoutExerciseRecordTable>? where,
    int? offset,
    _is.OrderByBuilder<WorkoutExerciseRecordTable>? orderBy,
    _is.OrderByListBuilder<WorkoutExerciseRecordTable>? orderByList,
    _is.Transaction? transaction,
    WorkoutExerciseRecordInclude? include,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<WorkoutExerciseRecord>(
      where: where?.call(WorkoutExerciseRecord.t),
      orderBy: orderBy?.call(WorkoutExerciseRecord.t),
      orderByList: orderByList?.call(WorkoutExerciseRecord.t),
      offset: offset,
      transaction: transaction,
      include: include,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [WorkoutExerciseRecord] by its [id] or null if no such row exists.
  Future<WorkoutExerciseRecord?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    WorkoutExerciseRecordInclude? include,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<WorkoutExerciseRecord>(
      id,
      transaction: transaction,
      include: include,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [WorkoutExerciseRecord]s in the list and returns the inserted rows.
  ///
  /// The returned [WorkoutExerciseRecord]s will have their `id` fields set.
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
  Future<List<WorkoutExerciseRecord>> insert(
    _is.DatabaseSession session,
    List<WorkoutExerciseRecord> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<WorkoutExerciseRecord>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [WorkoutExerciseRecord] and returns the inserted row.
  ///
  /// The returned [WorkoutExerciseRecord] will have its `id` field set.
  Future<WorkoutExerciseRecord> insertRow(
    _is.DatabaseSession session,
    WorkoutExerciseRecord row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<WorkoutExerciseRecord>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [WorkoutExerciseRecord]s in the list and returns the resulting rows.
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
  /// The returned [WorkoutExerciseRecord]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<WorkoutExerciseRecord>> upsert(
    _is.DatabaseSession session,
    List<WorkoutExerciseRecord> rows, {
    required _is.ColumnSelections<WorkoutExerciseRecordTable> conflictColumns,
    _is.ColumnSelections<WorkoutExerciseRecordTable>? updateColumns,
    _is.WhereExpressionBuilder<WorkoutExerciseRecordTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<WorkoutExerciseRecord>(
      rows,
      conflictColumns: conflictColumns(WorkoutExerciseRecord.t),
      updateColumns: updateColumns?.call(WorkoutExerciseRecord.t),
      updateWhere: updateWhere?.call(WorkoutExerciseRecord.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [WorkoutExerciseRecord] and returns the resulting row.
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
  /// The returned [WorkoutExerciseRecord] will have its `id` field set.
  Future<WorkoutExerciseRecord?> upsertRow(
    _is.DatabaseSession session,
    WorkoutExerciseRecord row, {
    required _is.ColumnSelections<WorkoutExerciseRecordTable> conflictColumns,
    _is.ColumnSelections<WorkoutExerciseRecordTable>? updateColumns,
    _is.WhereExpressionBuilder<WorkoutExerciseRecordTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<WorkoutExerciseRecord>(
      row,
      conflictColumns: conflictColumns(WorkoutExerciseRecord.t),
      updateColumns: updateColumns?.call(WorkoutExerciseRecord.t),
      updateWhere: updateWhere?.call(WorkoutExerciseRecord.t),
      transaction: transaction,
    );
  }

  /// Updates all [WorkoutExerciseRecord]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<WorkoutExerciseRecord>> update(
    _is.DatabaseSession session,
    List<WorkoutExerciseRecord> rows, {
    _is.ColumnSelections<WorkoutExerciseRecordTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<WorkoutExerciseRecord>(
      rows,
      columns: columns?.call(WorkoutExerciseRecord.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [WorkoutExerciseRecord]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<WorkoutExerciseRecord> updateRow(
    _is.DatabaseSession session,
    WorkoutExerciseRecord row, {
    _is.ColumnSelections<WorkoutExerciseRecordTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<WorkoutExerciseRecord>(
      row,
      columns: columns?.call(WorkoutExerciseRecord.t),
      transaction: transaction,
    );
  }

  /// Updates a single [WorkoutExerciseRecord] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<WorkoutExerciseRecord?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<WorkoutExerciseRecordUpdateTable>
    columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<WorkoutExerciseRecord>(
      id,
      columnValues: columnValues(WorkoutExerciseRecord.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [WorkoutExerciseRecord]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<WorkoutExerciseRecord>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<WorkoutExerciseRecordUpdateTable>
    columnValues,
    required _is.WhereExpressionBuilder<WorkoutExerciseRecordTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<WorkoutExerciseRecordTable>? orderBy,
    _is.OrderByListBuilder<WorkoutExerciseRecordTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<WorkoutExerciseRecord>(
      columnValues: columnValues(WorkoutExerciseRecord.t.updateTable),
      where: where(WorkoutExerciseRecord.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(WorkoutExerciseRecord.t),
      orderByList: orderByList?.call(WorkoutExerciseRecord.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [WorkoutExerciseRecord]s in the list and returns the deleted rows.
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
  Future<List<WorkoutExerciseRecord>> delete(
    _is.DatabaseSession session,
    List<WorkoutExerciseRecord> rows, {
    _is.OrderByBuilder<WorkoutExerciseRecordTable>? orderBy,
    _is.OrderByListBuilder<WorkoutExerciseRecordTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<WorkoutExerciseRecord>(
      rows,
      orderBy: orderBy?.call(WorkoutExerciseRecord.t),
      orderByList: orderByList?.call(WorkoutExerciseRecord.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [WorkoutExerciseRecord].
  Future<WorkoutExerciseRecord> deleteRow(
    _is.DatabaseSession session,
    WorkoutExerciseRecord row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<WorkoutExerciseRecord>(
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
  Future<List<WorkoutExerciseRecord>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<WorkoutExerciseRecordTable> where,
    _is.OrderByBuilder<WorkoutExerciseRecordTable>? orderBy,
    _is.OrderByListBuilder<WorkoutExerciseRecordTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<WorkoutExerciseRecord>(
      where: where(WorkoutExerciseRecord.t),
      orderBy: orderBy?.call(WorkoutExerciseRecord.t),
      orderByList: orderByList?.call(WorkoutExerciseRecord.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<WorkoutExerciseRecordTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<WorkoutExerciseRecord>(
      where: where?.call(WorkoutExerciseRecord.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [WorkoutExerciseRecord] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<WorkoutExerciseRecordTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<WorkoutExerciseRecord>(
      where: where(WorkoutExerciseRecord.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}

class WorkoutExerciseRecordAttachRowRepository {
  const WorkoutExerciseRecordAttachRowRepository._();

  /// Creates a relation between the given [WorkoutExerciseRecord] and [CompletedWorkout]
  /// by setting the [WorkoutExerciseRecord]'s foreign key `workoutId` to refer to the [CompletedWorkout].
  Future<void> workout(
    _is.DatabaseSession session,
    WorkoutExerciseRecord workoutExerciseRecord,
    _ijptn9p6.CompletedWorkout workout, {
    _is.Transaction? transaction,
  }) async {
    if (workoutExerciseRecord.id == null) {
      throw ArgumentError.notNull('workoutExerciseRecord.id');
    }
    if (workout.id == null) {
      throw ArgumentError.notNull('workout.id');
    }

    var $workoutExerciseRecord = workoutExerciseRecord.copyWith(
      workoutId: workout.id,
    );
    await session.db.updateRow<WorkoutExerciseRecord>(
      $workoutExerciseRecord,
      columns: [WorkoutExerciseRecord.t.workoutId],
      transaction: transaction,
    );
  }
}

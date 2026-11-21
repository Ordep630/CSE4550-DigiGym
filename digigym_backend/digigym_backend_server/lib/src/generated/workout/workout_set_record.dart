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
import '../workout/workout_exercise_record.dart' as _iehie1ky;
import '../workout/workout_set_type.dart' as _ixsszsam;
import '../workout/workout_weight_unit.dart' as _ilcxj7c7;

abstract class WorkoutSetRecord
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  WorkoutSetRecord._({
    this.id,
    required this.workoutId,
    this.workout,
    required this.exerciseId,
    this.exercise,
    required this.clientSetId,
    required this.setOrder,
    required this.setType,
    this.prescribedSlot,
    this.repetitions,
    this.durationSeconds,
    this.distanceMeters,
    this.weight,
    this.weightUnit,
    required this.completedAt,
    this.notes,
    this.effort,
  });

  factory WorkoutSetRecord({
    int? id,
    required int workoutId,
    _ijptn9p6.CompletedWorkout? workout,
    required int exerciseId,
    _iehie1ky.WorkoutExerciseRecord? exercise,
    required _is.UuidValue clientSetId,
    required int setOrder,
    required _ixsszsam.WorkoutSetType setType,
    int? prescribedSlot,
    int? repetitions,
    int? durationSeconds,
    double? distanceMeters,
    double? weight,
    _ilcxj7c7.WorkoutWeightUnit? weightUnit,
    required DateTime completedAt,
    String? notes,
    double? effort,
  }) = _WorkoutSetRecordImpl;

  factory WorkoutSetRecord.fromJson(Map<String, dynamic> jsonSerialization) {
    return WorkoutSetRecord(
      id: jsonSerialization['id'] as int?,
      workoutId: jsonSerialization['workoutId'] as int,
      workout: jsonSerialization['workout'] == null
          ? null
          : _iy52kuyx.Protocol().deserialize<_ijptn9p6.CompletedWorkout>(
              jsonSerialization['workout'],
            ),
      exerciseId: jsonSerialization['exerciseId'] as int,
      exercise: jsonSerialization['exercise'] == null
          ? null
          : _iy52kuyx.Protocol().deserialize<_iehie1ky.WorkoutExerciseRecord>(
              jsonSerialization['exercise'],
            ),
      clientSetId: _is.UuidValueJsonExtension.fromJson(
        jsonSerialization['clientSetId'],
      ),
      setOrder: jsonSerialization['setOrder'] as int,
      setType: _ixsszsam.WorkoutSetType.fromJson(
        (jsonSerialization['setType'] as String),
      ),
      prescribedSlot: jsonSerialization['prescribedSlot'] as int?,
      repetitions: jsonSerialization['repetitions'] as int?,
      durationSeconds: jsonSerialization['durationSeconds'] as int?,
      distanceMeters: (jsonSerialization['distanceMeters'] as num?)?.toDouble(),
      weight: (jsonSerialization['weight'] as num?)?.toDouble(),
      weightUnit: jsonSerialization['weightUnit'] == null
          ? null
          : _ilcxj7c7.WorkoutWeightUnit.fromJson(
              (jsonSerialization['weightUnit'] as String),
            ),
      completedAt: _is.DateTimeJsonExtension.fromJson(
        jsonSerialization['completedAt'],
      ),
      notes: jsonSerialization['notes'] as String?,
      effort: (jsonSerialization['effort'] as num?)?.toDouble(),
    );
  }

  static final t = WorkoutSetRecordTable();

  static const db = WorkoutSetRecordRepository._();

  @override
  int? id;

  int workoutId;

  _ijptn9p6.CompletedWorkout? workout;

  int exerciseId;

  _iehie1ky.WorkoutExerciseRecord? exercise;

  _is.UuidValue clientSetId;

  int setOrder;

  _ixsszsam.WorkoutSetType setType;

  int? prescribedSlot;

  int? repetitions;

  int? durationSeconds;

  double? distanceMeters;

  double? weight;

  _ilcxj7c7.WorkoutWeightUnit? weightUnit;

  DateTime completedAt;

  String? notes;

  double? effort;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [WorkoutSetRecord]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  WorkoutSetRecord copyWith({
    int? id,
    int? workoutId,
    _ijptn9p6.CompletedWorkout? workout,
    int? exerciseId,
    _iehie1ky.WorkoutExerciseRecord? exercise,
    _is.UuidValue? clientSetId,
    int? setOrder,
    _ixsszsam.WorkoutSetType? setType,
    int? prescribedSlot,
    int? repetitions,
    int? durationSeconds,
    double? distanceMeters,
    double? weight,
    _ilcxj7c7.WorkoutWeightUnit? weightUnit,
    DateTime? completedAt,
    String? notes,
    double? effort,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'WorkoutSetRecord',
      if (id != null) 'id': id,
      'workoutId': workoutId,
      if (workout != null) 'workout': workout?.toJson(),
      'exerciseId': exerciseId,
      if (exercise != null) 'exercise': exercise?.toJson(),
      'clientSetId': clientSetId.toJson(),
      'setOrder': setOrder,
      'setType': setType.toJson(),
      if (prescribedSlot != null) 'prescribedSlot': prescribedSlot,
      if (repetitions != null) 'repetitions': repetitions,
      if (durationSeconds != null) 'durationSeconds': durationSeconds,
      if (distanceMeters != null) 'distanceMeters': distanceMeters,
      if (weight != null) 'weight': weight,
      if (weightUnit != null) 'weightUnit': weightUnit?.toJson(),
      'completedAt': completedAt.toJson(),
      if (notes != null) 'notes': notes,
      if (effort != null) 'effort': effort,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'WorkoutSetRecord',
      if (id != null) 'id': id,
      'workoutId': workoutId,
      if (workout != null) 'workout': workout?.toJsonForProtocol(),
      'exerciseId': exerciseId,
      if (exercise != null) 'exercise': exercise?.toJsonForProtocol(),
      'clientSetId': clientSetId.toJson(),
      'setOrder': setOrder,
      'setType': setType.toJson(),
      if (prescribedSlot != null) 'prescribedSlot': prescribedSlot,
      if (repetitions != null) 'repetitions': repetitions,
      if (durationSeconds != null) 'durationSeconds': durationSeconds,
      if (distanceMeters != null) 'distanceMeters': distanceMeters,
      if (weight != null) 'weight': weight,
      if (weightUnit != null) 'weightUnit': weightUnit?.toJson(),
      'completedAt': completedAt.toJson(),
      if (notes != null) 'notes': notes,
      if (effort != null) 'effort': effort,
    };
  }

  static WorkoutSetRecordInclude include({
    _ijptn9p6.CompletedWorkoutInclude? workout,
    _iehie1ky.WorkoutExerciseRecordInclude? exercise,
  }) {
    return WorkoutSetRecordInclude._(
      workout: workout,
      exercise: exercise,
    );
  }

  static WorkoutSetRecordIncludeList includeList({
    _is.WhereExpressionBuilder<WorkoutSetRecordTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<WorkoutSetRecordTable>? orderBy,
    _is.OrderByListBuilder<WorkoutSetRecordTable>? orderByList,
    WorkoutSetRecordInclude? include,
  }) {
    return WorkoutSetRecordIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(WorkoutSetRecord.t),
      orderByList: orderByList?.call(WorkoutSetRecord.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _WorkoutSetRecordImpl extends WorkoutSetRecord {
  _WorkoutSetRecordImpl({
    int? id,
    required int workoutId,
    _ijptn9p6.CompletedWorkout? workout,
    required int exerciseId,
    _iehie1ky.WorkoutExerciseRecord? exercise,
    required _is.UuidValue clientSetId,
    required int setOrder,
    required _ixsszsam.WorkoutSetType setType,
    int? prescribedSlot,
    int? repetitions,
    int? durationSeconds,
    double? distanceMeters,
    double? weight,
    _ilcxj7c7.WorkoutWeightUnit? weightUnit,
    required DateTime completedAt,
    String? notes,
    double? effort,
  }) : super._(
         id: id,
         workoutId: workoutId,
         workout: workout,
         exerciseId: exerciseId,
         exercise: exercise,
         clientSetId: clientSetId,
         setOrder: setOrder,
         setType: setType,
         prescribedSlot: prescribedSlot,
         repetitions: repetitions,
         durationSeconds: durationSeconds,
         distanceMeters: distanceMeters,
         weight: weight,
         weightUnit: weightUnit,
         completedAt: completedAt,
         notes: notes,
         effort: effort,
       );

  /// Returns a shallow copy of this [WorkoutSetRecord]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  WorkoutSetRecord copyWith({
    Object? id = _Undefined,
    int? workoutId,
    Object? workout = _Undefined,
    int? exerciseId,
    Object? exercise = _Undefined,
    _is.UuidValue? clientSetId,
    int? setOrder,
    _ixsszsam.WorkoutSetType? setType,
    Object? prescribedSlot = _Undefined,
    Object? repetitions = _Undefined,
    Object? durationSeconds = _Undefined,
    Object? distanceMeters = _Undefined,
    Object? weight = _Undefined,
    Object? weightUnit = _Undefined,
    DateTime? completedAt,
    Object? notes = _Undefined,
    Object? effort = _Undefined,
  }) {
    return WorkoutSetRecord(
      id: id is int? ? id : this.id,
      workoutId: workoutId ?? this.workoutId,
      workout: workout is _ijptn9p6.CompletedWorkout?
          ? workout
          : this.workout?.copyWith(),
      exerciseId: exerciseId ?? this.exerciseId,
      exercise: exercise is _iehie1ky.WorkoutExerciseRecord?
          ? exercise
          : this.exercise?.copyWith(),
      clientSetId: clientSetId ?? this.clientSetId,
      setOrder: setOrder ?? this.setOrder,
      setType: setType ?? this.setType,
      prescribedSlot: prescribedSlot is int?
          ? prescribedSlot
          : this.prescribedSlot,
      repetitions: repetitions is int? ? repetitions : this.repetitions,
      durationSeconds: durationSeconds is int?
          ? durationSeconds
          : this.durationSeconds,
      distanceMeters: distanceMeters is double?
          ? distanceMeters
          : this.distanceMeters,
      weight: weight is double? ? weight : this.weight,
      weightUnit: weightUnit is _ilcxj7c7.WorkoutWeightUnit?
          ? weightUnit
          : this.weightUnit,
      completedAt: completedAt ?? this.completedAt,
      notes: notes is String? ? notes : this.notes,
      effort: effort is double? ? effort : this.effort,
    );
  }
}

class WorkoutSetRecordUpdateTable
    extends _is.UpdateTable<WorkoutSetRecordTable> {
  WorkoutSetRecordUpdateTable(super.table);

  _is.ColumnValue<int, int> workoutId(int value) => _is.ColumnValue(
    table.workoutId,
    value,
  );

  _is.ColumnValue<int, int> exerciseId(int value) => _is.ColumnValue(
    table.exerciseId,
    value,
  );

  _is.ColumnValue<_is.UuidValue, _is.UuidValue> clientSetId(
    _is.UuidValue value,
  ) => _is.ColumnValue(
    table.clientSetId,
    value,
  );

  _is.ColumnValue<int, int> setOrder(int value) => _is.ColumnValue(
    table.setOrder,
    value,
  );

  _is.ColumnValue<_ixsszsam.WorkoutSetType, _ixsszsam.WorkoutSetType> setType(
    _ixsszsam.WorkoutSetType value,
  ) => _is.ColumnValue(
    table.setType,
    value,
  );

  _is.ColumnValue<int, int> prescribedSlot(int? value) => _is.ColumnValue(
    table.prescribedSlot,
    value,
  );

  _is.ColumnValue<int, int> repetitions(int? value) => _is.ColumnValue(
    table.repetitions,
    value,
  );

  _is.ColumnValue<int, int> durationSeconds(int? value) => _is.ColumnValue(
    table.durationSeconds,
    value,
  );

  _is.ColumnValue<double, double> distanceMeters(double? value) =>
      _is.ColumnValue(
        table.distanceMeters,
        value,
      );

  _is.ColumnValue<double, double> weight(double? value) => _is.ColumnValue(
    table.weight,
    value,
  );

  _is.ColumnValue<_ilcxj7c7.WorkoutWeightUnit, _ilcxj7c7.WorkoutWeightUnit>
  weightUnit(_ilcxj7c7.WorkoutWeightUnit? value) => _is.ColumnValue(
    table.weightUnit,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> completedAt(DateTime value) =>
      _is.ColumnValue(
        table.completedAt,
        value,
      );

  _is.ColumnValue<String, String> notes(String? value) => _is.ColumnValue(
    table.notes,
    value,
  );

  _is.ColumnValue<double, double> effort(double? value) => _is.ColumnValue(
    table.effort,
    value,
  );
}

class WorkoutSetRecordTable extends _is.Table<int?> {
  WorkoutSetRecordTable({super.tableRelation})
    : super(tableName: 'workout_set_record') {
    updateTable = WorkoutSetRecordUpdateTable(this);
    workoutId = _is.ColumnInt(
      'workoutId',
      this,
    );
    exerciseId = _is.ColumnInt(
      'exerciseId',
      this,
    );
    clientSetId = _is.ColumnUuid(
      'clientSetId',
      this,
    );
    setOrder = _is.ColumnInt(
      'setOrder',
      this,
    );
    setType = _is.ColumnEnum(
      'setType',
      this,
      _is.EnumSerialization.byName,
    );
    prescribedSlot = _is.ColumnInt(
      'prescribedSlot',
      this,
    );
    repetitions = _is.ColumnInt(
      'repetitions',
      this,
    );
    durationSeconds = _is.ColumnInt(
      'durationSeconds',
      this,
    );
    distanceMeters = _is.ColumnDouble(
      'distanceMeters',
      this,
    );
    weight = _is.ColumnDouble(
      'weight',
      this,
    );
    weightUnit = _is.ColumnEnum(
      'weightUnit',
      this,
      _is.EnumSerialization.byName,
    );
    completedAt = _is.ColumnDateTime(
      'completedAt',
      this,
    );
    notes = _is.ColumnString(
      'notes',
      this,
    );
    effort = _is.ColumnDouble(
      'effort',
      this,
    );
  }

  late final WorkoutSetRecordUpdateTable updateTable;

  late final _is.ColumnInt workoutId;

  _ijptn9p6.CompletedWorkoutTable? _workout;

  late final _is.ColumnInt exerciseId;

  _iehie1ky.WorkoutExerciseRecordTable? _exercise;

  late final _is.ColumnUuid clientSetId;

  late final _is.ColumnInt setOrder;

  late final _is.ColumnEnum<_ixsszsam.WorkoutSetType> setType;

  late final _is.ColumnInt prescribedSlot;

  late final _is.ColumnInt repetitions;

  late final _is.ColumnInt durationSeconds;

  late final _is.ColumnDouble distanceMeters;

  late final _is.ColumnDouble weight;

  late final _is.ColumnEnum<_ilcxj7c7.WorkoutWeightUnit> weightUnit;

  late final _is.ColumnDateTime completedAt;

  late final _is.ColumnString notes;

  late final _is.ColumnDouble effort;

  _ijptn9p6.CompletedWorkoutTable get workout {
    if (_workout != null) return _workout!;
    _workout = _is.createRelationTable(
      relationFieldName: 'workout',
      field: WorkoutSetRecord.t.workoutId,
      foreignField: _ijptn9p6.CompletedWorkout.t.id,
      tableRelation: tableRelation,
      createTable: (foreignTableRelation) =>
          _ijptn9p6.CompletedWorkoutTable(tableRelation: foreignTableRelation),
    );
    return _workout!;
  }

  _iehie1ky.WorkoutExerciseRecordTable get exercise {
    if (_exercise != null) return _exercise!;
    _exercise = _is.createRelationTable(
      relationFieldName: 'exercise',
      field: WorkoutSetRecord.t.exerciseId,
      foreignField: _iehie1ky.WorkoutExerciseRecord.t.id,
      tableRelation: tableRelation,
      createTable: (foreignTableRelation) =>
          _iehie1ky.WorkoutExerciseRecordTable(
            tableRelation: foreignTableRelation,
          ),
    );
    return _exercise!;
  }

  @override
  List<_is.Column> get columns => [
    id,
    workoutId,
    exerciseId,
    clientSetId,
    setOrder,
    setType,
    prescribedSlot,
    repetitions,
    durationSeconds,
    distanceMeters,
    weight,
    weightUnit,
    completedAt,
    notes,
    effort,
  ];

  @override
  _is.Table? getRelationTable(String relationField) {
    if (relationField == 'workout') {
      return workout;
    }
    if (relationField == 'exercise') {
      return exercise;
    }
    return null;
  }
}

class WorkoutSetRecordInclude extends _is.IncludeObject {
  WorkoutSetRecordInclude._({
    _ijptn9p6.CompletedWorkoutInclude? workout,
    _iehie1ky.WorkoutExerciseRecordInclude? exercise,
  }) {
    _workout = workout;
    _exercise = exercise;
  }

  _ijptn9p6.CompletedWorkoutInclude? _workout;

  _iehie1ky.WorkoutExerciseRecordInclude? _exercise;

  @override
  Map<String, _is.Include?> get includes => {
    'workout': _workout,
    'exercise': _exercise,
  };

  @override
  _is.Table<int?> get table => WorkoutSetRecord.t;
}

class WorkoutSetRecordIncludeList extends _is.IncludeList {
  WorkoutSetRecordIncludeList._({
    _is.WhereExpressionBuilder<WorkoutSetRecordTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(WorkoutSetRecord.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => WorkoutSetRecord.t;
}

class WorkoutSetRecordRepository {
  const WorkoutSetRecordRepository._();

  final attachRow = const WorkoutSetRecordAttachRowRepository._();

  /// Returns a list of [WorkoutSetRecord]s matching the given query parameters.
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
  Future<List<WorkoutSetRecord>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<WorkoutSetRecordTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<WorkoutSetRecordTable>? orderBy,
    _is.OrderByListBuilder<WorkoutSetRecordTable>? orderByList,
    _is.Transaction? transaction,
    WorkoutSetRecordInclude? include,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<WorkoutSetRecord>(
      where: where?.call(WorkoutSetRecord.t),
      orderBy: orderBy?.call(WorkoutSetRecord.t),
      orderByList: orderByList?.call(WorkoutSetRecord.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      include: include,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Returns the first matching [WorkoutSetRecord] matching the given query parameters.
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
  Future<WorkoutSetRecord?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<WorkoutSetRecordTable>? where,
    int? offset,
    _is.OrderByBuilder<WorkoutSetRecordTable>? orderBy,
    _is.OrderByListBuilder<WorkoutSetRecordTable>? orderByList,
    _is.Transaction? transaction,
    WorkoutSetRecordInclude? include,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<WorkoutSetRecord>(
      where: where?.call(WorkoutSetRecord.t),
      orderBy: orderBy?.call(WorkoutSetRecord.t),
      orderByList: orderByList?.call(WorkoutSetRecord.t),
      offset: offset,
      transaction: transaction,
      include: include,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [WorkoutSetRecord] by its [id] or null if no such row exists.
  Future<WorkoutSetRecord?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    WorkoutSetRecordInclude? include,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<WorkoutSetRecord>(
      id,
      transaction: transaction,
      include: include,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [WorkoutSetRecord]s in the list and returns the inserted rows.
  ///
  /// The returned [WorkoutSetRecord]s will have their `id` fields set.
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
  Future<List<WorkoutSetRecord>> insert(
    _is.DatabaseSession session,
    List<WorkoutSetRecord> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<WorkoutSetRecord>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [WorkoutSetRecord] and returns the inserted row.
  ///
  /// The returned [WorkoutSetRecord] will have its `id` field set.
  Future<WorkoutSetRecord> insertRow(
    _is.DatabaseSession session,
    WorkoutSetRecord row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<WorkoutSetRecord>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [WorkoutSetRecord]s in the list and returns the resulting rows.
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
  /// The returned [WorkoutSetRecord]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<WorkoutSetRecord>> upsert(
    _is.DatabaseSession session,
    List<WorkoutSetRecord> rows, {
    required _is.ColumnSelections<WorkoutSetRecordTable> conflictColumns,
    _is.ColumnSelections<WorkoutSetRecordTable>? updateColumns,
    _is.WhereExpressionBuilder<WorkoutSetRecordTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<WorkoutSetRecord>(
      rows,
      conflictColumns: conflictColumns(WorkoutSetRecord.t),
      updateColumns: updateColumns?.call(WorkoutSetRecord.t),
      updateWhere: updateWhere?.call(WorkoutSetRecord.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [WorkoutSetRecord] and returns the resulting row.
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
  /// The returned [WorkoutSetRecord] will have its `id` field set.
  Future<WorkoutSetRecord?> upsertRow(
    _is.DatabaseSession session,
    WorkoutSetRecord row, {
    required _is.ColumnSelections<WorkoutSetRecordTable> conflictColumns,
    _is.ColumnSelections<WorkoutSetRecordTable>? updateColumns,
    _is.WhereExpressionBuilder<WorkoutSetRecordTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<WorkoutSetRecord>(
      row,
      conflictColumns: conflictColumns(WorkoutSetRecord.t),
      updateColumns: updateColumns?.call(WorkoutSetRecord.t),
      updateWhere: updateWhere?.call(WorkoutSetRecord.t),
      transaction: transaction,
    );
  }

  /// Updates all [WorkoutSetRecord]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<WorkoutSetRecord>> update(
    _is.DatabaseSession session,
    List<WorkoutSetRecord> rows, {
    _is.ColumnSelections<WorkoutSetRecordTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<WorkoutSetRecord>(
      rows,
      columns: columns?.call(WorkoutSetRecord.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [WorkoutSetRecord]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<WorkoutSetRecord> updateRow(
    _is.DatabaseSession session,
    WorkoutSetRecord row, {
    _is.ColumnSelections<WorkoutSetRecordTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<WorkoutSetRecord>(
      row,
      columns: columns?.call(WorkoutSetRecord.t),
      transaction: transaction,
    );
  }

  /// Updates a single [WorkoutSetRecord] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<WorkoutSetRecord?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<WorkoutSetRecordUpdateTable>
    columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<WorkoutSetRecord>(
      id,
      columnValues: columnValues(WorkoutSetRecord.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [WorkoutSetRecord]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<WorkoutSetRecord>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<WorkoutSetRecordUpdateTable>
    columnValues,
    required _is.WhereExpressionBuilder<WorkoutSetRecordTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<WorkoutSetRecordTable>? orderBy,
    _is.OrderByListBuilder<WorkoutSetRecordTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<WorkoutSetRecord>(
      columnValues: columnValues(WorkoutSetRecord.t.updateTable),
      where: where(WorkoutSetRecord.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(WorkoutSetRecord.t),
      orderByList: orderByList?.call(WorkoutSetRecord.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [WorkoutSetRecord]s in the list and returns the deleted rows.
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
  Future<List<WorkoutSetRecord>> delete(
    _is.DatabaseSession session,
    List<WorkoutSetRecord> rows, {
    _is.OrderByBuilder<WorkoutSetRecordTable>? orderBy,
    _is.OrderByListBuilder<WorkoutSetRecordTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<WorkoutSetRecord>(
      rows,
      orderBy: orderBy?.call(WorkoutSetRecord.t),
      orderByList: orderByList?.call(WorkoutSetRecord.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [WorkoutSetRecord].
  Future<WorkoutSetRecord> deleteRow(
    _is.DatabaseSession session,
    WorkoutSetRecord row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<WorkoutSetRecord>(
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
  Future<List<WorkoutSetRecord>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<WorkoutSetRecordTable> where,
    _is.OrderByBuilder<WorkoutSetRecordTable>? orderBy,
    _is.OrderByListBuilder<WorkoutSetRecordTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<WorkoutSetRecord>(
      where: where(WorkoutSetRecord.t),
      orderBy: orderBy?.call(WorkoutSetRecord.t),
      orderByList: orderByList?.call(WorkoutSetRecord.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<WorkoutSetRecordTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<WorkoutSetRecord>(
      where: where?.call(WorkoutSetRecord.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [WorkoutSetRecord] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<WorkoutSetRecordTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<WorkoutSetRecord>(
      where: where(WorkoutSetRecord.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}

class WorkoutSetRecordAttachRowRepository {
  const WorkoutSetRecordAttachRowRepository._();

  /// Creates a relation between the given [WorkoutSetRecord] and [CompletedWorkout]
  /// by setting the [WorkoutSetRecord]'s foreign key `workoutId` to refer to the [CompletedWorkout].
  Future<void> workout(
    _is.DatabaseSession session,
    WorkoutSetRecord workoutSetRecord,
    _ijptn9p6.CompletedWorkout workout, {
    _is.Transaction? transaction,
  }) async {
    if (workoutSetRecord.id == null) {
      throw ArgumentError.notNull('workoutSetRecord.id');
    }
    if (workout.id == null) {
      throw ArgumentError.notNull('workout.id');
    }

    var $workoutSetRecord = workoutSetRecord.copyWith(workoutId: workout.id);
    await session.db.updateRow<WorkoutSetRecord>(
      $workoutSetRecord,
      columns: [WorkoutSetRecord.t.workoutId],
      transaction: transaction,
    );
  }

  /// Creates a relation between the given [WorkoutSetRecord] and [WorkoutExerciseRecord]
  /// by setting the [WorkoutSetRecord]'s foreign key `exerciseId` to refer to the [WorkoutExerciseRecord].
  Future<void> exercise(
    _is.DatabaseSession session,
    WorkoutSetRecord workoutSetRecord,
    _iehie1ky.WorkoutExerciseRecord exercise, {
    _is.Transaction? transaction,
  }) async {
    if (workoutSetRecord.id == null) {
      throw ArgumentError.notNull('workoutSetRecord.id');
    }
    if (exercise.id == null) {
      throw ArgumentError.notNull('exercise.id');
    }

    var $workoutSetRecord = workoutSetRecord.copyWith(exerciseId: exercise.id);
    await session.db.updateRow<WorkoutSetRecord>(
      $workoutSetRecord,
      columns: [WorkoutSetRecord.t.exerciseId],
      transaction: transaction,
    );
  }
}

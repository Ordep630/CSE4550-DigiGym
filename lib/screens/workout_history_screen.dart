import 'package:digigym_backend_client/digigym_backend_client.dart'
    show CompletedWorkout, WorkoutOutcome;
import 'package:flutter/material.dart';

import '../widgets/duo_layout.dart';

import '../models/workout_record_details.dart';
import '../utils/workout_calories.dart';
import '../services/digigym_api.dart';
import '../services/digigym_data_source.dart';
import '../services/serverpod_digigym_data_source.dart';
import '../services/workout_session_controller.dart';
import '../theme/digigym_screen_theme.dart';
import '../theme/digigym_dashboard_theme.dart';
import '../theme/digigym_workout_theme.dart';
import '../widgets/workout_glass_card.dart';
import '../widgets/digigym_dialog.dart';
import '../widgets/digigym_atmospheric_background.dart';
import '../widgets/workout_app_bar.dart';

class WorkoutHistoryScreen extends StatefulWidget {
  final DigiGymApi api;
  final DigiGymDataSource? dataSource;
  final WorkoutSessionController? session;
  final DateTime? day;
  final DateTime Function()? clock;

  const WorkoutHistoryScreen({
    super.key,
    this.api = digiGymApi,
    this.dataSource,
    this.session,
    this.day,
    this.clock,
  });

  @override
  State<WorkoutHistoryScreen> createState() => _WorkoutHistoryScreenState();
}

class _WorkoutHistoryScreenState extends State<WorkoutHistoryScreen> {
  DigiGymDataSource get _data =>
      widget.dataSource ?? ServerpodDigiGymDataSource(api: widget.api);
  late Future<List<CompletedWorkout>> _history;

  final Set<int> _selectedIds = <int>{};
  int? _detailId;
  final _listScroll = ScrollController();
  BuildContext? _detailsSheet;
  bool _closingSheet = false;

  bool _selectionMode = false;
  bool _isDeleting = false;
  bool _confirmingDelete = false;
  bool _pickingDate = false;
  DateTime? _day;

  @override
  void initState() {
    super.initState();
    _day = widget.day == null ? null : workoutLocalDate(widget.day!);
    _history = _fetchHistory();
    widget.session?.history.addListener(_entriesChanged);
  }

  @override
  void dispose() {
    widget.session?.history.removeListener(_entriesChanged);
    _listScroll.dispose();
    super.dispose();
  }

  void _entriesChanged() {
    if (mounted) {
      setState(() {
        _history = Future.value(widget.session!.history.value);
      });
    }
  }

  Future<List<CompletedWorkout>> _fetchHistory() =>
      widget.session?.fetchHistory() ?? _data.getWorkoutHistory();

  void _reload() {
    setState(() {
      _history = _fetchHistory();
    });
  }

  Future<void> _refresh() async {
    final request = _fetchHistory();

    setState(() {
      _history = request;
    });

    try {
      await request;
    } catch (_) {}
  }

  void _filterBy(DateTime? day) {
    if (_isDeleting || _confirmingDelete) return;
    setState(() {
      _day = day == null ? null : workoutLocalDate(day);
      // A changed view must never leave hidden records selected for deletion.
      _selectedIds.clear();
      _selectionMode = false;
    });
  }

  Future<void> _pickDate(ThemeData theme) async {
    if (_pickingDate || _isDeleting || _confirmingDelete) return;
    _pickingDate = true;
    try {
      // The current history endpoint returns the complete owner-scoped list,
      // without pagination. Reuse this request; filtering does not refetch.
      final rows = await _history;
      if (!mounted) return;
      final initial =
          _day ?? workoutLocalDate((widget.clock ?? DateTime.now)());
      var first = DateTime(1900);
      var last = workoutLocalDate((widget.clock ?? DateTime.now)());
      for (final date in [
        initial,
        ...rows.map((r) => workoutLocalDate(r.completedAt)),
      ]) {
        if (date.isBefore(first)) first = date;
        if (date.isAfter(last)) last = date;
      }
      final selected = await showDatePicker(
        context: context,
        initialDate: initial,
        firstDate: first,
        lastDate: last,
        builder: (context, child) => Theme(data: theme, child: child!),
      );
      if (mounted && selected != null) _filterBy(selected);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Load workout history before choosing a date.'),
          ),
        );
      }
    } finally {
      _pickingDate = false;
    }
  }

  String _recordLabel(CompletedWorkout row) => switch (row.outcome) {
    WorkoutOutcome.completedAsPlanned => 'Completed as planned',
    WorkoutOutcome.partiallyCompleted => 'Partial workout',
    WorkoutOutcome.endedWithoutActivity => 'No qualifying work recorded',
    WorkoutOutcome.activityRecorded => 'Activity recorded',
    _ => 'Completed',
  };

  String _date(BuildContext context, DateTime value) =>
      MaterialLocalizations.of(context).formatShortDate(value.toLocal());

  String _time(BuildContext context, DateTime value) =>
      MaterialLocalizations.of(context).formatTimeOfDay(
        TimeOfDay.fromDateTime(value.toLocal()),
        alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
      );

  void _toggleSelected(int id) {
    if (_isDeleting) return;
    setState(() {
      if (!_selectedIds.add(id)) {
        _selectedIds.remove(id);
      }

      if (_selectedIds.isEmpty) {
        _selectionMode = false;
      }
    });
  }

  Future<void> _deleteSelected() async {
    if (_selectedIds.isEmpty || _isDeleting || _confirmingDelete) {
      return;
    }

    final ids = _selectedIds.toList(growable: false);
    final count = ids.length;
    _confirmingDelete = true;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return DigiGymDialog(
          title: 'Delete $count ${count == 1 ? 'workout' : 'workouts'}?',
          content: Text(
            _data.historyDeletionAffectsStreak
                ? 'This removes the selected demo workouts and recalculates your activity and streak.'
                : 'This removes the selected workouts from history. Your streak stays as it is.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Cancel'),
            ),
            FilledButton(
              key: const ValueKey('confirm-delete-workouts'),
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    _confirmingDelete = false;
    if (!mounted || confirmed != true) return;

    setState(() => _isDeleting = true);
    try {
      final deleted =
          await (widget.session?.deleteHistory(ids) ??
              _data.deleteWorkoutHistory(ids));

      if (!mounted) return;

      setState(() {
        _selectedIds.clear();
        _selectionMode = false;
        _history = widget.session == null
            ? _fetchHistory()
            : Future.value(widget.session!.history.value);
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '$deleted ${deleted == 1 ? 'workout' : 'workouts'} deleted from your history.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (_) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Could not delete the selected workouts. Please try again.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isDeleting = false;
        });
      }
    }
  }

  Widget _recordDetails(BuildContext context, CompletedWorkout workout) {
    final details = WorkoutRecordDetails.decode(workout.details);
    final exercises = details.exercises;
    final elapsed = details.activeTime;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          workout.workoutName,
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 8),
        Text(
          workout.outcome == null
              ? 'Completed ${_date(context, workout.completedAt)} at ${_time(context, workout.completedAt)}'
              : '${_recordLabel(workout)} · ${_date(context, workout.completedAt)} at ${_time(context, workout.completedAt)}',
        ),
        Text('Planned duration: ${workout.durationMinutes} minutes'),
        if (elapsed != null) Text('Active time: ${formatWorkoutTime(elapsed)}'),
        if (details.caloriesBurned case final estimate?) ...[
          Text('Plan calorie estimate: ${WorkoutCalories.format(estimate)}'),
          const Text(
            'Estimate for the planned exercises, not measured energy expenditure.',
          ),
        ],
        const SizedBox(height: 18),
        Text(
          workout.outcome == null ? 'Exercises' : 'Original prescription',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        if (exercises.isEmpty)
          const Text('No exercise details were saved for this workout.')
        else
          for (final exercise in exercises)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    exercise.name,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  if (exercise.sets case final sets?) Text(sets),
                  if (exercise.description case final description?)
                    Text(description),
                ],
              ),
            ),
      ],
    );
  }

  void _showWorkoutDetails(BuildContext context, CompletedWorkout workout) {
    _detailId = workout.id;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) {
        _detailsSheet = sheetContext;
        return SafeArea(
          bottom: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight:
                  MediaQuery.sizeOf(sheetContext).height -
                  MediaQuery.paddingOf(sheetContext).top -
                  48,
            ),
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                20,
                8,
                20,
                24 +
                    MediaQuery.viewInsetsOf(sheetContext).bottom +
                    MediaQuery.viewPaddingOf(sheetContext).bottom,
              ),
              child: _recordDetails(sheetContext, workout),
            ),
          ),
        );
      },
    ).whenComplete(() {
      _detailsSheet = null;
      _closingSheet = false;
    });
  }

  void _closeSheetForColumns() {
    final sheet = _detailsSheet;
    if (sheet == null || _closingSheet) return;
    _closingSheet = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (sheet.mounted && (ModalRoute.of(sheet)?.isCurrent ?? false)) {
        Navigator.of(sheet).pop();
      }
      _closingSheet = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = DigiGymWorkoutTheme.apply(DigiGymScreenTheme.route(context));

    return DuoSafeRoute(
      child: Theme(
        data: theme,
        child: DigiGymAtmosphericBackground(
          child: Scaffold(
            backgroundColor: Colors.transparent,
            appBar: workoutAppBar(
              context,
              title: _selectionMode
                  ? '${_selectedIds.length} selected'
                  : 'Workout History',
              showBack: true,
              theme: theme,
              actions: [
                IconButton(
                  key: const ValueKey('workout-history-calendar'),
                  tooltip: 'Filter workout history by date',
                  onPressed: _isDeleting || _confirmingDelete
                      ? null
                      : () => _pickDate(theme),
                  icon: const Icon(Icons.calendar_month_outlined),
                ),
                if (_selectionMode)
                  IconButton(
                    tooltip: 'Cancel selection',
                    onPressed: _isDeleting
                        ? null
                        : () {
                            setState(() {
                              _selectionMode = false;
                              _selectedIds.clear();
                            });
                          },
                    icon: const Icon(Icons.close),
                  )
                else
                  IconButton(
                    tooltip: 'Select workouts to delete',
                    onPressed: () {
                      setState(() {
                        _selectionMode = true;
                      });
                    },
                    icon: const Icon(Icons.checklist),
                  ),
                if (_selectionMode)
                  IconButton(
                    tooltip: 'Delete selected workouts',
                    onPressed: _selectedIds.isEmpty || _isDeleting
                        ? null
                        : _deleteSelected,
                    icon: _isDeleting
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.delete_outline),
                  ),
              ],
            ),
            body: SafeArea(
              top: false,
              bottom: false,
              child: FutureBuilder<List<CompletedWorkout>>(
                future: _history,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  if (snapshot.hasError) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text('Unable to load workout history.'),
                            const SizedBox(height: 12),
                            FilledButton(
                              onPressed: _reload,
                              child: const Text('Try Again'),
                            ),
                          ],
                        ),
                      ),
                    );
                  }

                  // Sort a presentation copy; keep distinct sessions and retain
                  // their existing order when timestamps are identical.
                  final indexed =
                      (snapshot.data ?? const <CompletedWorkout>[]).indexed
                          .toList()
                        ..sort((a, b) {
                          final byTime = b.$2.completedAt.compareTo(
                            a.$2.completedAt,
                          );
                          return byTime != 0 ? byTime : a.$1.compareTo(b.$1);
                        });
                  final all = indexed.map((entry) => entry.$2).toList();
                  final day = _day;
                  final workouts = day == null
                      ? all
                      : all
                            .where(
                              (row) => workoutLocalDate(row.completedAt) == day,
                            )
                            .toList();

                  Widget filteredView(Widget child) => day == null
                      ? child
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(20, 4, 12, 4),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      'Showing ${_date(context, day)} · ${workouts.length} of ${all.length}',
                                      key: const ValueKey(
                                        'workout-history-filter-summary',
                                      ),
                                      style: theme.textTheme.bodySmall,
                                    ),
                                  ),
                                  TextButton(
                                    key: const ValueKey(
                                      'clear-workout-history-filter',
                                    ),
                                    onPressed: _isDeleting
                                        ? null
                                        : () => _filterBy(null),
                                    child: const Text('Clear'),
                                  ),
                                ],
                              ),
                            ),
                            Expanded(child: child),
                          ],
                        );

                  if (workouts.isEmpty) {
                    _detailId = null;
                    return filteredView(
                      Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.history,
                                size: 48,
                                color: theme.colorScheme.primary,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                day == null
                                    ? 'No completed workouts yet'
                                    : 'No workouts recorded on this day.',
                                style: theme.textTheme.titleMedium,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Workouts you mark as completed will appear here.',
                                textAlign: TextAlign.center,
                                style: theme.textTheme.bodyMedium,
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }

                  final selectedWorkout =
                      workouts
                          .where((row) => row.id == _detailId)
                          .firstOrNull ??
                      workouts.first;
                  _detailId = selectedWorkout.id;
                  return LayoutBuilder(
                    builder: (context, constraints) {
                      final wide =
                          DuoLayout.poseOf(context) ==
                              DuoPose.expandedLandscape &&
                          constraints.maxWidth >= 680 &&
                          MediaQuery.textScalerOf(context).scale(14) <= 18.2;
                      if (wide) _closeSheetForColumns();
                      final list = RefreshIndicator(
                        onRefresh: _refresh,
                        child: ListView.separated(
                          key: const PageStorageKey('workout-history-list'),
                          controller: _listScroll,
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: EdgeInsets.fromLTRB(
                            wide ? 0 : 20,
                            20,
                            wide ? 0 : 20,
                            20 + MediaQuery.paddingOf(context).bottom,
                          ),
                          itemCount: workouts.length,
                          separatorBuilder: (_, _) {
                            return const SizedBox(height: 10);
                          },
                          itemBuilder: (context, index) {
                            final workout = workouts[index];
                            final workoutId = workout.id!;
                            final selected = _selectedIds.contains(workoutId);
                            final elapsed = WorkoutRecordDetails.decode(
                              workout.details,
                            ).activeTime;

                            final date = workoutLocalDate(workout.completedAt);
                            final beginsDate =
                                index == 0 ||
                                date !=
                                    workoutLocalDate(
                                      workouts[index - 1].completedAt,
                                    );
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (beginsDate)
                                  Padding(
                                    padding: EdgeInsets.only(
                                      top: index == 0 ? 0 : 10,
                                      bottom: 10,
                                    ),
                                    child: Text(
                                      MaterialLocalizations.of(context)
                                          .formatFullDate(date),
                                      key: ValueKey(
                                        'history-date-${date.toIso8601String()}',
                                      ),
                                      style: theme.textTheme.titleSmall
                                          ?.copyWith(
                                            fontWeight: FontWeight.w600,
                                          ),
                                    ),
                                  ),
                                Semantics(
                                  key: ValueKey(
                                    'workout-history-session-$workoutId',
                                  ),
                                  selected: wide && _detailId == workoutId,
                                  child: Container(
                                    foregroundDecoration:
                                        wide && _detailId == workoutId
                                        ? BoxDecoration(
                                            borderRadius: BorderRadius.circular(
                                              DigiGymDashboardTheme.cardRadius,
                                            ),
                                            border: Border.all(
                                              color: theme.colorScheme.primary
                                                  .withValues(alpha: .5),
                                            ),
                                          )
                                        : null,
                                    child: WorkoutGlassCard(
                                      child: ListTile(
                                        contentPadding:
                                            const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 4,
                                            ),
                                        leading: _selectionMode
                                            ? Checkbox(
                                                value: selected,
                                                onChanged: _isDeleting
                                                    ? null
                                                    : (_) => _toggleSelected(
                                                        workoutId,
                                                      ),
                                              )
                                            : Icon(
                                                Icons.check_circle,
                                                color:
                                                    theme.colorScheme.primary,
                                              ),
                                        title: Text(
                                          workout.workoutName,
                                          style: theme.textTheme.titleMedium,
                                        ),
                                        subtitle: Text(
                                          '${_recordLabel(workout)} ${_date(context, workout.completedAt)} · ${workout.durationMinutes} min planned'
                                          '${elapsed == null ? '' : ' · ${formatWorkoutTime(elapsed)} active'}',
                                        ),
                                        trailing: const Icon(
                                          Icons.chevron_right,
                                        ),
                                        onLongPress: !_selectionMode
                                            ? () {
                                                setState(() {
                                                  _selectionMode = true;
                                                  _selectedIds.add(workoutId);
                                                });
                                              }
                                            : null,
                                        onTap: () {
                                          if (_selectionMode) {
                                            _toggleSelected(workoutId);
                                          } else if (wide) {
                                            setState(
                                              () => _detailId = workoutId,
                                            );
                                          } else {
                                            _showWorkoutDetails(
                                              context,
                                              workout,
                                            );
                                          }
                                        },
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      );
                      if (!wide) return filteredView(list);
                      return filteredView(
                        Padding(
                          key: const ValueKey('workout-history-workspace'),
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: DuoLayout(
                            sideNavigation: true,
                            expandedLandscape: true,
                            pose: DuoLayout.poseOf(context),
                            navigationRegions: DuoLayout.regionsOf(context),
                            child: DuoColumns(
                              firstMin: 300,
                              secondMin: 320,
                              fillHeight: true,
                              first: list,
                              second: SingleChildScrollView(
                                key: ValueKey(
                                  'workout-history-detail-${selectedWorkout.id}',
                                ),
                                padding: EdgeInsets.only(
                                  top: 20,
                                  bottom:
                                      20 + MediaQuery.paddingOf(context).bottom,
                                ),
                                child: WorkoutGlassCard(
                                  child: _recordDetails(
                                    context,
                                    selectedWorkout,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

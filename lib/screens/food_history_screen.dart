import 'package:digigym_backend_client/digigym_backend_client.dart';
import 'package:digigym_nutrition/digigym_nutrition.dart';
import 'package:flutter/material.dart';

import '../services/nutrition_controller.dart';
import '../theme/digigym_screen_theme.dart';
import '../theme/digigym_workout_theme.dart';
import '../theme/meals_theme.dart';
import '../widgets/digigym_atmospheric_background.dart';
import '../widgets/digigym_dialog.dart';
import '../widgets/duo_layout.dart';
import '../widgets/workout_app_bar.dart';
import '../widgets/workout_glass_card.dart';
import 'food_entry_editor.dart';

/// Uses the same route, glass cards and adaptive list/detail presentation as
/// Workout History. Only persisted food snapshots are requested.
class FoodHistoryScreen extends StatefulWidget {
  final NutritionController controller;
  final DateTime day;

  const FoodHistoryScreen({
    super.key,
    required this.controller,
    required this.day,
  });

  @override
  State<FoodHistoryScreen> createState() => _FoodHistoryScreenState();
}

class _FoodHistoryScreenState extends State<FoodHistoryScreen> {
  final _listScroll = ScrollController();
  final _selected = <int>{};
  final _children = <Route<dynamic>>{};
  final _detail = ValueNotifier<FoodEntry?>(null);
  List<FoodEntry> _rows = [];
  DateTime? _day;
  bool _loading = true;
  bool _failed = false;
  bool _selectionMode = false;
  bool _deleting = false;
  bool _confirming = false;
  bool _pickingDate = false;
  bool _detailOpen = false;
  bool? _wasWide;
  bool _syncScheduled = false;
  ModalRoute<void>? _sheet;
  int _epoch = 0;
  NutritionController get data => widget.controller;
  bool get _blocked => !data.current || data.busy || _deleting || _confirming;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final epoch = ++_epoch;
    try {
      final rows = await data.foodHistory();
      if (!mounted || !data.current || epoch != _epoch) return;
      // A copied list leaves persisted snapshots untouched. Ties retain the
      // endpoint order, matching Workout History's stable presentation sort.
      final indexed = rows.indexed.toList()
        ..sort((a, b) {
          final time = b.$2.consumedAt.compareTo(a.$2.consumedAt);
          return time == 0 ? a.$1.compareTo(b.$1) : time;
        });
      setState(() {
        _rows = [for (final pair in indexed) pair.$2];
        _loading = false;
        _failed = false;
        _selected.retainAll(_rows.map((row) => row.id).whereType<int>());
      });
      final selectedId = _detail.value?.id;
      _detail.value = _rows.where((row) => row.id == selectedId).firstOrNull;
    } catch (_) {
      if (!mounted || epoch != _epoch) return;
      setState(() {
        _loading = false;
        _failed = true;
        if (!data.current) _rows = [];
      });
    }
  }

  String _date(BuildContext context, DateTime date) =>
      MaterialLocalizations.of(context).formatShortDate(date.toLocal());

  String _time(BuildContext context, DateTime date) =>
      MaterialLocalizations.of(context).formatTimeOfDay(
        TimeOfDay.fromDateTime(date.toLocal()),
        alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
      );

  void _filter(DateTime? day) {
    if (_blocked) return;
    setState(() {
      _day = day == null ? null : nutritionLocalDate(day);
      _selected.clear();
      _selectionMode = false;
    });
    _detailOpen = false;
    _detail.value = null;
  }

  Future<void> _pickDate(ThemeData theme) async {
    if (_blocked || _pickingDate || _loading || _failed) return;
    _pickingDate = true;
    try {
      final initial = _day ?? nutritionLocalDate(widget.day);
      var first = DateTime(1900);
      var last = nutritionLocalDate(data.clock());
      for (final date in [
        initial,
        ..._rows.map((r) => nutritionLocalDate(r.consumedAt)),
      ]) {
        if (date.isBefore(first)) first = date;
        if (date.isAfter(last)) last = date;
      }
      final selected = await showDatePicker(
        context: context,
        initialDate: initial,
        firstDate: first,
        lastDate: last,
        builder: (context, child) {
          _children.add(ModalRoute.of(context)!);
          return Theme(data: theme, child: child!);
        },
      );
      if (mounted && data.current && selected != null) _filter(selected);
    } finally {
      _pickingDate = false;
    }
  }

  void _toggle(int id) {
    if (_blocked) return;
    setState(() {
      if (!_selected.add(id)) _selected.remove(id);
    });
  }

  void _message(String message) {
    if (mounted && data.current) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _delete(Set<int> ids) async {
    if (_blocked || ids.isEmpty) return;
    setState(() => _confirming = true);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        _children.add(ModalRoute.of(context)!);
        return DigiGymDialog(
          title: ids.length == 1
              ? 'Delete food entry?'
              : 'Delete ${ids.length} food entries?',
          content: const Text(
            'Only the selected food entries will be deleted. This cannot be undone.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );
    if (!mounted) return;
    setState(() => _confirming = false);
    if (confirmed != true || !data.current || data.busy) return;
    setState(() => _deleting = true);
    var deleted = 0;
    try {
      for (final id in ids) {
        // There is no bulk endpoint: serialize the existing per-entry mutation.
        // Each success refreshes Diary and Home even if a later delete fails.
        await data.mutate(() async {
          if (!await data.source.deleteFoodEntry(id)) {
            throw StateError('Food unavailable.');
          }
        }, food: true);
        deleted++;
        _selected.remove(id);
        if (!mounted || !data.current) return;
      }
    } catch (_) {
      _message(
        deleted == 0
            ? 'Could not delete. Please retry.'
            : '$deleted deleted. Remaining entries could not be deleted; please retry.',
      );
    } finally {
      if (mounted) {
        await _refresh();
        if (mounted) {
          setState(() {
            _deleting = false;
            if (_selected.isEmpty) _selectionMode = false;
          });
          if (_detail.value == null) _dismissDetails();
        }
      }
    }
    if (deleted == ids.length) {
      _message(
        deleted == 1 ? 'Food entry deleted.' : '$deleted food entries deleted.',
      );
    }
  }

  Future<void> _edit(FoodEntry row) async {
    if (_blocked) return;
    final route = MaterialPageRoute<bool>(
      builder: (_) => MealsTheme(
        child: FoodEntryEditor(controller: data, entry: row),
      ),
    );
    _children.add(route);
    final saved = await Navigator.of(context).push(route);
    _children.remove(route);
    if (!mounted || !data.current) return;
    if (saved == true) {
      await _refresh();
      _message('Food saved.');
    }
  }

  Widget _recordDetails(BuildContext context, FoodEntry row) {
    String macro(double? grams) =>
        grams == null ? 'Unknown' : '${NutritionMath.format(grams)} g';
    final portion = row.portion;
    return Column(
      key: ValueKey('food-history-detail-${row.id}'),
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(row.name, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        Text(
          'Logged ${_date(context, row.consumedAt)} at ${_time(context, row.consumedAt)}',
        ),
        Text('${row.calories} Cal'),
        if (row.mealCategory case final category?) Text(category),
        if (portion != null)
          Text(
            'Serving: ${NutritionMath.format(portion.quantity)} ${portion.unit}',
          ),
        const SizedBox(height: 18),
        Text('Nutrition', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        Text('Protein: ${macro(row.proteinGrams)}'),
        Text('Carbohydrates: ${macro(row.carbohydrateGrams)}'),
        Text('Fat: ${macro(row.fatGrams)}'),
        const SizedBox(height: 18),
        Wrap(
          spacing: 12,
          children: [
            OutlinedButton.icon(
              key: const ValueKey('edit-food-history-entry'),
              onPressed: _blocked ? null : () => _edit(row),
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Edit'),
            ),
            TextButton.icon(
              key: const ValueKey('delete-food-history-entry'),
              onPressed: _blocked || row.id == null
                  ? null
                  : () => _delete({row.id!}),
              icon: const Icon(Icons.delete_outline),
              label: const Text('Delete'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _details(BuildContext context) {
    // Account replacement can dispose the shared controller before the owned
    // routes are removed at the end of this frame. Do not attach new listeners.
    if (!data.current) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: Listenable.merge([data, _detail]),
      builder: (context, _) {
        final row = _detail.value;
        if (!data.current || row == null) return const SizedBox.shrink();
        return _recordDetails(context, row);
      },
    );
  }

  void _showDetails(
    BuildContext context,
    FoodEntry row, {
    bool automatic = false,
  }) {
    if (!data.current || _sheet?.isActive == true) return;
    _detail.value = row;
    _detailOpen = true;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      sheetAnimationStyle: automatic ? AnimationStyle.noAnimation : null,
      builder: (sheetContext) {
        _sheet = ModalRoute.of<void>(sheetContext)!;
        _children.add(_sheet!);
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
              child: _details(sheetContext),
            ),
          ),
        );
      },
    ).whenComplete(() {
      if (_sheet?.isActive != true) {
        _children.remove(_sheet);
        _sheet = null;
      }
      // Automatic posture removal keeps the selected detail open in columns.
      if (_wasWide != true) _detailOpen = false;
    });
  }

  void _dismissDetails() {
    final sheet = _sheet;
    if (sheet?.isCurrent == true) sheet!.navigator?.pop();
    _detailOpen = false;
  }

  void _syncPresentation(BuildContext context, bool wide) {
    final changed = _wasWide != null && _wasWide != wide;
    _wasWide = wide;
    if (_syncScheduled || (!changed && !(wide && _sheet?.isActive == true))) {
      return;
    }
    _syncScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncScheduled = false;
      if (!mounted || !data.current) return;
      final sheet = _sheet;
      if (wide && sheet?.isActive == true) {
        // Resolve the presentation directly; an automatic unfold is not Back.
        sheet!.navigator?.removeRoute(sheet);
      } else if (!wide &&
          _detailOpen &&
          _detail.value != null &&
          ModalRoute.of(this.context)?.isCurrent == true) {
        _showDetails(context, _detail.value!, automatic: true);
      }
    });
  }

  Widget _body(BuildContext context, ThemeData theme) {
    if (!data.current) {
      return const Center(child: Text('Sign in again to view food history.'));
    }
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_failed) {
      return Center(
        child: TextButton(
          onPressed: _refresh,
          child: const Text('Could not load food history. Retry'),
        ),
      );
    }
    final rows = _day == null
        ? _rows
        : _rows
              .where((row) => nutritionLocalDate(row.consumedAt) == _day)
              .toList();
    Widget filtered(Widget child) => _day == null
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
                        'Showing ${_date(context, _day!)} · ${rows.length} of ${_rows.length}',
                        key: const ValueKey('food-history-filter-summary'),
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                    TextButton(
                      key: const ValueKey('clear-food-history-filter'),
                      onPressed: _blocked ? null : () => _filter(null),
                      child: const Text('Clear'),
                    ),
                  ],
                ),
              ),
              Expanded(child: child),
            ],
          );
    if (rows.isEmpty) {
      return filtered(
        Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.history, size: 48, color: theme.colorScheme.primary),
                const SizedBox(height: 12),
                Text(
                  _day == null
                      ? 'No logged foods yet'
                      : 'No food recorded on this day.',
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  'Foods you log will appear here.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium,
                ),
              ],
            ),
          ),
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide =
            DuoLayout.poseOf(context) == DuoPose.expandedLandscape &&
            constraints.maxWidth >= 680 &&
            MediaQuery.textScalerOf(context).scale(14) <= 18.2;
        _syncPresentation(context, wide);
        final selected =
            rows.where((row) => row.id == _detail.value?.id).firstOrNull ??
            rows.first;
        final list = RefreshIndicator(
          onRefresh: _refresh,
          child: ListView.separated(
            key: const PageStorageKey('food-history-list'),
            controller: _listScroll,
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              wide ? 0 : 20,
              20,
              wide ? 0 : 20,
              20 + MediaQuery.paddingOf(context).bottom,
            ),
            itemCount: rows.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final row = rows[index];
              final id = row.id;
              final date = nutritionLocalDate(row.consumedAt);
              final beginsDate =
                  index == 0 ||
                  date != nutritionLocalDate(rows[index - 1].consumedAt);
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
                        MaterialLocalizations.of(context).formatFullDate(date),
                        key: ValueKey(
                          'food-history-date-${date.toIso8601String()}',
                        ),
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  Semantics(
                    key: ValueKey('food-history-entry-$id'),
                    selected: wide && selected.id == id,
                    child: WorkoutGlassCard(
                      selectionOutline: wide && selected.id == id,
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        leading: _selectionMode
                            ? Checkbox(
                                value: _selected.contains(id),
                                onChanged: _blocked || id == null
                                    ? null
                                    : (_) => _toggle(id),
                              )
                            : Icon(
                                Icons.check_circle,
                                color: theme.colorScheme.primary,
                              ),
                        title: Text(
                          row.name,
                          style: theme.textTheme.titleMedium,
                        ),
                        subtitle: Text(
                          '${row.calories} Cal · ${_time(context, row.consumedAt)}${row.mealCategory == null ? '' : ' · ${row.mealCategory}'}',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onLongPress: _blocked || _selectionMode || id == null
                            ? null
                            : () => setState(() {
                                _selectionMode = true;
                                _selected.add(id);
                              }),
                        onTap: _blocked
                            ? null
                            : () {
                                if (_selectionMode) {
                                  if (id != null) _toggle(id);
                                } else if (wide) {
                                  _detailOpen = true;
                                  _detail.value = row;
                                  setState(() {});
                                } else {
                                  _showDetails(context, row);
                                }
                              },
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        );
        if (!wide) return filtered(list);
        return filtered(
          Padding(
            key: const ValueKey('food-history-workspace'),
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
                  key: ValueKey('food-history-pane-${selected.id}'),
                  padding: EdgeInsets.only(
                    top: 20,
                    bottom: 20 + MediaQuery.paddingOf(context).bottom,
                  ),
                  child: WorkoutGlassCard(
                    child: _recordDetails(context, selected),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = MealsTheme.retainAccent(
      context,
      DigiGymWorkoutTheme.apply(DigiGymScreenTheme.route(context)),
    );
    return DuoSafeRoute(
      child: Theme(
        data: theme,
        child: DigiGymAtmosphericBackground(
          child: Scaffold(
            backgroundColor: Colors.transparent,
            appBar: workoutAppBar(
              context,
              title: _selectionMode
                  ? '${_selected.length} selected'
                  : 'Food History',
              showBack: true,
              theme: theme,
              actions: [
                IconButton(
                  key: const ValueKey('food-history-calendar'),
                  tooltip: 'Filter food history by date',
                  onPressed: _blocked || _loading || _failed
                      ? null
                      : () => _pickDate(theme),
                  icon: const Icon(Icons.calendar_month_outlined),
                ),
                IconButton(
                  key: const ValueKey('food-history-selection'),
                  tooltip: _selectionMode
                      ? 'Cancel selection'
                      : 'Select food entries',
                  onPressed: _blocked
                      ? null
                      : () => setState(() {
                          _selectionMode = !_selectionMode;
                          _selected.clear();
                        }),
                  icon: Icon(_selectionMode ? Icons.close : Icons.checklist),
                ),
                if (_selectionMode)
                  IconButton(
                    key: const ValueKey('delete-selected-food-entries'),
                    tooltip: 'Delete selected food entries',
                    onPressed: _blocked || _selected.isEmpty
                        ? null
                        : () => _delete(Set.of(_selected)),
                    icon: _deleting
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
              // Match Workout History: consume native horizontal insets here;
              // each scroll view already reserves its bottom safe area.
              bottom: false,
              child: data.current
                  ? ListenableBuilder(
                      listenable: data,
                      builder: (context, _) => _body(context, theme),
                    )
                  : const SizedBox.shrink(),
            ),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    for (final route in _children) {
      if (route.isActive) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (route.isActive) route.navigator?.removeRoute(route);
        });
      }
    }
    _listScroll.dispose();
    _detail.dispose();
    super.dispose();
  }
}

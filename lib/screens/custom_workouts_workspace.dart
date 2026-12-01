import '../config/platform_features.dart';
import '../widgets/digigym_plan_wordmark.dart';
import '../widgets/workout_confirmation_dialog.dart';
import '../services/workout_scheduling.dart';
import '../services/workout_schedule_controller.dart';
import '../widgets/plan_weekday_selector.dart';
import '../widgets/workout_metric_chips.dart';
import '../widgets/workout_exercise_list.dart';
import '../models/workout_plan.dart';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:uuid/uuid.dart';

import '../models/custom_workout_plan.dart';
import '../models/exercise.dart';
import '../models/user_profile.dart';
import '../services/local_workout_plans.dart';
import '../widgets/duo_layout.dart';
import '../widgets/workout_glass_card.dart';
import '../widgets/workout_app_bar.dart';
import '../widgets/digigym_dialog.dart';
import '../widgets/duo_custom_workout_exercise_dialog.dart';
import '../widgets/digigym_atmospheric_background.dart';
import '../theme/digigym_dashboard_theme.dart';
import '../theme/digigym_workout_theme.dart';

const customWorkoutDays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

// The folded route and its retained My Plans workspace share preview state.
class _WorkoutPlanPreviewState {
  int day;
  final expansions = <Object, Set<int>>{};
  _WorkoutPlanPreviewState(this.day);
}

// Automatic folding presents the same editor immediately. User-initiated
// opening and Back still use the existing platform route transitions.
class _WorkoutCreationRoute extends MaterialPageRoute<String> {
  final bool immediate;
  _WorkoutCreationRoute({required super.builder, this.immediate = false});

  @override
  Duration get transitionDuration =>
      immediate ? Duration.zero : super.transitionDuration;
}

class CustomWorkoutsWorkspace extends StatefulWidget {
  final LocalWorkoutPlans store;
  final UserProfile user;
  final String? detailPlanId;
  final bool recommendedDetails;
  final Set<int>? recommendedDays;
  final WorkoutScheduleController? schedule;
  final double scrollTopInset;
  final double? compactTopPadding;
  final _WorkoutPlanPreviewState? _previewState;
  const CustomWorkoutsWorkspace({
    super.key,
    required this.store,
    required this.user,
    this.detailPlanId,
    this.recommendedDetails = false,
    this.recommendedDays,
    this.schedule,
    this.scrollTopInset = 0,
    this.compactTopPadding,
  }) : _previewState = null;
  const CustomWorkoutsWorkspace._detail({
    required this.store,
    required this.user,
    this.detailPlanId,
    this.recommendedDetails = false,
    this.recommendedDays,
    this.schedule,
    required this._previewState,
  }) : scrollTopInset = 0,
       compactTopPadding = null;
  @override
  State<CustomWorkoutsWorkspace> createState() =>
      CustomWorkoutsWorkspaceState();
}

class CustomWorkoutsWorkspaceState extends State<CustomWorkoutsWorkspace>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  Set<int>? get _recommendedDays => widget.schedule == null
      ? widget.recommendedDays
      : widget.schedule!.workoutDays;
  String? _selected;
  int _day = 0;
  late final _preview = widget._previewState ?? _WorkoutPlanPreviewState(_day);
  Route<void>? _foldedPlanRoute;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncCreationPresentation();
    final route = _foldedPlanRoute;
    if (route == null || !_wide) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_wide || !identical(_foldedPlanRoute, route)) return;
      _foldedPlanRoute = null;
      final navigator = route.navigator;
      if (navigator == null || !route.isActive) return;
      // Retain the preview while resolving its folded presentation without Back.
      navigator.removeRoute(route);
    });
  }

  void _pushPlanRoute(MaterialPageRoute<void> route) {
    if (Theme.of(context).platform == TargetPlatform.iOS &&
        DuoLayout.usesCompactTitles(context)) {
      if (_foldedPlanRoute?.isActive == true) return;
      _foldedPlanRoute = route;
    }
    Navigator.of(context).push<void>(route).whenComplete(() {
      if (identical(_foldedPlanRoute, route)) _foldedPlanRoute = null;
    });
  }

  Future<void> _edit([CustomWorkoutPlan? plan]) async {
    if (plan == null && _creating) return;
    if (!await leaveInlineEditor() || !mounted) return;
    if (plan == null &&
        Theme.of(context).platform == TargetPlatform.iOS &&
        DuoLayout.poseOf(context) != null) {
      setState(() {
        _creationEditorKey = GlobalKey();
        _creating = true;
      });
      if (!_creationWide) _openCreationRoute();
      return;
    }
    if (_wide && plan != null) {
      setState(() {
        _editing = plan;
        _selected = plan.id;
        _previewRecommended = false;
      });
      return;
    }
    final id = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => CustomWorkoutPlanEditor(
          store: widget.store,
          user: widget.user,
          plan: plan,
        ),
      ),
    );
    if (mounted && id != null) {
      setState(() {
        _selected = id;
        _previewRecommended = false;
      });
    }
  }

  Future<void> _delete(CustomWorkoutPlan plan) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => DigiGymDialog(
        title: 'Delete workout plan?',
        content: Text(
          'Delete “${plan.name}” from this device? ${widget.store.activePlanId == plan.id ? 'DigiGym Plan will become active. ' : ''}Saved workout history is kept.',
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
      ),
    );
    if (yes == true) await widget.store.delete(plan.id);
  }

  void _openPlan(CustomWorkoutPlan plan) {
    setState(() => _selected = plan.id);
    final wide =
        DuoLayout.hasExpandedLandscape(context) &&
        DuoLayout.fitsColumns(
          context,
          MediaQuery.sizeOf(context).width - 40,
          firstMin: 280,
          secondMin: 320,
        );
    if (wide) return;
    _pushPlanRoute(
      MaterialPageRoute<void>(
        builder: (context) => DuoSafeRoute(
          child: Theme(
            data: DigiGymWorkoutTheme.apply(Theme.of(context)),
            child: DigiGymAtmosphericBackground(
              child: Scaffold(
                backgroundColor: Colors.transparent,
                appBar: workoutAppBar(
                  context,
                  title: 'Workout Plan',
                  showBack: true,
                ),
                body: SafeArea(
                  top: false,
                  bottom: false,
                  child: CustomWorkoutsWorkspace._detail(
                    store: widget.store,
                    user: widget.user,
                    detailPlanId: plan.id,
                    recommendedDays: _recommendedDays,
                    schedule: widget.schedule,
                    previewState: _preview,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  final _editorKey = GlobalKey<CustomWorkoutPlanEditorState>();
  GlobalKey<CustomWorkoutPlanEditorState> _creationEditorKey = GlobalKey();
  CustomWorkoutPlan? _editing;
  bool _creating = false;
  Route<String>? _creationRoute;
  bool _creationSyncScheduled = false;
  bool _selectionInitialized = false;
  bool _previewRecommended = false;
  bool _activating = false;
  bool _leaving = false;

  bool get hasInlineEditor => _creating || _editing != null;
  bool get _wide =>
      Theme.of(context).platform == TargetPlatform.iOS &&
      DuoLayout.hasExpandedLandscape(context) &&
      DuoLayout.fitsColumns(
        context,
        MediaQuery.sizeOf(context).width - 40,
        firstMin: 280,
        secondMin: 320,
      );

  bool get _creationWide {
    final regions = DuoLayout.regionsOf(context);
    final media = MediaQuery.of(context);
    final width = regions == null
        ? media.size.width - media.padding.horizontal - 40
        : regions.size.width - regions.safeArea.horizontal - 40;
    return _wide &&
        DuoLayout.fitsColumns(context, width, firstMin: 280, secondMin: 320);
  }

  Widget _creationEditor({
    required bool embedded,
    GlobalKey<CustomWorkoutPlanEditorState>? editorKey,
  }) => CustomWorkoutPlanEditor(
    key: editorKey ?? _creationEditorKey,
    store: widget.store,
    user: widget.user,
    embedded: embedded,
    onDialogClosed: _syncCreationPresentation,
    onSaved: embedded
        ? (id) => setState(() {
            _creating = false;
            _selected = id;
            _previewRecommended = false;
          })
        : null,
    onCancel: embedded ? () => setState(() => _creating = false) : null,
  );

  Future<void> _openCreationRoute({bool immediate = false}) async {
    if (!mounted || !_creating || _creationRoute != null) return;
    final editorKey = _creationEditorKey;
    final route = _WorkoutCreationRoute(
      immediate: immediate,
      builder: (_) => _creationEditor(embedded: false, editorKey: editorKey),
    );
    setState(() => _creationRoute = route);
    final id = await Navigator.of(context).push<String>(route);
    if (!mounted || !identical(_creationRoute, route)) return;
    setState(() {
      _creationRoute = null;
      _creating = false;
      if (id != null) {
        _selected = id;
        _previewRecommended = false;
      }
    });
  }

  void _syncCreationPresentation() {
    if (!_creating || _creationSyncScheduled) return;
    _creationSyncScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _creationSyncScheduled = false;
      if (!mounted || !_creating || DuoLayout.poseOf(context) == null) return;
      final route = _creationRoute;
      if (_creationWide && route != null) {
        // Clear ownership before removal so its result does not cancel the
        // draft. The GlobalKey moves the existing editor into the inline host.
        setState(() => _creationRoute = null);
        if (route.isActive) route.navigator?.removeRoute(route);
      } else if (!_creationWide &&
          route == null &&
          DuoLayout.poseOf(context) != DuoPose.expandedLandscape &&
          _creationEditorKey.currentState?.hasOpenDialog != true) {
        _openCreationRoute(immediate: true);
      }
    });
  }

  Future<bool> leaveInlineEditor() async {
    if (!hasInlineEditor) return true;
    if (_leaving) return false;
    _leaving = true;
    try {
      final editorKey = _creating ? _creationEditorKey : _editorKey;
      if (!await (editorKey.currentState?.confirmDiscard() ??
          Future.value(true))) {
        return false;
      }
      if (mounted) {
        setState(() {
          _editing = null;
          _creating = false;
        });
      }
      return true;
    } finally {
      _leaving = false;
    }
  }

  Future<void> _activate(String? id, String name) async {
    final store = widget.store;
    if (_activating || !store.ready || store.busy || store.activePlanId == id) {
      return;
    }
    setState(() => _activating = true);
    try {
      if (!await confirmWorkoutAction(
            context,
            title: 'Switch Workout Plan?',
            description: 'Make "$name" your active workout plan?',
            action: 'Switch Plan',
            icon: Icons.swap_horiz_rounded,
          ) ||
          !mounted) {
        return;
      }
      if (!await leaveInlineEditor() || !mounted) return;
      if (store.activePlanId != id) await store.usePlan(id);
    } finally {
      if (mounted) setState(() => _activating = false);
    }
  }

  Future<void> _inspect(CustomWorkoutPlan? plan) async {
    if (!await leaveInlineEditor() || !mounted) return;
    if (plan == null) {
      await widget.schedule?.reload();
      if (!mounted) return;
    }
    setState(() {
      _selected = plan?.id;
      _previewRecommended = plan == null;
    });
    if (_wide) return;
    if (plan != null) {
      _openPlan(plan);
      return;
    }
    _pushPlanRoute(
      MaterialPageRoute<void>(
        builder: (_) => DuoSafeRoute(
          child: Theme(
            data: DigiGymWorkoutTheme.apply(Theme.of(context)),
            child: DigiGymAtmosphericBackground(
              child: Scaffold(
                backgroundColor: Colors.transparent,
                appBar: workoutAppBar(
                  context,
                  title: 'Workout Plan',
                  showBack: true,
                ),
                body: SafeArea(
                  top: false,
                  bottom: false,
                  child: CustomWorkoutsWorkspace._detail(
                    store: widget.store,
                    user: widget.user,
                    recommendedDetails: true,
                    recommendedDays: _recommendedDays,
                    schedule: widget.schedule,
                    previewState: _preview,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _modernBuild(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([widget.store, ?widget.schedule]),
    builder: (context, _) {
      final store = widget.store;
      final day = _preview.day;
      if (store.ready && !_selectionInitialized) {
        _selectionInitialized = true;
        _selected = widget.detailPlanId ?? store.activePlanId;
        _previewRecommended = widget.recommendedDetails || _selected == null;
      }
      final selected = store.plans
          .where((p) => p.id == (widget.detailPlanId ?? _selected))
          .firstOrNull;
      if (!_previewRecommended && selected == null && store.ready) {
        _previewRecommended = true;
      }
      final theme = Theme.of(context);
      final green = DigiGymActionColors.of(context);
      return LayoutBuilder(
        builder: (context, constraints) {
          final wide =
              _wide &&
              DuoLayout.fitsColumns(
                context,
                constraints.maxWidth - 40,
                firstMin: 280,
                secondMin: 320,
              );
          final nativeDuo =
              !kIsWeb &&
              Theme.of(context).platform == TargetPlatform.iOS &&
              DuoLayout.poseOf(context) != null &&
              DuoLayout.regionsOf(context) != null;
          final foldedPortrait = DigiGymFeatures.compactPresentation(context);
          final nativeWide =
              nativeDuo &&
              wide &&
              DuoLayout.poseOf(context) == DuoPose.expandedLandscape &&
              DuoLayout.regionsOf(context)?.display == DuoDisplay.inner;
          final detailRoute =
              widget.detailPlanId != null || widget.recommendedDetails;
          Widget activeLabel() => Text(
            'Active Plan',
            style: TextStyle(color: green, fontWeight: FontWeight.w600),
          );
          Widget scroll(String name, List<Widget> children) => ListView(
            key: PageStorageKey(name),
            primary: false,
            padding: EdgeInsets.fromLTRB(
              wide ? 0 : 20,
              foldedPortrait && name == 'custom-workouts-compact'
                  ? widget.compactTopPadding ?? 20 + widget.scrollTopInset
                  : 20 + widget.scrollTopInset,
              wide ? 0 : 20,
              24 + MediaQuery.paddingOf(context).bottom,
            ),
            children: children,
          );
          final controls = <Widget>[
            Text(
              'My Workout Plans',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            const Text('Create and manage your workout routines.'),
            const SizedBox(height: 16),
            FilledButton.icon(
              key: const ValueKey('create-custom-workout'),
              onPressed: store.ready && !store.busy ? () => _edit() : null,
              icon: const Icon(Icons.add),
              label: const Text('Create Plan'),
            ),
            const SizedBox(height: 12),
            WorkoutGlassCard(
              key: const ValueKey('recommended-workout-plan'),
              selectionOutline: wide && _previewRecommended,
              child: InkWell(
                onTap: store.ready ? () => _inspect(null) : null,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const DigiGymPlanWordmark(),
                    const Text('Recommended'),
                    const SizedBox(height: 8),
                    if (store.activePlanId == null)
                      activeLabel()
                    else
                      OutlinedButton(
                        key: const ValueKey('restore-digigym-plan'),
                        onPressed: !_activating && !store.busy
                            ? () => _activate(null, 'DigiGym Plan')
                            : null,
                        child: const Text('Restore DigiGym Plan'),
                      ),
                  ],
                ),
              ),
            ),
            if (!store.ready && store.error == null)
              const LinearProgressIndicator(),
            if (store.error != null) ...[
              Text(store.error!),
              if (!store.ready)
                TextButton(onPressed: store.retry, child: const Text('Retry')),
            ],
            if (store.ready && store.plans.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 16),
                child: Text('No custom workouts yet. Create your first plan.'),
              ),
            for (final plan in store.plans)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: WorkoutGlassCard(
                  key: ValueKey('custom-plan-card-${plan.id}'),
                  padding: const EdgeInsets.all(8),
                  selectionOutline:
                      wide && !_previewRecommended && plan.id == _selected,
                  child: ListTile(
                    key: ValueKey('custom-plan-${plan.id}'),
                    selected:
                        wide && !_previewRecommended && plan.id == _selected,
                    selectedColor: theme.colorScheme.onSurface,
                    leading: Icon(Icons.calendar_month_outlined, color: green),
                    title: Text(
                      plan.name,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color:
                            wide &&
                                    !_previewRecommended &&
                                    plan.id == _selected ||
                                !wide && store.activePlanId == plan.id
                            ? green
                            : DigiGymDashboardTheme.primaryTextOf(context),
                      ),
                    ),
                    subtitle: store.activePlanId == plan.id
                        ? activeLabel()
                        : Text(
                            '7-day plan',
                            style: TextStyle(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                    onTap: () => _inspect(plan),
                    trailing: PopupMenuButton<String>(
                      icon: Icon(
                        Icons.more_horiz,
                        color: theme.brightness == Brightness.dark
                            ? Colors.white
                            : Colors.black,
                      ),
                      enabled: !store.busy && !_activating,
                      onSelected: (action) async {
                        if (action == 'active') {
                          await _activate(plan.id, plan.name);
                        } else if (action == 'edit') {
                          await _edit(plan);
                        } else if (await leaveInlineEditor()) {
                          await _delete(plan);
                        }
                      },
                      itemBuilder: (_) => [
                        if (store.activePlanId != plan.id)
                          const PopupMenuItem(
                            value: 'active',
                            child: Text('Use as My Plan'),
                          ),
                        const PopupMenuItem(value: 'edit', child: Text('Edit')),
                        const PopupMenuItem(
                          value: 'delete',
                          child: Text('Delete'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ];
          final recommended =
              _previewRecommended ||
              widget.recommendedDetails ||
              selected == null;
          final name = recommended ? 'DigiGym Plan' : selected.name;
          final id = recommended ? null : selected.id;
          final active = store.activePlanId == id;
          final available = widget.detailPlanId == null || selected != null;
          final foldedDetail =
              detailRoute && DigiGymFeatures.compactPresentation(context);
          Future<void> deleteSelected() async {
            if (selected == null) return;
            await _delete(selected);
            if (context.mounted &&
                !store.plans.any((p) => p.id == selected.id)) {
              Navigator.pop(context);
            }
          }

          final prescription = recommended
              ? (_recommendedDays == null
                    ? WorkoutPlan.forUser(widget.user)
                    : WorkoutScheduling.week(
                        user: widget.user,
                        workoutDays: _recommendedDays,
                        date: DateTime.now(),
                      ).firstWhere((d) => d.date.weekday == day + 1).plan)
              : selected.days[day].rest
              ? null
              : WorkoutPlan.custom(
                  user: widget.user,
                  name: selected.name,
                  exercises: selected.days[day].exercises
                      .map((r) => r.exercise)
                      .toList(),
                  planId: selected.id,
                  weekday: day + 1,
                  exerciseIds: selected.days[day].exercises
                      .map((r) => r.id)
                      .toList(),
                );
          final actions = <Widget>[
            if (!active)
              FilledButton(
                key: const ValueKey('activate-custom-workout'),
                style: wide
                    ? FilledButton.styleFrom(
                        minimumSize: const Size(0, 34),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 6,
                        ),
                        tapTargetSize: MaterialTapTargetSize.padded,
                      )
                    : null,
                onPressed: store.ready && !store.busy && !_activating
                    ? () => _activate(id, name)
                    : null,
                child: Text(wide ? 'Use Plan' : 'Use as My Plan'),
              )
            else if (wide)
              activeLabel(),
            if (selected != null && !recommended)
              if (wide)
                IconButton(
                  key: const ValueKey('edit-custom-workout'),
                  tooltip: 'Edit Plan',
                  onPressed: store.busy ? null : () => _edit(selected),
                  icon: const Icon(Icons.edit_outlined),
                )
              else if (!foldedDetail)
                OutlinedButton.icon(
                  key: const ValueKey('edit-custom-workout'),
                  onPressed: store.busy ? null : () => _edit(selected),
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Edit Plan'),
                ),
          ];
          final heading = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (foldedDetail && !recommended)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        name,
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    IconButton(
                      key: const ValueKey('delete-custom-workout-detail'),
                      tooltip: 'Delete Plan',
                      iconSize: 20,
                      color: green,
                      onPressed: store.busy ? null : deleteSelected,
                      icon: const Icon(Icons.delete_outline),
                    ),
                    IconButton(
                      key: const ValueKey('edit-custom-workout'),
                      tooltip: 'Edit Plan',
                      iconSize: 20,
                      color: green,
                      onPressed: store.busy ? null : () => _edit(selected),
                      icon: const Icon(Icons.edit_outlined),
                    ),
                  ],
                )
              else
                Text(
                  name,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              const SizedBox(height: 8),
              Text(
                'Weekly Schedule',
                style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
              ),
              if (!wide && active) ...[
                const SizedBox(height: 6),
                activeLabel(),
              ],
            ],
          );
          final preview = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (wide)
                LayoutBuilder(
                  builder: (context, box) =>
                      box.maxWidth < 400 ||
                          MediaQuery.textScalerOf(context).scale(14) > 20
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            heading,
                            const SizedBox(height: 8),
                            Wrap(
                              alignment: WrapAlignment.end,
                              spacing: 8,
                              children: actions,
                            ),
                          ],
                        )
                      : Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: heading),
                            const SizedBox(width: 8),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: actions,
                            ),
                          ],
                        ),
                )
              else
                heading,
              const SizedBox(height: 12),
              PlanWeekdaySelector(
                keyPrefix: 'custom-preview-day',
                compactSpacing: detailRoute,
                selected: day,
                onSelected: (i) => setState(() => _preview.day = i),
              ),
              SizedBox(height: foldedPortrait ? workoutDetailsSectionGap : 16),
              if (prescription == null)
                const Text('Rest Day')
              else
                WorkoutExerciseList(
                  key: ValueKey(('custom-plan-exercises', id, day)),
                  prescriptionChips: true,
                  plan: prescription,
                  headerLeading: foldedPortrait && detailRoute
                      ? WorkoutRoutineMetrics(plan: prescription)
                      : nativeWide
                      ? Text(
                          recommended
                              ? prescription.title
                              : selected.days[day].workoutTitle ??
                                    'Custom Workout',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        )
                      : null,
                  headerBottomSpacing: foldedPortrait && detailRoute ? 4 : 8,
                  expandedExercises: _preview.expansions.putIfAbsent((
                    id,
                    day,
                  ), () => <int>{}),
                ),
              if (!wide) ...[
                const SizedBox(height: 12),
                ...actions.expand((w) => [w, const SizedBox(height: 8)]),
                if (!recommended && !foldedDetail)
                  TextButton.icon(
                    key: const ValueKey('delete-custom-workout-detail'),
                    onPressed: store.busy ? null : deleteSelected,
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Delete Plan'),
                  ),
              ],
            ],
          );
          final creatingHere = _creating && _creationRoute == null;
          final editingHere = _editing != null || creatingHere;
          Widget editor() => creatingHere
              ? _creationEditor(embedded: true)
              : CustomWorkoutPlanEditor(
                  key: _editorKey,
                  store: store,
                  user: widget.user,
                  plan: _editing,
                  embedded: true,
                  onSaved: (id) => setState(() {
                    _editing = null;
                    _selected = id;
                    _previewRecommended = false;
                  }),
                  onCancel: () => setState(() => _editing = null),
                );
          if (!wide && editingHere) {
            if (creatingHere) {
              // Keep the keyed editor mounted until the scheduled fullscreen
              // route takes ownership in the next frame.
              return scroll('custom-workouts-editor', [editor()]);
            }
            return editor();
          }
          if (detailRoute) {
            return scroll(
              'custom-workout-detail',
              available
                  ? [
                      KeyedSubtree(
                        key: ValueKey('custom-plan-detail-$id'),
                        child: preview,
                      ),
                    ]
                  : [const Text('This plan is no longer available.')],
            );
          }
          if (!wide) return scroll('custom-workouts-compact', controls);
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: DuoColumns(
              firstMin: 280,
              secondMin: 320,
              firstFraction: .4,
              fillHeight: true,
              first: scroll('custom-workouts-list', controls),
              second: editingHere
                  ? scroll('custom-workouts-editor', [
                      WorkoutGlassCard(
                        key: const ValueKey('inline-workout-editor'),
                        child: editor(),
                      ),
                    ])
                  : scroll('custom-workouts-detail', [
                      WorkoutGlassCard(
                        key: ValueKey('custom-plan-detail-$id'),
                        child: preview,
                      ),
                    ]),
            ),
          );
        },
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return (Theme.of(context).platform == TargetPlatform.iOS ||
            DigiGymFeatures.androidPresentation(context))
        ? _modernBuild(context)
        : _legacyBuild(context);
  }

  Widget _legacyBuild(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        final store = widget.store;
        final selected = widget.detailPlanId != null
            ? store.plans.where((p) => p.id == widget.detailPlanId).firstOrNull
            : store.plans.where((p) => p.id == _selected).firstOrNull ??
                  store.activePlan ??
                  store.plans.firstOrNull;
        _selected = selected?.id;
        final theme = Theme.of(context);
        final controls = <Widget>[
          Text(
            'My Workout Plans',
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          const Text('Create and manage your workout routines.'),
          const SizedBox(height: 16),
          FilledButton.icon(
            key: const ValueKey('create-custom-workout'),
            onPressed: store.ready && !store.busy ? () => _edit() : null,
            icon: const Icon(Icons.add),
            label: const Text('Create Plan'),
          ),
          const SizedBox(height: 12),
          WorkoutGlassCard(
            key: const ValueKey('recommended-workout-plan'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'DigiGym Plan',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Text('Recommended'),
                const SizedBox(height: 8),
                if (store.activePlan == null)
                  Text(
                    'Active Plan',
                    style: TextStyle(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  )
                else
                  OutlinedButton(
                    key: const ValueKey('restore-digigym-plan'),
                    onPressed: store.ready && !store.busy
                        ? () => store.usePlan(null)
                        : null,
                    child: const Text('Restore DigiGym Plan'),
                  ),
              ],
            ),
          ),
          if (!store.ready && store.error == null)
            const LinearProgressIndicator(),
          if (store.error != null) ...[
            Text(store.error!),
            if (!store.ready)
              TextButton(onPressed: store.retry, child: const Text('Retry')),
          ],
          if (store.ready && store.plans.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 16),
              child: Text('No custom workouts yet. Create your first plan.'),
            ),
          for (final plan in store.plans)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: WorkoutGlassCard(
                padding: const EdgeInsets.all(8),
                child: ListTile(
                  key: ValueKey('custom-plan-${plan.id}'),
                  selected: plan.id == _selected,
                  leading: const Icon(Icons.calendar_month_outlined),
                  title: Text(
                    plan.name,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    store.activePlanId == plan.id
                        ? 'Active Plan · local set tracking'
                        : '7-day plan',
                    style: TextStyle(
                      color: store.activePlanId == plan.id
                          ? theme.colorScheme.primary
                          : theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  onTap: () => _openPlan(plan),
                  trailing: PopupMenuButton<String>(
                    enabled: !store.busy,
                    onSelected: (action) {
                      if (action == 'active') {
                        store.usePlan(plan.id);
                      } else if (action == 'edit') {
                        _edit(plan);
                      } else {
                        _delete(plan);
                      }
                    },
                    itemBuilder: (_) => [
                      if (store.activePlanId != plan.id)
                        const PopupMenuItem(
                          value: 'active',
                          child: Text('Use as My Plan'),
                        ),
                      const PopupMenuItem(value: 'edit', child: Text('Edit')),
                      PopupMenuItem(value: 'delete', child: Text('Delete')),
                    ],
                  ),
                ),
              ),
            ),
        ];
        final details = <Widget>[
          if (selected != null)
            WorkoutGlassCard(
              key: ValueKey('custom-plan-detail-${selected.id}'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    selected.name,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    store.activePlanId == selected.id
                        ? 'Active Plan · local set tracking'
                        : 'Weekly schedule · preview',
                    style: TextStyle(
                      color: store.activePlanId == selected.id
                          ? theme.colorScheme.primary
                          : theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 12),
                  PlanWeekdaySelector(
                    keyPrefix: 'custom-preview-day',
                    compactSpacing: widget.detailPlanId != null,
                    selected: _day,
                    onSelected: (i) => setState(() => _day = i),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    selected.days[_day].rest
                        ? 'Rest Day'
                        : '${customWorkoutDays[_day]} exercises',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (theme.platform == TargetPlatform.iOS &&
                      !selected.days[_day].rest)
                    WorkoutExerciseList(
                      key: ValueKey((
                        'custom-plan-exercises',
                        selected.id,
                        _day,
                      )),
                      prescriptionChips: true,
                      plan: WorkoutPlan.custom(
                        user: widget.user,
                        name: selected.name,
                        exercises: selected.days[_day].exercises
                            .map((row) => row.exercise)
                            .toList(),
                        planId: selected.id,
                        weekday: _day + 1,
                        exerciseIds: selected.days[_day].exercises
                            .map((row) => row.id)
                            .toList(),
                      ),
                    ),
                  if (theme.platform != TargetPlatform.iOS)
                    for (final row in selected.days[_day].exercises)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          row.exercise.name,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 8),
                            WorkoutMetricChips(exercise: row.exercise),
                            const SizedBox(height: 8),
                            Text(row.exercise.description),
                          ],
                        ),
                      ),
                  const SizedBox(height: 12),
                  if (store.activePlanId != selected.id) ...[
                    FilledButton(
                      key: const ValueKey('activate-custom-workout'),
                      onPressed: store.ready && !store.busy
                          ? () => store.usePlan(selected.id)
                          : null,
                      child: const Text('Use as My Plan'),
                    ),
                    const SizedBox(height: 8),
                  ],
                  OutlinedButton.icon(
                    key: const ValueKey('edit-custom-workout'),
                    onPressed: store.busy ? null : () => _edit(selected),
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Edit Plan'),
                  ),
                  if (widget.detailPlanId != null) ...[
                    const SizedBox(height: 8),
                    TextButton.icon(
                      key: const ValueKey('delete-custom-workout-detail'),
                      onPressed: store.busy
                          ? null
                          : () async {
                              await _delete(selected);
                              if (context.mounted &&
                                  !store.plans.any(
                                    (p) => p.id == selected.id,
                                  )) {
                                Navigator.pop(context);
                              }
                            },
                      icon: const Icon(Icons.delete_outline),
                      label: const Text('Delete Plan'),
                    ),
                  ],
                ],
              ),
            )
          else if (store.ready)
            const WorkoutGlassCard(
              child: Text(
                'Select a saved plan to preview its weekly schedule.',
              ),
            ),
        ];
        return LayoutBuilder(
          builder: (context, constraints) {
            final wide =
                DuoLayout.hasExpandedLandscape(context) &&
                DuoLayout.fitsColumns(
                  context,
                  constraints.maxWidth - 40,
                  firstMin: 280,
                  secondMin: 320,
                );
            Widget scroll(String key, List<Widget> children) => ListView(
              key: PageStorageKey(key),
              primary: false,
              padding: EdgeInsets.fromLTRB(
                wide ? 0 : 20,
                20,
                wide ? 0 : 20,
                24 + MediaQuery.paddingOf(context).bottom,
              ),
              children: children,
            );
            if (widget.detailPlanId != null) {
              return scroll(
                'custom-workout-detail',
                selected == null
                    ? [const Text('This plan is no longer available.')]
                    : details,
              );
            }
            if (!wide) return scroll('custom-workouts-compact', controls);
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: DuoColumns(
                firstMin: 280,
                secondMin: 320,
                firstFraction: .4,
                fillHeight: true,
                first: scroll('custom-workouts-list', controls),
                second: scroll('custom-workouts-detail', details),
              ),
            );
          },
        );
      },
    );
  }
}

class CustomWorkoutPlanEditor extends StatefulWidget {
  final LocalWorkoutPlans store;
  final UserProfile user;
  final CustomWorkoutPlan? plan;
  final bool embedded;
  final ValueChanged<String>? onSaved;
  final VoidCallback? onCancel;
  final VoidCallback? onDialogClosed;
  const CustomWorkoutPlanEditor({
    super.key,
    required this.store,
    required this.user,
    this.plan,
    this.embedded = false,
    this.onSaved,
    this.onCancel,
    this.onDialogClosed,
  });
  @override
  State<CustomWorkoutPlanEditor> createState() =>
      CustomWorkoutPlanEditorState();
}

class CustomWorkoutPlanEditorState extends State<CustomWorkoutPlanEditor> {
  late final _original = widget.plan ?? CustomWorkoutPlan.empty();
  late final _name = TextEditingController(text: _original.name);
  late final _days = [..._original.days];
  final _form = GlobalKey<FormState>();
  int _day = 0;
  bool _dirty = false;
  bool _saved = false;
  bool _saving = false;
  String? _error;
  Set<String>? _expandedRows;
  Set<String> get _expandedExerciseIds => _expandedRows ??= <String>{};
  bool get _duoDayTitleUI => DigiGymFeatures.currentWorkflows(context);
  bool get _duoExerciseUI => DigiGymFeatures.currentWorkflows(context);

  int _openDialogs = 0;
  bool get hasOpenDialog => _openDialogs > 0;

  Future<T?> _showEditorDialog<T>({required WidgetBuilder builder}) async {
    _openDialogs++;
    try {
      return await showDialog<T>(context: context, builder: builder);
    } finally {
      _openDialogs--;
      if (mounted) widget.onDialogClosed?.call();
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    // The name field can be outside the lazy viewport when Save is reached.
    // Validate its controller as well as mounted FormFields.
    if (DigiGymFeatures.currentWorkflows(context) &&
        _name.text.trim().isEmpty) {
      setState(() => _error = 'Enter a plan name.');
      return;
    }
    if (!_form.currentState!.validate()) return;
    if (_days.any((d) => !d.rest && d.exercises.isEmpty)) {
      setState(() => _error = 'Add an exercise or mark the day as Rest Day.');
      return;
    }
    setState(() => _saving = true);
    final ok = await widget.store.save(
      CustomWorkoutPlan(id: _original.id, name: _name.text.trim(), days: _days),
    );
    if (!mounted) return;
    if (ok) {
      setState(() {
        _saved = true;
        _dirty = false;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (widget.onSaved != null) {
          widget.onSaved!(_original.id);
        } else {
          Navigator.pop(context, _original.id);
        }
      });
    } else {
      setState(() {
        _saving = false;
        _error = widget.store.error ?? 'Could not save. Please retry.';
      });
    }
  }

  bool get hasUnsavedChanges => _dirty;
  Future<bool> confirmDiscard() async {
    if (_saving) return false;
    if (!_dirty) return true;
    final discard = await _showEditorDialog<bool>(
      builder: (context) => DigiGymDialog(
        title: 'Discard unsaved changes?',
        content: const Text('Your saved workout plan will be kept.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep Editing'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    if (discard == true && mounted) {
      setState(() => _dirty = false);
      return true;
    }
    return false;
  }

  Future<void> _cancel() async {
    if (!await confirmDiscard() || !mounted) return;
    if (widget.onCancel != null) {
      widget.onCancel!();
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.pop(context);
      });
    }
  }

  Future<void> _leave(bool didPop) async {
    if (!didPop) await _cancel();
  }

  Future<void> _exercise([CustomWorkoutExercise? existing]) async {
    final catalog = CustomWorkoutExercise.catalog(widget.user);
    if (catalog.isEmpty) return;
    var exercise = existing?.exercise ?? catalog.first;
    var catalogId =
        existing?.catalogId ?? CustomWorkoutExercise.catalogKey(exercise);
    final choices = {
      for (final e in catalog) CustomWorkoutExercise.catalogKey(e): e,
    };
    if (existing != null) {
      choices.putIfAbsent(catalogId, () => existing.exercise);
    }
    final sets = TextEditingController(text: '${exercise.setCount}');
    final amount = TextEditingController(
      text: '${exercise.secondsPerSet ?? exercise.repetitions}',
    );
    final form = GlobalKey<FormState>();
    final duo = _duoExerciseUI;
    final result = await _showEditorDialog<CustomWorkoutExercise>(
      builder: (context) => duo
          ? DuoCustomWorkoutExerciseDialog(
              choices: choices,
              initialExercise: exercise,
              initialCatalogId: catalogId,
              existingId: existing?.id,
              sets: sets,
              amount: amount,
              form: form,
              positive: _positive,
            )
          : StatefulBuilder(
              builder: (context, update) => DigiGymDialog(
                title: existing == null ? 'Add exercise' : 'Edit exercise',
                content: Form(
                  key: form,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      DropdownButtonFormField<String>(
                        key: const ValueKey('custom-exercise-choice'),
                        initialValue: catalogId,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Exercise',
                        ),
                        items: [
                          for (final e in choices.entries)
                            DropdownMenuItem(
                              value: e.key,
                              child: Text(e.value.name),
                            ),
                        ],
                        onChanged: (id) => update(() {
                          catalogId = id!;
                          exercise = choices[id]!;
                          sets.text = '${exercise.setCount}';
                          amount.text =
                              '${exercise.secondsPerSet ?? exercise.repetitions}';
                        }),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        key: const ValueKey('custom-exercise-sets'),
                        controller: sets,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Sets'),
                        validator: (v) => _positive(v, 20),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        key: const ValueKey('custom-exercise-amount'),
                        controller: amount,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: exercise.secondsPerSet != null
                              ? 'Seconds per set'
                              : exercise.eachSide
                              ? 'Repetitions per side'
                              : 'Repetitions',
                        ),
                        validator: (v) => _positive(
                          v,
                          exercise.secondsPerSet != null ? 3600 : 500,
                        ),
                      ),
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cancel'),
                  ),
                  FilledButton(
                    key: const ValueKey('confirm-custom-exercise'),
                    onPressed: () {
                      if (!form.currentState!.validate()) return;
                      final suffix = exercise.secondsPerSet != null
                          ? ' seconds'
                          : exercise.eachSide
                          ? ' each side'
                          : '';
                      Navigator.pop(
                        context,
                        CustomWorkoutExercise(
                          id: existing?.id ?? const Uuid().v4(),
                          catalogId: catalogId,
                          exercise: Exercise(
                            name: exercise.name,
                            description: exercise.description,
                            sets:
                                '${int.parse(sets.text)} x ${int.parse(amount.text)}$suffix',
                            restSeconds: exercise.restSeconds,
                          ),
                        ),
                      );
                    },
                    child: const Text('Done'),
                  ),
                ],
              ),
            ),
    );
    // Dialog transition finishes before disposing its text controllers.
    await Future<void>.delayed(const Duration(milliseconds: 300));
    sets.dispose();
    amount.dispose();
    if (result == null || !mounted) return;
    setState(() {
      final rows = [..._days[_day].exercises];
      final index = rows.indexWhere((e) => e.id == result.id);
      if (index < 0) {
        rows.add(result);
      } else {
        rows[index] = result;
      }
      _days[_day] = CustomWorkoutDay(
        rest: false,
        workoutTitle: _days[_day].workoutTitle,
        exercises: rows,
      );
      _dirty = true;
    });
  }

  String? _positive(String? raw, int max) {
    final n = int.tryParse(raw?.trim() ?? '');
    return n == null || n < 1 || n > max
        ? 'Enter a whole number from 1 to $max.'
        : null;
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Widget _duoDraftExercise(BuildContext context, CustomWorkoutExercise row) {
    final theme = Theme.of(context);
    final expanded = _expandedExerciseIds.contains(row.id);
    final green = DigiGymActionColors.of(context);
    return WorkoutGlassCard(
      key: ValueKey('custom-exercise-row-${row.id}'),
      margin: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: _saving ? null : () => _exercise(row),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Text(
                      row.exercise.name,
                      key: ValueKey('custom-exercise-title-${row.id}'),
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontFamily: DigiGymDashboardTheme.textFont,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
              IconButton(
                key: ValueKey('custom-exercise-expand-${row.id}'),
                tooltip:
                    '${expanded ? 'Collapse' : 'Expand'} ${row.exercise.name}',
                onPressed: () => setState(
                  () => expanded
                      ? _expandedExerciseIds.remove(row.id)
                      : _expandedExerciseIds.add(row.id),
                ),
                icon: Icon(
                  expanded ? Icons.expand_less : Icons.expand_more,
                  color: expanded ? green : theme.colorScheme.onSurfaceVariant,
                ),
              ),
              IconButton(
                tooltip: 'Remove ${row.exercise.name}',
                color: green,
                onPressed: _saving
                    ? null
                    : () => setState(() {
                        final rows = _days[_day].exercises
                            .where((e) => e.id != row.id)
                            .toList();
                        _days[_day] = CustomWorkoutDay(
                          rest: rows.isEmpty,
                          workoutTitle: _days[_day].workoutTitle,
                          exercises: rows,
                        );
                        _expandedExerciseIds.remove(row.id);
                        _dirty = true;
                      }),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          WorkoutMetricChips(exercise: row.exercise),
          if (expanded)
            Padding(
              key: ValueKey('custom-exercise-instructions-${row.id}'),
              padding: const EdgeInsets.only(top: 12, bottom: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('How to perform', style: theme.textTheme.labelLarge),
                  const SizedBox(height: 8),
                  Text(row.exercise.description),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _formBody(BuildContext context, {Widget? heading}) => Form(
    key: _form,
    child: heading == null
        ? ListView(
            key: const PageStorageKey('custom-workout-editor'),
            padding: _formPadding(context),
            children: _formFields(context),
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              heading,
              Padding(
                padding: _formPadding(context),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: _formFields(context),
                ),
              ),
            ],
          ),
  );

  EdgeInsets _formPadding(BuildContext context) => EdgeInsets.fromLTRB(
    widget.embedded && widget.plan == null ? 0 : 20,
    12,
    widget.embedded && widget.plan == null ? 0 : 20,
    24 + MediaQuery.paddingOf(context).bottom,
  );

  List<Widget> _formFields(BuildContext context) => [
    TextFormField(
      key: const ValueKey('custom-workout-name'),
      controller: _name,
      maxLength: 100,
      decoration: const InputDecoration(labelText: 'Plan name'),
      onChanged: (_) => setState(() => _dirty = true),
      validator: (v) =>
          v == null || v.trim().isEmpty ? 'Enter a plan name.' : null,
    ),
    const SizedBox(height: 12),
    const Text('Plan your week.'),
    const SizedBox(height: 12),
    PlanWeekdaySelector(
      keyPrefix: 'custom-day',
      keyStart: 0,
      selected: _day,
      compactSpacing: widget.embedded && widget.plan == null,
      onSelected: (i) => setState(() => _day = i),
    ),
    const SizedBox(height: 12),
    SwitchListTile(
      key: const ValueKey('custom-rest-day'),
      contentPadding: EdgeInsets.zero,
      title: const Text('Rest Day'),
      subtitle: Text(
        _days[_day].rest
            ? 'No exercises assigned.'
            : 'Choose exercises for this day.',
      ),
      value: _days[_day].rest,
      onChanged: _saving
          ? null
          : (value) async {
              if (value && _days[_day].exercises.isNotEmpty) {
                final yes = await _showEditorDialog<bool>(
                  builder: (context) => DigiGymDialog(
                    title: 'Make this a rest day?',
                    content: const Text(
                      'Remove this day’s assigned exercises?',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: const Text('Cancel'),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.pop(context, true),
                        child: const Text('Rest Day'),
                      ),
                    ],
                  ),
                );
                if (yes != true || !mounted) return;
              }
              setState(() {
                _days[_day] = CustomWorkoutDay(
                  rest: value,
                  workoutTitle: _days[_day].workoutTitle,
                );
                _dirty = true;
              });
            },
    ),
    if (_duoDayTitleUI && !_days[_day].rest) ...[
      const SizedBox(height: 8),
      TextFormField(
        key: ValueKey(('custom-workout-title', _day)),
        initialValue: _days[_day].workoutTitle ?? '',
        maxLength: 120,
        enabled: !_saving,
        decoration: const InputDecoration(
          labelText: 'Workout title (optional)',
          counterText: '',
        ),
        onChanged: (value) => setState(() {
          final day = _days[_day];
          _days[_day] = CustomWorkoutDay(
            rest: day.rest,
            workoutTitle: value,
            exercises: day.exercises,
          );
          _dirty = true;
        }),
      ),
      const SizedBox(height: 12),
    ],
    for (final row in _days[_day].exercises)
      if (_duoExerciseUI)
        _duoDraftExercise(context, row)
      else
        WorkoutGlassCard(
          margin: const EdgeInsets.only(bottom: 10),
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(row.exercise.name),
            subtitle: WorkoutMetricChips(exercise: row.exercise),
            onTap: _saving ? null : () => _exercise(row),
            trailing: IconButton(
              tooltip: 'Remove ${row.exercise.name}',
              color:
                  Theme.of(context).platform == TargetPlatform.iOS &&
                      DuoLayout.poseOf(context) != null
                  ? DigiGymActionColors.of(context)
                  : null,
              onPressed: _saving
                  ? null
                  : () => setState(() {
                      final rows = _days[_day].exercises
                          .where((e) => e.id != row.id)
                          .toList();
                      _days[_day] = CustomWorkoutDay(
                        rest: rows.isEmpty,
                        workoutTitle: _days[_day].workoutTitle,
                        exercises: rows,
                      );
                      _dirty = true;
                    }),
              icon: const Icon(Icons.close),
            ),
          ),
        ),
    OutlinedButton.icon(
      key: const ValueKey('add-custom-exercise'),
      onPressed: _saving ? null : () => _exercise(),
      icon: const Icon(Icons.add),
      label: const Text('Add Exercise'),
    ),
    if (_error != null)
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Text(_error!, key: const ValueKey('custom-save-error')),
      ),
    const SizedBox(height: 16),
    FilledButton(
      key: const ValueKey('save-custom-workout'),
      onPressed: _saving ? null : _save,
      child: Text(_saving ? 'Saving…' : 'Save Plan'),
    ),
    TextButton(
      key: const ValueKey('cancel-custom-workout'),
      onPressed: _saving ? null : _cancel,
      child: const Text('Cancel'),
    ),
  ];

  @override
  Widget build(BuildContext context) => Theme(
    data: DigiGymWorkoutTheme.apply(
      DigiGymDashboardTheme.content(
        DigiGymDashboardTheme.resolve(Theme.of(context)),
      ),
    ),
    child: Builder(
      builder: (context) {
        if (widget.embedded) {
          // The surrounding right-column ListView owns the whole card, just
          // like preview mode. The heading and form have no inner viewport.
          return _formBody(
            context,
            heading: Row(
              children: [
                Expanded(
                  child: Text(
                    widget.plan == null
                        ? 'Create Workout Plan'
                        : 'Edit Workout Plan',
                    style: Theme.of(context).textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
                IconButton(
                  tooltip: 'Cancel editing',
                  onPressed: _saving ? null : _cancel,
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          );
        }
        return PopScope(
          canPop: (_saved || !_dirty) && !_saving,
          onPopInvokedWithResult: (didPop, result) => _leave(didPop),
          child: DuoSafeRoute(
            child: DigiGymAtmosphericBackground(
              child: Scaffold(
                backgroundColor: Colors.transparent,
                appBar: workoutAppBar(
                  context,
                  title: widget.plan == null
                      ? 'Create Workout Plan'
                      : 'Edit Workout Plan',
                  showBack: true,
                ),
                body: SafeArea(
                  top: false,
                  bottom: false,
                  child: _formBody(context),
                ),
              ),
            ),
          ),
        );
      },
    ),
  );
}

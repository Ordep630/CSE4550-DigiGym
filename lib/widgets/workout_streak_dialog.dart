import 'package:digigym_backend_client/digigym_backend_client.dart'
    show CompletedWorkout;
import 'package:flutter/foundation.dart' show ValueListenable, kIsWeb;
import 'package:flutter/material.dart';

import '../models/workout_record_details.dart';
import '../models/workout_streak_activity.dart';
import '../services/workout_scheduling.dart';
import '../theme/digigym_dashboard_theme.dart';
import '../theme/digigym_workout_theme.dart';
import 'dashboard_glass_card.dart';
import 'duo_popup_surface.dart';
import 'duo_layout.dart';
import 'weekly_workout_schedule.dart';

/// The streak endpoint supplies the count; confirmed history supplies the dates.
class WorkoutStreakDialog extends StatefulWidget {
  final ValueListenable<Future<int>?> streak;
  final ValueListenable<List<CompletedWorkout>>? history;
  final bool Function() isCurrentAccount;
  final DateTime Function() clock;
  final VoidCallback retryStreak;
  final Future<void> Function() loadHistory;
  final String? accountId;
  final Listenable? scheduleChanges;
  final bool Function()? neutralToday;
  final AssignedWorkoutDay? Function()? todayAssignment;
  final bool refinedAndroid;

  const WorkoutStreakDialog({
    super.key,
    required this.streak,
    required this.history,
    required this.isCurrentAccount,
    required this.clock,
    required this.retryStreak,
    required this.loadHistory,
    this.accountId,
    this.scheduleChanges,
    this.neutralToday,
    this.todayAssignment,
    this.refinedAndroid = false,
  });

  @override
  State<WorkoutStreakDialog> createState() => _WorkoutStreakDialogState();
}

class _WorkoutStreakDialogState extends State<WorkoutStreakDialog> {
  late Future<void>? _historyLoad;

  @override
  void initState() {
    super.initState();
    _historyLoad = widget.isCurrentAccount() ? widget.loadHistory() : null;
  }

  void _close({bool viewHistory = false}) {
    if (ModalRoute.of(context)?.isCurrent ?? false) {
      Navigator.pop(context, viewHistory);
    }
  }

  Widget _retry(String label, VoidCallback onPressed) => TextButton(
    onPressed: onPressed,
    style: TextButton.styleFrom(
      foregroundColor: Theme.of(context).colorScheme.onSurface,
      minimumSize: const Size(48, 48),
    ),
    child: Text(label),
  );

  Widget _currentStreak(
    Future<int> request, {
    bool compact = false,
    bool native = false,
  }) => FutureBuilder<int>(
    future: request,
    builder: (context, snapshot) {
      if (!widget.isCurrentAccount()) return const SizedBox.shrink();
      final theme = Theme.of(context);
      final loading = snapshot.connectionState != ConnectionState.done;
      final days = loading ? null : snapshot.data;
      return Column(
        children: [
          if (days != null) ...[
            if (native) ...[
              const _StreakFlame(size: 96),
              const SizedBox(height: 12),
              Text(
                '$days',
                key: const ValueKey('streak-count'),
                style: theme.textTheme.displayLarge?.copyWith(
                  fontSize: 80,
                  height: 1,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                days == 1 ? 'Day Streak' : 'Days Streak',
                style: theme.textTheme.titleLarge?.copyWith(fontSize: 22),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              const Text(
                'Keep building your workout consistency!',
                textAlign: TextAlign.center,
              ),
            ] else if (widget.refinedAndroid) ...[
              _StreakFlame(size: compact ? 48 : 64),
              const SizedBox(height: 4),
              Text(
                '$days',
                key: const ValueKey('streak-count'),
                style: theme.textTheme.displayLarge?.copyWith(
                  fontSize: compact ? 46 : 52,
                  height: 1,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 3),
              Text('Day streak', style: theme.textTheme.bodySmall),
              const SizedBox(height: 8),
              const Text(
                'Keep building your workout consistency!',
                textAlign: TextAlign.center,
              ),
            ] else
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const _StreakFlame(size: 60),
                  const SizedBox(width: 14),
                  Flexible(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '$days',
                          key: const ValueKey('streak-count'),
                          style: theme.textTheme.displayLarge?.copyWith(
                            fontSize: 52,
                            height: 1,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text('Day streak', style: theme.textTheme.bodySmall),
                      ],
                    ),
                  ),
                ],
              ),
          ] else
            Semantics(
              liveRegion: true,
              child: Text(
                loading
                    ? 'Loading current streak…'
                    : 'Current streak unavailable',
                textAlign: TextAlign.center,
              ),
            ),
          if (!loading && days == null)
            _retry('Retry streak', widget.retryStreak),
        ],
      );
    },
  );

  Widget _recentActivity({bool compact = false}) => FutureBuilder<void>(
    future: _historyLoad,
    builder: (context, snapshot) {
      if (!widget.isCurrentAccount()) return const SizedBox.shrink();
      if (snapshot.connectionState != ConnectionState.done) {
        return Semantics(
          liveRegion: true,
          child: const Text('Loading workout activity…'),
        );
      }
      if (snapshot.hasError) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              liveRegion: true,
              child: const Text('Recent workout activity is unavailable.'),
            ),
            _retry('Retry activity', () {
              if (widget.isCurrentAccount()) {
                final request = widget.loadHistory();
                setState(() {
                  _historyLoad = request;
                });
              }
            }),
          ],
        );
      }
      return ValueListenableBuilder<List<CompletedWorkout>>(
        valueListenable: widget.history!,
        builder: (context, rows, _) {
          if (!widget.isCurrentAccount()) return const SizedBox.shrink();
          return ListenableBuilder(
            listenable: Listenable.merge([
              widget.streak,
              ?widget.scheduleChanges,
            ]),
            builder: (context, _) {
              if (!widget.isCurrentAccount()) return const SizedBox.shrink();
              final now = widget.clock();
              final today = workoutLocalDate(now);
              WorkoutStreakActivity state(DateTime day) =>
                  workoutStreakActivity(
                    rows: rows,
                    accountId: widget.accountId ?? '',
                    date: day,
                    today: now,
                    neutralToday: widget.neutralToday?.call() ?? false,
                  );
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (var daysAgo = 6; daysAgo >= 0; daysAgo--)
                        Expanded(
                          child: _ActivityDay(
                            date: DateTime(
                              today.year,
                              today.month,
                              today.day - daysAgo,
                            ),
                            compact: compact,
                            isToday: daysAgo == 0,
                            activity: state(
                              DateTime(
                                today.year,
                                today.month,
                                today.day - daysAgo,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '✓ Completion · ○ Activity only · — Unknown',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Saved activity and streak credit can differ.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 10),
                  _ActivityStatus(
                    activity: state(today),
                    compact: compact,
                    restoredCard: widget.refinedAndroid,
                    recovery:
                        widget.todayAssignment?.call()?.plan?.isRecovery ==
                        true,
                  ),
                ],
              );
            },
          );
        },
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final theme = DigiGymDashboardTheme.content(
      DigiGymDashboardTheme.resolve(Theme.of(context)),
    );
    final dialogTheme = DigiGymWorkoutTheme.confirmation(theme);
    final surfaces = DigiGymSurfaces.of(context);
    final accent = surfaces.streakAccent;
    final native =
        !kIsWeb &&
        theme.platform == TargetPlatform.iOS &&
        DuoLayout.poseOf(context) != null &&
        DuoLayout.regionsOf(context) != null;
    final adaptive =
        widget.refinedAndroid && theme.platform == TargetPlatform.iOS;
    Widget historyHeading() => Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text('Your Last 7 Days', style: theme.textTheme.titleMedium),
          ),
        ),
        IconButton(
          key: const ValueKey('streak-view-history'),
          tooltip: 'View Workout History',
          onPressed: () => _close(viewHistory: true),
          style: IconButton.styleFrom(
            foregroundColor: accent,
            minimumSize: const Size(48, 48),
            side: BorderSide.none,
            backgroundColor: Colors.transparent,
          ),
          icon: const Icon(Icons.history_rounded),
        ),
      ],
    );
    return Theme(
      data: dialogTheme,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide =
              !native &&
              adaptive &&
              DuoLayout.poseOf(context) == DuoPose.expandedLandscape &&
              constraints.maxWidth >= 680 &&
              MediaQuery.textScalerOf(context).scale(14) <= 18.2;
          return Dialog(
            backgroundColor: Colors.transparent,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 20,
              vertical: 12,
            ),
            constraints: BoxConstraints(
              maxWidth: wide ? 720 : 440,
              maxHeight: native || adaptive
                  ? constraints.maxHeight - 24
                  : constraints.maxHeight * .75,
            ),
            child: DuoPopupSurface(
              referenceTheme: theme,
              surface: DashboardGlassCard(
                padding: EdgeInsets.all(
                  native
                      ? 20
                      : adaptive
                      ? 14
                      : 20,
                ),
                backdropSigma: DigiGymWorkoutTheme.confirmationBackdropSigma,
                lightingOpacity:
                    DigiGymWorkoutTheme.confirmationLightingOpacity,
                child: SingleChildScrollView(
                  key: const ValueKey('workout-streak-scroll'),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Semantics(
                              header: true,
                              child: Text(
                                'Workout Streak',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          SizedBox.square(
                            dimension: 48,
                            child: IconButton(
                              tooltip: 'Close',
                              color: theme.colorScheme.onSurfaceVariant,
                              onPressed: _close,
                              icon: const Icon(Icons.close_rounded),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ValueListenableBuilder<Future<int>?>(
                        valueListenable: widget.streak,
                        builder: (context, request, _) {
                          if (request == null || !widget.isCurrentAccount()) {
                            return const Padding(
                              padding: EdgeInsets.only(bottom: 8),
                              child: Text(
                                'Sign in to view your workout streak and recent activity.',
                              ),
                            );
                          }
                          if (native) {
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _currentStreak(request, native: true),
                                const SizedBox(height: 24),
                                OutlinedButton.icon(
                                  key: const ValueKey('streak-view-history'),
                                  onPressed: () => _close(viewHistory: true),
                                  style: OutlinedButton.styleFrom(
                                    side: BorderSide(color: accent),
                                    backgroundColor: accent.withValues(
                                      alpha: .10,
                                    ),
                                    foregroundColor:
                                        theme.colorScheme.onSurface,
                                    minimumSize: const Size(48, 52),
                                    padding: const EdgeInsets.all(12),
                                  ),
                                  icon: Icon(
                                    Icons.history_rounded,
                                    color: accent,
                                  ),
                                  label: const Text(
                                    'View Workout History',
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                              ],
                            );
                          }
                          if (wide) {
                            return Row(
                              key: const ValueKey('streak-wide-content'),
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  flex: 2,
                                  child: _currentStreak(request),
                                ),
                                const SizedBox(width: 16),
                                Container(
                                  width: 1,
                                  height: 220,
                                  color: theme.colorScheme.outlineVariant,
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  flex: 3,
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      historyHeading(),
                                      const SizedBox(height: 4),
                                      _recentActivity(compact: true),
                                    ],
                                  ),
                                ),
                              ],
                            );
                          }
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _currentStreak(request, compact: adaptive),
                              SizedBox(height: adaptive ? 8 : 14),
                              const Divider(height: 1),
                              SizedBox(height: adaptive ? 4 : 12),
                              if (widget.refinedAndroid)
                                historyHeading()
                              else
                                Semantics(
                                  header: true,
                                  child: Text(
                                    'Your Last 7 Days',
                                    style: theme.textTheme.titleMedium,
                                  ),
                                ),
                              SizedBox(height: adaptive ? 4 : 12),
                              _recentActivity(compact: adaptive),
                              if (!widget.refinedAndroid) ...[
                                const SizedBox(height: 12),
                                OutlinedButton.icon(
                                  key: const ValueKey('streak-view-history'),
                                  onPressed: () => _close(viewHistory: true),
                                  style: OutlinedButton.styleFrom(
                                    side: surfaces.streak.border?.top,
                                    backgroundColor: accent.withValues(
                                      alpha: .10,
                                    ),
                                    foregroundColor:
                                        theme.colorScheme.onSurface,
                                    minimumSize: const Size(48, 52),
                                    padding: const EdgeInsets.all(12),
                                  ),
                                  icon: Icon(
                                    Icons.history_rounded,
                                    color: accent,
                                  ),
                                  label: const Text(
                                    'View Workout History',
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                              ],
                            ],
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _StreakFlame extends StatelessWidget {
  final double size;

  const _StreakFlame({required this.size});

  @override
  Widget build(BuildContext context) {
    final surfaces = DigiGymSurfaces.of(context);
    return Icon(
      Icons.local_fire_department_rounded,
      size: size,
      color: surfaces.streakAccent,
      shadows: surfaces.streak.boxShadow,
    );
  }
}

class _ActivityDay extends StatelessWidget {
  final DateTime date;
  final bool compact;
  final bool isToday;
  final WorkoutStreakActivity activity;

  const _ActivityDay({
    required this.date,
    this.compact = false,
    required this.isToday,
    required this.activity,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final surfaces = DigiGymSurfaces.of(context);
    final labels = MaterialLocalizations.of(context);
    final completed = activity == WorkoutStreakActivity.completion;
    final description = switch (activity) {
      WorkoutStreakActivity.completion =>
        'Saved workout completion; streak credit confirmed separately',
      WorkoutStreakActivity.activityOnly =>
        'Saved activity only; streak credit unconfirmed',
      WorkoutStreakActivity.noCredit =>
        'Saved record without confirmed completion credit',
      WorkoutStreakActivity.rest =>
        'Rest or non-recording recovery today; no additional streak credit',
      WorkoutStreakActivity.open => 'Today’s workout opportunity is still open',
      WorkoutStreakActivity.unknown =>
        'No confirmed activity; historical schedule unknown',
    };
    final accent = surfaces.streakAccent;
    final id = date.toIso8601String().split('T').first;
    return Semantics(
      label:
          '${labels.formatFullDate(date)}${isToday ? ', Today' : ''}, $description',
      excludeSemantics: true,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = compact
              ? 32.0
              : WeeklyWorkoutSchedule.dayBadgeSize(constraints.maxWidth);
          final badge = WeeklyWorkoutSchedule.dayBadgeDecoration(
            context,
            selected: completed,
            currentDayColor: accent,
          );
          return Column(
            children: [
              SizedBox(
                height: MediaQuery.textScalerOf(context).scale(13) * 1.2,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    labels.narrowWeekdays[date.weekday % 7],
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontSize: 13,
                      height: 1.2,
                      fontWeight: isToday ? FontWeight.w600 : null,
                      color: isToday
                          ? DigiGymDashboardTheme.primaryTextOf(context)
                          : colors.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox.square(
                dimension: size,
                child: DecoratedBox(
                  key: ValueKey('streak-badge-$id'),
                  decoration: completed
                      ? badge.copyWith(
                          color: accent.withValues(alpha: .12),
                          border: surfaces.streak.border,
                          boxShadow: surfaces.streak.boxShadow,
                        )
                      : badge,
                  child: Icon(
                    switch (activity) {
                      WorkoutStreakActivity.completion => Icons.check_rounded,
                      WorkoutStreakActivity.activityOnly =>
                        Icons.circle_outlined,
                      WorkoutStreakActivity.noCredit => Icons.block_outlined,
                      WorkoutStreakActivity.rest => Icons.bedtime_outlined,
                      WorkoutStreakActivity.open => Icons.more_horiz_rounded,
                      WorkoutStreakActivity.unknown => Icons.remove_rounded,
                    },
                    size: size * .5,
                    color: completed ? accent : colors.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ActivityStatus extends StatelessWidget {
  final WorkoutStreakActivity activity;
  final bool restoredCard;
  final bool compact;
  final bool recovery;

  const _ActivityStatus({
    required this.activity,
    this.restoredCard = false,
    this.compact = false,
    this.recovery = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (restoredCard) {
      final title = switch (activity) {
        WorkoutStreakActivity.completion => 'Workout recorded today!',
        WorkoutStreakActivity.activityOnly => 'Activity saved today',
        WorkoutStreakActivity.noCredit => 'No qualifying completion recorded',
        WorkoutStreakActivity.rest => recovery ? 'Recovery Day' : 'Rest Day',
        WorkoutStreakActivity.open ||
        WorkoutStreakActivity.unknown => 'No workout recorded today',
      };
      final message = switch (activity) {
        WorkoutStreakActivity.completion =>
          'Your consistency is building one day at a time.',
        WorkoutStreakActivity.activityOnly =>
          'Saved activity is separate from confirmed streak credit.',
        WorkoutStreakActivity.noCredit =>
          'This saved record does not confirm workout completion.',
        WorkoutStreakActivity.rest =>
          recovery
              ? 'Optional light movement; no completion or streak credit.'
              : 'Time to recover. No workout or streak credit is added.',
        WorkoutStreakActivity.open || WorkoutStreakActivity.unknown => 'A saved workout will appear here. Local checkmarks are not a saved workout.',
      };
      return DashboardGlassCard(
        key: const ValueKey('streak-today-status'),
        padding: EdgeInsets.all(compact ? 8 : 12),
        child: Row(
          children: [
            if (activity == WorkoutStreakActivity.completion)
              const _StreakFlame(size: 26)
            else
              Icon(
                activity == WorkoutStreakActivity.rest
                    ? Icons.bedtime_outlined
                    : Icons.event_outlined,
                size: 26,
                color: DigiGymSurfaces.of(context).streakAccent,
              ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    message,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }
    return Row(
      children: [
        Expanded(
          child: Text(
            switch (activity) {
              WorkoutStreakActivity.completion => 'Workout recorded today!',
              WorkoutStreakActivity.activityOnly =>
                'Activity saved today · completion credit unconfirmed',
              WorkoutStreakActivity.noCredit =>
                'Saved today · no confirmed completion credit',
              WorkoutStreakActivity.rest =>
                'Rest / recovery today · no additional streak credit',
              WorkoutStreakActivity.open ||
              WorkoutStreakActivity.unknown => 'No workout recorded today',
            },
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall,
          ),
        ),
      ],
    );
  }
}

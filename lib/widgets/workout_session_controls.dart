import 'package:flutter/material.dart';

import '../config/platform_features.dart';
import '../services/workout_session_controller.dart';
import '../theme/digigym_dashboard_theme.dart';
import 'digigym_dialog.dart';
import 'duo_layout.dart';
import 'workout_start_button.dart';

class WorkoutSessionControls extends StatelessWidget {
  final WorkoutSessionController session;
  final bool showTimingControls;

  const WorkoutSessionControls({
    super.key,
    required this.session,
    this.showTimingControls = true,
  });

  // Both side actions reserve the wider label so the primary stays centered.
  Widget _sideLabel(String label) => Stack(
    alignment: Alignment.center,
    children: [
      for (final reserved in const ['Resume', 'Discard'])
        if (reserved != label)
          Opacity(
            opacity: 0,
            child: Text(reserved, textAlign: TextAlign.center),
          ),
      Text(label, textAlign: TextAlign.center),
    ],
  );

  @override
  Widget build(BuildContext context) {
    // Keep detailed drafts intact without exposing them to legacy timer actions.
    if (session.isDetailed) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Your earlier detailed workout draft is retained on this device. '
            'The restored workout timer cannot edit or save that draft.',
          ),
          if (session.storageFailed)
            TextButton(
              onPressed: session.busy ? null : session.retryStorage,
              child: const Text('Retry local storage'),
            ),
          WorkoutDiscardButton(
            session: session,
            label: const Text('Discard draft'),
          ),
        ],
      );
    }
    final phase = session.phase;
    if (phase == null) return const SizedBox.shrink();
    final running = phase == WorkoutSessionPhase.running;
    final paused = phase == WorkoutSessionPhase.paused;
    final saved = phase == WorkoutSessionPhase.saved;
    final canFinish = running || paused;
    final hasTimerControls = showTimingControls && canFinish && session.timed;
    final outerActions =
        hasTimerControls &&
        (DuoLayout.isOuterDisplay(context) ||
            DigiGymFeatures.compactPresentation(context));
    final label = switch (phase) {
      WorkoutSessionPhase.running => 'Workout in progress',
      WorkoutSessionPhase.paused => 'Workout paused',
      WorkoutSessionPhase.saving => 'Saving workout…',
      WorkoutSessionPhase.unconfirmed => 'Workout save unconfirmed',
      WorkoutSessionPhase.saved => 'Workout saved',
    };
    final discard = WorkoutDiscardButton(
      session: session,
      label: hasTimerControls ? _sideLabel('Discard') : const Text('Discard'),
      padding: hasTimerControls
          ? const EdgeInsets.symmetric(horizontal: 12)
          : null,
    );
    const timerActionStyle = ButtonStyle(
      padding: WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 12)),
    );
    final actionStyle = outerActions
        ? timerActionStyle.copyWith(
            minimumSize: const WidgetStatePropertyAll(Size(0, 48)),
          )
        : timerActionStyle;
    final pause = OutlinedButton(
      key: const ValueKey('pause-resume-workout'),
      onPressed: session.busy
          ? null
          : running
          ? session.pause
          : session.resume,
      style: actionStyle,
      child: _sideLabel(running ? 'Pause' : 'Resume'),
    );
    final finish = FilledButton(
      key: const ValueKey('finish-workout'),
      onPressed: session.busy ? null : session.finish,
      style: hasTimerControls ? actionStyle : null,
      child: Text(
        'Finish and Save',
        textAlign: hasTimerControls ? TextAlign.center : null,
      ),
    );

    return Column(
      key: const ValueKey('workout-session-controls'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(liveRegion: true, child: Text(label)),
        if (phase == WorkoutSessionPhase.unconfirmed) ...[
          const SizedBox(height: 8),
          const Text(
            'Could not confirm the save. Check Workout History before discarding this session.',
          ),
        ],
        if (saved && session.streakPending && !session.busy) ...[
          const SizedBox(height: 8),
          const Text('Workout saved. The streak could not be updated.'),
        ],
        if (session.storageFailed) ...[
          const SizedBox(height: 8),
          const Text('Could not save the session on this device.'),
        ],
        const SizedBox(height: 8),
        if (outerActions)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(flex: 2, child: pause),
                    const SizedBox(width: 8),
                    Expanded(flex: 3, child: finish),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Align(alignment: Alignment.centerLeft, child: discard),
            ],
          )
        else if (hasTimerControls)
          Wrap(
            spacing: 8,
            alignment: WrapAlignment.spaceBetween,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [pause, finish, discard],
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              if (canFinish) finish,
              if (phase == WorkoutSessionPhase.unconfirmed)
                FilledButton(
                  key: const ValueKey('check-workout-save'),
                  onPressed: session.busy ? null : session.checkSave,
                  child: const Text('Check Save'),
                ),
              if (saved && session.streakPending)
                OutlinedButton(
                  key: const ValueKey('retry-workout-streak'),
                  onPressed: session.busy ? null : session.retryStreak,
                  child: const Text('Retry streak update'),
                ),
              if (saved)
                TextButton(
                  onPressed: session.canDiscard ? session.discard : null,
                  child: const Text('Dismiss'),
                )
              else if (phase != WorkoutSessionPhase.saving)
                discard,
            ],
          ),
      ],
    );
  }
}

/// Reuses the existing unsaved-workout confirmation from either control.
class WorkoutDiscardButton extends StatefulWidget {
  final WorkoutSessionController session;
  final Widget? label;
  final EdgeInsetsGeometry? padding;

  const WorkoutDiscardButton({
    super.key,
    required this.session,
    this.label,
    this.padding,
  });

  @override
  State<WorkoutDiscardButton> createState() => _WorkoutDiscardButtonState();
}

class _WorkoutDiscardButtonState extends State<WorkoutDiscardButton> {
  bool _confirming = false;

  Future<void> _discard() async {
    final session = widget.session;
    if (_confirming || !session.canDiscard) return;
    _confirming = true;
    try {
      final unconfirmed = session.phase == WorkoutSessionPhase.unconfirmed;
      final confirmed = await showDialog<bool>(
        context: Navigator.of(context, rootNavigator: true).context,
        builder: (dialogContext) {
          final theme = DigiGymDashboardTheme.resolve(Theme.of(dialogContext));
          final light = theme.brightness == Brightness.light;
          return DigiGymDialog.workoutConfirmation(
            title: 'Discard workout?',
            content: Text(
              unconfirmed
                  ? session.dataSource.isSessionLocal
                        ? 'This clears the demo session. Any saved completion remains in local History.'
                        : 'This clears the local session. If the save reached the server, the entry will still appear in History.'
                  : 'Your unsaved workout and its timer will be cleared.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Keep Workout'),
              ),
              FilledButton(
                key: const ValueKey('confirm-workout-discard'),
                style: FilledButton.styleFrom(
                  backgroundColor: light
                      ? theme.colorScheme.error
                      : DigiGymDarkColors.destructive,
                  foregroundColor: light
                      ? theme.colorScheme.onError
                      : DigiGymDarkColors.graphite,
                ),
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Discard'),
              ),
            ],
          );
        },
      );
      if (mounted && widget.session == session && confirmed == true) {
        await session.discard();
      }
    } finally {
      _confirming = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.brightness == Brightness.light
        ? theme.colorScheme.error
        : DigiGymDarkColors.destructive;
    final onPressed = widget.session.canDiscard ? _discard : null;
    if (widget.label case final label?) {
      return TextButton(
        key: const ValueKey('discard-workout'),
        onPressed: onPressed,
        style: TextButton.styleFrom(
          foregroundColor: color,
          padding: widget.padding,
        ),
        child: label,
      );
    }
    return WorkoutCircularAction(
      buttonKey: const ValueKey('stop-live-workout'),
      tooltip: 'Stop Workout',
      onPressed: onPressed,
      color: color,
      icon: Icons.stop_rounded,
    );
  }
}

import 'dart:async';

import 'package:flutter/material.dart';

import '../models/workout_plan.dart';
import '../models/workout_record_details.dart';
import '../services/workout_session_controller.dart';
import '../services/workout_start_preference.dart';
import 'digigym_dialog.dart';
import 'weekly_workout_schedule.dart';

class WorkoutStartButton extends StatefulWidget {
  static const diameter = 53.0;
  final WorkoutPlan plan;
  final WorkoutSessionController session;
  final WorkoutStartPreference? preference;
  final Future<bool> Function()? beforeStart;
  final bool Function()? canStartPlan;

  const WorkoutStartButton({
    super.key,
    required this.plan,
    required this.session,
    this.preference,
    this.beforeStart,
    this.canStartPlan,
  });

  @override
  State<WorkoutStartButton> createState() => _WorkoutStartButtonState();
}

class _WorkoutStartButtonState extends State<WorkoutStartButton> {
  bool _starting = false;

  Future<bool?> _confirmStart(WorkoutPlan plan) {
    var skip = false;
    var closed = false;
    void close(BuildContext dialogContext, bool? result) {
      if (closed) return;
      closed = true;
      Navigator.pop(dialogContext, result);
    }

    final duration = formatWorkoutTime(
      Duration(seconds: plan.estimatedSeconds),
    );
    return showDialog<bool>(
      // Let the dialog inherit the app's live appearance from the navigator.
      context: Navigator.of(context, rootNavigator: true).context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => DigiGymDialog.workoutConfirmation(
          title: 'Start Workout?',
          content: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                "You're about to begin ${plan.title}. Your workout timer will start when you confirm.",
              ),
              const SizedBox(height: 12),
              Text('Planned duration · $duration'),
              const SizedBox(height: 8),
              CheckboxListTile(
                key: const ValueKey('skip-workout-start-confirmation'),
                title: const Text("Don't ask me again"),
                value: skip,
                onChanged: (value) =>
                    setDialogState(() => skip = value ?? false),
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
              ),
            ],
          ),
          actions: [
            TextButton(
              key: const ValueKey('cancel-workout-start'),
              onPressed: () => close(dialogContext, null),
              child: const Text('Cancel'),
            ),
            FilledButton(
              key: const ValueKey('confirm-workout-start'),
              onPressed: () => close(dialogContext, skip),
              child: const Text('Start Workout'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _start() async {
    final session = widget.session;
    if (_starting || !session.canStart) return;
    setState(() => _starting = true);
    final plan = widget.plan;
    final preference =
        widget.preference ??
        WorkoutStartPreference(accountId: session.accountId);
    try {
      final shouldConfirm = await preference.confirmationEnabled();
      if (!mounted || widget.session != session || !session.canStart) return;
      final skip = shouldConfirm ? await _confirmStart(plan) : false;
      if (!mounted ||
          widget.session != session ||
          !session.canStart ||
          !(widget.canStartPlan?.call() ?? true) ||
          skip == null) {
        return;
      }

      final messenger = ScaffoldMessenger.maybeOf(context);
      final scroll = Scrollable.maybeOf(context);
      var freshChecklist = false;
      try {
        freshChecklist = await widget.beforeStart?.call() ?? false;
      } catch (_) {
        if (messenger != null && messenger.mounted) {
          messenger.showSnackBar(
            const SnackBar(
              content: Text(
                'Could not preserve the previous checklist. Retry Play.',
              ),
            ),
          );
        }
        return;
      }
      if (!mounted ||
          widget.session != session ||
          !session.canStart ||
          !(widget.canStartPlan?.call() ?? true)) {
        return;
      }
      session.start(plan);
      if (freshChecklist && messenger != null && messenger.mounted) {
        messenger.showSnackBar(
          const SnackBar(
            content: Text(
              'New checklist started. Earlier marks are kept on this device.',
            ),
          ),
        );
      }
      unawaited(
        scroll?.position.animateTo(
          0,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        ),
      );
      if (skip) {
        try {
          await preference.setConfirmationEnabled(false);
        } catch (_) {
          if (messenger != null && messenger.mounted) {
            messenger.showSnackBar(
              const SnackBar(
                content: Text(
                  'Could not save the workout preference. DigiGym will ask again next time.',
                ),
              ),
            );
          }
        }
      }
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  @override
  Widget build(BuildContext context) => WorkoutCircularAction(
    buttonKey: const ValueKey('start-live-workout'),
    tooltip: 'Start Workout',
    onPressed: _starting ? null : _start,
    color: Theme.of(context).colorScheme.primary,
    icon: Icons.play_arrow_rounded,
  );
}

class WorkoutCircularAction extends StatelessWidget {
  final Key buttonKey;
  final String tooltip;
  final VoidCallback? onPressed;
  final Color color;
  final IconData icon;

  const WorkoutCircularAction({
    super.key,
    required this.buttonKey,
    required this.tooltip,
    required this.onPressed,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: WorkoutStartButton.diameter,
    child: DecoratedBox(
      decoration: WeeklyWorkoutSchedule.dayBadgeDecoration(
        context,
        selected: true,
        currentDayColor: color,
      ),
      child: IconButton(
        key: buttonKey,
        tooltip: tooltip,
        onPressed: onPressed,
        style: IconButton.styleFrom(
          foregroundColor: color,
          shape: const CircleBorder(),
        ),
        icon: Icon(icon),
      ),
    ),
  );
}

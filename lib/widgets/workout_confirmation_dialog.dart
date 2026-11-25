import 'package:flutter/material.dart';

import 'digigym_dialog.dart';

/// Shared presentation for explicit workout completion and plan changes.
Future<bool> confirmWorkoutAction(
  BuildContext context, {
  required String title,
  required String description,
  required String action,
  required IconData icon,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => DigiGymDialog.workoutConfirmation(
        title: title,
        content: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 24),
            const SizedBox(width: 12),
            Expanded(child: Text(description)),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const ValueKey('confirm-workout-action'),
            onPressed: () => Navigator.pop(context, true),
            child: Text(action),
          ),
        ],
      ),
    ) ==
    true;

Future<bool> confirmWorkoutCompletion(BuildContext context) =>
    confirmWorkoutAction(
      context,
      title: 'Complete Workout?',
      description:
          "Mark all remaining sets complete and finish today's workout?",
      action: 'Complete Workout',
      icon: Icons.flag_outlined,
    );

Future<bool> confirmReopenWorkout(BuildContext context) => confirmWorkoutAction(
  context,
  title: 'Reopen Workout?',
  description: 'Return this local workout to in progress? Its saved completion will be kept in local reference records.',
  action: 'Reopen Workout',
  icon: Icons.replay_outlined,
);

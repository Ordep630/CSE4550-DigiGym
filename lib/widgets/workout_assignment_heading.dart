import 'package:flutter/material.dart';

/// A readable day/date with a secondary preview qualifier, without changing
/// the assignment or adding another heading to the recommended workout card.
class WorkoutAssignmentHeading extends StatelessWidget {
  final String label;
  final bool previewOnly;
  const WorkoutAssignmentHeading({
    super.key,
    required this.label,
    this.previewOnly = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: label),
          if (previewOnly)
            TextSpan(
              text: ' · Preview only',
              style: theme.textTheme.bodySmall?.copyWith(
                fontSize: 12,
                fontWeight: FontWeight.w400,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
        ],
      ),
      style: theme.textTheme.titleMedium?.copyWith(
        fontSize: 18,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}

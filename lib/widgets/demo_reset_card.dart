import 'package:flutter/material.dart';

import 'dashboard_glass_card.dart';
import 'profile_components.dart';

/// Rendered only when the dedicated demo root supplies a reset action.
class DemoResetCard extends StatelessWidget {
  final VoidCallback onReset;
  final bool compact;
  final bool resetting;

  const DemoResetCard({
    super.key,
    required this.onReset,
    this.compact = false,
    this.resetting = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DashboardGlassCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Semantics(
              header: true,
              child: Text(
                'DEMO CONTROLS',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  letterSpacing: 1.1,
                ),
              ),
            ),
          ),
          ProfileMenuRow(
            key: const ValueKey('reset-demo'),
            label: 'Reset Demo',
            icon: Icons.restart_alt_rounded,
            color: theme.colorScheme.error,
            compact: compact,
            loading: resetting,
            onTap: resetting ? null : onReset,
          ),
        ],
      ),
    );
  }
}

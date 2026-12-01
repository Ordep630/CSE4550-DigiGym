import 'package:flutter/material.dart';

import 'dashboard_glass_card.dart';
import 'dashboard_number.dart';
import 'soft_glow_icon.dart';

class StatCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final bool highlightValue;
  final bool embedded;
  final bool dotted;
  final Color? iconColor;
  final bool fitNumber;
  final bool iconGlowOnly;
  final Shadow? lightIconShadow;

  /// Opt in only for the three approved right-hand dashboard statistics.
  final bool statisticTypography;

  /// Retain compact numerical typography when embedding a former small card.
  final bool? compactNumber;
  final bool centerContent;
  final bool solidIcon;

  static const compactFontSize = 27.0 * 1.17;
  static const compactUnitFontSize = 27.0 * .53;
  static const iconGap = 10.0;
  static const iconSize = 32.0;

  const StatCard({
    super.key,
    required this.title,
    required this.value,
    required this.icon,
    this.highlightValue = false,
    this.embedded = false,
    this.dotted = true,
    this.iconColor,
    this.fitNumber = false,
    this.iconGlowOnly = false,
    this.lightIconShadow,
    this.statisticTypography = false,
    this.compactNumber,
    this.centerContent = false,
    this.solidIcon = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final compact = compactNumber ?? !embedded;
    final originalSize = !compact && dotted ? 29.0 : 27.0;
    final numberScale = !dotted ? 1.0 : (compact ? 1.17 : 1.15);
    final content = Row(
      mainAxisSize: centerContent ? MainAxisSize.min : MainAxisSize.max,
      children: [
        if (iconGlowOnly)
          SoftGlowIcon(
            icon: icon,
            solid: solidIcon,
            size: iconSize,
            color: iconColor ?? theme.colorScheme.primary,
            lightShadow: lightIconShadow,
          )
        else
          DashboardIconBadge(
            icon: icon,
            size: iconSize,
            color: iconColor,
            luminous: false,
          ),
        const SizedBox(width: iconGap),
        Flexible(
          fit: centerContent ? FlexFit.loose : FlexFit.tight,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DashboardNumber(
                value: value,
                statisticTypography: statisticTypography,
                dotted: dotted,
                fontSize: compact && dotted
                    ? compactFontSize
                    : originalSize * numberScale,
                // Larger glyphs use the existing line box and unit sizing.
                lineHeight: 1.2 / numberScale,
                unitFontSize: compact
                    ? compactUnitFontSize
                    : originalSize * .53,
                color: highlightValue ? theme.colorScheme.primary : null,
                fitToWidth: fitNumber,
                shrinkWrap: centerContent,
              ),
              const SizedBox(height: 3),
              Text(
                title,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontSize: 12,
                  height: 1.35,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
    return embedded
        ? Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: content,
          )
        : DashboardGlassCard(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: content,
          );
  }
}

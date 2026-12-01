import 'package:flutter/material.dart';

import '../config/platform_features.dart';
import '../theme/digigym_dashboard_theme.dart';

/// Shared Monday-first planning controls. Seven equal cells fit a normal
/// unfolded detail pane; narrow or enlarged-text views scroll horizontally.
class PlanWeekdaySelector extends StatelessWidget {
  final int selected;
  final ValueChanged<int> onSelected;
  final String keyPrefix;
  final int keyStart;
  final bool compactSpacing;
  final Color? accentColor;
  const PlanWeekdaySelector({
    super.key,
    required this.selected,
    required this.onSelected,
    required this.keyPrefix,
    this.keyStart = 1,
    this.compactSpacing = false,
    this.accentColor,
  });
  static const labels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final painter = TextPainter(
        text: TextSpan(
          text: 'Wed',
          style: Theme.of(context).textTheme.labelLarge,
        ),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
      )..layout();
      final textWidth = painter.width;
      painter.dispose();
      final gap = compactSpacing ? 2.0 : 4.0;
      final minimumCell = compactSpacing ? 38.0 : 44.0;
      final cellMinimum = textWidth + (compactSpacing ? 8 : 12);
      final minimum =
          (cellMinimum < minimumCell ? minimumCell : cellMinimum) * 7 + gap * 6;
      Widget row(double width) => SizedBox(
        width: width,
        child: Row(
          children: [
            for (var i = 0; i < 7; i++) ...[
              if (i > 0) SizedBox(width: gap),
              Expanded(
                child: ChoiceChip(
                  key: ValueKey('$keyPrefix-${i + keyStart}'),
                  label: Center(child: Text(labels[i])),
                  showCheckmark: false,
                  selected: selected == i,
                  backgroundColor:
                      (Theme.of(context).platform == TargetPlatform.iOS ||
                              DigiGymFeatures.androidPresentation(context)) &&
                          Theme.of(context).brightness == Brightness.dark
                      ? Color.lerp(
                          DigiGymDarkColors.charcoal,
                          DigiGymDarkColors.primaryText,
                          .08,
                        )
                      : null,
                  side:
                      (Theme.of(context).platform == TargetPlatform.iOS ||
                              DigiGymFeatures.androidPresentation(context)) &&
                          Theme.of(context).brightness == Brightness.dark
                      ? BorderSide(
                          color: selected == i
                              ? accentColor ?? DigiGymActionColors.of(context)
                              : DigiGymDarkColors.secondaryText.withValues(
                                  alpha: .55,
                                ),
                        )
                      : null,
                  onSelected: (_) => onSelected(i),
                  materialTapTargetSize: MaterialTapTargetSize.padded,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 2,
                    vertical: 6,
                  ),
                  labelPadding: EdgeInsets.zero,
                  labelStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w500,
                    color: selected == i
                        ? Theme.of(context).colorScheme.primary
                        : (Theme.of(context).platform == TargetPlatform.iOS ||
                                  DigiGymFeatures.androidPresentation(
                                    context,
                                  )) &&
                              Theme.of(context).brightness == Brightness.dark
                        ? DigiGymDarkColors.primaryText.withValues(alpha: .86)
                        : Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(9),
                  ),
                ),
              ),
            ],
          ],
        ),
      );
      return constraints.maxWidth >= minimum
          ? row(constraints.maxWidth)
          : SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: row(minimum),
            );
    },
  );
}

import 'package:flutter/material.dart';

import 'dashboard_glass_card.dart';
import 'segmented_progress_ring.dart';

class DashboardProgressCard extends StatelessWidget {
  final double progress;
  final String? caption;
  final double minimumHeight;
  final double ringDiameter;
  final bool showHeading;
  final TextStyle? headingStyle;
  final StrutStyle? headingStrutStyle;
  final Widget? footer;
  final Widget Function(Widget child)? progressAction;

  const DashboardProgressCard({
    super.key,
    this.progress = 0,
    this.caption,
    this.minimumHeight = 0,
    this.ringDiameter = 148,
    this.showHeading = true,
    this.headingStyle,
    this.headingStrutStyle,
    this.footer,
    this.progressAction,
  });

  @override
  Widget build(BuildContext context) {
    final upper = [
      if (showHeading) ...[
        Text(
          "Today's Progress",
          strutStyle: headingStrutStyle,
          style:
              headingStyle ??
              Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(fontSize: 15, fontWeight: FontWeight.w500),
        ),
        SizedBox(height: footer == null ? 8 : 12),
      ],
      Center(
        child: SegmentedProgressRing(
          progress: progress,
          caption: caption,
          diameter: ringDiameter,
        ),
      ),
    ];
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: minimumHeight),
      child: DashboardGlassCard(
        padding: footer == null
            ? const EdgeInsets.symmetric(horizontal: 12, vertical: 14)
            : const EdgeInsets.all(16),
        child: Column(
          mainAxisAlignment: footer == null
              ? MainAxisAlignment.start
              : MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (progressAction case final action?)
              action(
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: upper,
                ),
              )
            else
              ...upper,
            if (footer case final lower?)
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 12),
                  Divider(
                    height: 1,
                    color: Theme.of(context).colorScheme.outlineVariant,
                  ),
                  const SizedBox(height: 12),
                  lower,
                ],
              ),
          ],
        ),
      ),
    );
  }
}

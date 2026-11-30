import '../theme/groceries_theme.dart';
import '../theme/digigym_dashboard_theme.dart';

import 'package:flutter/material.dart';

import '../models/meal.dart';
import '../models/saved_grocery_list.dart';
import '../theme/digigym_screen_theme.dart';
import '../widgets/dashboard_glass_card.dart';
import '../widgets/digigym_atmospheric_background.dart';
import '../widgets/duo_layout.dart';
import '../widgets/workout_app_bar.dart';

/// A read-only view of the saved snapshot, independent of the active checklist.
class SavedGroceryListDetailScreen extends StatelessWidget {
  const SavedGroceryListDetailScreen({
    super.key,
    required this.list,
    this.embedded = false,
    this.actions,
  });
  final SavedGroceryList list;
  final bool embedded;
  final Widget? actions;

  @override
  Widget build(BuildContext context) => embedded
      ? _content(context)
      : DuoSafeRoute(
          child: Theme(
            data: GroceriesTheme.apply(
              context,
              DigiGymScreenTheme.route(context),
            ),
            child: DigiGymAtmosphericBackground(
              child: Builder(
                builder: (context) {
                  return Scaffold(
                    backgroundColor: Colors.transparent,
                    appBar: workoutAppBar(
                      context,
                      title: 'Saved List',
                      showBack: true,
                      backColor: GroceriesTheme.sageAccentOf(context),
                    ),
                    body: SafeArea(
                      top: false,
                      bottom:
                          !(Theme.of(context).platform == TargetPlatform.iOS &&
                              DuoLayout.isOuterDisplay(context)),
                      child: _content(context),
                    ),
                  );
                },
              ),
            ),
          ),
        );

  Widget _content(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      key: PageStorageKey(('saved-list-detail', list.id)),
      primary: embedded ? false : null,
      padding: EdgeInsets.fromLTRB(
        embedded ? 0 : 20,
        20,
        embedded ? 0 : 20,
        20 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        Row(
          key: const ValueKey('saved-list-detail-heading'),
          children: [
            Expanded(
              child: Text(
                list.name,
                key: const ValueKey('saved-list-detail-name'),
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (actions != null) ...[const SizedBox(width: 8), actions!],
          ],
        ),
        const SizedBox(height: 8),
        Text(
          '${list.entries.length} groceries',
          key: const ValueKey('saved-list-detail-count'),
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        for (final category in GroceryCategory.values)
          if (list.entries.any((item) => item.category == category)) ...[
            const SizedBox(height: 20),
            Text(
              category.label,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 10),
            DashboardGlassCard(
              key: ValueKey('saved-list-detail-category-${category.name}'),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Column(
                children: [
                  for (final (index, item)
                      in list.entries
                          .where((item) => item.category == category)
                          .indexed) ...[
                    if (index > 0)
                      Divider(
                        key: ValueKey('saved-list-detail-divider-${item.id}'),
                        height: 1,
                        thickness: 1,
                        color: theme.dividerColor.withValues(
                          alpha: theme.dividerColor.a * .6,
                        ),
                      ),
                    ListTile(
                      key: ValueKey('saved-list-detail-row-${item.id}'),
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      title: Text(
                        item.name,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: DigiGymDashboardTheme.primaryTextOf(context),
                        ),
                      ),
                      subtitle: Text(
                        item.quantityLabel.isEmpty
                            ? 'Quantity not set'
                            : item.quantityLabel,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
      ],
    );
  }
}

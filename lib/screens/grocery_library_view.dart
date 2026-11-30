import '../theme/groceries_theme.dart';

import 'package:flutter/material.dart';

import '../models/grocery_item.dart';
import '../models/meal.dart';
import '../services/grocery_list_controller.dart';
import '../theme/digigym_dashboard_theme.dart';
import '../widgets/dashboard_glass_card.dart';
import '../widgets/duo_layout.dart';
import '../widgets/grocery_dialog.dart';
import 'grocery_item_editor.dart';

class GroceryLibraryView extends StatelessWidget {
  const GroceryLibraryView({
    super.key,
    required this.controller,
    required this.onAdd,
    required this.category,
    required this.onCategory,
    this.embedded = false,
  });
  final GroceryListController controller;
  final VoidCallback onAdd;
  final GroceryCategory? category;
  final ValueChanged<GroceryCategory?> onCategory;
  final bool embedded;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = DigiGymSurfaces.of(context).accent;
    final foldedDuo =
        theme.platform == TargetPlatform.iOS &&
        DuoLayout.isOuterDisplay(context);
    final headerAdd =
        embedded &&
        theme.platform == TargetPlatform.iOS &&
        DuoLayout.hasExpandedLandscape(context);
    final compactHeader = (foldedDuo && !embedded) || headerAdd;
    final heading = Text(
      'My Groceries',
      style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600),
    );
    final items = controller.personalLibrary;
    final counts = <GroceryCategory, int>{};
    for (final item in items) {
      counts.update(item.category, (count) => count + 1, ifAbsent: () => 1);
    }
    final categories = GroceryCategory.values.where(counts.containsKey);
    final shown = items.where(
      (i) => category == null || i.category == category,
    );
    final header = Row(
      key: const ValueKey('personal-library-header'),
      children: [
        Expanded(
          child: headerAdd
              ? FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: heading,
                )
              : heading,
        ),
        if (compactHeader) ...[
          if (headerAdd) const SizedBox(width: 8),
          SizedBox.square(
            dimension: 48,
            child: Center(
              child: IconButton.filled(
                key: const ValueKey('personal-add-grocery'),
                tooltip: 'Add Grocery',
                iconSize: 22,
                style: IconButton.styleFrom(
                  backgroundColor:
                      GroceriesTheme.sageAccentOf(context) ??
                      DigiGymSurfaces.light.accent,
                  foregroundColor: GroceriesTheme.sageAccentOf(context) == null
                      ? Colors.white
                      : theme.colorScheme.onPrimary,
                  minimumSize: const Size(36, 36),
                  fixedSize: const Size(36, 36),
                  padding: const EdgeInsets.all(7),
                  tapTargetSize: MaterialTapTargetSize.padded,
                  visualDensity: VisualDensity.standard,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(11.7),
                  ),
                ),
                onPressed: onAdd,
                icon: const Icon(Icons.add_rounded),
              ),
            ),
          ),
          if (!embedded) const SizedBox(width: 8),
        ],
        if (!embedded)
          PopupMenuButton<String>(
            key: const ValueKey('personal-category-menu'),
            tooltip:
                'My Groceries category: ${category?.label ?? 'All Categories'}',
            icon: Icon(
              Icons.filter_list_rounded,
              color: category == null ? null : accent,
            ),
            onSelected: (v) => onCategory(
              v == 'all' ? null : GroceryCategory.values.byName(v),
            ),
            itemBuilder: (_) => [
              PopupMenuItem(
                key: const ValueKey('personal-category-all'),
                value: 'all',
                child: Text('All Categories (${items.length})'),
              ),
              for (final c in categories)
                PopupMenuItem(
                  key: ValueKey('personal-category-${c.name}'),
                  value: c.name,
                  child: Text('${c.label} (${counts[c]})'),
                ),
            ],
          ),
      ],
    );
    final groceryCards = <Widget>[
      if (items.isEmpty)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 20),
          child: Text('No saved groceries yet.'),
        ),
      if (items.isNotEmpty && shown.isEmpty)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 20),
          child: Text('No saved groceries in this category.'),
        ),
      for (final c in categories)
        if (category == null || category == c) ...[
          const SizedBox(height: 16),
          Text(
            c.label,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          DashboardGlassCard(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Column(
              children: [
                for (final (index, item)
                    in shown.where((i) => i.category == c).indexed) ...[
                  if (index > 0)
                    Divider(
                      key: ValueKey('personal-divider-${item.id}'),
                      height: 1,
                      thickness: 1,
                      color: theme.dividerColor.withValues(
                        alpha: theme.dividerColor.a * .6,
                      ),
                    ),
                  Row(
                    key: ValueKey('personal-row-${item.id}'),
                    children: [
                      Expanded(
                        child: ListTile(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          title: Text(
                            item.name,
                            semanticsLabel: 'Edit saved grocery ${item.name}',
                            style: theme.textTheme.bodyLarge?.copyWith(
                              color: DigiGymDashboardTheme.primaryTextOf(
                                context,
                              ),
                            ),
                          ),
                          subtitle: Text(
                            item.preferredAmount.label,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          onTap: () => showGroceryItemEditor(
                            context,
                            controller,
                            personal: item,
                          ),
                        ),
                      ),
                      _LibraryShoppingAction(
                        key: ValueKey('personal-shopping-action-${item.id}'),
                        controller: controller,
                        item: item,
                        accent: accent,
                      ),
                      IconButton(
                        tooltip: 'Remove saved ${item.name}',
                        icon: Icon(
                          Icons.close_rounded,
                          size: 20,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        onPressed: () async {
                          final yes = await showDialog<bool>(
                            context: context,
                            builder: (context) => GroceryDialog(
                              title: 'Remove saved grocery?',
                              content: Text(
                                'Remove ${item.name} from My Groceries? Your current shopping list and saved lists will stay unchanged.',
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () =>
                                      Navigator.pop(context, false),
                                  child: const Text('Cancel'),
                                ),
                                FilledButton(
                                  key: const ValueKey(
                                    'personal-confirm-delete',
                                  ),
                                  onPressed: () => Navigator.pop(context, true),
                                  child: const Text('Remove grocery'),
                                ),
                              ],
                            ),
                          );
                          if (yes == true) {
                            controller.removePersonal(item.id);
                            await controller.flush();
                          }
                        },
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
    ];
    if (compactHeader) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(
              embedded ? 0 : 20,
              20,
              embedded ? 0 : 20,
              0,
            ),
            child: Material(type: MaterialType.transparency, child: header),
          ),
          Expanded(
            child: ClipRect(
              child: Material(
                type: MaterialType.transparency,
                child: ListView(
                  key: const PageStorageKey('my-groceries-scroll'),
                  primary: false,
                  padding: EdgeInsets.fromLTRB(
                    embedded ? 0 : 20,
                    0,
                    embedded ? 0 : 20,
                    20 + MediaQuery.paddingOf(context).bottom,
                  ),
                  children: [
                    const SizedBox(height: 8),
                    Text(
                      'Tap + beside a grocery to add it to your Shopping List, or create your own above.',
                      key: const ValueKey('personal-library-instructions'),
                      textAlign: TextAlign.left,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    ...groceryCards,
                  ],
                ),
              ),
            ),
          ),
        ],
      );
    }
    return ListView(
      key: const PageStorageKey('my-groceries-scroll'),
      primary: false,
      padding: EdgeInsets.fromLTRB(
        embedded ? 0 : 20,
        20,
        embedded ? 0 : 20,
        20 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        header,
        const SizedBox(height: 8),
        const Text('Your groceries are saved here until you remove them.'),
        const SizedBox(height: 12),
        if (!embedded)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              key: const ValueKey('personal-add-grocery'),
              onPressed: onAdd,
              icon: const Icon(Icons.add),
              label: const Text('Add Grocery'),
            ),
          ),
        ...groceryCards,
      ],
    );
  }
}

class _LibraryShoppingAction extends StatefulWidget {
  const _LibraryShoppingAction({
    super.key,
    required this.controller,
    required this.item,
    required this.accent,
  });
  final GroceryListController controller;
  final GroceryLibraryItem item;
  final Color accent;

  @override
  State<_LibraryShoppingAction> createState() => _LibraryShoppingActionState();
}

class _LibraryShoppingActionState extends State<_LibraryShoppingAction> {
  bool _busy = false;

  Future<void> _changeMembership() async {
    final controller = widget.controller;
    if (_busy || !mounted || !controller.ready) return;
    setState(() => _busy = true);
    try {
      final current = controller.personalMember(widget.item);
      if (current == null) {
        controller.addPersonal(widget.item);
      } else {
        var answered = false;
        void finish(BuildContext dialogContext, bool remove) {
          if (answered) return;
          answered = true;
          Navigator.pop(dialogContext, remove);
        }

        final remove = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => GroceryDialog(
            title: 'Remove from Shopping List?',
            content: Text(
              'Remove ${widget.item.name} from Shopping List? It will remain saved in My Groceries.',
            ),
            actions: [
              TextButton(
                key: const ValueKey('personal-shopping-remove-cancel'),
                onPressed: () => finish(dialogContext, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                key: const ValueKey('personal-shopping-confirm-remove'),
                onPressed: () => finish(dialogContext, true),
                child: const Text('Remove'),
              ),
            ],
          ),
        );
        if (remove != true ||
            !mounted ||
            widget.controller != controller ||
            !controller.ready) {
          return;
        }
        if (!controller.items.any((i) => i.id == current.id)) return;
        controller.remove(current.id);
      }
      await controller.flush();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final included = widget.controller.personalMember(widget.item) != null;
    return IconButton(
      key: ValueKey('personal-shopping-${widget.item.id}'),
      tooltip: included
          ? 'Remove ${widget.item.name} from Shopping List'
          : 'Add ${widget.item.name} to Shopping List',
      icon: Icon(
        included ? Icons.check_circle : Icons.add_circle_outline,
        color: widget.accent,
      ),
      onPressed: _busy || !widget.controller.ready ? null : _changeMembership,
    );
  }
}

import 'package:flutter/material.dart';

import '../models/meal.dart';
import '../services/grocery_list_controller.dart';
import '../theme/digigym_dashboard_theme.dart';
import '../widgets/dashboard_glass_card.dart';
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
    final items = controller.personalLibrary;
    final categories = GroceryCategory.values.where(
      (c) => items.any((i) => i.category == c),
    );
    final shown = items.where(
      (i) => category == null || i.category == category,
    );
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
        Row(
          children: [
            Expanded(
              child: Text(
                'My Groceries',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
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
                  const PopupMenuItem(
                    value: 'all',
                    child: Text('All Categories'),
                  ),
                  for (final c in categories)
                    PopupMenuItem(value: c.name, child: Text(c.label)),
                ],
              ),
          ],
        ),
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
            Text(c.label, style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            DashboardGlassCard(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Column(
                children: [
                  for (final item in shown.where((i) => i.category == c))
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
                            ),
                            subtitle: Text(item.preferredAmount.label),
                            onTap: () => showGroceryItemEditor(
                              context,
                              controller,
                              personal: item,
                            ),
                            titleTextStyle: theme.textTheme.bodyLarge,
                          ),
                        ),
                        IconButton(
                          key: ValueKey('personal-shopping-${item.id}'),
                          tooltip: controller.personalMember(item) == null
                              ? 'Add ${item.name} to My List'
                              : '${item.name} already on My List; edit shopping quantity',
                          icon: Icon(
                            controller.personalMember(item) == null
                                ? Icons.add_circle_outline
                                : Icons.check_circle,
                            color: accent,
                          ),
                          onPressed: () async {
                            final current = controller.personalMember(item);
                            if (current != null) {
                              await showGroceryItemEditor(
                                context,
                                controller,
                                item: current,
                              );
                            } else {
                              controller.addPersonal(item);
                              await controller.flush();
                            }
                          },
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
                                    onPressed: () =>
                                        Navigator.pop(context, true),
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
              ),
            ),
          ],
      ],
    );
  }
}

import 'package:flutter/material.dart';

import '../services/grocery_list_controller.dart';
import '../screens/saved_grocery_lists_screen.dart';
import 'grocery_dialog.dart';

enum _ListAction { save, saved, reset, clear }

class GroceryListOptions extends StatelessWidget {
  const GroceryListOptions({
    super.key,
    required this.controller,
    this.onSavedLists,
  });
  final GroceryListController controller;
  final VoidCallback? onSavedLists;

  Future<void> _choose(BuildContext context, _ListAction action) async {
    if (action == _ListAction.saved) {
      onSavedLists?.call();
      return;
    }
    if (action == _ListAction.save) {
      await saveCurrentGroceryList(context, controller);
      return;
    }
    if (!controller.ready ||
        controller.items.isEmpty ||
        action == _ListAction.reset && controller.purchasedCount == 0) {
      return;
    }
    final reset = action == _ListAction.reset;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => GroceryDialog(
        title: reset ? 'Reset checkmarks?' : 'Clear shopping list?',
        translucentSurface: Theme.of(context).brightness == Brightness.light,
        content: Text(
          reset
              ? 'All items will be marked as To Buy again. Your list and quantities will stay the same.'
              : 'This will remove all items from your current list. Your saved groceries will still be available.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: ValueKey(
              reset ? 'grocery-confirm-reset' : 'grocery-confirm-clear',
            ),
            onPressed: () => Navigator.pop(context, true),
            child: Text(reset ? 'Reset Checkmarks' : 'Clear List'),
          ),
        ],
      ),
    );
    if (!context.mounted || confirmed != true) return;
    if (reset) {
      controller.resetCheckmarks();
    } else {
      controller.clearList();
    }
    await controller.flush();
  }

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 48,
    child: PopupMenuButton<_ListAction>(
      key: const ValueKey('grocery-list-options'),
      tooltip: 'Shopping list options',
      icon: const Icon(Icons.more_horiz),
      onSelected: (value) => _choose(context, value),
      itemBuilder: (_) => [
        if (onSavedLists != null) ...[
          PopupMenuItem(
            value: _ListAction.save,
            key: const ValueKey('grocery-save-current-list'),
            enabled: controller.ready && controller.items.isNotEmpty,
            child: const Row(
              children: [
                Icon(Icons.playlist_add, size: 20),
                SizedBox(width: 10),
                Text('Save Current List'),
              ],
            ),
          ),
          const PopupMenuItem(
            value: _ListAction.saved,
            key: ValueKey('grocery-saved-lists'),
            child: Row(
              children: [
                Icon(Icons.list_alt, size: 20),
                SizedBox(width: 10),
                Text('Saved Lists'),
              ],
            ),
          ),
        ],
        PopupMenuItem(
          value: _ListAction.reset,
          key: const ValueKey('grocery-reset-checkmarks'),
          enabled: controller.ready && controller.purchasedCount > 0,
          child: const Row(
            children: [
              Icon(Icons.restart_alt, size: 20),
              SizedBox(width: 10),
              Text('Reset Checkmarks'),
            ],
          ),
        ),
        PopupMenuItem(
          value: _ListAction.clear,
          key: const ValueKey('grocery-clear-list'),
          enabled: controller.ready && controller.items.isNotEmpty,
          child: const Row(
            children: [
              Icon(Icons.playlist_remove, size: 20),
              SizedBox(width: 10),
              Text('Clear List'),
            ],
          ),
        ),
      ],
    ),
  );
}

import 'package:flutter/material.dart';

import '../models/saved_grocery_list.dart';
import '../services/grocery_list_controller.dart';
import '../widgets/dashboard_glass_card.dart';
import '../widgets/grocery_dialog.dart';
import '../widgets/workout_app_bar.dart';

Future<void> saveCurrentGroceryList(
  BuildContext context,
  GroceryListController controller,
) async {
  if (controller.items.isEmpty) return;
  final name = await showDialog<String>(
    context: context,
    builder: (_) => _ListNameDialog(controller: controller),
  );
  if (name == null || !context.mounted) return;
  final duplicate = controller.savedListNamed(name);
  if (duplicate != null) {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => GroceryDialog(
        title: 'Replace saved list?',
        content: Text(
          'A list named “${duplicate.name}” already exists. Replace its saved groceries and quantities with your current list?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const ValueKey('saved-list-confirm-overwrite'),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Replace saved list'),
          ),
        ],
      ),
    );
    if (yes != true || !context.mounted) return;
  }
  controller.saveCurrentList(name, overwriteId: duplicate?.id);
  await controller.flush();
  if (context.mounted) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('Saved “$name”.')));
  }
}

class _ListNameDialog extends StatefulWidget {
  const _ListNameDialog({required this.controller, this.list});
  final GroceryListController controller;
  final SavedGroceryList? list;
  @override
  State<_ListNameDialog> createState() => _ListNameDialogState();
}

class _ListNameDialogState extends State<_ListNameDialog> {
  final form = GlobalKey<FormState>();
  late final name = TextEditingController(text: widget.list?.name ?? '');
  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GroceryDialog(
    title: widget.list == null ? 'Save Current List' : 'Rename Saved List',
    content: Form(
      key: form,
      child: TextFormField(
        key: const ValueKey('saved-list-name'),
        controller: name,
        maxLength: 80,
        decoration: const InputDecoration(labelText: 'List name'),
        textCapitalization: TextCapitalization.words,
        validator: (v) {
          if ((v ?? '').trim().isEmpty) return 'Enter a list name.';
          final duplicate = widget.controller.savedListNamed(v!);
          if (widget.list != null &&
              duplicate != null &&
              duplicate.id != widget.list!.id) {
            return 'That list name is already in use.';
          }
          return null;
        },
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        key: const ValueKey('saved-list-save-name'),
        onPressed: () {
          if (form.currentState!.validate()) {
            Navigator.pop(context, name.text.trim());
          }
        },
        child: const Text('Save'),
      ),
    ],
  );
}

class SavedGroceryListsScreen extends StatelessWidget {
  const SavedGroceryListsScreen({
    super.key,
    required this.controller,
    required this.onLoaded,
    this.embedded = false,
  });
  final GroceryListController controller;
  final VoidCallback onLoaded;
  final bool embedded;

  Future<void> _load(BuildContext context, SavedGroceryList list) async {
    final choice = await showDialog<String>(
      context: context,
      builder: (context) => GroceryDialog(
        title: 'Load Saved List',
        content: Text('“${list.name}” · ${list.entries.length} groceries'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            key: const ValueKey('saved-list-replace'),
            onPressed: () => Navigator.pop(context, 'replace'),
            child: const Text('Replace My List'),
          ),
          FilledButton(
            key: const ValueKey('saved-list-merge'),
            onPressed: () => Navigator.pop(context, 'merge'),
            child: const Text('Add to My List'),
          ),
        ],
      ),
    );
    if (choice == null || !context.mounted) return;
    if (choice == 'replace' && controller.items.isNotEmpty) {
      final yes = await showDialog<bool>(
        context: context,
        builder: (context) => GroceryDialog(
          title: 'Replace My List?',
          content: const Text(
            'Your current shopping items will be replaced. Loaded groceries start unchecked. My Groceries and saved lists stay unchanged.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              key: const ValueKey('saved-list-confirm-replace'),
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Replace My List'),
            ),
          ],
        ),
      );
      if (yes != true || !context.mounted) return;
    }
    controller.loadSavedList(list.id, replace: choice == 'replace');
    await controller.flush();
    if (context.mounted) onLoaded();
  }

  @override
  Widget build(BuildContext context) {
    final content = AnimatedBuilder(
      animation: controller,
      builder: (context, _) => ListView(
        key: const PageStorageKey('saved-lists-scroll'),
        primary: false,
        padding: EdgeInsets.fromLTRB(
          embedded ? 0 : 20,
          20,
          embedded ? 0 : 20,
          20 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          if (embedded)
            Text(
              'Saved Lists',
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w600),
            ),
          if (controller.savedLists.isEmpty) ...[
            const SizedBox(height: 20),
            const Text('No saved lists yet.'),
            if (controller.items.isNotEmpty)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => saveCurrentGroceryList(context, controller),
                  icon: const Icon(Icons.playlist_add),
                  label: const Text('Save Current List'),
                ),
              ),
          ],
          for (final list in controller.savedLists)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: DashboardGlassCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                child: ListTile(
                  key: ValueKey('saved-list-${list.id}'),
                  contentPadding: EdgeInsets.zero,
                  title: Text(list.name),
                  subtitle: Text('${list.entries.length} groceries'),
                  onTap: () => _load(context, list),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Load ${list.name}',
                        icon: const Icon(Icons.playlist_add),
                        onPressed: () => _load(context, list),
                      ),
                      PopupMenuButton<String>(
                        tooltip: 'Manage ${list.name}',
                        icon: const Icon(Icons.more_horiz),
                        itemBuilder: (_) => [
                          const PopupMenuItem(
                            value: 'rename',
                            child: Text('Rename'),
                          ),
                          const PopupMenuItem(
                            value: 'delete',
                            child: Text('Delete'),
                          ),
                        ],
                        onSelected: (value) async {
                          if (value == 'rename') {
                            final name = await showDialog<String>(
                              context: context,
                              builder: (_) => _ListNameDialog(
                                controller: controller,
                                list: list,
                              ),
                            );
                            if (name != null) {
                              controller.renameSavedList(list.id, name);
                              await controller.flush();
                            }
                          } else {
                            final yes = await showDialog<bool>(
                              context: context,
                              builder: (context) => GroceryDialog(
                                title: 'Delete saved list?',
                                content: Text(
                                  'Delete “${list.name}”? My List and My Groceries will stay unchanged.',
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () =>
                                        Navigator.pop(context, false),
                                    child: const Text('Cancel'),
                                  ),
                                  FilledButton(
                                    key: const ValueKey(
                                      'saved-list-confirm-delete',
                                    ),
                                    onPressed: () =>
                                        Navigator.pop(context, true),
                                    child: const Text('Delete list'),
                                  ),
                                ],
                              ),
                            );
                            if (yes == true) {
                              controller.deleteSavedList(list.id);
                              await controller.flush();
                            }
                          }
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
    return embedded
        ? content
        : Scaffold(
            backgroundColor: Colors.transparent,
            appBar: workoutAppBar(
              context,
              title: 'Saved Lists',
              showBack: true,
            ),
            body: SafeArea(top: false, child: content),
          );
  }
}

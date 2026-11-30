import 'package:flutter/material.dart';

import '../models/saved_grocery_list.dart';
import '../theme/digigym_dashboard_theme.dart';
import '../theme/groceries_theme.dart';
import '../widgets/grocery_empty_state.dart';
import '../services/grocery_list_controller.dart';
import '../widgets/dashboard_glass_card.dart';
import '../widgets/duo_layout.dart';
import '../widgets/grocery_dialog.dart';
import '../widgets/workout_app_bar.dart';
import 'saved_grocery_list_detail_screen.dart';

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
    this.selectionMode = false,
    this.selectedId,
    this.onSelected,
  });
  final GroceryListController controller;
  final VoidCallback onLoaded;
  final bool embedded;
  final bool selectionMode;
  final String? selectedId;
  final ValueChanged<SavedGroceryList>? onSelected;

  Future<void> _load(BuildContext context, SavedGroceryList list) =>
      SavedGroceryListActions(
        controller: controller,
        list: list,
        onLoaded: onLoaded,
      )._load(context, list);

  Future<void> _openDetail(BuildContext context, SavedGroceryList list) async {
    if (ModalRoute.of(context)?.isCurrent == false) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        settings: RouteSettings(
          name: '/groceries/saved-lists/detail',
          arguments: list.id,
        ),
        builder: (_) => SavedGroceryListDetailScreen(
          list: list,
          actions: SavedGroceryListActions(
            controller: controller,
            list: list,
            onLoaded: onLoaded,
          ),
        ),
      ),
    );
  }

  String _savedListSummary(BuildContext context, SavedGroceryList list) {
    // Both dates are persisted; createdAt remains the original save time even
    // when a list is renamed. Never substitute a display-time timestamp.
    final local = list.createdAt.toLocal();
    final labels = MaterialLocalizations.of(context);
    final date = labels.formatShortDate(local);
    final time = labels.formatTimeOfDay(
      TimeOfDay.fromDateTime(local),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );
    return '${list.entries.length} groceries · $date, $time';
  }

  Widget _saveButton(BuildContext context, {bool large = false}) =>
      OutlinedButton.icon(
        key: const ValueKey('save-current-grocery-list'),
        onPressed: controller.ready && controller.items.isNotEmpty
            ? () => saveCurrentGroceryList(context, controller)
            : null,
        style: OutlinedButton.styleFrom(
          minimumSize: Size(0, large ? 40 : 34),
          padding: EdgeInsets.symmetric(
            horizontal: large ? 16 : 12,
            vertical: large ? 10 : 6,
          ),
          tapTargetSize: MaterialTapTargetSize.padded,
        ),
        icon: const Icon(Icons.playlist_add, size: 20),
        label: const Text('Save Current List', textAlign: TextAlign.center),
      );

  Widget _header(BuildContext context) {
    if (controller.savedLists.isNotEmpty) {
      return embedded
          ? Text(
              'Saved Lists',
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w600),
            )
          : const SizedBox.shrink();
    }
    if (!embedded) {
      return Align(
        alignment: Alignment.centerRight,
        child: _saveButton(context),
      );
    }
    final theme = Theme.of(context);
    final style = theme.textTheme.titleLarge?.copyWith(
      fontWeight: FontWeight.w600,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        double width(String text, TextStyle? style) {
          final painter = TextPainter(
            text: TextSpan(text: text, style: style),
            textDirection: Directionality.of(context),
            textScaler: MediaQuery.textScalerOf(context),
          )..layout();
          final result = painter.width;
          painter.dispose();
          return result;
        }

        final title = Text('Saved Lists', style: style);
        final button = _saveButton(context);
        final fits =
            width('Saved Lists', style) +
                12 +
                width('Save Current List', theme.textTheme.labelLarge) +
                20 +
                8 +
                24 <=
            constraints.maxWidth;
        return fits
            ? Row(
                children: [
                  Expanded(child: title),
                  const SizedBox(width: 12),
                  button,
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  title,
                  const SizedBox(height: 8),
                  Align(alignment: Alignment.centerRight, child: button),
                ],
              );
      },
    );
  }

  @override
  Widget build(BuildContext context) =>
      GroceriesTheme(child: Builder(builder: _buildPage));

  Widget _buildPage(BuildContext context) {
    final native = GroceriesTheme.isNativeDuo(context);
    final foldedDuo =
        Theme.of(context).platform == TargetPlatform.iOS &&
        DuoLayout.isOuterDisplay(context);
    final content = AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final selected =
            controller.savedLists
                .where((list) => list.id == selectedId)
                .firstOrNull ??
            controller.savedLists.firstOrNull;
        if (native && !controller.ready) {
          return Center(
            child: Text(controller.error ?? 'Loading saved lists…'),
          );
        }
        final cards = <Widget>[
          for (final list in controller.savedLists)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Container(
                key: ValueKey('saved-list-outline-${list.id}'),
                foregroundDecoration: selectionMode && list.id == selected?.id
                    ? BoxDecoration(
                        borderRadius: BorderRadius.circular(
                          DigiGymDashboardTheme.cardRadius,
                        ),
                        border: Border.all(
                          color: GroceriesTheme.actionColor(context)
                              .withValues(alpha: .5),
                        ),
                      )
                    : null,
                child: DashboardGlassCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  child: Builder(
                    builder: (context) {
                      final theme = Theme.of(context);
                      final accent =
                          GroceriesTheme.sageAccentOf(context) ??
                          (theme.brightness == Brightness.dark
                              ? DigiGymDarkColors.loginGreen
                              : GroceriesTheme.actionColor(context));
                      final tile = ListTile(
                        key: ValueKey('saved-list-${list.id}'),
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          list.name,
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: selectionMode && list.id == selected?.id
                                ? accent
                                : null,
                          ),
                        ),
                        subtitle: Text(
                          _savedListSummary(context, list),
                          style: TextStyle(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        dense: selectionMode ? true : null,
                        selected: selectionMode && list.id == selected?.id,
                        selectedTileColor: selectionMode
                            ? Colors.transparent
                            : null,
                        selectedColor: selectionMode ? accent : null,
                        shape: selectionMode
                            ? RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              )
                            : null,
                        onTap: () {
                          if (selectionMode ||
                              (foldedDuo && onSelected != null)) {
                            onSelected?.call(list);
                          } else if (foldedDuo) {
                            _openDetail(context, list);
                          } else {
                            _load(context, list);
                          }
                        },
                        trailing: selectionMode
                            ? null
                            : SavedGroceryListActions(
                                controller: controller,
                                list: list,
                                onLoaded: onLoaded,
                              ),
                      );
                      return selectionMode
                          ? Material(
                              type: MaterialType.transparency,
                              child: tile,
                            )
                          : tile;
                    },
                  ),
                ),
              ),
            ),
        ];
        final bottom = 20 + MediaQuery.paddingOf(context).bottom;
        if (native && !selectionMode) {
          return CustomScrollView(
            key: const PageStorageKey('saved-lists-scroll'),
            primary: false,
            slivers: [
              SliverPadding(
                padding: EdgeInsets.fromLTRB(
                  embedded ? 0 : 20,
                  20,
                  embedded ? 0 : 20,
                  0,
                ),
                sliver: SliverToBoxAdapter(child: _header(context)),
              ),
              if (controller.savedLists.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Padding(
                    padding: EdgeInsets.only(bottom: bottom),
                    child: const GroceryEmptyState.saved(
                      key: ValueKey('saved-lists-empty'),
                    ),
                  ),
                ),
              if (controller.savedLists.isNotEmpty)
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                    embedded ? 0 : 20,
                    0,
                    embedded ? 0 : 20,
                    bottom,
                  ),
                  sliver: SliverList.list(children: cards),
                ),
            ],
          );
        }
        if (native && selectionMode && controller.savedLists.isEmpty) {
          return Center(child: _saveButton(context, large: true));
        }
        return ListView(
          key: const PageStorageKey('saved-lists-scroll'),
          primary: false,
          padding: EdgeInsets.fromLTRB(
            embedded ? 0 : 20,
            selectionMode ? 0 : 20,
            embedded ? 0 : 20,
            selectionMode ? 20 : bottom,
          ),
          children: [
            if (embedded && !selectionMode)
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Saved Lists',
                      style: Theme.of(context).textTheme.titleLarge
                          ?.copyWith(fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            if (!native && controller.savedLists.isEmpty) ...[
              const SizedBox(height: 20),
              const Text('No saved lists yet.'),
              if (controller.items.isNotEmpty)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () =>
                        saveCurrentGroceryList(context, controller),
                    icon: const Icon(Icons.playlist_add),
                    label: const Text('Save Current List'),
                  ),
                ),
            ],
            ...cards,
          ],
        );
      },
    );
    return embedded
        ? content
        : Scaffold(
            backgroundColor: Colors.transparent,
            appBar: workoutAppBar(
              context,
              title: 'Saved Lists',
              showBack: true,
              backColor: GroceriesTheme.sageAccentOf(context),
            ),
            // Keep the native bottom inset inside scroll padding, as Workout
            // details do, instead of clipping the viewport above a bottom band.
            body: SafeArea(top: false, bottom: !foldedDuo, child: content),
          );
  }
}

/// The same explicit actions accompany a saved card or its read-only detail.
class SavedGroceryListActions extends StatelessWidget {
  const SavedGroceryListActions({
    super.key,
    required this.controller,
    required this.list,
    required this.onLoaded,
  });
  final GroceryListController controller;
  final SavedGroceryList list;
  final VoidCallback onLoaded;

  Future<void> _load(BuildContext context, SavedGroceryList list) async {
    final choice = await showDialog<String>(
      context: context,
      builder: (context) => GroceryDialog(
        title: 'Load Saved List',
        content: Text('“${list.name}” · ${list.entries.length} groceries'),
        actions: [
          SizedBox(
            width: double.infinity,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FilledButton(
                  key: const ValueKey('saved-list-merge'),
                  style: FilledButton.styleFrom(
                    backgroundColor:
                        GroceriesTheme.sageAccentOf(context) ??
                        DigiGymSurfaces.light.accent,
                    foregroundColor:
                        GroceriesTheme.sageAccentOf(context) == null
                        ? Colors.white
                        : Theme.of(context).colorScheme.onPrimary,
                    minimumSize: const Size(48, 48),
                    shape: const StadiumBorder(),
                  ),
                  onPressed: () => Navigator.pop(context, 'merge'),
                  child: const Text('Add to Shopping List'),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  key: const ValueKey('saved-list-replace'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor:
                        GroceriesTheme.sageAccentOf(context) ??
                        Theme.of(context).colorScheme.onSurface,
                    side: BorderSide(
                      color:
                          GroceriesTheme.sageAccentOf(context) ??
                          Theme.of(context).colorScheme.outline,
                    ),
                    minimumSize: const Size(48, 48),
                    shape: const StadiumBorder(),
                  ),
                  onPressed: () => Navigator.pop(context, 'replace'),
                  child: const Text('Replace Shopping List'),
                ),
                const SizedBox(height: 4),
                Center(
                  child: TextButton(
                    key: const ValueKey('saved-list-load-cancel'),
                    style: TextButton.styleFrom(
                      foregroundColor: Theme.of(context)
                          .colorScheme
                          .onSurfaceVariant,
                    ),
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cancel'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    if (choice == null || !context.mounted) return;
    if (choice == 'replace' && controller.items.isNotEmpty) {
      final yes = await showDialog<bool>(
        context: context,
        builder: (context) => GroceryDialog(
          title: 'Replace Shopping List?',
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
              child: const Text('Replace Shopping List'),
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
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      IconButton(
        key: ValueKey('saved-list-load-${list.id}'),
        tooltip: 'Load ${list.name}',
        icon: const Icon(Icons.playlist_add),
        onPressed: () => _load(context, list),
      ),
      PopupMenuButton<String>(
        key: ValueKey('saved-list-manage-${list.id}'),
        tooltip: 'Manage ${list.name}',
        icon: const Icon(Icons.more_horiz),
        itemBuilder: (_) => [
          if (GroceriesTheme.isNativeDuo(context))
            PopupMenuItem(
              value: 'save-current',
              enabled: controller.ready && controller.items.isNotEmpty,
              child: const Text('Save Current List'),
            ),
          const PopupMenuItem(value: 'rename', child: Text('Rename')),
          const PopupMenuItem(value: 'delete', child: Text('Delete')),
        ],
        onSelected: (value) async {
          if (value == 'save-current') {
            await saveCurrentGroceryList(context, controller);
            return;
          }
          if (value == 'rename') {
            final name = await showDialog<String>(
              context: context,
              builder: (_) =>
                  _ListNameDialog(controller: controller, list: list),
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
                  'Delete “${list.name}”? Shopping List and My Groceries will stay unchanged.',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Cancel'),
                  ),
                  FilledButton(
                    key: const ValueKey('saved-list-confirm-delete'),
                    onPressed: () => Navigator.pop(context, true),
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
  );
}

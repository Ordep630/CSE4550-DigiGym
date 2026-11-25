import 'package:flutter/material.dart';

import '../data/grocery_catalog.dart';
import '../models/grocery_item.dart';
import '../models/meal.dart';
import '../services/grocery_list_controller.dart';
import '../theme/digigym_screen_theme.dart';
import '../theme/digigym_dashboard_theme.dart';
import '../widgets/dashboard_glass_card.dart';
import '../widgets/digigym_atmospheric_background.dart';
import '../widgets/duo_layout.dart';
import '../widgets/workout_app_bar.dart';
import 'grocery_item_editor.dart';

Future<GroceryItem?> openAddGroceries(
  BuildContext context,
  GroceryListController controller,
) {
  final theme = Theme.of(context);
  if (DuoLayout.hasExpandedLandscape(context)) {
    return showDialog<GroceryItem>(
      context: context,
      builder: (context) => Theme(
        data: theme,
        child: Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.all(24),
          constraints: const BoxConstraints(maxWidth: 800, maxHeight: 650),
          child: DashboardGlassCard(
            backdropSigma: 14,
            padding: EdgeInsets.zero,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: AddGroceriesScreen(controller: controller, modal: true),
            ),
          ),
        ),
      ),
    );
  }
  return Navigator.push<GroceryItem>(
    context,
    MaterialPageRoute(
      builder: (_) => DuoSafeRoute(
        child: Theme(
          data: DigiGymScreenTheme.route(context),
          child: DigiGymAtmosphericBackground(
            child: AddGroceriesScreen(controller: controller),
          ),
        ),
      ),
    ),
  );
}

/// Presentation state shared when the same catalog moves between a route and
/// the Duo detail pane. Shopping data remains in GroceryListController.
class GroceryCatalogSession extends ChangeNotifier {
  final search = TextEditingController();
  GroceryCategory? category;
  GroceryItem? last;
  String? notice;
  double scrollOffset = 0;
  bool busy = false;
  bool _disposed = false;
  void changed() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    search.dispose();
    super.dispose();
  }
}

class AddGroceriesScreen extends StatefulWidget {
  final GroceryListController controller;
  final bool modal;
  final bool embedded;
  final GroceryCatalogSession? session;
  final VoidCallback? onClose;
  const AddGroceriesScreen({
    super.key,
    required this.controller,
    this.modal = false,
    this.embedded = false,
    this.session,
    this.onClose,
  });
  @override
  State<AddGroceriesScreen> createState() => _AddGroceriesScreenState();
}

class _AddGroceriesScreenState extends State<AddGroceriesScreen> {
  late final GroceryCatalogSession _session;
  late final ScrollController _scroll;
  @override
  void initState() {
    super.initState();
    _session = widget.session ?? GroceryCatalogSession();
    _scroll = ScrollController(initialScrollOffset: _session.scrollOffset)
      ..addListener(() => _session.scrollOffset = _scroll.offset);
  }

  Future<void> _add(GroceryCatalogEntry entry, {bool edit = false}) async {
    if (_session.busy) return;
    _session.busy = true;
    _session.changed();
    final controller = widget.controller;
    try {
      final item = edit
          ? await showGroceryItemEditor(
              context,
              widget.controller,
              name: entry.name,
              amount: entry.amount,
              category: entry.category,
              catalogId: entry.id,
            )
          : await addGroceryWithDuplicateCheck(
              context,
              widget.controller,
              entry.name,
              entry.amount,
              entry.category,
              catalogId: entry.id,
            );
      await controller.flush();
      if (item != null) {
        _session.last = item;
        _session.notice = '${item.name} added to your shopping list.';
        _session.changed();
      }
    } catch (_) {
      _session.notice = 'Could not add this amount. Try a smaller quantity.';
      _session.changed();
    } finally {
      _session.busy = false;
      _session.changed();
    }
  }

  Future<void> _custom({GroceryItem? recent}) async {
    if (_session.busy) return;
    _session.busy = true;
    _session.changed();
    try {
      final item = await showGroceryItemEditor(
        context,
        widget.controller,
        name: recent?.name,
        amount: recent?.amount,
        category: recent?.category,
        catalogId: recent?.catalogId,
      );
      if (item != null) {
        _session.last = item;
        _session.notice = '${item.name} added to your shopping list.';
      }
    } finally {
      _session.busy = false;
      _session.changed();
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    if (widget.session == null) _session.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PrimaryScrollController(
    controller: _scroll,
    child: Scaffold(
      backgroundColor: Colors.transparent,
      resizeToAvoidBottomInset: !widget.embedded,
      appBar: widget.modal || widget.embedded
          ? null
          : workoutAppBar(context, title: 'Add Groceries', showBack: true),
      body: SafeArea(
        top: widget.modal,
        bottom: !widget.embedded,
        child: AnimatedBuilder(
          animation: Listenable.merge([
            widget.controller,
            _session,
            _session.search,
          ]),
          builder: (context, _) {
            final entries = searchGroceries(
              _session.search.text,
              category: _session.category,
            );
            final header = Row(
              children: [
                Expanded(
                  child: Text(
                    'Add Groceries',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                ),
                IconButton(
                  tooltip: 'Close Add Groceries',
                  onPressed:
                      widget.onClose ??
                      () => Navigator.pop(context, _session.last),
                  icon: const Icon(Icons.close),
                ),
              ],
            );
            final controls = Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (widget.modal)
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Add Groceries',
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Close Add Groceries',
                          onPressed:
                              widget.onClose ??
                              () => Navigator.pop(context, _session.last),
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                  TextField(
                    key: const ValueKey('grocery-catalog-search'),
                    controller: _session.search,
                    onChanged: (_) {
                      _scroll.jumpTo(0);
                      _session.changed();
                    },
                    decoration: InputDecoration(
                      labelText: 'Search groceries',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _session.search.text.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Clear search',
                              onPressed: () {
                                _session.search.clear();
                                _session.changed();
                              },
                              icon: const Icon(Icons.clear),
                            ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<GroceryCategory?>(
                          key: const ValueKey('grocery-catalog-category'),
                          initialValue: _session.category,
                          isExpanded: true,
                          itemHeight: null,
                          decoration: const InputDecoration(
                            labelText: 'Category',
                          ),
                          items: [
                            const DropdownMenuItem<GroceryCategory?>(
                              value: null,
                              child: Text('All categories'),
                            ),
                            for (final c in GroceryCategory.values)
                              DropdownMenuItem(value: c, child: Text(c.label)),
                          ],
                          onChanged: (v) {
                            _session.category = v;
                            _scroll.jumpTo(0);
                            _session.changed();
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      IconButton.filled(
                        tooltip: 'Add Custom Item',
                        style: IconButton.styleFrom(
                          backgroundColor: DigiGymSurfaces.of(context).accent,
                          foregroundColor: DigiGymSurfaces.of(context).onAccent,
                        ),
                        onPressed: _session.busy ? null : () => _custom(),
                        icon: const Icon(Icons.edit_note),
                      ),
                    ],
                  ),
                ],
              ),
            );
            final rows = <Widget>[
              TextButton.icon(
                key: const ValueKey('grocery-add-custom'),
                onPressed: _session.busy ? null : () => _custom(),
                icon: const Icon(Icons.add),
                label: const Text('Add Custom Item'),
              ),
              if (_session.notice != null)
                Semantics(
                  liveRegion: true,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(_session.notice!),
                  ),
                ),
              if (widget.controller.error != null)
                Text(widget.controller.error!),
              if (_session.search.text.isEmpty &&
                  _session.category == null &&
                  widget.controller.recent.isNotEmpty) ...[
                Text(
                  'Recently Added',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                for (final item in widget.controller.recent.take(4))
                  ListTile(
                    dense: true,
                    title: Text(item.name),
                    subtitle: Text(item.quantityLabel),
                    trailing: IconButton(
                      tooltip: 'Add recent ${item.name}',
                      onPressed: _session.busy
                          ? null
                          : () => _custom(recent: item),
                      icon: const Icon(Icons.add),
                    ),
                  ),
                const Divider(),
              ],
              Text(
                '${entries.length} common ${entries.length == 1 ? 'item' : 'items'}',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              if (entries.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Text(
                    'No groceries match. Try another search or add a custom item.',
                  ),
                ),
              for (final entry in entries)
                ListTile(
                  key: ValueKey('grocery-catalog-${entry.id}'),
                  contentPadding: EdgeInsets.zero,
                  title: Text(entry.name),
                  subtitle: Text(
                    '${entry.amount.label} · ${entry.category.label}',
                  ),
                  onTap: _session.busy ? null : () => _add(entry, edit: true),
                  trailing: IconButton(
                    key: ValueKey('grocery-quick-${entry.id}'),
                    tooltip: 'Add ${entry.name}',
                    onPressed: _session.busy ? null : () => _add(entry),
                    icon: const Icon(Icons.add_circle_outline),
                  ),
                ),
            ];
            final list = ListView(
              key: const ValueKey('grocery-catalog-list'),
              primary: true,
              padding: EdgeInsets.only(
                bottom: 20 + MediaQuery.viewPaddingOf(context).bottom,
              ),
              children: [
                if (widget.embedded) controls,
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: rows,
                  ),
                ),
              ],
            );
            return widget.embedded
                ? Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                        child: header,
                      ),
                      Expanded(child: list),
                    ],
                  )
                : Column(
                    children: [
                      controls,
                      Expanded(child: list),
                    ],
                  );
          },
        ),
      ),
    ),
  );
}

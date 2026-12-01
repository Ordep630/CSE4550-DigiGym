import '../theme/groceries_theme.dart';

import 'package:flutter/material.dart';

import '../data/grocery_catalog.dart';
import '../models/grocery_item.dart';
import '../models/meal.dart';
import '../services/grocery_list_controller.dart';
import '../theme/digigym_screen_theme.dart';
import '../theme/digigym_dashboard_theme.dart';
import '../widgets/dashboard_glass_card.dart';
import '../widgets/duo_popup_surface.dart';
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
        data: GroceriesTheme.apply(context, theme),
        child: Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.all(24),
          constraints: const BoxConstraints(maxWidth: 800, maxHeight: 650),
          child: DuoPopupSurface(
            referenceTheme: theme,
            surface: DashboardGlassCard(
              backdropSigma: 14,
              padding: EdgeInsets.zero,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: AddGroceriesScreen(controller: controller, modal: true),
              ),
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
          data: GroceriesTheme.apply(
            context,
            DigiGymScreenTheme.route(context),
          ),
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
enum GroceryCatalogTarget { shopping, personal }

class GroceryCatalogSession extends ChangeNotifier {
  GroceryCatalogTarget target = GroceryCatalogTarget.shopping;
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

  void selectCategory(GroceryCategory? value) {
    if (category == value) return;
    category = value;
    scrollOffset = 0;
    changed();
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
  GroceryCategory? _lastCategory;
  @override
  void initState() {
    super.initState();
    _session = widget.session ?? GroceryCatalogSession();
    _lastCategory = _session.category;
    _session.addListener(_categoryChanged);
    _scroll = ScrollController(initialScrollOffset: _session.scrollOffset)
      ..addListener(() => _session.scrollOffset = _scroll.offset);
  }

  void _categoryChanged() {
    if (_lastCategory == _session.category) return;
    _lastCategory = _session.category;
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  Future<void> _add(GroceryCatalogEntry entry, {bool edit = false}) async {
    if (_session.busy) return;
    _session.busy = true;
    _session.changed();
    final controller = widget.controller;
    try {
      if (_session.target == GroceryCatalogTarget.personal) {
        final saved = _savedCatalog(entry);
        if (saved != null || edit) {
          final result = await showGroceryItemEditor(
            context,
            controller,
            personal: saved,
            name: entry.name,
            amount: entry.amount,
            category: entry.category,
            catalogId: entry.id,
            saveToLibrary: true,
          );
          if (result == null) return;
        } else {
          controller.saveGrocery(
            entry.name,
            entry.amount,
            entry.category,
            catalogId: entry.id,
          );
        }
        await controller.flush();
        _session.notice =
            '${entry.name} saved to My Groceries. Shopping List is unchanged.';
        return;
      }
      final existing = controller.catalogMember(entry);
      final item = existing != null
          ? await showGroceryItemEditor(context, controller, item: existing)
          : edit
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
        _session.notice = existing == null
            ? '${item.name} added to your shopping list.'
            : '${item.name} updated on your shopping list.';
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

  Future<void> _custom({GroceryLibraryItem? saved, bool quick = false}) async {
    if (_session.busy) return;
    _session.busy = true;
    _session.changed();
    final controller = widget.controller;
    try {
      if (_session.target == GroceryCatalogTarget.personal) {
        final result = await showGroceryItemEditor(
          context,
          controller,
          personal: saved,
          saveToLibrary: true,
        );
        await controller.flush();
        if (result != null) {
          _session.notice =
              '${result.name} saved to My Groceries. Shopping List is unchanged.';
        }
        return;
      }
      final existing = saved == null ? null : controller.personalMember(saved);
      final item = existing != null
          ? await showGroceryItemEditor(context, controller, item: existing)
          : saved != null && quick
          ? controller.addPersonal(saved)
          : await showGroceryItemEditor(
              context,
              controller,
              name: saved?.name,
              amount: saved?.preferredAmount,
              category: saved?.category,
            );
      await controller.flush();
      if (item != null) {
        _session.last = item;
        _session.notice = existing == null
            ? '${item.name} added to your shopping list.'
            : '${item.name} updated on your shopping list.';
      }
    } finally {
      _session.busy = false;
      _session.changed();
    }
  }

  GroceryLibraryItem? _savedCatalog(GroceryCatalogEntry entry) =>
      widget.controller.libraryFor(
        GroceryItem(
          id: entry.id,
          name: entry.name,
          category: entry.category,
          amount: entry.amount,
          catalogId: entry.id,
        ),
      );

  bool _catalogSelected(GroceryCatalogEntry entry) =>
      _session.target == GroceryCatalogTarget.personal
      ? _savedCatalog(entry) != null
      : widget.controller.catalogMember(entry) != null;

  bool _personalSelected(GroceryLibraryItem item) =>
      _session.target == GroceryCatalogTarget.personal ||
      widget.controller.personalMember(item) != null;

  @override
  void dispose() {
    _session.removeListener(_categoryChanged);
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
          : workoutAppBar(
              context,
              title: 'Add Groceries',
              showBack: true,
              backColor: GroceriesTheme.sageAccentOf(context),
            ),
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
            final theme = Theme.of(context);
            final accent = DigiGymSurfaces.of(context).accent;
            final entries = searchGroceries(
              _session.search.text,
              category: _session.category,
            );
            final saved = widget.controller.searchPersonal(
              _session.search.text,
              category: _session.category,
            );
            final customAction = IconButton.filled(
              key: const ValueKey('grocery-add-custom'),
              tooltip: 'Add Custom Item',
              style: IconButton.styleFrom(
                backgroundColor: accent,
                foregroundColor: Colors.white,
                minimumSize: const Size(48, 48),
                shape: const CircleBorder(),
              ),
              onPressed: _session.busy ? null : () => _custom(),
              icon: const Icon(Icons.edit_square),
            );
            final search = TextField(
              key: const ValueKey('grocery-catalog-search'),
              controller: _session.search,
              onChanged: (_) {
                if (_scroll.hasClients) _scroll.jumpTo(0);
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
                          if (_scroll.hasClients) _scroll.jumpTo(0);
                          _session.changed();
                        },
                        icon: const Icon(Icons.clear),
                      ),
              ),
            );
            final controls = Padding(
              key: const ValueKey('grocery-catalog-controls'),
              padding: EdgeInsets.fromLTRB(
                widget.embedded ? 0 : 20,
                widget.embedded ? 0 : 12,
                widget.embedded ? 0 : 20,
                8,
              ),
              child: widget.embedded
                  ? Row(
                      children: [
                        Expanded(child: search),
                        const SizedBox(width: 10),
                        customAction,
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        search,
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
                                    DropdownMenuItem(
                                      value: c,
                                      child: Text(c.label),
                                    ),
                                ],
                                onChanged: _session.selectCategory,
                              ),
                            ),
                            const SizedBox(width: 10),
                            customAction,
                          ],
                        ),
                      ],
                    ),
            );
            final rows = <Widget>[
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
              if (saved.isNotEmpty) ...[
                Text(
                  'Saved Groceries',
                  key: const ValueKey('grocery-personal-library'),
                  style: theme.textTheme.titleMedium,
                ),
                for (final item in saved)
                  ListTile(
                    key: ValueKey('grocery-personal-${item.id}'),
                    contentPadding: EdgeInsets.zero,
                    title: Text(item.name),
                    subtitle: Text(
                      '${item.preferredAmount.label} · ${item.category.label}',
                    ),
                    onTap: _session.busy ? null : () => _custom(saved: item),
                    trailing: IconButton(
                      key: ValueKey('grocery-personal-add-${item.id}'),
                      tooltip: _session.target == GroceryCatalogTarget.personal
                          ? 'Edit saved ${item.name}'
                          : widget.controller.personalMember(item) == null
                          ? 'Add saved ${item.name}'
                          : 'Edit ${item.name} on Shopping List',
                      onPressed: _session.busy
                          ? null
                          : () => _custom(saved: item, quick: true),
                      icon: Icon(
                        !_personalSelected(item)
                            ? Icons.add_circle_outline
                            : Icons.check_circle,
                        color: accent,
                      ),
                    ),
                  ),
                const Divider(),
              ],
              Text('Common Groceries', style: theme.textTheme.titleMedium),
              if (entries.isEmpty && saved.isEmpty)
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
                    tooltip: _session.target == GroceryCatalogTarget.personal
                        ? (_catalogSelected(entry)
                              ? 'Edit saved ${entry.name}'
                              : 'Save ${entry.name} to My Groceries')
                        : widget.controller.catalogMember(entry) == null
                        ? 'Add ${entry.name}'
                        : 'Edit ${entry.name} on Shopping List',
                    onPressed: _session.busy ? null : () => _add(entry),
                    icon: Icon(
                      !_catalogSelected(entry)
                          ? Icons.add_circle_outline
                          : Icons.check_circle,
                      color: accent,
                    ),
                  ),
                ),
            ];
            return Column(
              children: [
                if (widget.embedded || widget.modal)
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      widget.embedded ? 0 : 20,
                      20,
                      widget.embedded ? 0 : 20,
                      12,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Add Groceries',
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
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
                  ),
                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: widget.embedded ? 0 : 20,
                  ),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      _session.target == GroceryCatalogTarget.personal
                          ? 'Saving to My Groceries'
                          : 'Adding to Shopping List',
                      key: const ValueKey('grocery-catalog-target'),
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ),
                controls,
                Expanded(
                  child: ListView(
                    key: const ValueKey('grocery-catalog-list'),
                    primary: true,
                    padding: EdgeInsets.fromLTRB(
                      widget.embedded ? 0 : 20,
                      8,
                      widget.embedded ? 0 : 20,
                      20 + MediaQuery.viewPaddingOf(context).bottom,
                    ),
                    children: rows,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    ),
  );
}

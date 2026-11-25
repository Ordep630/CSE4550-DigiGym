import 'dart:async';

import 'package:flutter/material.dart';

import '../models/grocery_item.dart';
import '../models/meal.dart';
import '../models/session.dart';
import '../models/user_profile.dart';
import '../services/grocery_list_controller.dart';
import '../services/meal_recommendation_service.dart';
import '../theme/digigym_dashboard_theme.dart';
import '../theme/digigym_screen_theme.dart';
import '../widgets/dashboard_glass_card.dart';
import '../widgets/grocery_shopping_card.dart';
import '../widgets/digigym_dialog.dart';
import '../widgets/workout_app_bar.dart';
import '../widgets/duo_layout.dart';

class GroceryScreen extends StatefulWidget {
  final GroceryListController? controller;
  final UserProfile? user;
  const GroceryScreen({super.key, this.controller, this.user});
  @override
  State<GroceryScreen> createState() => _GroceryScreenState();
}

class _GroceryScreenState extends State<GroceryScreen> {
  GroceryListController? _owned;
  Timer? _snackBarTimer;
  @override
  void dispose() {
    _snackBarTimer?.cancel();
    _owned?.dispose();
    super.dispose();
  }

  GroceryListController _controller() {
    if (widget.controller case final controller?) return controller;
    final profile = widget.user ?? DigiGymSession.currentUser;
    final account = profile?.email.trim().toLowerCase() ?? '';
    if (_owned?.accountKey != account) {
      _owned?.dispose();
      _owned = GroceryListController(accountKey: account);
    }
    _owned!.reconcile(
      profile == null
          ? []
          : const MealRecommendationService().recommend(profile),
      notify: false,
    );
    return _owned!;
  }

  Future<GroceryItem?> _addItem(GroceryListController controller) =>
      showDialog<GroceryItem>(
        context: context,
        builder: (_) => _CustomGroceryDialog(controller: controller),
      );

  void _removeItem(GroceryListController controller, GroceryItem item) {
    controller.remove(item.id);
    final notice = ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 5),
        content: const Text('Grocery item removed'),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () => controller.restore(item),
        ),
      ),
    );
    _snackBarTimer?.cancel();
    _snackBarTimer = Timer(const Duration(seconds: 5), () {
      if (mounted) notice.close();
    });
  }

  Widget _itemRow(
    BuildContext context,
    GroceryListController controller,
    GroceryItem item, {
    Color? selectionColor,
  }) {
    final theme = Theme.of(context);
    return Row(
      key: ValueKey('grocery-row-${item.id}'),
      children: [
        Expanded(
          child: CheckboxListTile(
            key: ValueKey('grocery-check-${item.id}'),
            dense: true,
            visualDensity: const VisualDensity(vertical: -.5),
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: EdgeInsets.zero,
            value: item.purchased,
            activeColor: selectionColor,
            onChanged: (value) =>
                controller.setPurchased(item.id, value ?? false),
            title: Text(
              item.name,
              style: theme.textTheme.bodyLarge?.copyWith(
                decoration: item.purchased ? TextDecoration.lineThrough : null,
                color: item.purchased
                    ? theme.colorScheme.onSurfaceVariant
                    : theme.colorScheme.onSurface,
              ),
            ),
            subtitle: Text(
              item.quantityLabel.isEmpty ? 'Custom item' : item.quantityLabel,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
        IconButton(
          tooltip: 'Remove ${item.name}',
          onPressed: () => _removeItem(controller, item),
          icon: Icon(
            Icons.close_rounded,
            size: 20,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller();
    final theme = Theme.of(context);
    final expandedDuo = DuoLayout.hasExpandedLandscape(context);
    final currentPresentation =
        theme.platform == TargetPlatform.android ||
        (theme.platform == TargetPlatform.iOS &&
            (widget.user ?? DigiGymSession.currentUser)?.isDemo != true);
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: workoutAppBar(
        context,
        title: 'Groceries',
        large: true,
        lowerOnExpandedDuo: true,
        centerTitle:
            DuoLayout.hasSideNavigation(context) ||
                DuoLayout.usesCompactTitles(context)
            ? false
            : null,
      ),
      body: SafeArea(
        top: false,
        bottom: expandedDuo && Theme.of(context).platform != TargetPlatform.iOS,
        minimum: EdgeInsets.only(
          bottom:
              expandedDuo && Theme.of(context).platform != TargetPlatform.iOS
              ? MediaQuery.systemGestureInsetsOf(context).bottom
              : 0,
        ),
        child: AnimatedBuilder(
          animation: controller,
          builder: (context, _) {
            final items = controller.items;
            final purchased = controller.purchasedCount;
            if (expandedDuo && !currentPresentation) {
              return _DuoShoppingWorkspace(
                key: ValueKey(controller.accountKey),
                items: items,
                purchased: purchased,
                addItem: () => _addItem(controller),
                itemRow: (item) => _itemRow(context, controller, item),
              );
            }
            if (currentPresentation) {
              return _CurrentShoppingWorkspace(
                key: ValueKey(controller.accountKey),
                items: items,
                purchased: purchased,
                addItem: () => _addItem(controller),
                itemRow: (item) => _itemRow(
                  context,
                  controller,
                  item,
                  selectionColor: theme.brightness == Brightness.dark
                      ? DigiGymDarkColors.loginGreen
                      : null,
                ),
              );
            }
            final summary = DashboardGlassCard(
              key: const ValueKey('grocery-summary'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'YOUR GROCERY LIST',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      letterSpacing: 1.1,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '$purchased / ${items.length} items purchased',
                    style: theme.textTheme.titleLarge,
                    key: const ValueKey('grocery-purchased-count'),
                  ),
                  const SizedBox(height: 12),
                  _groceryProgress(context, purchased, items.length),
                  const SizedBox(height: 12),
                  Text(
                    'Your shopping list is based on your recommended meals.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _sessionNotice,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontSize: 11,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            );
            final addItem = OutlinedButton.icon(
              key: const ValueKey('grocery-add'),
              style: OutlinedButton.styleFrom(
                foregroundColor: DigiGymSurfaces.of(context).accent,
                minimumSize: const Size(48, 48),
                padding: const EdgeInsets.all(12),
              ),
              onPressed: () => _addItem(controller),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add item'),
            );
            final categoryCards = [
              for (final category in GroceryCategory.values)
                if (items.any((item) => item.category == category))
                  Column(
                    key: ValueKey('grocery-category-${category.name}'),
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 24),
                      Text(
                        category.label,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 10),
                      DashboardGlassCard(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 4,
                        ),
                        child: Column(
                          children: [
                            for (final item in items.where(
                              (item) => item.category == category,
                            ))
                              _itemRow(context, controller, item),
                          ],
                        ),
                      ),
                    ],
                  ),
            ];
            return ListView(
              key: PageStorageKey(('groceries', controller.accountKey)),
              padding: EdgeInsets.fromLTRB(
                20,
                20,
                20,
                20 + MediaQuery.paddingOf(context).bottom,
              ),
              children: [
                if (DuoLayout.hasSideNavigation(context))
                  DuoColumns(
                    first: summary,
                    second: Align(
                      alignment: Alignment.centerLeft,
                      child: addItem,
                    ),
                    firstMin: 340,
                    secondMin: 320,
                    stackedGap: 16,
                  )
                else ...[
                  summary,
                  const SizedBox(height: 16),
                  addItem,
                ],
                if (items.isEmpty) ...[
                  const SizedBox(height: 20),
                  const DashboardGlassCard(
                    key: ValueKey('groceries-empty'),
                    child: Text(
                      'Your grocery list is empty. Add an item, or review your meal preferences.',
                    ),
                  ),
                ],
                if (DuoLayout.hasSideNavigation(context) &&
                    categoryCards.isNotEmpty)
                  DuoCardGrid(cards: categoryCards, spacing: 0)
                else
                  ...categoryCards,
              ],
            );
          },
        ),
      ),
    );
  }
}

const _sessionNotice = 'Changes are saved for this session only.';

Widget _groceryProgress(BuildContext context, int purchased, int total) =>
    LinearProgressIndicator(
      value: total == 0 ? 0 : purchased / total,
      backgroundColor: DigiGymScreenTheme.isLight(context)
          ? DigiGymSurfaces.light.progressTrack
          : null,
      semanticsLabel: 'Grocery purchases: $purchased of $total items',
      borderRadius: BorderRadius.circular(8),
      minHeight: 5,
    );

enum _PurchaseFilter {
  all('All'),
  toBuy('To Buy'),
  purchased('Purchased');

  const _PurchaseFilter(this.label);
  final String label;

  bool includes(GroceryItem item) => switch (this) {
    all => true,
    toBuy => !item.purchased,
    purchased => item.purchased,
  };
}

class _CurrentShoppingWorkspace extends StatefulWidget {
  final List<GroceryItem> items;
  final int purchased;
  final Future<GroceryItem?> Function() addItem;
  final Widget Function(GroceryItem) itemRow;

  const _CurrentShoppingWorkspace({
    super.key,
    required this.items,
    required this.purchased,
    required this.addItem,
    required this.itemRow,
  });

  @override
  State<_CurrentShoppingWorkspace> createState() =>
      _CurrentShoppingWorkspaceState();
}

class _CurrentShoppingWorkspaceState extends State<_CurrentShoppingWorkspace> {
  GroceryCategory? _category;
  _PurchaseFilter _filter = _PurchaseFilter.all;

  Future<void> _addItem() async {
    final item = await widget.addItem();
    if (!mounted || item == null) return;
    // Keep the newly added item visible without changing any purchase state.
    setState(() {
      if (_category != null) _category = item.category;
      if (!_filter.includes(item)) _filter = _PurchaseFilter.all;
    });
  }

  Widget _chip({
    required Key key,
    required String label,
    required bool selected,
    required VoidCallback onSelected,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final accent = theme.brightness == Brightness.dark
        ? DigiGymDarkColors.loginGreen
        : colors.primary;
    return ChoiceChip(
      key: key,
      label: Text(label),
      selected: selected,
      selectedColor: accent.withValues(alpha: .13),
      backgroundColor: colors.onSurface.withValues(alpha: .035),
      side: BorderSide(
        color: selected
            ? accent.withValues(alpha: .45)
            : colors.onSurface.withValues(alpha: .12),
      ),
      labelStyle: theme.textTheme.labelLarge?.copyWith(
        color: selected ? accent : colors.onSurfaceVariant,
        fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
      ),
      showCheckmark: false,
      onSelected: (_) => onSelected(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final accent = theme.brightness == Brightness.dark
        ? DigiGymDarkColors.loginGreen
        : colors.primary;
    final groups = <GroceryCategory, List<GroceryItem>>{
      for (final category in GroceryCategory.values)
        if (category == _category ||
            widget.items.any((item) => item.category == category))
          category: widget.items
              .where((item) => item.category == category)
              .toList(),
    };
    final shown = <GroceryCategory, List<GroceryItem>>{
      for (final entry in groups.entries)
        if ((_category == null || entry.key == _category) &&
            entry.value.any(_filter.includes))
          entry.key: entry.value.where(_filter.includes).toList(),
    };
    final emptyText = widget.items.isEmpty
        ? 'Your grocery list is empty. Add an item, or review your meal preferences.'
        : _filter == _PurchaseFilter.purchased
        ? 'No purchased items${_category == null ? ' yet' : ' in ${_category!.label}'}.'
        : _filter == _PurchaseFilter.toBuy
        ? 'No items left to buy${_category == null ? '' : ' in ${_category!.label}'}.'
        : 'No items in ${_category?.label ?? 'your shopping list'}.';
    PopupMenuItem<String> categoryChoice(GroceryCategory? category, int count) {
      final selected = category == _category;
      return PopupMenuItem<String>(
        key: ValueKey(
          category == null
              ? 'grocery-category-all'
              : 'grocery-category-${category.name}-filter',
        ),
        value: category?.name ?? 'all',
        child: Semantics(
          selected: selected,
          child: Row(
            children: [
              SizedBox(
                width: 28,
                child: selected
                    ? Icon(Icons.check_rounded, size: 20, color: accent)
                    : null,
              ),
              Expanded(
                child: Text(
                  '${category?.label ?? 'All Items'} ($count)',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: selected ? accent : colors.onSurface,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final statusFilters = SingleChildScrollView(
      key: const ValueKey('grocery-status-filters'),
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final status in _PurchaseFilter.values) ...[
            if (status != _PurchaseFilter.all) const SizedBox(width: 8),
            _chip(
              key: ValueKey('grocery-filter-${status.name}'),
              label: status.label,
              selected: _filter == status,
              onSelected: () => setState(() => _filter = status),
            ),
          ],
        ],
      ),
    );
    final categoryMenu = Semantics(
      key: const ValueKey('grocery-category-filter-state'),
      selected: _category != null,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: _category == null
              ? colors.onSurface.withValues(alpha: .035)
              : accent.withValues(alpha: .13),
          border: Border.all(
            color: _category == null
                ? colors.onSurface.withValues(alpha: .12)
                : accent.withValues(alpha: .45),
          ),
        ),
        child: SizedBox.square(
          dimension: 48,
          child: PopupMenuButton<String>(
            key: const ValueKey('grocery-category-menu'),
            tooltip: 'Category: ${_category?.label ?? 'All Items'}',
            icon: Badge(
              isLabelVisible: _category != null,
              backgroundColor: accent,
              child: Icon(
                Icons.filter_list_rounded,
                color: _category == null ? colors.onSurfaceVariant : accent,
              ),
            ),
            onSelected: (value) => setState(() {
              _category = value == 'all'
                  ? null
                  : GroceryCategory.values.byName(value);
            }),
            itemBuilder: (_) => [
              categoryChoice(null, widget.items.length),
              for (final entry in groups.entries)
                categoryChoice(entry.key, entry.value.length),
            ],
          ),
        ),
      ),
    );
    final summary = GroceryShoppingCard(
      key: const ValueKey('grocery-summary'),
      purchased: widget.purchased,
      total: widget.items.length,
      onAddItem: _addItem,
      sessionNotice: _sessionNotice,
    );
    final children = <Widget>[
      summary,
      const SizedBox(height: 12),
      Row(
        children: [
          Expanded(child: statusFilters),
          const SizedBox(width: 8),
          categoryMenu,
        ],
      ),
      if (shown.isEmpty) ...[
        const SizedBox(height: 12),
        DashboardGlassCard(
          key: const ValueKey('groceries-empty'),
          child: Text(emptyText),
        ),
      ],
      for (final entry in shown.entries) ...[
        SizedBox(height: _category == null ? 20 : 12),
        if (_category == null) ...[
          Text(
            entry.key.label,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
        ],
        DashboardGlassCard(
          key: ValueKey('grocery-category-${entry.key.name}'),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Column(
            children: [for (final item in entry.value) widget.itemRow(item)],
          ),
        ),
      ],
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = DuoLayout.columns(
          context,
          constraints.maxWidth - 40,
          firstMin: 300,
          secondMin: 320,
          firstFraction: .43,
        );
        if (columns == null) {
          return ListView(
            key: const PageStorageKey('android-shopping-list'),
            padding: EdgeInsets.fromLTRB(
              20,
              20,
              20,
              20 + MediaQuery.paddingOf(context).bottom,
            ),
            children: children,
          );
        }
        return Padding(
          key: const ValueKey('duo-shopping-workspace'),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: DuoColumns(
            firstMin: 300,
            secondMin: 320,
            firstFraction: .43,
            fillHeight: true,
            first: ListView(
              primary: false,
              key: const PageStorageKey('duo-shopping-controls'),
              padding: const EdgeInsets.symmetric(vertical: 20),
              children: [
                summary,
                const SizedBox(height: 12),
                if (DuoLayout.poseOf(context) == DuoPose.expandedLandscape)
                  for (final entry in <MapEntry<GroceryCategory?, int>>[
                    MapEntry(null, widget.items.length),
                    for (final group in groups.entries)
                      MapEntry(group.key, group.value.length),
                  ])
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: ListTile(
                        key: ValueKey(
                          'grocery-sidebar-${entry.key?.name ?? 'all'}',
                        ),
                        minTileHeight: 44,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        selected: _category == entry.key,
                        selectedTileColor: accent.withValues(alpha: .1),
                        selectedColor: accent,
                        title: Text(entry.key?.label ?? 'All Items'),
                        trailing: Text('${entry.value}'),
                        onTap: () => setState(() => _category = entry.key),
                      ),
                    )
                else
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _category?.label ?? 'All Items',
                          style: theme.textTheme.titleMedium,
                        ),
                      ),
                      categoryMenu,
                    ],
                  ),
              ],
            ),
            second: ListView(
              primary: false,
              key: const PageStorageKey('duo-shopping-items'),
              padding: EdgeInsets.only(
                top: 20,
                bottom: 20 + MediaQuery.paddingOf(context).bottom,
              ),
              children: [
                Text(
                  'Shopping List',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 12),
                statusFilters,
                ...children.skip(3),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _DuoShoppingWorkspace extends StatefulWidget {
  const _DuoShoppingWorkspace({
    super.key,
    required this.items,
    required this.purchased,
    required this.addItem,
    required this.itemRow,
  });

  final List<GroceryItem> items;
  final int purchased;
  final Future<GroceryItem?> Function() addItem;
  final Widget Function(GroceryItem) itemRow;

  @override
  State<_DuoShoppingWorkspace> createState() => _DuoShoppingWorkspaceState();
}

class _DuoShoppingWorkspaceState extends State<_DuoShoppingWorkspace> {
  GroceryCategory? _category;
  _PurchaseFilter _filter = _PurchaseFilter.all;

  Future<void> _addItem() async {
    final item = await widget.addItem();
    if (!mounted || item == null) return;
    setState(() {
      if (_category != null) _category = item.category;
      if (!_filter.includes(item)) _filter = _PurchaseFilter.all;
    });
  }

  Widget _categoryButton(GroceryCategory? category, int count, bool selected) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final radius = BorderRadius.circular(12);
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected
            ? colors.primary.withValues(alpha: .13)
            : Colors.transparent,
        borderRadius: radius,
        child: InkWell(
          key: ValueKey('duo-grocery-category-${category?.name ?? 'all'}'),
          borderRadius: radius,
          onTap: () => setState(() => _category = category),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      category?.label ?? 'All Items',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: selected ? FontWeight.w600 : null,
                        color: selected ? colors.primary : colors.onSurface,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '$count',
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: selected
                          ? colors.primary
                          : colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _overview(
    Map<GroceryCategory, List<GroceryItem>> groups,
    GroceryCategory? category,
  ) {
    final theme = Theme.of(context);
    final secondary = theme.colorScheme.onSurfaceVariant;
    final total = widget.items.length;
    return DashboardGlassCard(
      key: const ValueKey('duo-grocery-overview'),
      padding: EdgeInsets.zero,
      child: ListView(
        key: const ValueKey('duo-grocery-overview-scroll'),
        primary: false,
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'YOUR SHOPPING LIST',
            style: theme.textTheme.labelMedium?.copyWith(
              color: secondary,
              letterSpacing: 1.1,
            ),
          ),
          const SizedBox(height: 8),
          Semantics(
            label: '${widget.purchased} of $total items purchased',
            excludeSemantics: true,
            child: Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  '${widget.purchased} / $total',
                  key: const ValueKey('grocery-purchased-count'),
                  style: theme.textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  'items purchased',
                  style: theme.textTheme.bodySmall?.copyWith(color: secondary),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          _groceryProgress(context, widget.purchased, total),
          const SizedBox(height: 16),
          FilledButton.icon(
            key: const ValueKey('grocery-add'),
            style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
            onPressed: _addItem,
            icon: const Icon(Icons.add_rounded),
            label: const Text('Add item'),
          ),
          const SizedBox(height: 12),
          const Divider(),
          const SizedBox(height: 8),
          Text('Categories', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          _categoryButton(null, total, category == null),
          for (final entry in groups.entries)
            _categoryButton(
              entry.key,
              entry.value.length,
              category == entry.key,
            ),
          const SizedBox(height: 12),
          Text(
            _sessionNotice,
            style: theme.textTheme.bodySmall?.copyWith(color: secondary),
          ),
        ],
      ),
    );
  }

  Widget _shoppingList(
    Map<GroceryCategory, List<GroceryItem>> groups,
    GroceryCategory? category,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final shown = <GroceryCategory, List<GroceryItem>>{};
    for (final entry in groups.entries) {
      if (category != null && entry.key != category) continue;
      final matching = entry.value.where(_filter.includes).toList();
      if (matching.isNotEmpty) shown[entry.key] = matching;
    }
    return DashboardGlassCard(
      key: const ValueKey('duo-grocery-list'),
      padding: EdgeInsets.zero,
      child: Material(
        type: MaterialType.transparency,
        child: ListView(
          // A filter change starts at the top of that list. Toggling a
          // checkbox in All keeps the same viewport and item order.
          key: ValueKey(('duo-grocery-list-scroll', category, _filter)),
          primary: false,
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
          children: [
            Semantics(
              header: true,
              child: Text(
                category?.label ?? 'All Items',
                key: const ValueKey('duo-grocery-list-heading'),
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final status in _PurchaseFilter.values)
                  ChoiceChip(
                    key: ValueKey('duo-grocery-filter-${status.name}'),
                    label: Text(status.label),
                    selected: status == _filter,
                    selectedColor: colors.primary.withValues(alpha: .13),
                    labelStyle: theme.textTheme.labelLarge?.copyWith(
                      color: status == _filter
                          ? colors.primary
                          : colors.onSurface,
                    ),
                    showCheckmark: false,
                    onSelected: (_) => setState(() => _filter = status),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            if (shown.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: Text(
                  widget.items.isEmpty
                      ? 'Your grocery list is empty. Add an item, or review your meal preferences.'
                      : _filter == _PurchaseFilter.purchased
                      ? 'No purchased items yet.'
                      : 'No items left to buy.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
            for (final entry in shown.entries) ...[
              if (category == null)
                Padding(
                  padding: const EdgeInsets.only(top: 12, bottom: 2),
                  child: Semantics(
                    header: true,
                    child: Text(
                      entry.key.label,
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: colors.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              for (final (index, item) in entry.value.indexed) ...[
                if (index > 0) const Divider(height: 1),
                widget.itemRow(item),
              ],
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final groups = <GroceryCategory, List<GroceryItem>>{};
    for (final item in widget.items) {
      (groups[item.category] ??= []).add(item);
    }
    final category = groups.containsKey(_category) ? _category : null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: DuoLayout.columnGap,
        children: [
          Expanded(flex: 34, child: _overview(groups, category)),
          Expanded(flex: 66, child: _shoppingList(groups, category)),
        ],
      ),
    );
  }
}

class _CustomGroceryDialog extends StatefulWidget {
  final GroceryListController controller;
  const _CustomGroceryDialog({required this.controller});
  @override
  State<_CustomGroceryDialog> createState() => _CustomGroceryDialogState();
}

class _CustomGroceryDialogState extends State<_CustomGroceryDialog> {
  final _name = TextEditingController();
  final _amount = TextEditingController();
  final _form = GlobalKey<FormState>();
  IngredientUnit _unit = IngredientUnit.item;
  GroceryCategory _category = GroceryCategory.pantry;
  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => DigiGymDialog(
    title: 'Add grocery item',
    translucentSurface: DigiGymScreenTheme.isLight(context),
    content: Form(
      key: _form,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextFormField(
            key: const ValueKey('grocery-custom-name'),
            controller: _name,
            autofocus: true,
            maxLength: 80,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Item name'),
            validator: (value) =>
                (value ?? '').trim().isEmpty ? 'Enter an item name.' : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            key: const ValueKey('grocery-custom-quantity'),
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Quantity (optional)'),
            validator: (value) {
              if ((value ?? '').trim().isEmpty) return null;
              final parsed = double.tryParse(value!.trim());
              return parsed == null ||
                      !parsed.isFinite ||
                      parsed <= 0 ||
                      !IngredientQuantity(parsed, _unit).baseAmount.isFinite
                  ? 'Enter a positive quantity.'
                  : null;
            },
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<IngredientUnit>(
            initialValue: _unit,
            isExpanded: true,
            itemHeight: null,
            decoration: const InputDecoration(labelText: 'Unit'),
            items: const [
              DropdownMenuItem(
                value: IngredientUnit.item,
                child: Text('Items'),
              ),
              DropdownMenuItem(
                value: IngredientUnit.ounce,
                child: Text('Ounces (oz)'),
              ),
              DropdownMenuItem(
                value: IngredientUnit.fluidOunce,
                child: Text('Fluid ounces (fl oz)'),
              ),
            ],
            onChanged: (value) => setState(() => _unit = value!),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<GroceryCategory>(
            initialValue: _category,
            isExpanded: true,
            itemHeight: null,
            decoration: const InputDecoration(labelText: 'Category'),
            items: [
              for (final value in GroceryCategory.values)
                DropdownMenuItem(value: value, child: Text(value.label)),
            ],
            onChanged: (value) => setState(() => _category = value!),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () {
          if (!_form.currentState!.validate()) return;
          final quantity = double.tryParse(_amount.text.trim());
          final item = widget.controller.addCustom(
            _name.text,
            quantity: quantity == null
                ? null
                : IngredientQuantity(quantity, _unit),
            category: _category,
          );
          Navigator.pop(context, item);
        },
        child: const Text('Add item'),
      ),
    ],
  );
}

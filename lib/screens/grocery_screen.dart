import '../config/platform_features.dart';

import 'package:serverpod_auth_idp_flutter/serverpod_auth_idp_flutter.dart'
    show FlutterSecureKeyValueStorage;

import 'dart:async';

import 'package:flutter/material.dart';

import '../data/grocery_catalog.dart';
import '../models/grocery_item.dart';
import '../models/meal.dart';
import '../models/saved_grocery_list.dart';
import '../models/session.dart';
import '../models/user_profile.dart';
import '../services/grocery_list_controller.dart';
import '../services/nutrition_controller.dart';
import '../widgets/grocery_list_options.dart';
import '../widgets/digigym_atmospheric_background.dart';
import 'add_groceries_screen.dart';
import 'grocery_item_editor.dart';
import 'grocery_library_view.dart';
import 'saved_grocery_lists_screen.dart';
import 'saved_grocery_list_detail_screen.dart';
import '../theme/digigym_dashboard_theme.dart';
import '../theme/digigym_screen_theme.dart';
import '../theme/groceries_theme.dart';
import '../widgets/grocery_empty_state.dart';
import '../widgets/dashboard_glass_card.dart';
import '../widgets/grocery_shopping_card.dart';
import '../widgets/workout_app_bar.dart';
import '../widgets/duo_layout.dart';

enum _GrocerySection { list, library, savedLists }

class GroceryScreen extends StatefulWidget {
  final GroceryListController? controller;
  final UserProfile? user;
  final NutritionController? nutrition;
  const GroceryScreen({super.key, this.controller, this.user, this.nutrition});
  @override
  State<GroceryScreen> createState() => _GroceryScreenState();
}

class _GroceryScreenState extends State<GroceryScreen> {
  GroceryListController? _owned;
  Timer? _snackBarTimer;
  final _catalogSession = GroceryCatalogSession();
  bool _catalogOpen = false, _catalogSyncScheduled = false;
  Route<GroceryItem>? _catalogRoute;
  Route<void>? _savedListsRoute;
  Route<void>? _savedListDetailRoute;
  String? _selectedSavedListId;
  String? _savedSelectionAccount;
  bool _savedListDetailOpen = false;
  bool? _savedWasInline;
  _GrocerySection _section = _GrocerySection.list;
  bool get _duo =>
      (DigiGymFeatures.androidPresentation(context) ||
          (Theme.of(context).platform == TargetPlatform.iOS &&
              DuoLayout.poseOf(context) != null)) &&
      (widget.user ?? DigiGymSession.currentUser)?.isDemo != true;
  bool get _inlineCatalog => _duo && DuoLayout.hasExpandedLandscape(context);
  bool get _savedListsTab =>
      _duo && DigiGymFeatures.compactPresentation(context);

  @override
  void initState() {
    super.initState();
    _catalogSession.addListener(_scheduleCatalogPresentation);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _scheduleCatalogPresentation();
  }

  void _scheduleCatalogPresentation() {
    if (_catalogSyncScheduled) return;
    _catalogSyncScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _catalogSyncScheduled = false;
      if (!mounted) return;
      final navigator = Navigator.of(context);
      final controller = _controller();
      // A ready controller may predate a hot-reloaded library-default version.
      // The existing refresh is additive, account-scoped and a no-op once saved.
      if (_duo && controller.needsCatalogRefresh) {
        unawaited(controller.refreshCatalogLibrary());
      }
      final accountChanged =
          _savedSelectionAccount != null &&
          _savedSelectionAccount != controller.accountKey;
      _savedSelectionAccount = controller.accountKey;
      if (accountChanged) {
        _selectedSavedListId = null;
        _savedListDetailOpen = false;
      }
      final selected = _savedSelection(controller);
      if (_selectedSavedListId != selected?.id) {
        setState(() => _selectedSavedListId = selected?.id);
      }
      if (selected == null || _section != _GrocerySection.savedLists) {
        _savedListDetailOpen = false;
      }
      final restoring = _savedWasInline == true && !_inlineCatalog;
      _savedWasInline = _inlineCatalog;
      if (_savedListDetailRoute != null &&
          (_inlineCatalog || !_savedListDetailOpen || accountChanged)) {
        final route = _savedListDetailRoute!;
        _savedListDetailRoute = null;
        // Resolve posture presentation like Workout/Meals, without Back.
        if (route.isActive) navigator.removeRoute(route);
      }
      if (_savedListsRoute != null &&
          (_inlineCatalog ||
              _savedListsTab ||
              _section != _GrocerySection.savedLists ||
              accountChanged)) {
        final route = _savedListsRoute!;
        _savedListsRoute = null;
        if (route.isActive) navigator.removeRoute(route);
      }
      if (_section == _GrocerySection.savedLists &&
          !_inlineCatalog &&
          !_savedListsTab &&
          _savedListsRoute == null) {
        final route = _savedPageRoute(
          immediate: restoring,
          settings: const RouteSettings(name: '/groceries/saved-lists'),
          builder: (_) => DuoSafeRoute(
            child: Theme(
              data: GroceriesTheme.apply(
                context,
                DigiGymScreenTheme.route(context),
              ),
              child: DigiGymAtmosphericBackground(
                child: SavedGroceryListsScreen(
                  controller: controller,
                  onLoaded: () => _selectSection(_GrocerySection.list),
                  onSelected: _selectSavedList,
                ),
              ),
            ),
          ),
        );
        _savedListsRoute = route;
        unawaited(
          navigator.push(route).then((_) {
            if (!mounted || _savedListsRoute != route) return;
            _savedListsRoute = null;
            _selectSection(_GrocerySection.list);
          }),
        );
      }
      if (_section == _GrocerySection.savedLists &&
          !_inlineCatalog &&
          _savedListDetailOpen &&
          selected != null &&
          _savedListDetailRoute == null) {
        final route = _savedPageRoute(
          immediate: restoring,
          settings: RouteSettings(
            name: '/groceries/saved-lists/detail',
            arguments: selected.id,
          ),
          builder: (_) => AnimatedBuilder(
            animation: controller,
            builder: (context, _) {
              final list = _savedSelection(controller);
              return list == null
                  ? const SizedBox.shrink()
                  : SavedGroceryListDetailScreen(
                      list: list,
                      actions: SavedGroceryListActions(
                        controller: controller,
                        list: list,
                        onLoaded: () => _selectSection(_GrocerySection.list),
                      ),
                    );
            },
          ),
        );
        _savedListDetailRoute = route;
        unawaited(
          navigator.push(route).then((_) {
            if (!mounted || _savedListDetailRoute != route) return;
            setState(() {
              _savedListDetailRoute = null;
              _savedListDetailOpen = false;
            });
          }),
        );
      }
      if (!_catalogOpen) return;
      if (_inlineCatalog) {
        final route = _catalogRoute;
        if (route != null) {
          // Remove only our catalog page, even if its quantity form is on top.
          // The existing form route and shared catalog session stay alive.
          _catalogRoute = null;
          navigator.removeRoute(route);
          setState(() {});
        }
      } else if (_catalogRoute == null && !_catalogSession.busy) {
        final theme = DigiGymScreenTheme.route(context);
        final route = MaterialPageRoute<GroceryItem>(
          settings: const RouteSettings(name: '/groceries/add'),
          builder: (_) => DuoSafeRoute(
            child: Theme(
              data: theme,
              child: DigiGymAtmosphericBackground(
                child: AddGroceriesScreen(
                  controller: _controller(),
                  session: _catalogSession,
                ),
              ),
            ),
          ),
        );
        _catalogRoute = route;
        unawaited(
          navigator.push(route).then((_) {
            if (!mounted || _catalogRoute != route) return;
            setState(() {
              _catalogRoute = null;
              _catalogOpen = false;
            });
          }),
        );
      }
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  void _closeCatalog() {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _catalogOpen = false);
  }

  void _selectSection(_GrocerySection section) {
    setState(() {
      _section = section;
      if (section == _GrocerySection.savedLists && _inlineCatalog) {
        _savedListDetailOpen = _savedSelection(_controller()) != null;
      }
    });
    _scheduleCatalogPresentation();
  }

  SavedGroceryList? _savedSelection(GroceryListController controller) =>
      controller.savedLists
          .where((list) => list.id == _selectedSavedListId)
          .firstOrNull ??
      controller.savedLists.firstOrNull;

  void _selectSavedList(SavedGroceryList list) {
    if (!mounted ||
        !_controller().savedLists.any((saved) => saved.id == list.id)) {
      return;
    }
    setState(() {
      _selectedSavedListId = list.id;
      _savedListDetailOpen = true;
    });
    _scheduleCatalogPresentation();
  }

  Route<void> _savedPageRoute({
    required RouteSettings settings,
    required WidgetBuilder builder,
    bool immediate = false,
  }) => immediate
      ? PageRouteBuilder<void>(
          settings: settings,
          transitionDuration: Duration.zero,
          reverseTransitionDuration: Duration.zero,
          pageBuilder: (context, _, _) => builder(context),
        )
      : MaterialPageRoute<void>(settings: settings, builder: builder);

  @override
  void dispose() {
    _snackBarTimer?.cancel();
    _owned?.dispose();
    _catalogSession.removeListener(_scheduleCatalogPresentation);
    _catalogSession.dispose();
    super.dispose();
  }

  GroceryListController _controller() {
    if (widget.controller case final controller?) return controller;
    final profile = widget.user ?? DigiGymSession.currentUser;
    final account =
        profile?.accountId ??
        'session:${profile?.email.trim().toLowerCase() ?? ''}';
    if (_owned?.accountKey != account) {
      _owned?.dispose();
      _owned = GroceryListController(
        accountKey: account,
        storage: profile?.accountId == null || profile?.isDemo == true
            ? null
            : FlutterSecureKeyValueStorage(null),
      );
      unawaited(_owned!.initialize());
    }
    return _owned!;
  }

  Future<GroceryItem?> _addItem(GroceryListController controller) async {
    if (_duo) {
      return showGroceryItemEditor(
        context,
        controller,
        saveToLibrary: _section == _GrocerySection.library,
      );
    }
    final previous = {for (final item in controller.items) item.id: item};
    final selected = await openAddGroceries(context, controller);
    return selected ??
        controller.items
            .where((item) => !identical(previous[item.id], item))
            .lastOrNull;
  }

  void _removeItem(GroceryListController controller, GroceryItem item) {
    controller.remove(item.id);
    _snackBarTimer?.cancel();
    final messenger = ScaffoldMessenger.of(context);
    // The latest removal owns Undo. Do not leave an older queued notice whose
    // controller could be closed after it has already left the messenger.
    messenger.clearSnackBars();
    messenger.removeCurrentSnackBar();
    final notice = messenger.showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 5),
        content: const Text('Grocery item removed'),
        action: SnackBarAction(
          label: 'Undo',
          textColor: GroceriesTheme.sageAccentOf(context),
          onPressed: () => controller.restore(item),
        ),
      ),
    );
    var open = true;
    unawaited(notice.closed.then((_) => open = false));
    _snackBarTimer = Timer(const Duration(seconds: 5), () {
      if (mounted && open) notice.close();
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
        Checkbox(
          key: ValueKey('grocery-check-${item.id}'),
          value: item.purchased,
          activeColor: selectionColor,
          semanticLabel: 'Check off ${item.name}',
          onChanged: (value) =>
              controller.setPurchased(item.id, value ?? false),
        ),
        Expanded(
          child: ListTile(
            key: ValueKey('grocery-edit-${item.id}'),
            contentPadding: EdgeInsets.zero,
            dense: true,
            onTap: () => showGroceryItemEditor(context, controller, item: item),
            title: Text(
              item.name,
              style: theme.textTheme.bodyLarge?.copyWith(
                decoration: item.purchased ? TextDecoration.lineThrough : null,
                color: item.purchased
                    ? theme.colorScheme.onSurfaceVariant
                    : DigiGymDashboardTheme.primaryTextOf(context),
              ),
            ),
            subtitle: Text(
              item.quantityLabel.isEmpty
                  ? 'Tap to set quantity'
                  : item.quantityLabel,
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
  Widget build(BuildContext context) =>
      GroceriesTheme(child: Builder(builder: _buildPage));

  Widget _buildPage(BuildContext context) {
    final controller = _controller();
    final theme = Theme.of(context);
    final expandedDuo = DuoLayout.hasExpandedLandscape(context);
    _scheduleCatalogPresentation();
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
            _scheduleCatalogPresentation();
            if (!controller.ready) {
              return Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(controller.error ?? 'Loading your shopping list…'),
                    if (controller.error != null)
                      TextButton(
                        onPressed: controller.retryLoad,
                        child: const Text('Retry'),
                      ),
                  ],
                ),
              );
            }
            final sourceActions = controller.error == null
                ? null
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(controller.error!),
                      TextButton(
                        onPressed: controller.retrySave,
                        child: const Text('Retry saving'),
                      ),
                    ],
                  );
            final items = controller.items;
            final purchased = controller.purchasedCount;
            if (expandedDuo && !currentPresentation) {
              return _DuoShoppingWorkspace(
                key: ValueKey(controller.accountKey),
                items: items,
                purchased: purchased,
                sourceActions: sourceActions,
                addItem: () => _addItem(controller),
                itemRow: (item) => _itemRow(context, controller, item),
              );
            }
            if (currentPresentation) {
              return _CurrentShoppingWorkspace(
                key: ValueKey(controller.accountKey),
                duo: _duo,
                section: _section,
                onSection: _selectSection,
                selectedSavedListId: _savedSelection(controller)?.id,
                onSavedListSelected: _selectSavedList,
                controller: controller,
                catalogSession: _catalogSession,
                catalog: _catalogOpen && _inlineCatalog && _catalogRoute == null
                    ? AddGroceriesScreen(
                        key: const ValueKey('grocery-inline-catalog'),
                        controller: controller,
                        embedded: true,
                        session: _catalogSession,
                        onClose: _closeCatalog,
                      )
                    : null,
                items: items,
                purchased: purchased,
                sourceActions: sourceActions,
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
                    'Your Shopping List',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    controller.storage == null
                        ? 'Local shopping list'
                        : 'Saved on this device',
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

const _sessionNotice = 'Saved on this device';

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
  final bool duo;
  final GroceryListController controller;
  final Widget? catalog;
  final GroceryCatalogSession catalogSession;
  final List<GroceryItem> items;
  final int purchased;
  final Widget? sourceActions;
  final Future<GroceryItem?> Function() addItem;
  final Widget Function(GroceryItem) itemRow;
  final _GrocerySection section;
  final ValueChanged<_GrocerySection> onSection;
  final String? selectedSavedListId;
  final ValueChanged<SavedGroceryList> onSavedListSelected;

  const _CurrentShoppingWorkspace({
    super.key,
    this.duo = false,
    required this.controller,
    required this.catalogSession,
    this.catalog,
    required this.items,
    required this.purchased,
    required this.sourceActions,
    required this.addItem,
    required this.itemRow,
    required this.section,
    required this.onSection,
    required this.selectedSavedListId,
    required this.onSavedListSelected,
  });

  @override
  State<_CurrentShoppingWorkspace> createState() =>
      _CurrentShoppingWorkspaceState();
}

class _CurrentShoppingWorkspaceState extends State<_CurrentShoppingWorkspace>
    with TickerProviderStateMixin {
  GroceryCategory? _category;
  GroceryCategory? _personalCategory;
  _PurchaseFilter _filter = _PurchaseFilter.all;
  List<_GrocerySection> get _compactSections =>
      widget.duo && DigiGymFeatures.compactPresentation(context)
      ? _GrocerySection.values
      : const [_GrocerySection.list, _GrocerySection.library];
  bool _syncingTabs = false;
  late TabController _tabs = _createTabs();

  TabController _createTabs() =>
      TabController(
        length: _compactSections.length,
        vsync: this,
        initialIndex: _compactSections
            .indexOf(widget.section)
            .clamp(0, _compactSections.length - 1),
      )..addListener(() {
        if (!_syncingTabs &&
            _compactSections.contains(widget.section) &&
            _compactSections[_tabs.index] != widget.section) {
          widget.onSection(_compactSections[_tabs.index]);
        }
      });

  void _syncTabCount() {
    if (_tabs.length == _compactSections.length) return;
    _tabs.dispose();
    _tabs = _createTabs();
  }

  @override
  void didUpdateWidget(_CurrentShoppingWorkspace oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncTabCount();
    if (oldWidget.section != widget.section &&
        _compactSections.contains(widget.section)) {
      _syncingTabs = true;
      _tabs.index = _compactSections.indexOf(widget.section);
      _syncingTabs = false;
    }
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _addItem() async {
    final item = await widget.addItem();
    if (!mounted || item == null || widget.duo) return;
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
    bool expandLabel = false,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final accent =
        GroceriesTheme.sageAccentOf(context) ??
        (theme.brightness == Brightness.dark
            ? DigiGymDarkColors.loginGreen
            : colors.primary);
    return ChoiceChip(
      key: key,
      label: expandLabel
          ? SizedBox(
              width: double.infinity,
              height: 20,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(label, maxLines: 1),
              ),
            )
          : Text(label),
      visualDensity: const VisualDensity(horizontal: -3, vertical: -1),
      materialTapTargetSize: MaterialTapTargetSize.padded,
      labelPadding: const EdgeInsets.symmetric(horizontal: 4),
      selected: selected,
      selectedColor: accent.withValues(alpha: .13),
      backgroundColor: colors.onSurface.withValues(alpha: .035),
      side: BorderSide(
        color: selected
            ? accent.withValues(alpha: .45)
            : colors.onSurface.withValues(alpha: .12),
      ),
      labelStyle:
          (expandLabel
                  ? theme.textTheme.labelMedium
                  : theme.textTheme.labelLarge)
              ?.copyWith(
                color: selected ? accent : colors.onSurfaceVariant,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
              ),
      showCheckmark: false,
      onSelected: (_) => onSelected(),
    );
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: widget.catalogSession,
    builder: (context, _) => _workspace(context),
  );

  Widget _workspace(BuildContext context) {
    // Native posture can change the compact tab count; recreate only the
    // controller, retaining the workspace's filters and selected saved list.
    _syncTabCount();
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final accent =
        GroceriesTheme.sageAccentOf(context) ??
        (theme.brightness == Brightness.dark
            ? DigiGymDarkColors.loginGreen
            : colors.primary);
    final browsing =
        widget.duo &&
        widget.catalog != null &&
        DuoLayout.hasExpandedLandscape(context);
    final personal = widget.controller.personalLibrary;
    final selectedSavedList =
        widget.controller.savedLists
            .where((list) => list.id == widget.selectedSavedListId)
            .firstOrNull ??
        widget.controller.savedLists.firstOrNull;
    final personalCounts = <GroceryCategory, int>{};
    for (final item in personal) {
      personalCounts.update(
        item.category,
        (count) => count + 1,
        ifAbsent: () => 1,
      );
    }
    final catalogCategories = <GroceryCategory>{
      ...groceryCatalog.map((entry) => entry.category),
      ...personal.map((entry) => entry.category),
    };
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
        ? '0 items\nYour shopping list is empty. Use Add Item to add groceries.'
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
                    color: selected
                        ? accent
                        : DigiGymDashboardTheme.primaryTextOf(context),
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
            if (status != _PurchaseFilter.all) const SizedBox(width: 4),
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
      child: Container(
        decoration: widget.duo
            ? null
            : BoxDecoration(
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
      sourceActions: widget.sourceActions,
      duoAdd: widget.duo,
      showAdd: widget.duo
          ? !browsing &&
                !DigiGymFeatures.compactPresentation(context) &&
                !DuoLayout.hasExpandedLandscape(context)
          : !DuoLayout.isOuterDisplay(context),
      compactAdd: DuoLayout.hasExpandedLandscape(context),
    );
    final trulyEmpty =
        widget.duo &&
        GroceriesTheme.usesCurrentPresentation(context) &&
        widget.controller.ready &&
        widget.items.isEmpty;
    List<Widget> itemCards() => <Widget>[
      if (shown.isEmpty && !trulyEmpty) ...[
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
            children: [
              for (final (index, item) in entry.value.indexed) ...[
                if (index > 0)
                  Divider(
                    key: ValueKey('grocery-divider-${item.id}'),
                    height: 1,
                    thickness: 1,
                    color: theme.dividerColor.withValues(
                      alpha: theme.dividerColor.a * .6,
                    ),
                  ),
                widget.itemRow(item),
              ],
            ],
          ),
        ),
      ],
    ];
    Widget shoppingItems({required bool primary}) => trulyEmpty
        ? CustomScrollView(
            key: const PageStorageKey('empty-shopping-items'),
            primary: primary,
            slivers: [
              SliverFillRemaining(
                hasScrollBody: false,
                child: Padding(
                  padding: EdgeInsets.only(
                    bottom: 20 + MediaQuery.paddingOf(context).bottom,
                  ),
                  child: const GroceryEmptyState.shopping(
                    key: ValueKey('groceries-empty'),
                  ),
                ),
              ),
            ],
          )
        : ListView(
            key: const PageStorageKey('folded-shopping-items'),
            primary: primary,
            padding: EdgeInsets.only(
              bottom: 20 + MediaQuery.paddingOf(context).bottom,
            ),
            children: itemCards(),
          );
    final filterRow = Row(
      key: const ValueKey('grocery-filter-row'),
      children: [
        Expanded(child: statusFilters),
        const SizedBox(width: 8),
        categoryMenu,
        if (widget.duo) ...[
          const SizedBox(width: 4),
          GroceryListOptions(
            controller: widget.controller,
            onSavedLists: () => widget.onSection(_GrocerySection.savedLists),
          ),
        ],
        if (!widget.duo && DuoLayout.isOuterDisplay(context)) ...[
          const SizedBox(width: 6),
          SizedBox.square(
            dimension: 48,
            child: IconButton.filled(
              key: const ValueKey('grocery-add'),
              tooltip: 'Add Item',
              style: IconButton.styleFrom(
                backgroundColor: accent,
                foregroundColor: theme.brightness == Brightness.dark
                    ? Colors.black
                    : Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: _addItem,
              icon: const Icon(Icons.add),
            ),
          ),
        ],
      ],
    );
    final children = <Widget>[
      summary,
      if (widget.duo && widget.sourceActions != null) widget.sourceActions!,
      const SizedBox(height: 12),
      filterRow,
      ...itemCards(),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = DuoLayout.columns(
          context,
          constraints.maxWidth - 40,
          firstMin: 300,
          secondMin: 320,
          firstFraction: .43,
          allowLargeText: widget.duo,
        );
        if (columns == null) {
          final Widget list =
              widget.duo && DigiGymFeatures.compactPresentation(context)
              ? _FoldedShoppingScroll(
                  child: NestedScrollView(
                    key: const PageStorageKey('android-shopping-list'),
                    headerSliverBuilder: (context, innerBoxIsScrolled) => [
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                        sliver: SliverToBoxAdapter(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              summary,
                              if (widget.sourceActions != null)
                                widget.sourceActions!,
                              const SizedBox(height: 12),
                            ],
                          ),
                        ),
                      ),
                    ],
                    body: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Material(
                            type: MaterialType.transparency,
                            child: filterRow,
                          ),
                          Expanded(
                            child: ClipRect(
                              child: Material(
                                type: MaterialType.transparency,
                                child: shoppingItems(primary: true),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              : ListView(
                  key: const PageStorageKey('android-shopping-list'),
                  padding: EdgeInsets.fromLTRB(
                    20,
                    20,
                    20,
                    20 + MediaQuery.paddingOf(context).bottom,
                  ),
                  children: children,
                );
          if (!widget.duo) return list;
          return Column(
            children: [
              DuoLayout.safePanel(
                context,
                TabBar(
                  key: const ValueKey('groceries-tabs'),
                  controller: _tabs,
                  labelPadding: const EdgeInsets.symmetric(horizontal: 6),
                  isScrollable:
                      MediaQuery.textScalerOf(context).scale(14) >
                      (_compactSections.length == 3 ? 17.5 : 21),
                  tabAlignment:
                      MediaQuery.textScalerOf(context).scale(14) >
                          (_compactSections.length == 3 ? 17.5 : 21)
                      ? TabAlignment.start
                      : TabAlignment.fill,
                  tabs: [
                    for (final section in _compactSections)
                      Tab(
                        key: ValueKey('grocery-tab-${section.name}'),
                        height: MediaQuery.textScalerOf(context).scale(16) + 28,
                        text: switch (section) {
                          _GrocerySection.list => 'Shopping List',
                          _GrocerySection.library => 'My Groceries',
                          _GrocerySection.savedLists => 'Saved Lists',
                        },
                      ),
                  ],
                ),
              ),
              Expanded(
                child: TabBarView(
                  controller: _tabs,
                  children: [
                    list,
                    _libraryView(),
                    if (_compactSections.contains(_GrocerySection.savedLists))
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: SavedGroceryListsScreen(
                          controller: widget.controller,
                          embedded: true,
                          onSelected: widget.onSavedListSelected,
                          onLoaded: () =>
                              widget.onSection(_GrocerySection.list),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          );
        }
        final stationarySummary =
            widget.duo && DuoLayout.hasExpandedLandscape(context);
        Widget leftPane(Widget sidebar) => stationarySummary
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 20),
                    child: summary,
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 44,
                    child: Row(
                      key: const ValueKey('grocery-section-navigation'),
                      children: [
                        for (final section in _GrocerySection.values) ...[
                          if (section != _GrocerySection.list)
                            const SizedBox(width: 6),
                          Expanded(
                            child: _chip(
                              key: ValueKey('grocery-section-${section.name}'),
                              label: switch (section) {
                                _GrocerySection.list => 'Shopping List',
                                _GrocerySection.library => 'My Groceries',
                                _GrocerySection.savedLists => 'Saved Lists',
                              },
                              selected: widget.section == section,
                              onSelected: () => widget.onSection(section),
                              expandLabel: true,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  Divider(
                    key: const ValueKey('grocery-sidebar-divider'),
                    height: 24,
                    thickness: 1,
                    color: theme.dividerColor,
                  ),
                  Expanded(
                    // Clip the Material that paints category ink as well as
                    // the scrolling tiles, keeping the surface transparent.
                    child: ClipRect(
                      child: Material(
                        type: MaterialType.transparency,
                        child: sidebar,
                      ),
                    ),
                  ),
                ],
              )
            : sidebar;
        return Padding(
          key: const ValueKey('duo-shopping-workspace'),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: DuoColumns(
            firstMin: 300,
            secondMin: 320,
            firstFraction: .43,
            fillHeight: true,
            first: leftPane(
              stationarySummary && widget.section == _GrocerySection.savedLists
                  ? SavedGroceryListsScreen(
                      controller: widget.controller,
                      embedded: true,
                      selectionMode: true,
                      selectedId: selectedSavedList?.id,
                      onSelected: widget.onSavedListSelected,
                      onLoaded: () => widget.onSection(_GrocerySection.list),
                    )
                  : ListView(
                      primary: false,
                      key: const PageStorageKey('duo-shopping-controls'),
                      padding: EdgeInsets.only(
                        top: stationarySummary ? 0 : 20,
                        bottom: 20,
                      ),
                      children: [
                        if (!stationarySummary) ...[
                          summary,
                          const SizedBox(height: 12),
                        ],
                        if (widget.duo && widget.sourceActions != null)
                          widget.sourceActions!,
                        if (browsing)
                          for (final category in <GroceryCategory?>[
                            null,
                            ...GroceryCategory.values.where(
                              catalogCategories.contains,
                            ),
                          ])
                            Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: ListTile(
                                key: ValueKey(
                                  'grocery-catalog-sidebar-${category?.name ?? 'all'}',
                                ),
                                minTileHeight: 44,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                selected:
                                    widget.catalogSession.category == category,
                                selectedTileColor: accent.withValues(alpha: .1),
                                selectedColor: accent,
                                title: Text(
                                  category?.label ?? 'All Categories',
                                ),
                                onTap: () => widget.catalogSession
                                    .selectCategory(category),
                              ),
                            )
                        else ...[
                          if (widget.duo && !stationarySummary)
                            for (final section in _GrocerySection.values)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: ListTile(
                                  key: ValueKey(
                                    'grocery-section-${section.name}',
                                  ),
                                  minTileHeight: 44,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  selected: widget.section == section,
                                  selectedTileColor: accent.withValues(
                                    alpha: .1,
                                  ),
                                  selectedColor: accent,
                                  title: Text(switch (section) {
                                    _GrocerySection.list => 'Shopping List',
                                    _GrocerySection.library => 'My Groceries',
                                    _GrocerySection.savedLists => 'Saved Lists',
                                  }),
                                  onTap: () => widget.onSection(section),
                                ),
                              ),
                          if (widget.duo &&
                              widget.section == _GrocerySection.library)
                            for (final category in <GroceryCategory?>[
                              null,
                              ...GroceryCategory.values.where(
                                personalCounts.containsKey,
                              ),
                            ])
                              ListTile(
                                key: ValueKey(
                                  'personal-sidebar-${category?.name ?? 'all'}',
                                ),
                                minTileHeight: 44,
                                selected: _personalCategory == category,
                                selectedTileColor: accent.withValues(alpha: .1),
                                selectedColor: accent,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                title: Text(
                                  category?.label ?? 'All Categories',
                                ),
                                trailing: Text(
                                  '${category == null ? personal.length : personalCounts[category] ?? 0}',
                                ),
                                onTap: () => setState(
                                  () => _personalCategory = category,
                                ),
                              )
                          else if ((!widget.duo ||
                                  widget.section == _GrocerySection.list) &&
                              DuoLayout.poseOf(context) ==
                                  DuoPose.expandedLandscape)
                            for (final entry
                                in <MapEntry<GroceryCategory?, int>>[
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
                                  selectedTileColor: accent.withValues(
                                    alpha: .1,
                                  ),
                                  selectedColor: accent,
                                  title: Text(entry.key?.label ?? 'All Items'),
                                  trailing: Text('${entry.value}'),
                                  onTap: () =>
                                      setState(() => _category = entry.key),
                                ),
                              )
                          else if (!widget.duo ||
                              widget.section == _GrocerySection.list)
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
                      ],
                    ),
            ),
            second: IndexedStack(
              index: widget.catalog != null
                  ? 3
                  : switch (widget.section) {
                      _GrocerySection.list => 0,
                      _GrocerySection.library => 1,
                      _GrocerySection.savedLists => 2,
                    },
              children: [
                if (stationarySummary)
                  NestedScrollView(
                    key: const PageStorageKey('unfolded-shopping-scroll'),
                    headerSliverBuilder: (context, innerBoxIsScrolled) => [
                      SliverPadding(
                        padding: const EdgeInsets.only(top: 20, bottom: 12),
                        sliver: SliverToBoxAdapter(
                          child: Text(
                            'Shopping List',
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                    body: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Material(
                          type: MaterialType.transparency,
                          child: Row(
                            key: const ValueKey('grocery-filter-row'),
                            children: [
                              Expanded(child: statusFilters),
                              const SizedBox(width: 4),
                              GroceryListOptions(
                                controller: widget.controller,
                                onSavedLists: () => widget.onSection(
                                  _GrocerySection.savedLists,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: ClipRect(
                            child: Material(
                              type: MaterialType.transparency,
                              child: trulyEmpty
                                  ? shoppingItems(primary: true)
                                  : ListView(
                                      key: const PageStorageKey(
                                        'duo-shopping-items',
                                      ),
                                      primary: true,
                                      padding: EdgeInsets.only(
                                        bottom:
                                            20 +
                                            MediaQuery.paddingOf(context)
                                                .bottom,
                                      ),
                                      children: itemCards(),
                                    ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  ListView(
                    primary: false,
                    key: const PageStorageKey('duo-shopping-items'),
                    padding: EdgeInsets.only(
                      top: 20,
                      bottom: 20 + MediaQuery.paddingOf(context).bottom,
                    ),
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Shopping List',
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          if (widget.duo)
                            GroceryListOptions(
                              controller: widget.controller,
                              onSavedLists: () =>
                                  widget.onSection(_GrocerySection.savedLists),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      statusFilters,
                      ...itemCards(),
                    ],
                  ),
                _libraryView(embedded: true),
                if (stationarySummary)
                  if (selectedSavedList != null)
                    SavedGroceryListDetailScreen(
                      list: selectedSavedList,
                      embedded: true,
                      actions: SavedGroceryListActions(
                        controller: widget.controller,
                        list: selectedSavedList,
                        onLoaded: () => widget.onSection(_GrocerySection.list),
                      ),
                    )
                  else
                    GroceriesTheme.usesCurrentPresentation(context)
                        ? const GroceryEmptyState.saved(
                            key: ValueKey('saved-lists-empty'),
                          )
                        : ListView(
                            primary: false,
                            padding: const EdgeInsets.only(top: 20),
                            children: const [Text('No saved lists yet.')],
                          )
                else
                  SavedGroceryListsScreen(
                    controller: widget.controller,
                    embedded: true,
                    onLoaded: () => widget.onSection(_GrocerySection.list),
                  ),
                widget.catalog ?? const SizedBox.shrink(),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _libraryView({bool embedded = false}) => GroceryLibraryView(
    controller: widget.controller,
    category: _personalCategory,
    onCategory: (category) => setState(() => _personalCategory = category),
    embedded: embedded,
    onAdd: () {
      widget.onSection(_GrocerySection.library);
      _addItem();
    },
  );
}

// Retain both coordinated scroll positions while the library tab is visible.
class _FoldedShoppingScroll extends StatefulWidget {
  const _FoldedShoppingScroll({required this.child});
  final Widget child;

  @override
  State<_FoldedShoppingScroll> createState() => _FoldedShoppingScrollState();
}

class _FoldedShoppingScrollState extends State<_FoldedShoppingScroll>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

class _DuoShoppingWorkspace extends StatefulWidget {
  const _DuoShoppingWorkspace({
    super.key,
    required this.items,
    required this.purchased,
    required this.sourceActions,
    required this.addItem,
    required this.itemRow,
  });

  final List<GroceryItem> items;
  final int purchased;
  final Widget? sourceActions;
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
                        color: selected
                            ? colors.primary
                            : DigiGymDashboardTheme.primaryTextOf(context),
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
                          : DigiGymDashboardTheme.primaryTextOf(context),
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

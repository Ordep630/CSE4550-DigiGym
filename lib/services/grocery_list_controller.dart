import 'account_document_storage.dart';

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:serverpod_auth_idp_flutter/serverpod_auth_idp_flutter.dart'
    show KeyValueStorage;
import 'package:uuid/uuid.dart';

import '../data/grocery_catalog.dart';
import '../data/genesis_grocery_defaults.dart';
import '../data/recommended_grocery_defaults.dart';
import '../models/grocery_amount.dart';
import '../models/grocery_item.dart';
import '../models/meal.dart';
import '../models/saved_grocery_list.dart';
import 'meal_plan_grocery_adapter.dart';

class GroceryUpdate {
  final Map<String, List<GroceryItem>> contributions;
  final List<GroceryItem> suggestions;
  final String sourceId;
  final String sourceName;
  final int added;
  final int changed;
  final int removed;
  final int skipped;
  final List<String> protectedPurchases;
  const GroceryUpdate(
    this.contributions,
    this.suggestions,
    this.sourceId,
    this.sourceName,
    this.added,
    this.changed,
    this.removed,
    this.skipped, {
    this.protectedPurchases = const [],
  });
  bool get changesList => added + changed + removed > 0;
}

/// One account-scoped shopping document with injected persistent storage.
/// Failed/corrupt loads never silently overwrite saved data.
class GroceryListController extends ChangeNotifier {
  final String accountKey;
  final KeyValueStorage? storage;
  GroceryListController({required this.accountKey, this.storage})
    : ready = storage == null;
  String get storageKey =>
      'digigym.groceries.v1.${const Uuid().v5(Namespace.url.value, accountKey)}';
  final Map<String, GroceryItem> _generated = {};
  final Map<String, GroceryItem> _custom = {};
  final Map<String, List<GroceryItem>> _contributions = {};
  final Set<String> _removed = {};
  final List<GroceryItem> _recent = [];
  final Map<String, GroceryLibraryItem> _personal = {};
  final Map<String, SavedGroceryList> _savedLists = {};
  static const _currentCatalogVersion = 3;
  int _catalogVersion = 0;
  bool _catalogPending = false;
  int _nextCustom = 0;
  bool _disposed = false;
  bool ready;
  String? error;
  String? sourceId;
  String? sourceName;
  Future<void>? _loading;
  Future<void>? _catalogRefresh;
  Future<void> _writes = Future.value();
  bool get hasGenerated => _contributions.containsKey('active-plan');
  bool get needsCatalogRefresh =>
      ready &&
      error == null &&
      _catalogVersion > 0 &&
      _catalogVersion < _currentCatalogVersion;

  /// Compare meal requirements with the saved requirements, never with the
  /// user's checkboxes, overrides or intentionally removed suggestions.
  bool sourceMatches(GroceryPlanSnapshot snapshot) =>
      hasGenerated &&
      sameSource(
        GroceryPlanSnapshot(
          sourceId ?? '',
          sourceName ?? '',
          _contributions['active-plan']!,
        ),
        snapshot,
      );

  static bool sameSource(GroceryPlanSnapshot a, GroceryPlanSnapshot b) =>
      a.sourceId == b.sourceId &&
      a.name == b.name &&
      _sourceSignature(a.ingredients) == _sourceSignature(b.ingredients);

  static String _sourceSignature(List<GroceryItem> ingredients) {
    final rows = aggregateGroceryIngredients(ingredients).map((i) {
      final refs = i.sourceRefs.toList()..sort();
      return '${i.id}|${i.name}|${i.category.name}|${i.amount?.micros}|'
          '${i.amount?.unit.name}|${refs.join(',')}';
    }).toList()..sort();
    return rows.join('\n');
  }

  /// Remember a newly compared source when all differences are masked by user
  /// choices. Applying this preview preserves visible entries and tombstones.
  /// Existing version-1 contribution metadata is sufficient; no migration.
  void acknowledgeUnchangedSource(GroceryPlanSnapshot snapshot) {
    if (sourceMatches(snapshot)) return;
    final update = preview(snapshot);
    if (update.changesList) {
      throw StateError('Ingredient changes need approval.');
    }
    apply(update);
  }

  List<GroceryItem> get recent => List.unmodifiable(_recent);
  List<GroceryLibraryItem> get personalLibrary {
    final list = _personal.values.toList()
      ..sort((a, b) => a.name.compareTo(b.name));
    return List.unmodifiable(list);
  }

  List<GroceryLibraryItem> searchPersonal(
    String query, {
    GroceryCategory? category,
  }) {
    final words = normalizeGroceryName(query)
        .split(' ')
        .where((w) => w.isNotEmpty);
    return personalLibrary
        .where(
          (item) =>
              (category == null || item.category == category) &&
              words.every(normalizeGroceryName(item.name).contains),
        )
        .toList();
  }

  String? _catalogIdentity(GroceryItem item) =>
      item.catalogId ?? groceryForIngredient(item.ingredientId)?.id;

  String? _libraryCatalogIdentity(GroceryItem item) =>
      item.catalogId ?? groceryLibraryForIngredient(item.ingredientId)?.id;

  String _libraryKey(GroceryItem item) {
    final catalog = _libraryCatalogIdentity(item);
    final identity = catalog != null
        ? 'catalog:$catalog'
        : item.ingredientId != null
        ? 'ingredient:${genesisLibraryIngredientId(item.ingredientId)}'
        : '${normalizeGroceryName(item.name)}:${item.category.name}';
    return 'personal:${const Uuid().v5(Namespace.url.value, '$accountKey:$identity')}';
  }

  bool _libraryMatches(GroceryLibraryItem saved, GroceryItem item) {
    if (saved.id == item.libraryId || saved.id == _libraryKey(item)) {
      return true;
    }
    final catalog = _libraryCatalogIdentity(item);
    final savedCatalog =
        saved.catalogId ?? groceryLibraryForIngredient(saved.ingredientId)?.id;
    if (catalog != null && savedCatalog == catalog) {
      return true;
    }
    if (item.ingredientId != null &&
        genesisLibraryIngredientId(saved.ingredientId) ==
            genesisLibraryIngredientId(item.ingredientId)) {
      return true;
    }
    final savedKnown = saved.catalogId != null || saved.ingredientId != null;
    final itemKnown = catalog != null || item.ingredientId != null;
    return (!savedKnown || !itemKnown) &&
        saved.category == item.category &&
        normalizeGroceryName(saved.name) == normalizeGroceryName(item.name);
  }

  GroceryLibraryItem? libraryFor(GroceryItem item) => _personal.values
      .where((saved) => _libraryMatches(saved, item))
      .firstOrNull;

  GroceryLibraryItem _savePersonal(GroceryItem item) {
    final existing = libraryFor(item);
    if (existing != null) return existing;
    final catalog = _libraryCatalogIdentity(item);
    final id = _libraryKey(item);
    final original = mergeIngredientQuantities(item.quantities);
    return _personal.putIfAbsent(
      id,
      () => GroceryLibraryItem(
        id: id,
        name: item.name,
        category: item.category,
        preferredAmount:
            item.amount ??
            (original.length == 1
                ? GroceryAmount.ingredient(original.single)
                : GroceryAmount(1, GroceryUnit.count)),
        catalogId: catalog,
        ingredientId: item.ingredientId,
        sourceRefs: List.unmodifiable(item.sourceRefs),
      ),
    );
  }

  GroceryLibraryItem saveGrocery(
    String name,
    GroceryAmount amount,
    GroceryCategory category, {
    String? catalogId,
  }) {
    _editable();
    _validateName(name);
    final saved = _savePersonal(
      GroceryItem(
        id: 'library',
        name: name.trim(),
        category: category,
        amount: amount,
        catalogId: catalogId,
      ),
    );
    _changed();
    return saved;
  }

  GroceryLibraryItem editPersonal(
    String id, {
    required String name,
    required GroceryAmount amount,
    required GroceryCategory category,
  }) {
    _editable();
    _validateName(name);
    final old = _personal[id];
    if (old == null) throw ArgumentError('Saved grocery no longer exists.');
    if (_personal.values.any(
      (i) =>
          i.id != id &&
          normalizeGroceryName(i.name) == normalizeGroceryName(name) &&
          i.category == category,
    )) {
      throw ArgumentError(
        'A saved grocery with this name and category already exists.',
      );
    }
    final updated = GroceryLibraryItem(
      id: id,
      name: name.trim(),
      category: category,
      preferredAmount: amount,
      catalogId: old.catalogId,
      ingredientId: old.ingredientId,
      sourceRefs: old.sourceRefs,
    );
    _personal[id] = updated;
    _changed();
    return updated;
  }

  void removePersonal(String id) {
    _editable();
    if (_personal.remove(id) != null) _changed();
  }

  void _validateName(String name) {
    if (name.trim().isEmpty || name.trim().length > 80) {
      throw ArgumentError('Use a name of 1–80 characters.');
    }
  }

  List<SavedGroceryList> get savedLists => List.unmodifiable(
    _savedLists.values.toList()..sort((a, b) {
      final newestFirst = b.createdAt.compareTo(a.createdAt);
      return newestFirst != 0 ? newestFirst : a.id.compareTo(b.id);
    }),
  );
  SavedGroceryList? savedListNamed(String name) => _savedLists.values
      .where(
        (list) => normalizeGroceryName(list.name) == normalizeGroceryName(name),
      )
      .firstOrNull;

  SavedGroceryList saveCurrentList(String name, {String? overwriteId}) {
    _editable();
    _validateName(name);
    if (items.isEmpty) throw StateError('Your shopping list is empty.');
    final duplicate = savedListNamed(name);
    if (duplicate != null && duplicate.id != overwriteId) {
      throw StateError('Choose explicitly before replacing a saved list.');
    }
    if (overwriteId != null && duplicate?.id != overwriteId) {
      throw StateError('Saved list changed. Retry saving.');
    }
    final now = DateTime.now().toUtc();
    final saved = SavedGroceryList(
      id: duplicate?.id ?? 'list:${const Uuid().v4()}',
      name: name.trim(),
      createdAt: duplicate?.createdAt ?? now,
      updatedAt: now,
      entries: items,
    );
    _savedLists[saved.id] = saved;
    _changed();
    return saved;
  }

  void renameSavedList(String id, String name) {
    _editable();
    _validateName(name);
    final old = _savedLists[id];
    if (old == null) throw ArgumentError('Saved list no longer exists.');
    final duplicate = savedListNamed(name);
    if (duplicate != null && duplicate.id != id) {
      throw ArgumentError('That list name is already in use.');
    }
    _savedLists[id] = SavedGroceryList(
      id: id,
      name: name.trim(),
      createdAt: old.createdAt,
      updatedAt: DateTime.now().toUtc(),
      entries: old.entries,
    );
    _changed();
  }

  void deleteSavedList(String id) {
    _editable();
    if (_savedLists.remove(id) != null) _changed();
  }

  bool _samePurchase(GroceryItem a, GroceryItem b) {
    final catalog = _catalogIdentity(a);
    if (catalog != null && catalog == _catalogIdentity(b)) return true;
    if (a.ingredientId != null && a.ingredientId == b.ingredientId) return true;
    if (a.libraryId != null &&
        a.libraryId == b.libraryId &&
        a.amount?.unit.dimension == b.amount?.unit.dimension) {
      return true;
    }
    return a.ingredientId == null &&
        b.ingredientId == null &&
        a.catalogId == null &&
        b.catalogId == null &&
        normalizeGroceryName(a.name) == normalizeGroceryName(b.name) &&
        a.category == b.category &&
        a.amount?.unit.dimension == b.amount?.unit.dimension;
  }

  /// Loading never edits a permanent grocery or template. Merge keeps every
  /// existing amount/check state; replacement is called only after UI approval.
  void loadSavedList(String id, {required bool replace}) {
    _editable();
    final template = _savedLists[id];
    if (template == null) throw ArgumentError('Saved list no longer exists.');
    if (replace) {
      _generated.clear();
      _custom.clear();
      _contributions.clear();
      sourceId = null;
      sourceName = null;
    }
    for (final entry in template.entries) {
      if (!replace && items.any((item) => _samePurchase(item, entry))) continue;
      final item = GroceryItem(
        id: 'custom:${_nextCustom++}',
        name: entry.name,
        category: entry.category,
        amount: entry.amount,
        quantities: entry.quantities,
        custom: true,
        catalogId: entry.catalogId,
        ingredientId: entry.ingredientId,
        libraryId: entry.libraryId,
        sourceRefs: entry.sourceRefs,
        overridden: entry.overridden,
        shoppingDefault: entry.shoppingDefault,
      );
      _custom[item.id] = item;
    }
    _changed();
  }

  /// Retain the last generation metadata for updates, but label only sources
  /// represented by entries still visible in the shopping list.
  String? get visibleSourceName {
    final visible = items.where((i) => !i.custom).map((i) => i.id).toSet();
    if (visible.isEmpty) return null;
    final active = aggregateGroceryIngredients(
      _contributions['active-plan'] ?? const [],
    );
    if (active.any((i) => visible.contains(i.id))) return sourceName;
    return _contributions.keys.any((key) => key.startsWith('recipe:'))
        ? 'Individual meals'
        : null;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> initialize() => _loading ??= _load();
  Future<void>? _refreshing;
  Future<void> refresh() => _refreshing ??= (() async {
    await initialize();
    await flush();
    if (_disposed) return;
    // Use the existing loading state to prevent edits against a model whose
    // reviewed revision is being replaced by a different device's snapshot.
    ready = false;
    _notify();
    await _load();
  })().whenComplete(() => _refreshing = null);

  Future<void> retryLoad() {
    _loading = null;
    return initialize();
  }

  /// Also supports a controller retained across hot reload. Check the stored
  /// marker before adding defaults so completed accounts retain deletions.
  Future<void> refreshCatalogLibrary() => _catalogRefresh ??=
      _refreshCatalogLibrary().whenComplete(() => _catalogRefresh = null);

  Future<void> _refreshCatalogLibrary() async {
    await initialize();
    await flush();
    if (_disposed ||
        !ready ||
        error != null ||
        _catalogVersion >= _currentCatalogVersion) {
      return;
    }
    try {
      final raw = await storage?.get(storageKey);
      if (_disposed || !ready || error != null) return;
      if (raw != null && raw.isNotEmpty) {
        final j = jsonDecode(raw) as Map<String, dynamic>;
        if (j['version'] != 1 || j['account'] != accountKey) {
          throw const FormatException('Wrong grocery owner/version');
        }
        final version = j['catalogLibraryVersion'] as int? ?? 0;
        if (version < 0) throw const FormatException('Invalid catalog version');
        _catalogVersion = version;
      }
      if (!_initializeCatalogLibrary()) return;
      if (storage == null) {
        _catalogVersion = _currentCatalogVersion;
        _catalogPending = false;
      } else {
        _save();
        await flush();
      }
    } catch (failure) {
      error = failure is AccountSyncConflict ? failure.toString() : 'Could not initialize saved groceries. Your shopping list is unchanged. Retry loading when storage is available.';
    }
    _notify();
  }

  bool _initializeCatalogLibrary() {
    if (_catalogVersion >= _currentCatalogVersion) return false;
    // Library-only, additive initialization. Existing matches retain their
    // names, categories and purchase preferences; neither list is changed.
    if (_catalogVersion < 1) {
      for (final entry in groceryCatalog) {
        _savePersonal(
          GroceryItem(
            id: 'catalog:${entry.id}',
            name: entry.name,
            category: entry.category,
            amount: entry.amount,
            catalogId: entry.id,
          ),
        );
      }
    }
    // Upgrade only the new defaults. Never resurrect deleted version-1 entries.
    if (_catalogVersion < 2) {
      for (final item in recommendedGroceryDefaults) {
        _savePersonal(item);
      }
    }
    if (_catalogVersion < 3) {
      for (final item in genesisGroceryDefaults) {
        _savePersonal(item);
      }
    }
    _catalogPending = true;
    return true;
  }

  Future<void> _load() async {
    try {
      var migrated = false;
      final raw = await storage?.get(storageKey);
      if (_disposed) return;
      if (raw != null && raw.isNotEmpty) {
        final j = jsonDecode(raw) as Map<String, dynamic>;
        if (j['version'] != 1 || j['account'] != accountKey) {
          throw const FormatException('Wrong grocery owner/version');
        }
        List<GroceryItem> decode(dynamic value) => [
          for (final row in value as List)
            GroceryItem.fromJson(Map<String, dynamic>.from(row as Map)),
        ];
        final generated = decode(j['generated']);
        final custom = decode(j['custom']);
        final recent = decode(j['recent']);
        final removed = Set<String>.from(j['removed'] as List);
        final contributions = {
          for (final e in (j['contributions'] as Map).entries)
            e.key as String: decode(e.value),
        };
        final nextCustom = j['nextCustom'] as int;
        final savedSourceId = j['sourceId'] as String?;
        final savedSourceName = j['sourceName'] as String?;
        final library = j['personalLibrary'] == null
            ? <GroceryLibraryItem>[]
            : [
                for (final row in j['personalLibrary'] as List)
                  GroceryLibraryItem.fromJson(
                    Map<String, dynamic>.from(row as Map),
                  ),
              ];
        final savedLists = [
          for (final row in j['savedLists'] as List? ?? const [])
            SavedGroceryList.fromJson(Map<String, dynamic>.from(row as Map)),
        ];
        final catalogVersion = j['catalogLibraryVersion'] as int? ?? 0;
        if (catalogVersion < 0) {
          throw const FormatException('Invalid catalog version');
        }
        if (nextCustom < 0) throw const FormatException('Invalid sequence');
        // Decode everything before changing live state. A confirmed newer
        // server snapshot replaces the cache, including intentional deletions.
        // The storage adapter rejects unresolved local edits before this point.
        _generated.clear();
        _custom.clear();
        _recent.clear();
        _removed.clear();
        _contributions.clear();
        _personal.clear();
        _savedLists.clear();
        _catalogPending = false;
        _generated.addEntries(generated.map((i) => MapEntry(i.id, i)));
        _custom.addEntries(custom.map((i) => MapEntry(i.id, i)));
        _recent.addAll(recent.take(6));
        _removed.addAll(removed);
        _contributions.addAll(contributions);
        _nextCustom = nextCustom;
        sourceId = savedSourceId;
        sourceName = savedSourceName;
        _personal.addEntries(library.map((item) => MapEntry(item.id, item)));
        _savedLists.addEntries(
          savedLists.map((item) => MapEntry(item.id, item)),
        );
        _catalogVersion = catalogVersion;
        if (j['personalLibrary'] == null) {
          // Old version-1 lists are read verbatim. Only reusable preferences
          // are derived from existing manual items/history; no list is rebuilt.
          for (final item in [...custom, ...recent]) {
            _savePersonal(item);
          }
        }
        if (j['personalLibraryVersion'] != 2 || j['personalLibrary'] == null) {
          // One-time additive migration. Never replace a shopping row, its
          // amount, checks, order, source contributions or manual overrides.
          for (final item in items) {
            _savePersonal(item);
          }
          migrated = true;
        }
      }
      _initializeCatalogLibrary();
      ready = true;
      error = null;
      if (storage == null) {
        _catalogVersion = _currentCatalogVersion;
        _catalogPending = false;
      } else if (migrated || _catalogPending) {
        _save();
        await flush();
      }
    } catch (failure) {
      ready = false;
      error = failure is AccountSyncConflict ? failure.toString() : 'Could not load this account’s shopping list. Retry to keep saved items safe.';
    }
    _notify();
  }

  String _serialize({required int catalogVersion}) => jsonEncode({
    'version': 1,
    'account': accountKey,
    'generated': _generated.values.map((i) => i.toJson()).toList(),
    'custom': _custom.values.map((i) => i.toJson()).toList(),
    'removed': _removed.toList(),
    'recent': _recent.map((i) => i.toJson()).toList(),
    'personalLibrary': _personal.values.map((i) => i.toJson()).toList(),
    'personalLibraryVersion': 2,
    'catalogLibraryVersion': catalogVersion,
    'savedLists': _savedLists.values.map((i) => i.toJson()).toList(),
    'nextCustom': _nextCustom,
    'sourceId': sourceId,
    'sourceName': sourceName,
    'contributions': _contributions.map(
      (k, v) => MapEntry(k, v.map((i) => i.toJson()).toList()),
    ),
  });
  void _save() {
    if (storage == null || !ready) return;
    final catalogVersion = _catalogPending
        ? _currentCatalogVersion
        : _catalogVersion;
    final snapshot = _serialize(catalogVersion: catalogVersion);
    final repository = storage;
    final journal = repository is AccountDocumentStorage
        ? repository.captureDraft(storageKey, snapshot)
        : Future<void>.value();
    journal.ignore(); // The queued save still observes and reports any failure.
    _writes = _writes.then((_) async {
      try {
        await journal;
        await storage!.set(storageKey, snapshot);
        if (_disposed) return;
        // Commit the marker only after the same write saved its library rows.
        // Failed writes keep the initialization pending for Retry saving.
        _catalogVersion = catalogVersion;
        if (catalogVersion >= _currentCatalogVersion) _catalogPending = false;
        error = null;
      } catch (failure) {
        if (_disposed) return;
        error = failure is AccountSyncConflict ? failure.toString() : 'Shopping changes could not be saved on this device. Retry saving before leaving.';
      }
      _notify();
    });
  }

  Future<void> flush() async => _writes;
  Future<void> retrySave() async {
    _save();
    await flush();
  }

  void _changed() {
    _save();
    _notify();
  }

  void _editable() {
    if (_disposed || !ready) throw StateError('Shopping list is not ready.');
  }

  List<GroceryItem> get items {
    if (_disposed) return const [];
    final list =
        [
          ..._generated.values.where((i) => !_removed.contains(i.id)),
          ..._custom.values,
        ]..sort((a, b) {
          final c = a.category.index.compareTo(b.category.index);
          return c != 0 ? c : a.name.compareTo(b.name);
        });
    return List.unmodifiable(list);
  }

  int get purchasedCount => items.where((i) => i.purchased).length;
  double get progress => items.isEmpty ? 0 : purchasedCount / items.length;
  int get remainingCount => items.length - purchasedCount;

  /// Membership is independent of quantity/unit and purchased state. Stable
  /// catalog/ingredient identities come first; manual rows use an exact name
  /// and category, never fuzzy names or an inferred preparation conversion.
  GroceryItem? catalogMember(GroceryCatalogEntry entry) => items
      .where(
        (item) =>
            item.catalogId == entry.id ||
            groceryForIngredient(item.ingredientId)?.id == entry.id ||
            (item.ingredientId == null &&
                item.category == entry.category &&
                normalizeGroceryName(item.name) ==
                    normalizeGroceryName(entry.name)),
      )
      .firstOrNull;

  GroceryItem? personalMember(GroceryLibraryItem entry) =>
      items.where((item) => _libraryMatches(entry, item)).firstOrNull;
  GroceryItem? duplicate(
    String name,
    GroceryAmount amount, {
    String? catalogId,
    String? exceptId,
  }) => items
      .where(
        (i) =>
            i.id != exceptId &&
            (catalogId != null && i.catalogId == catalogId ||
                normalizeGroceryName(i.name) == normalizeGroceryName(name)) &&
            i.amount?.unit.dimension == amount.unit.dimension,
      )
      .firstOrNull;
  void _remember(GroceryItem item) {
    _recent.removeWhere(
      (i) => normalizeGroceryName(i.name) == normalizeGroceryName(item.name),
    );
    _recent.insert(0, item);
    if (_recent.length > 6) _recent.removeLast();
  }

  GroceryItem addItem(
    String name,
    GroceryAmount amount,
    GroceryCategory category, {
    String? catalogId,
  }) {
    _editable();
    final clean = name.trim();
    if (clean.isEmpty || clean.length > 80) {
      throw ArgumentError('Use a grocery name of 1–80 characters.');
    }
    var item = GroceryItem(
      id: 'custom:${_nextCustom++}',
      name: clean,
      category: category,
      amount: amount,
      custom: true,
      catalogId: catalogId,
    );
    final saved = _savePersonal(item);
    item = item.copyWith(libraryId: saved.id);
    _custom[item.id] = item;
    _remember(item);
    _changed();
    return item;
  }

  GroceryItem addCatalog(GroceryCatalogEntry entry) =>
      addItem(entry.name, entry.amount, entry.category, catalogId: entry.id);
  GroceryItem addPersonal(GroceryLibraryItem entry) {
    _editable();
    final existing = personalMember(entry);
    if (existing != null) return existing;
    final item = GroceryItem(
      id: 'custom:${_nextCustom++}',
      name: entry.name,
      category: entry.category,
      amount: entry.preferredAmount,
      custom: true,
      libraryId: entry.id,
      ingredientId: entry.ingredientId,
      catalogId: entry.catalogId,
      sourceRefs: entry.sourceRefs,
      overridden: true,
    );
    _custom[item.id] = item;
    _savePersonal(item);
    _remember(item);
    _changed();
    return item;
  }

  // Compatibility for existing callers; the shared shopping form uses addItem.
  GroceryItem addCustom(
    String name, {
    IngredientQuantity? quantity,
    GroceryCategory category = GroceryCategory.pantry,
  }) {
    _editable();
    final clean = name.trim();
    if (clean.isEmpty || clean.length > 80) {
      throw ArgumentError('Use a grocery name of 1–80 characters.');
    }
    var item = GroceryItem(
      id: 'custom:${_nextCustom++}',
      name: clean,
      category: category,
      quantities: quantity == null ? [] : [quantity],
      custom: true,
      amount: quantity == null ? null : GroceryAmount.ingredient(quantity),
    );
    final saved = _savePersonal(item);
    item = item.copyWith(libraryId: saved.id);
    _custom[item.id] = item;
    _remember(item);
    _changed();
    return item;
  }

  GroceryItem edit(
    String id, {
    required String name,
    required GroceryAmount amount,
    required GroceryCategory category,
  }) {
    _editable();
    final map = _custom.containsKey(id) ? _custom : _generated;
    final old = map[id];
    if (old == null) throw ArgumentError('Item no longer exists.');
    final clean = name.trim();
    if (clean.isEmpty || clean.length > 80) {
      throw ArgumentError('Use a grocery name of 1–80 characters.');
    }
    final item = old.copyWith(
      name: clean,
      amount: amount,
      category: category,
      overridden: true,
      libraryId: old.libraryId ?? libraryFor(old)?.id,
    );
    map[id] = item;
    _remember(item);
    _changed();
    return item;
  }

  void setPurchased(String id, bool value) {
    if (_disposed || !ready) return;
    final map = _custom.containsKey(id) ? _custom : _generated;
    final item = map[id];
    if (item == null || item.purchased == value) return;
    map[id] = item.withPurchased(value);
    _changed();
  }

  void remove(String id) {
    if (_disposed || !ready) return;
    if (_custom.remove(id) == null) {
      if (!_generated.containsKey(id)) return;
      _removed.add(id);
    }
    _changed();
  }

  void restore(GroceryItem item) {
    if (_disposed || !ready) return;
    if (item.custom) {
      _custom[item.id] = item;
    } else if (_generated.containsKey(item.id)) {
      _removed.remove(item.id);
    } else {
      return;
    }
    _changed();
  }

  bool resetCheckmarks() {
    _editable();
    final checked = items.where((item) => item.purchased).toList();
    if (checked.isEmpty) return false;
    for (final item in checked) {
      final map = item.custom ? _custom : _generated;
      map[item.id] = item.withPurchased(false);
    }
    _changed();
    return true;
  }

  bool clearList() {
    _editable();
    if (items.isEmpty) return false;
    _generated.clear();
    _custom.clear();
    _contributions.clear();
    sourceId = null;
    sourceName = null;
    // Keep templates, history, ID sequence and prior intentional tombstones.
    // Cleared visible entries can be generated again only by explicit action.
    _changed();
    return true;
  }

  GroceryUpdate preview(
    GroceryPlanSnapshot snapshot, {
    bool individual = false,
    bool protectExistingPurchases = false,
  }) {
    final contributions = Map<String, List<GroceryItem>>.from(_contributions);
    if (individual && snapshot.sourceContributions != null) {
      // A day followed by its week updates each scheduled occurrence once;
      // it never adds the same day twice or removes unrelated day sources.
      contributions.addAll(snapshot.sourceContributions!);
    } else {
      contributions[individual ? snapshot.sourceId : 'active-plan'] =
          snapshot.ingredients;
    }
    final aggregated = aggregateGroceryIngredients(
      contributions.values.expand((v) => v),
    );
    final protected = <String>[];
    final eligible = aggregated.where((item) {
      if (!protectExistingPurchases || _generated.containsKey(item.id)) {
        return true;
      }
      final identity = _catalogIdentity(item);
      final manual = _custom.values
          .where(
            (existing) =>
                (identity != null && identity == _catalogIdentity(existing)) ||
                (item.ingredientId != null &&
                    item.ingredientId == existing.ingredientId) ||
                (identity == null &&
                    item.ingredientId == null &&
                    existing.ingredientId == null &&
                    existing.catalogId == null &&
                    item.category == existing.category &&
                    normalizeGroceryName(item.name) ==
                        normalizeGroceryName(existing.name)),
          )
          .firstOrNull;
      if (manual == null) return true;
      protected.add(
        '${manual.name}: current ${manual.quantityLabel} kept; recipe requires ${item.amount?.label ?? 'an unknown amount'}.',
      );
      return false;
    });
    final suggestions = [
      for (final item in eligible)
        // Existing legacy rows retain their original purchase representation.
        // Loading/opening never migrates a user's chosen quantities.
        if (_generated[item.id] case final old? when !old.shoppingDefault)
          item
        else
          _shoppingSuggestion(item),
    ];
    if (protectExistingPurchases) {
      // Adding meals is not a cleanup operation. Keep old purchases even when
      // an edited scheduled occurrence no longer requires their ingredient.
      final ids = suggestions.map((i) => i.id).toSet();
      suggestions.addAll(_generated.values.where((i) => !ids.contains(i.id)));
    }
    final next = {for (final i in suggestions) i.id: i};
    String signature(GroceryItem i) =>
        '${i.amount?.micros}|${i.amount?.unit.name}|${i.name}|${i.category.name}';
    return GroceryUpdate(
      contributions,
      suggestions,
      snapshot.sourceId,
      snapshot.name,
      next.keys
          .where((id) => !_generated.containsKey(id) && !_removed.contains(id))
          .length,
      next.values
          .where(
            (i) =>
                _generated[i.id] != null &&
                !_removed.contains(i.id) &&
                !_generated[i.id]!.overridden &&
                signature(i) != signature(_generated[i.id]!),
          )
          .length,
      _generated.keys
          .where((id) => !next.containsKey(id) && !_removed.contains(id))
          .length,
      snapshot.skippedMeals,
      protectedPurchases: protected,
    );
  }

  GroceryItem _shoppingSuggestion(GroceryItem item) {
    final amount = item.amount;
    if (amount == null || item.preciseRecipeAmount) return item;
    final purchase = suggestedGroceryPurchase(item.ingredientId, amount);
    return purchase == null
        ? item
        : item.copyWith(amount: purchase, shoppingDefault: true);
  }

  void apply(GroceryUpdate update, {bool individual = false}) {
    _editable();
    final previous = items.map((i) => i.id).toSet();
    _contributions
      ..clear()
      ..addAll(update.contributions);
    final next = <String, GroceryItem>{};
    for (final suggestion in update.suggestions) {
      final old = _generated[suggestion.id];
      next[suggestion.id] = old?.overridden == true
          ? old!.copyWith(sourceRefs: suggestion.sourceRefs)
          : suggestion.copyWith(
              purchased: old?.purchased ?? false,
              libraryId: old?.libraryId,
            );
    }
    _generated
      ..clear()
      ..addAll(next);
    for (final item in items.where((i) => !previous.contains(i.id))) {
      final saved = _savePersonal(item);
      _generated[item.id] = item.copyWith(libraryId: saved.id);
    }
    // Tombstones intentionally survive plan switches and absent ingredients.
    if (!individual) {
      sourceId = update.sourceId;
      sourceName = update.sourceName;
    }
    _changed();
  }

  /// Explicit legacy generation API; never called from a screen build.
  void reconcile(List<Meal> meals, {bool notify = true}) {
    if (_disposed || !ready) return;
    // Keep legacy stable ingredient ids for callers of the older pure API.
    final suggestions = generateGroceries(meals);
    final next = <String, GroceryItem>{};
    for (final i in suggestions) {
      final old = _generated[i.id];
      next[i.id] = old?.overridden == true
          ? old!
          : i.copyWith(
              purchased: old?.purchased ?? false,
              libraryId: old?.libraryId,
            );
    }
    _generated
      ..clear()
      ..addAll(next);
    for (final item in items.where((i) => !i.custom)) {
      final saved = _savePersonal(item);
      _generated[item.id] = item.copyWith(libraryId: saved.id);
    }
    _save();
    if (notify) _notify();
  }

  @override
  void dispose() {
    _disposed = true;
    _generated.clear();
    _custom.clear();
    super.dispose();
  }
}

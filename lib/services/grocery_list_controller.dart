import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:serverpod_auth_idp_flutter/serverpod_auth_idp_flutter.dart'
    show KeyValueStorage;
import 'package:uuid/uuid.dart';

import '../data/grocery_catalog.dart';
import '../models/grocery_amount.dart';
import '../models/grocery_item.dart';
import '../models/meal.dart';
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
  const GroceryUpdate(
    this.contributions,
    this.suggestions,
    this.sourceId,
    this.sourceName,
    this.added,
    this.changed,
    this.removed,
    this.skipped,
  );
  bool get changesList => added + changed + removed > 0;
}

/// One account-scoped shopping list, using the app's existing secure local store.
/// No server writes. Failed/corrupt loads never silently overwrite saved data.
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
  int _nextCustom = 0;
  bool _disposed = false;
  bool ready;
  String? error;
  String? sourceId;
  String? sourceName;
  Future<void>? _loading;
  Future<void> _writes = Future.value();
  bool get hasGenerated => _contributions.containsKey('active-plan');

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
  Future<void> retryLoad() {
    _loading = null;
    return initialize();
  }

  Future<void> _load() async {
    if (storage == null) return;
    try {
      final raw = await storage!.get(storageKey);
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
        if (nextCustom < 0) throw const FormatException('Invalid sequence');
        // Decode everything before changing live state.
        _generated.addEntries(generated.map((i) => MapEntry(i.id, i)));
        _custom.addEntries(custom.map((i) => MapEntry(i.id, i)));
        _recent.addAll(recent.take(6));
        _removed.addAll(removed);
        _contributions.addAll(contributions);
        _nextCustom = nextCustom;
        sourceId = savedSourceId;
        sourceName = savedSourceName;
      }
      ready = true;
      error = null;
    } catch (_) {
      ready = false;
      error = 'Could not load this account’s shopping list. Retry to keep saved items safe.';
    }
    _notify();
  }

  String _serialize() => jsonEncode({
    'version': 1,
    'account': accountKey,
    'generated': _generated.values.map((i) => i.toJson()).toList(),
    'custom': _custom.values.map((i) => i.toJson()).toList(),
    'removed': _removed.toList(),
    'recent': _recent.map((i) => i.toJson()).toList(),
    'nextCustom': _nextCustom,
    'sourceId': sourceId,
    'sourceName': sourceName,
    'contributions': _contributions.map(
      (k, v) => MapEntry(k, v.map((i) => i.toJson()).toList()),
    ),
  });
  void _save() {
    if (storage == null || !ready) return;
    final snapshot = _serialize();
    _writes = _writes.then((_) async {
      try {
        await storage!.set(storageKey, snapshot);
        error = null;
      } catch (_) {
        error = 'Shopping changes could not be saved on this device. Retry saving before leaving.';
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
    final item = GroceryItem(
      id: 'custom:${_nextCustom++}',
      name: clean,
      category: category,
      amount: amount,
      custom: true,
      catalogId: catalogId,
    );
    _custom[item.id] = item;
    _remember(item);
    _changed();
    return item;
  }

  GroceryItem addCatalog(GroceryCatalogEntry entry) =>
      addItem(entry.name, entry.amount, entry.category, catalogId: entry.id);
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
    final item = GroceryItem(
      id: 'custom:${_nextCustom++}',
      name: clean,
      category: category,
      quantities: quantity == null ? [] : [quantity],
      custom: true,
      amount: quantity == null ? null : GroceryAmount.ingredient(quantity),
    );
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

  GroceryUpdate preview(
    GroceryPlanSnapshot snapshot, {
    bool individual = false,
  }) {
    final contributions = Map<String, List<GroceryItem>>.from(_contributions);
    contributions[individual ? snapshot.sourceId : 'active-plan'] =
        snapshot.ingredients;
    final suggestions = aggregateGroceryIngredients(
      contributions.values.expand((v) => v),
    );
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
    );
  }

  void apply(GroceryUpdate update, {bool individual = false}) {
    _editable();
    _contributions
      ..clear()
      ..addAll(update.contributions);
    final next = <String, GroceryItem>{};
    for (final suggestion in update.suggestions) {
      final old = _generated[suggestion.id];
      next[suggestion.id] = old?.overridden == true
          ? old!.copyWith(sourceRefs: suggestion.sourceRefs)
          : suggestion.copyWith(purchased: old?.purchased ?? false);
    }
    _generated
      ..clear()
      ..addAll(next);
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
          : i.withPurchased(old?.purchased ?? false);
    }
    _generated
      ..clear()
      ..addAll(next);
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

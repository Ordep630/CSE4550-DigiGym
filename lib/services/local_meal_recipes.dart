import 'account_document_storage.dart';

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:serverpod_auth_idp_flutter/serverpod_auth_idp_flutter.dart'
    show KeyValueStorage, FlutterSecureKeyValueStorage;
import 'package:digigym_backend_client/digigym_backend_client.dart';

import '../models/meal_recipe.dart';

/// Recipe ingredients use the existing account-scoped secure storage adapter.
/// Food consumption remains exclusively in the existing Serverpod food logs.
class LocalMealRecipes extends ChangeNotifier {
  final String accountId;
  final KeyValueStorage storage;
  LocalMealRecipes({required this.accountId, KeyValueStorage? storage})
    : storage = storage ?? FlutterSecureKeyValueStorage(null);
  String get storageKey =>
      'digigym.mealRecipes.v1.${const Uuid().v5(Namespace.url.value, accountId)}';
  final Map<String, CustomMealRecipe> _recipes = {};
  List<CustomMealRecipe> get recipes => List.unmodifiable(_recipes.values);
  CustomMealRecipe? find(String? id) => _recipes[id];
  bool ready = false, _closed = false;
  String? error;
  Future<void>? _loading;
  Future<void> _writes = Future.value();
  CustomMealRecipe? _pendingRecipe;
  String? _pendingSignature;
  Future<void> initialize() => _loading ??= _load();
  Future<void> retry() {
    _loading = null;
    return initialize();
  }

  Future<void> _load() async {
    try {
      final raw = await storage.get(storageKey);
      final loaded = <String, CustomMealRecipe>{};
      if (raw != null && raw.isNotEmpty) {
        final doc = jsonDecode(raw) as Map<String, dynamic>;
        if (doc['version'] != 1 || doc['owner'] != accountId) {
          throw const FormatException('Wrong recipe owner/version');
        }
        for (final row in doc['recipes'] as List) {
          final recipe = CustomMealRecipe.fromJson(
            Map<String, dynamic>.from(row as Map),
          );
          loaded[recipe.id] = recipe;
        }
      }
      if (_closed) return;
      _recipes
        ..clear()
        ..addAll(loaded);
      ready = true;
      error = null;
    } catch (failure) {
      if (!_closed) {
        error = failure is AccountSyncConflict ? failure.toString() : 'Could not load saved custom recipes. Existing recipes were not overwritten.';
      }
    }
    if (!_closed) notifyListeners();
  }

  Future<CustomMealRecipe> save(
    String name,
    FoodPortion portion,
    List<RecipeIngredient> ingredients,
  ) async {
    await initialize();
    final pending = _writes.then((_) async {
      if (_closed || !ready) throw StateError('Saved recipes are unavailable.');
      String signature(
        String title,
        FoodPortion p,
        List<RecipeIngredient> rows,
      ) => jsonEncode({
        'name': title,
        'portion': p.copyWith(sourceType: null, sourceId: null).toJson(),
        'ingredients': rows.map((i) => i.toJson()).toList(),
      });
      final content = signature(name, portion, ingredients);
      for (final existing in _recipes.values) {
        if (signature(existing.name, existing.portion, existing.ingredients) ==
            content) {
          return existing;
        }
      }
      if (_pendingSignature != null && _pendingSignature != content) {
        throw StateError(
          'A recipe save is still unconfirmed. Retry it before saving another recipe.',
        );
      }
      final id = _pendingRecipe?.id ?? const Uuid().v4();
      final recipe =
          _pendingRecipe ??
          CustomMealRecipe(
            id: id,
            name: name,
            portion: portion.copyWith(
              sourceType: 'custom-recipe',
              sourceId: id,
            ),
            ingredients: ingredients,
          );
      _pendingRecipe = recipe;
      _pendingSignature = content;
      final next = {..._recipes, id: recipe};
      await storage.set(
        storageKey,
        jsonEncode({
          'version': 1,
          'owner': accountId,
          'recipes': next.values.map((r) => r.toJson()).toList(),
        }),
      );
      if (_closed) throw StateError('Recipe account changed.');
      _recipes[id] = recipe;
      _pendingRecipe = null;
      _pendingSignature = null;
      error = null;
      notifyListeners();
      return recipe;
    });
    _writes = pending.then<void>((_) {}, onError: (Object e) {});
    return pending;
  }

  Future<void> delete(String id) async {
    await initialize();
    final pending = _writes.then((_) async {
      if (_closed || !ready || _pendingRecipe != null) {
        throw StateError('Saved recipes are unavailable.');
      }
      final next = {..._recipes}..remove(id);
      await storage.set(
        storageKey,
        jsonEncode({
          'version': 1,
          'owner': accountId,
          'recipes': next.values.map((r) => r.toJson()).toList(),
        }),
      );
      if (_closed) return;
      _recipes.remove(id);
      notifyListeners();
    });
    _writes = pending.then<void>((_) {}, onError: (Object _) {});
    return pending;
  }

  @override
  void dispose() {
    _closed = true;
    super.dispose();
  }
}

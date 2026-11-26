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
      _recipes.addAll(loaded);
      ready = true;
      error = null;
    } catch (_) {
      if (!_closed) error = 'Could not load saved custom recipes. Existing recipes were not overwritten.';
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
      final id = const Uuid().v4();
      final recipe = CustomMealRecipe(
        id: id,
        name: name,
        portion: portion.copyWith(sourceType: 'custom-recipe', sourceId: id),
        ingredients: ingredients,
      );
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
      error = null;
      notifyListeners();
      return recipe;
    });
    _writes = pending.then<void>((_) {}, onError: (Object e) {});
    return pending;
  }

  @override
  void dispose() {
    _closed = true;
    super.dispose();
  }
}

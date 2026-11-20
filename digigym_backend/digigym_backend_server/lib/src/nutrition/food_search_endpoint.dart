import 'package:serverpod/serverpod.dart';
import 'package:serverpod_auth_idp_server/core.dart';

import '../generated/protocol.dart';
import 'food_search_provider.dart';

class FoodSearchEndpoint extends Endpoint {
  @override
  bool get requireLogin => true;
  static final _requests = <DateTime>[];
  static final _userRequests = <String, DateTime>{};
  static final _cache = <String, ({DateTime at, List<FoodSearchFood> foods})>{};

  Future<FoodSearchResult> search(Session session, String query) async {
    final owner = session.authenticated?.authUserId;
    if (owner == null) throw StateError('Sign in to search foods.');
    final text = query.trim();
    if (text.length < 2) return FoodSearchResult(foods: [], status: 'ready');
    if (text.length > 100) {
      throw ArgumentError('Use a search of at most 100 characters.');
    }
    final provider = foodSearchProvider(
      session.passwords['usdaFoodDataCentralApiKey'],
    );
    if (provider == null) {
      return FoodSearchResult(
        foods: [],
        status: 'unconfigured',
        message:
            'Online food lookup is unavailable. Your meals, recent foods and manual entry remain available.',
      );
    }
    final now = DateTime.now().toUtc();
    final cached = _cache[text.toLowerCase()];
    if (cached != null &&
        now.difference(cached.at) < const Duration(minutes: 5)) {
      return FoodSearchResult(foods: cached.foods, status: 'ready');
    }
    _requests.removeWhere(
      (time) => now.difference(time) >= const Duration(hours: 1),
    );
    _userRequests.removeWhere(
      (_, time) => now.difference(time) >= const Duration(hours: 1),
    );
    final previous = _userRequests[owner.toString()];
    if (_requests.length >= 900 ||
        (previous != null &&
            now.difference(previous) < const Duration(milliseconds: 500))) {
      return FoodSearchResult(
        foods: [],
        status: 'unavailable',
        message: 'Catalogue search is busy. Please try again later.',
      );
    }
    _requests.add(now);
    _userRequests[owner.toString()] = now;
    try {
      final foods = await provider.search(text);
      if (_cache.length >= 100) _cache.remove(_cache.keys.first);
      _cache[text.toLowerCase()] = (at: now, foods: foods);
      return FoodSearchResult(
        foods: foods,
        status: 'ready',
        message: foods.isEmpty
            ? 'No catalogue matches with reported calories. You can enter food manually.'
            : 'USDA FoodData Central · per 100 g',
      );
    } catch (_) {
      return FoodSearchResult(
        foods: [],
        status: 'unavailable',
        message:
            'Catalogue search is temporarily unavailable. Local foods and manual entry still work.',
      );
    }
  }
}

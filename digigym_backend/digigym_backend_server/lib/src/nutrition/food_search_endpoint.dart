import 'package:serverpod/serverpod.dart';
import 'package:serverpod_auth_idp_server/core.dart';

import '../generated/protocol.dart';
import 'food_search_provider.dart';
import 'usda_nutrition_provider.dart';

class FoodSearchEndpoint extends Endpoint {
  @override
  bool get requireLogin => true;

  Future<FoodSearchResult> search(Session session, String query) async {
    final owner = session.authenticated?.authUserId;
    if (owner == null) throw StateError('Sign in to search foods.');
    if (query.trim().length < 2) {
      return FoodSearchResult(foods: [], status: 'ready');
    }
    final text = normalizeUsdaQuery(query);
    final provider = foodSearchProvider(
      resolveUsdaApiKey((name) => session.passwords[name]),
      ownerId: owner.toString(),
    );
    if (provider == null) {
      return FoodSearchResult(
        foods: [],
        status: 'unconfigured',
        message: 'Online food lookup is unavailable. Your meals, recent foods and manual entry remain available.',
      );
    }
    try {
      final foods = await provider.search(text);
      return FoodSearchResult(
        foods: foods,
        status: 'ready',
        message: foods.isEmpty
            ? 'No catalogue matches with reported calories. You can enter food manually.'
            : 'USDA FoodData Central · per 100 g',
      );
    } on UsdaProviderUnavailable catch (error) {
      return FoodSearchResult(
        foods: [],
        status: 'unavailable',
        message: error.busy
            ? 'Catalogue search is busy. Please try again later.'
            : 'Catalogue search is temporarily unavailable. Local foods and manual entry still work.',
      );
    } catch (_) {
      return FoodSearchResult(
        foods: [],
        status: 'unavailable',
        message: 'Catalogue search is temporarily unavailable. Local foods and manual entry still work.',
      );
    }
  }
}

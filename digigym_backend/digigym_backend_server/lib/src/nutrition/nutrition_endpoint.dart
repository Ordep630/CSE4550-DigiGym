import 'package:serverpod/serverpod.dart';
import 'package:serverpod_auth_idp_server/core.dart';

import '../generated/protocol.dart';
import 'nutrition_service.dart';
import 'usda_nutrition_provider.dart';

class NutritionEndpoint extends Endpoint {
  @override
  bool get requireLogin => true;

  Future<List<NutritionResult>> searchFoods(
    Session session,
    String query,
  ) async {
    final owner = session.authenticated?.authUserId;
    if (owner == null) throw StateError('Sign in to search foods.');
    final apiKey = resolveUsdaApiKey((name) => session.passwords[name]);
    if (apiKey == null) throw StateError('Nutrition API is not configured.');
    return NutritionService().searchFoods(
      query: query,
      apiKey: apiKey,
      ownerId: owner.toString(),
    );
  }
}

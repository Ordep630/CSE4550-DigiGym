import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import 'nutrition_service.dart';

class NutritionEndpoint extends Endpoint {
  @override
  bool get requireLogin => true;

  Future<List<NutritionResult>> searchFoods(
    Session session,
    String query,
  ) async {
    final apiKey = pod.getPassword(
      'nutritionApiKey',
    ); // Change this to Real API key here soon.

    if (apiKey == null || apiKey.trim().isEmpty) {
      throw StateError('Nutrition API is not configured.');
    }

    return NutritionService().searchFoods(
      query: query,
      apiKey: apiKey,
    );
  }
}

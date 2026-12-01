import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:digigym_nutrition/digigym_nutrition.dart';
import 'package:http/http.dart' as http;

/// USDA search nutrients are reference values per 100 g, never consumed totals.
typedef UsdaNutritionFood = ({
  int foodId,
  String name,
  double? calories,
  double? proteinGrams,
  double? carbohydrateGrams,
  double? fatGrams,
});

String? usableUsdaApiKey(String? value) {
  final key = value?.trim();
  return key == null || key.isEmpty || key.toUpperCase() == 'DEMO_KEY'
      ? null
      : key;
}

/// Both endpoint adapters use the same deterministic deployment aliases.
/// Prefer the team's name when both exist; never inspect or log key values.
String? resolveUsdaApiKey(String? Function(String name) read) =>
    usableUsdaApiKey(read('nutritionApiKey')) ??
    usableUsdaApiKey(read('usdaFoodDataCentralApiKey'));

String normalizeUsdaQuery(String query) {
  final text = query.trim();
  if (text.isEmpty || text.length > 100) {
    throw ArgumentError('Use a food search of 1–100 characters.');
  }
  return text.replaceAll(RegExp(r'\s+'), ' ');
}

class UsdaProviderUnavailable extends HttpException {
  final bool busy;
  UsdaProviderUnavailable({this.busy = false})
    : super(busy ? 'Catalogue search is busy.' : 'Food provider unavailable.');
}

/// The sole USDA transport, parser, cache and request budget for both APIs.
/// HTTP injection retains NutritionService's mockable provider boundary.
class UsdaNutritionProvider {
  static const requestTimeout = Duration(seconds: 6);
  static const cacheLifetime = Duration(minutes: 5);
  static const resultLimit = 15;
  static const maximumResponseBytes = 2000000;
  static final shared = UsdaNutritionProvider();

  final http.Client? _client;
  final Uri endpoint;
  final Duration timeout;
  final DateTime Function() _clock;
  final _cache =
      <(String, String), ({DateTime at, List<UsdaNutritionFood> foods})>{};
  final _pending = <(String, String), Future<List<UsdaNutritionFood>>>{};
  final _requests = <DateTime>[];
  final _userRequests = <(String, String), DateTime>{};

  UsdaNutritionProvider({
    http.Client? client,
    Uri? endpoint,
    this.timeout = requestTimeout,
    DateTime Function()? clock,
  }) : _client = client,
       endpoint =
           endpoint ?? Uri.https('api.nal.usda.gov', '/fdc/v1/foods/search'),
       _clock = clock ?? DateTime.now;

  Future<List<UsdaNutritionFood>> search({
    required String query,
    required String apiKey,
    String? ownerId,
  }) {
    final text = normalizeUsdaQuery(query);
    final key = usableUsdaApiKey(apiKey);
    if (key == null) throw StateError('Nutrition API is not configured.');
    // Credentials partition caches but are never sent in URLs or results.
    final identity = (key, text.toLowerCase());
    final now = _clock().toUtc();
    final cached = _cache[identity];
    if (cached != null) {
      final age = now.difference(cached.at);
      if (age >= Duration.zero && age < cacheLifetime) {
        return Future.value(cached.foods);
      }
      _cache.remove(identity);
    }
    final pending = _pending[identity];
    if (pending != null) return pending;
    _requests.removeWhere(
      (at) => now.difference(at) >= const Duration(hours: 1),
    );
    _userRequests.removeWhere(
      (_, at) => now.difference(at) >= const Duration(hours: 1),
    );
    final owner = ownerId == null ? null : (key, ownerId);
    final previous = owner == null ? null : _userRequests[owner];
    if (_requests.length >= 900 ||
        _pending.length >= 100 ||
        (previous != null &&
            now.difference(previous) < const Duration(milliseconds: 500))) {
      throw UsdaProviderUnavailable(busy: true);
    }
    _requests.add(now);
    if (owner != null) _userRequests[owner] = now;
    final request = _fetch(text, key)
        .then((foods) {
          if (_cache.length >= 100) _cache.remove(_cache.keys.first);
          _cache[identity] = (at: _clock().toUtc(), foods: foods);
          return foods;
        })
        .whenComplete(() {
          _pending.remove(identity);
        });
    _pending[identity] = request;
    return request;
  }

  Future<List<UsdaNutritionFood>> _fetch(String query, String key) async {
    final client = _client ?? http.Client();
    try {
      // One total deadline includes headers, streaming, decoding and parsing.
      return await _read(client, query, key).timeout(timeout);
    } on FormatException {
      rethrow;
    } on UsdaProviderUnavailable {
      rethrow;
    } catch (_) {
      // Do not expose transport errors, provider bodies or credentials.
      throw UsdaProviderUnavailable();
    } finally {
      if (_client == null) client.close();
    }
  }

  Future<List<UsdaNutritionFood>> _read(
    http.Client client,
    String query,
    String key,
  ) async {
    final request = http.Request('POST', endpoint)
      ..followRedirects = false
      ..headers['X-Api-Key'] = key
      ..headers['Content-Type'] = 'application/json'
      ..body = jsonEncode({
        'query': query,
        'pageSize': resultLimit,
        'dataType': ['Foundation', 'SR Legacy'],
      });
    final response = await client.send(request);
    if (response.statusCode != 200) {
      throw UsdaProviderUnavailable(busy: response.statusCode == 429);
    }
    if ((response.contentLength ?? 0) > maximumResponseBytes) {
      throw const FormatException('Food response is too large.');
    }
    final bytes = <int>[];
    await for (final chunk in response.stream) {
      bytes.addAll(chunk);
      if (bytes.length > maximumResponseBytes) {
        throw const FormatException('Food response is too large.');
      }
    }
    final decoded = jsonDecode(utf8.decode(bytes));
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid nutrition provider response.');
    }
    return parse(decoded);
  }

  static bool _validIdentity(Map<String, dynamic> food) {
    final id = food['fdcId'];
    final name = food['description'];
    return id is int &&
        id > 0 &&
        id <= 9007199254740991 &&
        name is String &&
        name.trim().isNotEmpty;
  }

  static List<UsdaNutritionFood> parse(Map<String, dynamic> body) {
    final rows = body['foods'];
    if (rows is! List) throw const FormatException('Invalid food response.');
    return List.unmodifiable([
      for (final row in rows.take(resultLimit))
        if (row is Map<String, dynamic> && _validIdentity(row)) parseFood(row),
    ]);
  }

  /// Name-based fallback retains the team's parser support, but units must be
  /// explicit. Missing nutrients stay null; household serving weights are not
  /// inferred. Foundation/SR Legacy results use the same 100 g reference.
  static UsdaNutritionFood parseFood(Map<String, dynamic> food) {
    if (!_validIdentity(food)) {
      throw const FormatException('Invalid USDA food data.');
    }
    final raw = food['foodNutrients'];
    if (raw != null && raw is! List) {
      throw const FormatException('Invalid food nutrients.');
    }
    final nutrients = raw is List ? raw.whereType<Map>() : const <Map>[];
    double? value(
      List<int> identifiers,
      List<String> names, {
      bool energy = false,
    }) {
      final found = <int, double>{};
      for (final nutrient in nutrients) {
        final id = nutrient['nutrientId'];
        var rank = -1;
        for (var index = 0; index < identifiers.length; index++) {
          if (id == identifiers[index]) rank = index;
        }
        if (rank < 0) {
          final name = nutrient['nutrientName'];
          if (id != null ||
              name is! String ||
              !names.contains(name.trim().toLowerCase())) {
            continue;
          }
          rank = identifiers.length;
        }
        final amount = nutrient['value'];
        if (amount is! num || !amount.isFinite || amount < 0) {
          throw const FormatException('Invalid food nutrient.');
        }
        final unit = nutrient['unitName'];
        final multiplier = switch (unit is String
            ? unit.trim().toLowerCase()
            : '') {
          'kcal' when energy => 1.0,
          'kj' when energy => 1 / 4.184,
          'g' || 'gram' || 'grams' when !energy => 1.0,
          'mg' when !energy => .001,
          'ug' || 'µg' || 'μg' || 'mcg' when !energy => .000001,
          _ => null,
        };
        if (multiplier == null) continue;
        final normalized = amount.toDouble() * multiplier;
        try {
          NutritionMath.amount(normalized);
        } on ArgumentError {
          throw const FormatException('Invalid food nutrient.');
        }
        final prior = found[rank];
        if (prior != null && (prior - normalized).abs() > .000001) {
          throw const FormatException('Conflicting food nutrients.');
        }
        found[rank] = normalized;
      }
      for (var rank = 0; rank <= identifiers.length; rank++) {
        if (found.containsKey(rank)) return found[rank];
      }
      return null;
    }

    final name = (food['description'] as String).trim();
    return (
      foodId: food['fdcId'] as int,
      name: name.length > 200 ? name.substring(0, 200) : name,
      calories: value([1008, 2047, 2048, 1062], ['energy'], energy: true),
      proteinGrams: value([1003], ['protein']),
      carbohydrateGrams: value([1005], ['carbohydrate, by difference']),
      fatGrams: value([1004], ['total lipid (fat)']),
    );
  }
}

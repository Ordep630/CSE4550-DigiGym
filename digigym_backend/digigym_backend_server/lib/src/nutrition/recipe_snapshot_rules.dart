import 'dart:convert';

/// Validates stored ingredient rows without changing identities or g/mL units.
abstract final class RecipeSnapshotRules {
  static String encode(Object? ingredients) {
    final raw = jsonEncode({'version': 1, 'ingredients': ingredients});
    validate(raw);
    return raw;
  }

  static void validate(String? raw) {
    if (raw == null) return;
    if (utf8.encode(raw).length > 60000) {
      throw ArgumentError('Ingredient snapshot too large.');
    }
    final doc = jsonDecode(raw);
    if (doc is! Map ||
        doc['version'] != 1 ||
        doc['ingredients'] is! List ||
        (doc['ingredients'] as List).length > 100) {
      throw ArgumentError('Invalid ingredient snapshot.');
    }
    for (final row in doc['ingredients'] as List) {
      if (row is! Map ||
          row['name'] is! String ||
          (row['name'] as String).trim().isEmpty ||
          row['amount'] is! Map) {
        throw ArgumentError('Invalid ingredient row.');
      }
      final amount = row['amount'] as Map;
      if (amount['micros'] is! int ||
          (amount['micros'] as int) <= 0 ||
          amount['unit'] is! String) {
        throw ArgumentError('Invalid ingredient quantity.');
      }
    }
  }
}

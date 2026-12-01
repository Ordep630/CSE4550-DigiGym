import 'package:digigym_backend_client/digigym_backend_client.dart';

// Preparation descriptors, not food-specific exceptions. Explicit requests for
// these preparations retain their normal text-match priority.
const _processed = {
  'breaded',
  'cured',
  'dehydrated',
  'dried',
  'powder',
  'powdered',
  'sweetened',
  'smoked',
  'pickled',
  'canned',
  'prepackaged',
  'seasoned',
  'processed',
};
const _preparations = {
  ..._processed,
  'raw',
  'uncooked',
  'cooked',
  'baked',
  'boiled',
  'roasted',
  'grilled',
  'fried',
  'steamed',
};

String _singular(String token) {
  if (token.length > 4 && token.endsWith('ies')) {
    return '${token.substring(0, token.length - 3)}y';
  }
  if (token.length > 4 &&
      ['oes', 'sses', 'shes', 'ches', 'xes', 'zes'].any(token.endsWith)) {
    return token.substring(0, token.length - 2);
  }
  if (token.length > 3 &&
      token.endsWith('s') &&
      !['ss', 'us', 'is'].any(token.endsWith)) {
    return token.substring(0, token.length - 1);
  }
  return token;
}

List<String> _words(String text) => RegExp(
  r'[\p{L}\p{N}]+',
  unicode: true,
).allMatches(text.toLowerCase()).map((m) => _singular(m.group(0)!)).toList();

int _match(List<String> query, String description, List<String> words) {
  final phrase = query.join(' ');
  if (words.join(' ') == phrase) return 0;
  if (!query.every(words.contains)) return query.any(words.contains) ? 5 : 6;
  final foodWords = query
      .where((word) => !_preparations.contains(word))
      .toList();
  final primary = foodWords.isEmpty ? query : foodWords;
  final primaryPhrase = primary.join(' ');
  // USDA often separates the food and cut with commas. Treat both "food cut"
  // and "food, cut" as the same leading subject, without promoting a different
  // food whose later qualifiers happen to mention the query.
  final subject = <String>[];
  for (final part in description.split(',')) {
    subject.addAll(_words(part));
    if (subject.join(' ') == primaryPhrase) return 1;
    if (subject.length >= primary.length) break;
  }
  if (words.take(primary.length).join(' ') == primaryPhrase) return 2;
  var next = 0;
  for (final word in words) {
    if (next < primary.length && word == primary[next]) next++;
  }
  if (words.isNotEmpty &&
      words.first == primary.first &&
      next == primary.length) {
    return 3;
  }
  return 4;
}

/// Reorders only the returned candidates. No rows are removed or manufactured;
/// original food objects, USDA descriptions, identities and portions survive.
List<FoodSearchFood> rankUsdaSearchResults(
  String query,
  List<FoodSearchFood> foods,
) {
  final tokens = _words(query);
  if (tokens.isEmpty) return List.unmodifiable(foods);
  final explicitPreparation = tokens.any(_preparations.contains);
  final ranked = [
    for (var i = 0; i < foods.length; i++)
      (() {
        final words = _words(foods[i].name);
        final preparation = explicitPreparation
            ? 0
            : words.any(_processed.contains)
            ? 2
            : words.contains('raw') || words.contains('uncooked')
            ? 0
            : 1;
        final match = _match(tokens, foods[i].name, words);
        return (
          food: foods[i],
          group: match == 0
              ? 0
              : match <= 3
              ? 1
              : match - 2,
          match: match,
          preparation: preparation,
          extra: words.length > tokens.length
              ? words.length - tokens.length
              : 0,
          index: i,
        );
      })(),
  ];
  ranked.sort((a, b) {
    for (final order in [
      a.group.compareTo(b.group),
      a.preparation.compareTo(b.preparation),
      a.match.compareTo(b.match),
      a.extra.compareTo(b.extra),
      a.index.compareTo(b.index),
    ]) {
      if (order != 0) return order;
    }
    return 0;
  });
  return List.unmodifiable(ranked.map((item) => item.food));
}

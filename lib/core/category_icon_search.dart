/// Category name search is deterministic and offline. Index both languages,
/// normalized semantic labels and official IDs once, not on every grid build.
final _knownNamespaces = RegExp(r'\b(?:fluent|phosphor|health|material|hugeicons)__');
final _wordSeparators = RegExp(r'[^a-z0-9а-я]+');
final _russianLetters = RegExp(r'^[а-я]+$');
final _englishLetters = RegExp(r'^[a-z]+$');
final _aliasSeparators = RegExp(r'[|,;]+');

String normalizeCategoryIconQuery(String value) => value
    .toLowerCase()
    .replaceAll('ё', 'е')
    .replaceAll(_knownNamespaces, '')
    .replaceAll(_wordSeparators, ' ')
    .trim();

List<String> _tokens(String value) =>
    value.isEmpty ? const [] : value.split(' ');

const _russianEndings = [
  'иями', 'ьями', 'ами', 'ями', 'ого', 'ему', 'ому', 'его', 'ыми', 'ими',
  'иях', 'ии', 'ий', 'ый', 'ой', 'ая', 'яя', 'ое', 'ее', 'ую', 'юю',
  'ых', 'их', 'ам', 'ям', 'ах', 'ях', 'ев', 'ов', 'ей', 'ие', 'ые', 'ью',
  'ия', 'ья', 'ом', 'ем', 'ою', 'ею', 'ию', 'а', 'я', 'у', 'ю',
  'ы', 'и', 'о', 'е', 'ь', 'й',
];

/// Conservative shared stem for case, number and adjective agreement.
/// Do not strip a short noun into an unrelated two-letter token.
String _stem(String token) {
  if (_russianLetters.hasMatch(token)) {
    for (final ending in _russianEndings) {
      if (token.length - ending.length >= 3 && token.endsWith(ending)) {
        return token.substring(0, token.length - ending.length);
      }
    }
  } else if (_englishLetters.hasMatch(token)) {
    if (token.length > 4 && token.endsWith('ies')) {
      return '${token.substring(0, token.length - 3)}y';
    }
    if (token.length > 3 && token.endsWith('s') &&
        !token.endsWith('ss')) {
      return token.substring(0, token.length - 1);
    }
  }
  return token;
}

class CategoryIconSearchDocument<T> {
  const CategoryIconSearchDocument(this.value, {
    required this.key,
    required this.russian,
    required this.english,
    required this.aliases,
    this.preferredAliases = '',
    required this.everyday,
  });
  final T value;
  final String key, russian, english, aliases, preferredAliases;
  final bool everyday;
}

class _IndexedIcon<T> {
  _IndexedIcon(CategoryIconSearchDocument<T> doc, this.position)
      : value = doc.value,
        everyday = doc.everyday,
        labels = [normalizeCategoryIconQuery(doc.russian),
          normalizeCategoryIconQuery(doc.english)],
        key = normalizeCategoryIconQuery(doc.key),
        aliases = doc.aliases.split(_aliasSeparators)
          .map(normalizeCategoryIconQuery).where((s) => s.isNotEmpty).toSet(),
        preferredAliases = doc.preferredAliases.split(_aliasSeparators)
          .map(normalizeCategoryIconQuery).where((s) => s.isNotEmpty).toSet() {
    labelStems = labels.map(_stemPhrase).toSet();
    aliasStems = aliases.map(_stemPhrase).toSet();
    preferredAliasStems = preferredAliases.map(_stemPhrase).toSet();
    tokens = <String>{
      for (final text in [...labels, key, ...aliases, ...preferredAliases]) ..._tokens(text),
    };
    stems = tokens.map(_stem).toSet();
  }
  final T value;
  final int position;
  final bool everyday;
  final List<String> labels;
  final String key;
  final Set<String> aliases, preferredAliases;
  late final Set<String> labelStems, aliasStems, preferredAliasStems, tokens, stems;

  static String _stemPhrase(String phrase) =>
      _tokens(phrase).map(_stem).join(' ');

  int? score(String query, List<String> terms, List<String> queryStems,
      String stemPhrase) {
    // Exact semantic labels always rank above family names and aliases.
    final priority = everyday ? 5 : 0;
    if (labels.contains(query)) return 1200 + priority;
    if (labelStems.contains(stemPhrase)) return 1150 + priority;
    if (key == query) return 1100 + priority;
    if (preferredAliases.contains(query)) return 1090 + priority;
    if (preferredAliasStems.contains(stemPhrase)) return 1080 + priority;
    if (aliases.contains(query)) return 1050 + priority;
    if (aliasStems.contains(stemPhrase)) return 1000 + priority;
    // Every *whole query token* must match, even for mixed RU/EN searches.
    // Prefix matching is limited to word boundaries (no substring matches).
    var tokenScore = 0;
    for (var i = 0; i < terms.length; i++) {
      final term = terms[i];
      if (tokens.contains(term)) {
        tokenScore += 12;
      } else if (stems.contains(queryStems[i])) {
        tokenScore += 9;
      } else if (term.length >= 2 &&
          tokens.any((word) => word.startsWith(term))) {
        tokenScore += 4;
      } else if (queryStems[i].length >= 3 &&
          stems.any((word) => word.startsWith(queryStems[i]))) {
        tokenScore += 2;
      } else {
        return null;
      }
    }
    final labelPrefix = labels.any((label) => label.startsWith(query));
    return (labelPrefix ? 600 : 100) + tokenScore + priority;
  }
}

class CategoryIconSearchIndex<T> {
  CategoryIconSearchIndex(List<CategoryIconSearchDocument<T>> documents)
      : _icons = List.unmodifiable([
          for (var i = 0; i < documents.length; i++)
            _IndexedIcon(documents[i], i),
        ]);
  final List<_IndexedIcon<T>> _icons;
  String? _lastQuery;
  List<T> _lastResults = const [];

  List<T> search(String raw) {
    final query = normalizeCategoryIconQuery(raw);
    if (_lastQuery == query) return _lastResults;
    if (query.isEmpty) return List.unmodifiable(_icons.map((icon) => icon.value));
    final terms = _tokens(query);
    final stems = terms.map(_stem).toList(growable: false);
    final phrase = stems.join(' ');
    final matches = <({int score, _IndexedIcon<T> icon})>[];
    for (final icon in _icons) {
      final score = icon.score(query, terms, stems, phrase);
      if (score != null) matches.add((score: score, icon: icon));
    }
    matches.sort((a, b) {
      final byScore = b.score.compareTo(a.score);
      return byScore != 0 ? byScore : a.icon.position.compareTo(b.icon.position);
    });
    _lastQuery = query;
    return _lastResults = List.unmodifiable(matches.map((m) => m.icon.value));
  }
}

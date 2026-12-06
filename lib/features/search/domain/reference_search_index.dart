import 'package:lpinyin/lpinyin.dart';

import '../../../core/services/fuzzy_matcher.dart';

enum SearchCategory {
  generals('Generals'),
  cards('Cards'),
  skills('Skills'),
  rules('Rules');

  const SearchCategory(this.label);
  final String label;
}

class SearchEntry {
  SearchEntry({
    required this.category,
    required this.id,
    required this.english,
    required this.chinese,
    this.detail = '',
    this.detailChinese = '',
    this.ownerEnglish = '',
    this.ownerChinese = '',
    this.editionEnglish = '',
    this.editionChinese = '',
    this.definition = '',
    this.original = '',
    this.image,
    this.skillIndex,
    String keywords = '',
  }) : _id = _normalize(id),
       _keywords = _normalize('$keywords $definition $original');

  final SearchCategory category;
  final String id;
  final String english;
  final String chinese;
  final String detail;
  final String detailChinese;
  final String ownerEnglish;
  final String ownerChinese;
  final String editionEnglish;
  final String editionChinese;
  final String definition;
  final String original;
  final String? image;
  final int? skillIndex;
  late final _names = [
    _normalize(english),
    _normalize(chinese),
    _spacedPinyin,
  ].where((name) => name.isNotEmpty).toList(growable: false);
  late final _spacedPinyin = _normalize(_pinyin(chinese, ' '));
  late final _compactPinyin = _spacedPinyin.replaceAll(' ', '');
  late final _fuzzyNames = _names.map(_FuzzyName.new).toList(growable: false);
  final String _id;
  final String _keywords;
}

final _whitespace = RegExp(r'\s+');

String _normalize(String value) =>
    value.trim().toLowerCase().replaceAll(_whitespace, ' ');

String _pinyin(String text, String separator) => PinyinHelper.getPinyin(
  text,
  separator: separator,
  format: PinyinFormat.WITHOUT_TONE,
).toLowerCase();

class _FuzzyName {
  _FuzzyName(String name)
    : _literal = TrigramProfile(name),
      _spaced = FuzzyMatcher.hasCjk(name) ? _pinyin(name, ' ').trim() : null,
      _compact = FuzzyMatcher.hasCjk(name) ? _pinyin(name, '') : null;

  final TrigramProfile _literal;
  final String? _spaced;
  final String? _compact;
  late final _romanized = switch (_spaced) {
    final name? => TrigramProfile(name),
    null => null,
  };

  bool matches(String query, TrigramProfile profile) =>
      (_compact?.contains(query) ?? false) ||
      (_spaced?.contains(query) ?? false) ||
      profile.similarity(_literal) >= FuzzyMatcher.fuzzyThreshold ||
      (_romanized != null &&
          profile.similarity(_romanized) >= FuzzyMatcher.fuzzyThreshold);
}

class ReferenceSearchIndex {
  const ReferenceSearchIndex(this.entries);

  final List<SearchEntry> entries;

  List<SearchEntry> search(
    String input,
    Set<SearchCategory> scope, {
    Set<String> inPlay = const {},
  }) {
    final query = _normalize(input);
    if (query.isEmpty) return const [];
    final hits = <({SearchEntry entry, int score})>[];
    final compact = query.replaceAll(' ', '');
    final profile = query.length >= 3 ? TrigramProfile(query) : null;
    for (final entry in entries) {
      if (scope.isNotEmpty && !scope.contains(entry.category)) continue;
      final names = entry._names;
      final int score;
      if (entry._id == query && entry.category != SearchCategory.skills) {
        score = 600;
      } else if (entry.category == SearchCategory.rules &&
          entry.detail == query) {
        score = 550;
      } else if (names.any((name) => name == query)) {
        score = 500;
      } else if (names.any((name) => name.startsWith(query))) {
        score = 400;
      } else if (names.any((name) => name.contains(query)) ||
          entry._compactPinyin.contains(compact)) {
        score = 300;
      } else if (entry._id.contains(query) || entry._keywords.contains(query)) {
        score = 200;
      } else if (profile != null &&
          entry._fuzzyNames.any((name) => name.matches(query, profile))) {
        score = 100;
      } else {
        continue;
      }
      hits.add((entry: entry, score: score));
    }
    hits.sort((a, b) {
      final byScore = b.score.compareTo(a.score);
      if (byScore != 0) return byScore;
      final byTable = (inPlay.contains(b.entry.id) ? 1 : 0).compareTo(
        inPlay.contains(a.entry.id) ? 1 : 0,
      );
      if (byTable != 0) return byTable;
      final byName = a.entry.english.compareTo(b.entry.english);
      return byName != 0 ? byName : a.entry.id.compareTo(b.entry.id);
    });
    return hits.map((hit) => hit.entry).toList(growable: false);
  }
}

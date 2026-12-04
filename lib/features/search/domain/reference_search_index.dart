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
  }) : _names = [
         _normalize(english),
         _normalize(chinese),
         _normalize(
           PinyinHelper.getPinyin(
             chinese,
             separator: ' ',
             format: PinyinFormat.WITHOUT_TONE,
           ),
         ),
       ],
       _id = _normalize(id),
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
  final List<String> _names;
  final String _id;
  final String _keywords;
}

String _normalize(String value) =>
    value.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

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
    for (final entry in entries) {
      if (scope.isNotEmpty && !scope.contains(entry.category)) continue;
      final names = entry._names.where((name) => name.isNotEmpty);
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
          entry._names.last.replaceAll(' ', '').contains(compact)) {
        score = 300;
      } else if (entry._id.contains(query) || entry._keywords.contains(query)) {
        score = 200;
      } else if (query.length >= 3 &&
          names.any((name) => FuzzyMatcher.fuzzyMatch(query, name))) {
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

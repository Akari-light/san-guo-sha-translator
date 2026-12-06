// lib/features/codex/data/repository/codex_loader.dart

import 'dart:convert';
import 'package:flutter/services.dart';
import '../models/codex_entry_dto.dart';

class _Chapter {
  final String key;
  final String filename;
  const _Chapter(this.key, this.filename);
}

const _kChapters = [
  _Chapter('setup',    'setup'),
  _Chapter('glossary', 'glossary'),
  _Chapter('flow',     'flow'),
  _Chapter('rules',    'rules'),
];

class CodexLoader {
  CodexLoader._();
  static final CodexLoader instance = CodexLoader._();

  final _cache = <String, Future<List<CodexEntryDTO>>>{};

  Future<List<CodexEntryDTO>> _load(_Chapter chapter) {
    if (_cache[chapter.key] case final pending?) return pending;
    late final Future<List<CodexEntryDTO>> pending;
    pending = _readChapter(chapter).catchError((Object error, StackTrace stack) {
      if (identical(_cache[chapter.key], pending)) _cache.remove(chapter.key);
      Error.throwWithStackTrace(error, stack);
    });
    return _cache[chapter.key] = pending;
  }

  Future<List<CodexEntryDTO>> _readChapter(_Chapter chapter) async {
    final raw = await rootBundle
        .loadString('assets/data/ruleset/${chapter.filename}.json');
    return (jsonDecode(raw) as List<dynamic>)
        .map((entry) => CodexEntryDTO.fromJson(
          entry as Map<String, dynamic>,
          chapter.key,
        ))
        .toList();
  }

  Future<List<CodexEntryDTO>> getChapter(String key) async {
    final ch = _kChapters.firstWhere((c) => c.key == key);
    return _load(ch);
  }

  Future<List<CodexEntryDTO>> getAll() async {
    final results = await Future.wait(_kChapters.map(_load));
    return results.expand((l) => l).toList();
  }

  // Live search called on every keystroke.
  // Future vector search: replace this body only — callers unchanged.
  Future<List<CodexEntryDTO>> search(String query) async {
    if (query.trim().isEmpty) return const [];
    final all = await getAll();
    final q = query.trim().toLowerCase();
    final matches = all.where((e) => e.matchesQuery(q)).toList();
    matches.sort((a, b) => _scoreEntry(b, q).compareTo(_scoreEntry(a, q)));
    return matches;
  }

  int _scoreEntry(CodexEntryDTO entry, String query) {
    var score = 0;

    final termCn = entry.termCn.toLowerCase();
    final termEn = entry.termEn.toLowerCase();
    final titleCn = entry.sectionTitleCn.toLowerCase();
    final titleEn = entry.sectionTitleEn.toLowerCase();
    final searchCn = entry.searchTextCn.toLowerCase();
    final searchEn = entry.searchTextEn.toLowerCase();

    if (termCn == query || termEn == query) score += 120;
    if (termCn.startsWith(query) || termEn.startsWith(query)) score += 80;
    if (termCn.contains(query) || termEn.contains(query)) score += 45;
    if (titleCn.contains(query) || titleEn.contains(query)) score += 20;
    if (searchCn.contains(query) || searchEn.contains(query)) score += 10;

    score += switch (entry.chapter) {
      'glossary' => 8,
      'setup' => 4,
      'flow' => 2,
      _ => 0,
    };

    return score;
  }

  void clearCache() => _cache.clear();
}

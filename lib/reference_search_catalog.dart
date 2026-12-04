import 'package:flutter/material.dart';

import 'core/navigation/app_router.dart';
import 'core/services/home_service.dart';
import 'features/codex/data/repository/codex_loader.dart';
import 'features/codex/presentation/screens/codex_entry_screen.dart';
import 'features/generals/data/repository/general_loader.dart';
import 'features/generals/presentation/screens/general_detail_screen.dart';
import 'features/library/data/repository/library_loader.dart';
import 'features/library/presentation/screens/library_detail_screen.dart';
import 'features/search/domain/reference_search_index.dart';
import 'features/search/presentation/reference_search_screen.dart';

Future<ReferenceSearchIndex>? _catalog;

Future<void> openReferenceSearch(BuildContext context, {SearchCategory? scope}) async {
  await Navigator.of(context).push(detailRoute(ReferenceSearchScreen(
    initialScope: scope,
    loadIndex: _load,
    openEntry: _openEntry,
  )));
}

Future<ReferenceSearchIndex> _load() async {
  try {
    return await (_catalog ??= _build());
  } catch (_) {
    _catalog = null;
    rethrow;
  }
}

Future<ReferenceSearchIndex> _build() async {
  final (generals, cards, rules) = await (
    GeneralLoader().getGenerals(),
    LibraryLoader().getCards(),
    CodexLoader.instance.getAll(),
  ).wait;
  return ReferenceSearchIndex([
    for (final general in generals) ...[
      SearchEntry(
        category: SearchCategory.generals, id: general.id,
        english: general.nameEn, chinese: general.nameCn, image: general.imagePath,
        keywords: general.aliases.join(' '), detail: general.id,
      ),
      for (final (index, skill) in general.skills.indexed)
        SearchEntry(
          category: SearchCategory.skills, id: general.id, skillIndex: index,
          english: skill.nameEn, chinese: skill.nameCn, image: general.imagePath,
          detail: '${general.nameEn} · ${general.id}',
          definition: skill.descriptionEn, original: skill.descriptionCn,
          keywords: '${general.nameEn} ${general.nameCn}',
        ),
    ],
    for (final card in cards)
      SearchEntry(
        category: SearchCategory.cards, id: card.id,
        english: card.nameEn, chinese: card.nameCn, image: card.imagePath,
        detail: card.categoryEn, definition: card.effectEn.join('\n'), original: card.effectCn.join('\n'),
      ),
    for (final rule in rules)
      SearchEntry(
        category: SearchCategory.rules, id: rule.id,
        english: rule.termEn.isEmpty ? rule.sectionTitleEn : rule.termEn,
        chinese: rule.termCn.isEmpty ? rule.sectionTitleCn : rule.termCn,
        detail: rule.sectionNum,
        definition: rule.definitionEn, original: rule.definitionCn,
        keywords: '${rule.sectionTitleEn} ${rule.sectionTitleCn} ${rule.searchTextEn} ${rule.searchTextCn}',
      ),
  ]);
}

Future<void> _openEntry(BuildContext context, SearchEntry entry) async {
  final Widget page;
  switch (entry.category) {
    case SearchCategory.generals:
    case SearchCategory.skills:
      final card = await GeneralLoader().findById(entry.id);
      if (card == null) return;
      await HomeService.instance.recordGeneralView(card.id);
      page = GeneralDetailScreen(card: card, initialSkillIndex: entry.skillIndex);
    case SearchCategory.cards:
      final card = await LibraryLoader().findById(entry.id);
      if (card == null) return;
      await HomeService.instance.recordLibraryView(card.id);
      page = LibraryDetailScreen(card: card);
    case SearchCategory.rules:
      final rules = await CodexLoader.instance.getAll();
      final rule = rules.firstWhere((rule) => rule.id == entry.id);
      page = CodexEntryScreen(entry: rule, showChinese: false);
  }
  if (context.mounted) await Navigator.of(context).push(detailRoute(page));
}

import 'features/codex/data/repository/codex_loader.dart';
import 'features/generals/data/repository/general_loader.dart';
import 'features/library/data/repository/library_loader.dart';
import 'features/search/domain/reference_search_index.dart';

Future<ReferenceSearchIndex>? _catalog;

Future<ReferenceSearchIndex> loadReferenceSearchIndex() async {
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
        category: SearchCategory.generals,
        id: general.id,
        english: general.nameEn,
        chinese: general.nameCn,
        image: general.imagePath,
        keywords: general.aliases.join(' '),
        detail: general.id,
        detailChinese: general.id,
        editionEnglish: '${general.faction} · ${general.expansion.labelEn}',
        editionChinese: '${general.factionCn} · ${general.expansion.labelCn}',
      ),
      for (final (index, skill) in general.skills.indexed)
        SearchEntry(
          category: SearchCategory.skills,
          id: general.id,
          skillIndex: index,
          english: skill.nameEn,
          chinese: skill.nameCn,
          image: general.imagePath,
          detail: '${general.nameEn} · ${general.id}',
          ownerEnglish: general.nameEn,
          ownerChinese: general.nameCn,
          editionEnglish: general.expansion.labelEn,
          editionChinese: general.expansion.labelCn,
          definition: skill.descriptionEn,
          original: skill.descriptionCn,
          keywords: '${general.nameEn} ${general.nameCn}',
        ),
    ],
    for (final card in cards)
      SearchEntry(
        category: SearchCategory.cards,
        id: card.id,
        english: card.nameEn,
        chinese: card.nameCn,
        image: card.imagePath,
        detail: card.categoryEn,
        detailChinese: card.categoryCn,
        definition: card.effectEn.join('\n'),
        original: card.effectCn.join('\n'),
      ),
    for (final rule in rules)
      SearchEntry(
        category: SearchCategory.rules,
        id: rule.id,
        english: rule.termEn.isEmpty ? rule.sectionTitleEn : rule.termEn,
        chinese: rule.termCn.isEmpty ? rule.sectionTitleCn : rule.termCn,
        detail: rule.sectionNum,
        detailChinese: rule.sectionNum,
        editionEnglish: rule.chapter,
        editionChinese: rule.chapter,
        definition: [
          rule.definitionEn,
          rule.searchTextEn,
        ].where((text) => text.isNotEmpty).join(' '),
        original: [
          rule.definitionCn,
          rule.searchTextCn,
        ].where((text) => text.isNotEmpty).join(' '),
        keywords:
            '${rule.sectionTitleEn} ${rule.sectionTitleCn} ${rule.searchTextEn} ${rule.searchTextCn}',
      ),
  ]);
}

import 'package:flutter/material.dart';
import 'package:sgs_sha/presentation/mobile/navigation/app_router.dart';
import 'package:sgs_sha/core/services/home_service.dart';
import 'package:sgs_sha/presentation/mobile/codex/screens/codex_entry_screen.dart';
import 'package:sgs_sha/presentation/mobile/generals/screens/general_detail_screen.dart';
import 'package:sgs_sha/presentation/mobile/library/screens/library_detail_screen.dart';
import 'package:sgs_sha/features/search/domain/reference_search_index.dart';
import 'package:sgs_sha/presentation/mobile/search/reference_search_screen.dart';
import '../../../reference_search_catalog.dart';
import '../../../features/codex/data/repository/codex_loader.dart';
import '../../../features/generals/data/repository/general_loader.dart';
import '../../../features/library/data/repository/library_loader.dart';

Future<void> openReferenceSearch(BuildContext context, {SearchCategory? scope}) async {
  await Navigator.of(context).push(detailRoute(ReferenceSearchScreen(
    initialScope: scope,
    loadIndex: loadReferenceSearchIndex,
    openEntry: _openEntry,
  )));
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

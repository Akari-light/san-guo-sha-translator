import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../features/codex/data/models/codex_entry_dto.dart';
import '../../features/codex/data/repository/codex_loader.dart';
import '../../features/search/domain/reference_search_index.dart';
import 'web_language.dart';
import 'web_search.dart';

typedef WebCodexJump = ({CodexEntryDTO rule, bool chapterOnly});

typedef _Section = ({String number, String english, String chinese});

class WebCodex extends StatefulWidget {
  const WebCodex({
    super.key,
    required this.selectedId,
    required this.onOpen,
    required this.jump,
  });

  final String? selectedId;
  final ValueChanged<String> onOpen;
  final ValueNotifier<WebCodexJump?> jump;

  @override
  State<WebCodex> createState() => _WebCodexState();
}

class _WebCodexState extends State<WebCodex> {
  static const _chapters = {
    'setup': 'Setup',
    'glossary': 'Glossary',
    'flow': 'Flow',
    'rules': 'Rules',
  };
  static const _quickLinks = [
    'flow_3_1_turn_flow',
    'rules_4_1_resolution_principles',
    'setup_1_0_role_distribution',
  ];

  late Future<List<CodexEntryDTO>> _rules = _load();
  final _search = WebSearchController()..scope.add(SearchCategory.rules);
  final _browseScroll = ScrollController();
  String _chapter = 'flow';
  _Section? _section;
  double _chapterOffset = 0;

  static _Section _sectionOf(CodexEntryDTO rule) => (
    number: rule.sectionNum,
    english: rule.sectionTitleEn,
    chinese: rule.sectionTitleCn,
  );

  Future<List<CodexEntryDTO>> _load() async {
    final rules = await CodexLoader.instance.getAll();
    final direct = rules
        .where((rule) => rule.id == widget.selectedId)
        .firstOrNull;
    if (mounted && direct != null) {
      _chapter = direct.chapter;
      _section = _sectionOf(direct);
    }
    return rules;
  }

  @override
  void initState() {
    super.initState();
    widget.jump.addListener(_jumpToIndex);
    _jumpToIndex();
  }

  void _jumpToIndex() {
    final target = widget.jump.value;
    if (target == null) return;
    if (_search.field.text.isNotEmpty) {
      _search.field.clear();
      _search.update();
    }
    _browse(
      target.rule.chapter,
      target.chapterOnly ? null : _sectionOf(target.rule),
    );
  }

  @override
  void dispose() {
    widget.jump.removeListener(_jumpToIndex);
    _search.dispose();
    _browseScroll.dispose();
    super.dispose();
  }

  void _browse(String chapter, _Section? section, {bool returning = false}) {
    if (_section == null && _browseScroll.hasClients) {
      _chapterOffset = _browseScroll.offset;
    }
    if (chapter != _chapter) _chapterOffset = 0;
    setState(() {
      _chapter = chapter;
      _section = section;
    });
    final offset = returning ? _chapterOffset : 0.0;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _browseScroll.hasClients) {
        _browseScroll.jumpTo(
          offset.clamp(0.0, _browseScroll.position.maxScrollExtent),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(13, 13, 13, 8),
        child: WebSearchField(
          search: _search,
          hint: 'Find a rule',
          autofocus: false,
          onQueryChanged: _search.load,
          onOpen: (entry) => widget.onOpen(entry.id),
        ),
      ),
      Expanded(
        child: ListenableBuilder(
          listenable: _search,
          builder: (context, _) => _search.field.text.trim().isEmpty
              ? _browseRules()
              : _searchRules(),
        ),
      ),
    ],
  );

  Widget _browseRules() => FutureBuilder(
    future: _rules,
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.waiting) {
        return const Center(child: CircularProgressIndicator());
      }
      if (snapshot.hasError) {
        return Center(
          child: TextButton(
            onPressed: () => setState(() => _rules = _load()),
            child: const WebLabel('Could not load the rules. Retry'),
          ),
        );
      }
      final rules = snapshot.data ?? [];
      final byId = {for (final rule in rules) rule.id: rule};
      final sections = <_Section, List<CodexEntryDTO>>{};
      for (final rule in rules.where((rule) => rule.chapter == _chapter)) {
        sections.putIfAbsent(_sectionOf(rule), () => []).add(rule);
      }
      final section = _section;
      final theme = Theme.of(context);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              children: [
                for (final item in _chapters.entries)
                  Expanded(
                    child: Semantics(
                      selected: _chapter == item.key,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(9),
                        onTap: () => _browse(item.key, null),
                        child: Container(
                          alignment: Alignment.center,
                          constraints: const BoxConstraints(minHeight: 44),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 2,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: _chapter == item.key
                                ? AppTheme.codexNumBg(item.key, theme.brightness == Brightness.dark)
                                : null,
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Text(
                            context.tr(item.value),
                            textAlign: TextAlign.center,
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: _chapter == item.key
                                  ? theme.colorScheme.onSurface
                                  : theme.colorScheme.onSurfaceVariant,
                              fontWeight: _chapter == item.key
                                  ? FontWeight.w800
                                  : FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: Scrollbar(
              controller: _browseScroll,
              child: ListView(
                key: const PageStorageKey('codex-outline'),
                controller: _browseScroll,
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 22),
                children: [
                  if (section == null) ...[
                    _featuredRules(byId),
                    const SizedBox(height: 18),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
                      child: Semantics(
                        header: true,
                        child: Text(
                          context.chapterName(_chapter),
                          style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                    for (final entry in sections.entries)
                      if (entry.value.length == 1)
                        _ruleTile(entry.value.single)
                      else
                        ListTile(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 7,
                          ),
                          minLeadingWidth: 44,
                          leading: _number(entry.key.number),
                          title: Text(
                            context.name(entry.key.english, entry.key.chinese),
                            style: theme.textTheme.titleSmall,
                          ),
                          trailing: const Icon(Icons.chevron_right, size: 17),
                          onTap: () => _browse(_chapter, entry.key),
                        ),
                  ] else ...[
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: () =>
                            _browse(_chapter, null, returning: true),
                        icon: const Icon(Icons.arrow_back, size: 17),
                        label: const WebLabel('Sections'),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
                      child: Text(
                        '${section.number} ${context.name(section.english, section.chinese)}',
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                    for (final rule
                        in sections[section] ?? const <CodexEntryDTO>[])
                      _ruleTile(rule),
                  ],
                ],
              ),
            ),
          ),
        ],
      );
    },
  );

  Widget _featuredRules(Map<String, CodexEntryDTO> byId) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    const icons = [Icons.schedule, Icons.account_tree_outlined, Icons.groups_outlined];
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.alphaBlend(
              const Color(0xFFC08E3A).withValues(alpha: .16),
              theme.colorScheme.surface,
            ),
            theme.colorScheme.surface,
          ],
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(9, 11, 9, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(9, 0, 9, 4),
              child: Text(
                context.tr('Quick links'),
                style: theme.textTheme.labelLarge?.copyWith(
                  color: dark ? const Color(0xFFD4B895) : const Color(0xFF70501C),
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            for (final (i, id) in _quickLinks.indexed)
              if (byId[id] case final rule?)
                ListTile(
                  minTileHeight: 46,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 9),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  leading: Icon(
                    icons[i],
                    size: 20,
                    color: AppTheme.codexChapterAccent(rule.chapter, dark),
                  ),
                  title: Text(
                    context.name(rule.termEn, rule.termCn),
                    style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  trailing: const Icon(Icons.arrow_outward, size: 15),
                  onTap: () => widget.onOpen(rule.id),
                ),
          ],
        ),
      ),
    );
  }

  Widget _searchRules() {
    if (_search.loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_search.failed) {
      return Center(
        child: TextButton(
          onPressed: _search.load,
          child: const WebLabel('Could not load search. Retry'),
        ),
      );
    }
    if (_search.results.isEmpty) {
      return const Center(child: WebLabel('No rules matched.'));
    }
    return Scrollbar(
      controller: _search.scroll,
      child: ListView.builder(
        key: const PageStorageKey('codex-search-results'),
        controller: _search.scroll,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        itemCount: _search.results.length,
        itemExtent: WebSearchController.rowHeight,
        itemBuilder: (context, i) {
          final result = _search.results[i];
          return ListTile(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            leading: _number(result.detail),
            title: Text(context.name(result.english, result.chinese)),
            subtitle: Text(
              context.chinese ? result.english : result.chinese,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: const Icon(Icons.chevron_right),
            selected:
                result.id == widget.selectedId ||
                (widget.selectedId == null && i == _search.cursor),
            selectedTileColor: Theme.of(context).colorScheme.primaryContainer,
            onTap: () => widget.onOpen(result.id),
          );
        },
      ),
    );
  }

  Widget _ruleTile(CodexEntryDTO rule) {
    final title = rule.termEn.isEmpty ? rule.sectionTitleEn : rule.termEn;
    final chinese = rule.termCn.isEmpty ? rule.sectionTitleCn : rule.termCn;
    return ListTile(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      leading: _number(rule.sectionNum, chapter: rule.chapter),
      title: Text(context.name(title, chinese)),
      trailing: const Icon(Icons.chevron_right),
      selected: rule.id == widget.selectedId,
      selectedTileColor: Theme.of(context).colorScheme.primaryContainer,
      onTap: () => widget.onOpen(rule.id),
    );
  }

  Widget _number(String value, {String? chapter}) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final key = chapter ?? _chapter;
    return Container(
      alignment: Alignment.center,
      width: 42,
      height: 29,
      decoration: BoxDecoration(
        color: AppTheme.codexNumBg(key, dark),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Text(
        value,
        style: theme.textTheme.labelSmall?.copyWith(
          color: AppTheme.codexNumText(key, dark),
        ),
      ),
    );
  }
}

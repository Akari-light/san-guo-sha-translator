import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../features/codex/data/models/codex_entry_dto.dart';
import '../../features/codex/data/repository/codex_loader.dart';
import '../../features/search/domain/reference_search_index.dart';
import 'web_search.dart';

typedef _Section = ({String number, String english, String chinese});

class WebCodex extends StatefulWidget {
  const WebCodex({super.key, required this.selectedId, required this.onOpen});

  final String? selectedId;
  final ValueChanged<String> onOpen;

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
  String _chapter = 'setup';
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
  void dispose() {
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
        padding: const EdgeInsets.fromLTRB(18, 19, 18, 13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Codex', style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 13),
            WebSearchField(
              search: _search,
              hint: 'Find a rule',
              autofocus: false,
              onQueryChanged: _search.load,
              onOpen: (entry) => widget.onOpen(entry.id),
            ),
          ],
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
            child: const Text('Could not load the rules. Retry'),
          ),
        );
      }
      final rules = snapshot.data ?? [];
      final byId = {for (final rule in rules) rule.id: rule};
      final chapter = rules.where((rule) => rule.chapter == _chapter);
      final sections = <_Section, int>{};
      for (final rule in chapter) {
        sections.update(_sectionOf(rule), (n) => n + 1, ifAbsent: () => 1);
      }
      final section = _section;
      final theme = Theme.of(context);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
            child: Wrap(
              spacing: 7,
              runSpacing: 4,
              children: [
                for (final item in _chapters.entries)
                  ChoiceChip(
                    label: Text(item.value),
                    selected: _chapter == item.key,
                    showCheckmark: false,
                    onSelected: (_) => _browse(item.key, null),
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
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
                      child: Text(
                        'Quick links',
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                    for (final id in _quickLinks)
                      if (byId[id] case final rule?) _ruleTile(rule),
                    const Divider(height: 20),
                    for (final entry in sections.entries)
                      ListTile(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        leading: _number(entry.key.number),
                        title: Text(
                          entry.key.english.isEmpty
                              ? entry.key.chinese
                              : entry.key.english,
                        ),
                        subtitle: entry.key.chinese.isEmpty
                            ? null
                            : Text(entry.key.chinese),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => _browse(_chapter, entry.key),
                      ),
                  ] else ...[
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: () =>
                            _browse(_chapter, null, returning: true),
                        icon: const Icon(Icons.arrow_back, size: 17),
                        label: const Text('Sections'),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
                      child: Text(
                        '${section.number} ${section.english.isEmpty ? section.chinese : section.english}',
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                    for (final rule in chapter.where(
                      (rule) => _sectionOf(rule) == section,
                    ))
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

  Widget _searchRules() {
    if (_search.loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_search.failed) {
      return Center(
        child: TextButton(
          onPressed: _search.load,
          child: const Text('Could not load search. Retry'),
        ),
      );
    }
    if (_search.results.isEmpty) {
      return const Center(child: Text('No rules matched.'));
    }
    return Scrollbar(
      controller: _search.scroll,
      child: ListView.builder(
        key: const PageStorageKey('codex-search-results'),
        controller: _search.scroll,
        itemCount: _search.results.length,
        itemExtent: WebSearchController.rowHeight,
        itemBuilder: (context, i) {
          final result = _search.results[i];
          return ListTile(
            leading: _number(result.detail),
            title: Text(result.english),
            subtitle: Text(result.chinese),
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
      title: Text(title.isEmpty ? chinese : title),
      subtitle: chinese.isEmpty ? null : Text(chinese),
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

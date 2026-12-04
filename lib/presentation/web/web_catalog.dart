import 'package:flutter/material.dart';

import '../../features/codex/data/models/codex_entry_dto.dart';
import '../../features/codex/data/repository/codex_loader.dart';
import '../../features/generals/data/repository/general_loader.dart';
import '../../features/library/data/repository/library_loader.dart';
import '../../features/search/domain/reference_search_index.dart';
import 'web_style.dart';

typedef _GalleryItem = ({
  String id,
  String english,
  String chinese,
  String image,
  String group,
  String? expansion,
});

class WebCatalog extends StatefulWidget {
  const WebCatalog({
    super.key,
    required this.category,
    required this.selectedId,
    required this.onOpen,
  });

  final SearchCategory category;
  final String? selectedId;
  final ValueChanged<String> onOpen;

  @override
  State<WebCatalog> createState() => _WebCatalogState();
}

class _WebCatalogState extends State<WebCatalog> {
  late Future<List<_GalleryItem>> _items = _load();
  final _scroll = ScrollController();
  String? _group;
  String? _expansion;

  bool get _generals => widget.category == SearchCategory.generals;

  Future<List<_GalleryItem>> _load() async {
    if (_generals) {
      final generals = await GeneralLoader().getGenerals();
      return [
        for (final card in generals)
          (
            id: card.id,
            english: card.nameEn,
            chinese: card.nameCn,
            image: card.imagePath,
            group: card.faction,
            expansion: card.expansion.labelEn,
          ),
      ];
    }
    final cards = await LibraryLoader().getCards();
    return [
      for (final card in cards)
        (
          id: card.id,
          english: card.nameEn,
          chinese: card.nameCn,
          image: card.imagePath,
          group: card.categoryEn,
          expansion: null,
        ),
    ];
  }

  void _filter(ValueChanged<String?> update, String? value) {
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() => update(value == '' ? null : value));
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _items,
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.waiting) {
        return const Center(child: CircularProgressIndicator());
      }
      if (snapshot.hasError) {
        return Center(
          child: TextButton(
            onPressed: () => setState(() => _items = _load()),
            child: const Text('Could not load the catalog. Retry'),
          ),
        );
      }
      final items = snapshot.data ?? [];
      final groups =
          items
              .map((item) => item.group)
              .where((group) => group.isNotEmpty)
              .toSet()
              .toList()
            ..sort();
      final expansions =
          items.map((item) => item.expansion).nonNulls.toSet().toList()..sort();
      final visible = items
          .where(
            (item) =>
                (_group == null || item.group == _group) &&
                (_expansion == null || item.expansion == _expansion),
          )
          .toList();
      return LayoutBuilder(
        builder: (context, size) {
          final sidebar = size.maxWidth >= 690;
          final filters = [
            _dropdown(
              _generals ? 'Faction' : 'Category',
              _group,
              groups,
              (v) => _group = v,
            ),
            if (_generals)
              _dropdown(
                'Expansion',
                _expansion,
                expansions,
                (v) => _expansion = v,
              ),
          ];
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              WebPaneTitle(
                _generals ? 'Generals' : 'Library',
                subtitle:
                    '${visible.length} ${_generals ? 'generals' : 'cards'}',
              ),
              const Divider(height: 1),
              if (!sidebar)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                  child: Wrap(spacing: 8, runSpacing: 8, children: filters),
                ),
              Expanded(
                child: Row(
                  children: [
                    if (sidebar) ...[
                      SizedBox(
                        width: 166,
                        child: ListView(
                          padding: const EdgeInsets.all(12),
                          children: [
                            for (final filter in filters)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: filter,
                              ),
                          ],
                        ),
                      ),
                      const VerticalDivider(width: 1),
                    ],
                    Expanded(
                      child: visible.isEmpty
                          ? const Center(
                              child: Text('No entries match these filters.'),
                            )
                          : Scrollbar(
                              controller: _scroll,
                              child: GridView.builder(
                                controller: _scroll,
                                padding: const EdgeInsets.all(16),
                                gridDelegate:
                                    const SliverGridDelegateWithMaxCrossAxisExtent(
                                      maxCrossAxisExtent: 174,
                                      mainAxisExtent: 218,
                                      mainAxisSpacing: 12,
                                      crossAxisSpacing: 12,
                                    ),
                                itemCount: visible.length,
                                itemBuilder: (context, index) {
                                  final item = visible[index];
                                  return _GalleryTile(
                                    item: item,
                                    selected: widget.selectedId == item.id,
                                    onTap: () => widget.onOpen(item.id),
                                  );
                                },
                              ),
                            ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      );
    },
  );

  Widget _dropdown(
    String label,
    String? value,
    List<String> options,
    ValueChanged<String?> update,
  ) => SizedBox(
    width: 142,
    child: DropdownButtonFormField<String>(
      initialValue: value ?? '',
      isExpanded: true,
      decoration: InputDecoration(
        labelText: label,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 9, vertical: 9),
      ),
      items: [
        DropdownMenuItem(value: '', child: Text('All')),
        for (final option in options)
          DropdownMenuItem(
            value: option,
            child: Text(option, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: (value) => _filter(update, value),
    ),
  );
}

class _GalleryTile extends StatelessWidget {
  const _GalleryTile({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final _GalleryItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final border = BorderRadius.circular(8);
    return Semantics(
      selected: selected,
      child: Material(
        color: selected ? colors.surfaceContainerHighest : colors.surface,
        shape: RoundedRectangleBorder(
          side: BorderSide(
            color: selected ? colors.primary : colors.outlineVariant,
          ),
          borderRadius: border,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          mouseCursor: SystemMouseCursors.click,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: WebArtwork(item.image),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.english,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall,
                    ),
                    Text(
                      item.chinese,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class WebCodex extends StatefulWidget {
  const WebCodex({super.key, required this.selectedId, required this.onOpen});

  final String? selectedId;
  final ValueChanged<String> onOpen;

  @override
  State<WebCodex> createState() => _WebCodexState();
}

class _WebCodexState extends State<WebCodex> {
  late Future<List<CodexEntryDTO>> _rules = CodexLoader.instance.getAll();
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const WebPaneTitle('Codex', subtitle: 'Rules by chapter'),
      const Divider(height: 1),
      Expanded(
        child: FutureBuilder(
          future: _rules,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Center(
                child: TextButton(
                  onPressed: () =>
                      setState(() => _rules = CodexLoader.instance.getAll()),
                  child: const Text('Could not load the rules. Retry'),
                ),
              );
            }
            final rules = snapshot.data ?? [];
            return Scrollbar(
              controller: _scroll,
              child: ListView(
                controller: _scroll,
                padding: const EdgeInsets.all(12),
                children: [
                  for (final (key, title) in const [
                    ('setup', 'Setup'),
                    ('glossary', 'Glossary'),
                    ('flow', 'Flow'),
                    ('rules', 'Rules'),
                  ])
                    _chapter(
                      key,
                      title,
                      rules.where((rule) => rule.chapter == key).toList(),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    ],
  );

  Widget _chapter(String key, String title, List<CodexEntryDTO> rules) =>
      ExpansionTile(
        key: PageStorageKey('chapter-$key'),
        title: Text(title),
        initiallyExpanded:
            key == 'setup' || rules.any((rule) => rule.id == widget.selectedId),
        children: [
          for (final rule in rules)
            ListTile(
              dense: true,
              selected: rule.id == widget.selectedId,
              leading: SizedBox(
                width: 51,
                child: Text(
                  rule.sectionNum,
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ),
              title: Text(
                rule.termEn.isEmpty ? rule.sectionTitleEn : rule.termEn,
              ),
              subtitle: Text(
                rule.termCn.isEmpty ? rule.sectionTitleCn : rule.termCn,
              ),
              onTap: () => widget.onOpen(rule.id),
            ),
        ],
      );
}

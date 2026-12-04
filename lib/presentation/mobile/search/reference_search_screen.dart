import 'package:flutter/material.dart';

import 'package:sgs_sha/features/search/domain/reference_search_index.dart';

class ReferenceSearchScreen extends StatefulWidget {
  const ReferenceSearchScreen({
    super.key,
    required this.loadIndex,
    required this.openEntry,
    this.initialScope,
  });

  final Future<ReferenceSearchIndex> Function() loadIndex;
  final Future<void> Function(BuildContext, SearchEntry) openEntry;
  final SearchCategory? initialScope;

  @override
  State<ReferenceSearchScreen> createState() => _ReferenceSearchScreenState();
}

class _ReferenceSearchScreenState extends State<ReferenceSearchScreen> {
  final _query = TextEditingController();
  final _scroll = ScrollController();
  late final Set<SearchCategory> _scope = {
    if (widget.initialScope case final category?) category,
  };
  ReferenceSearchIndex? _index;
  SearchEntry? _selection;
  List<SearchEntry> _results = [];
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final index = await widget.loadIndex();
      if (!mounted) return;
      _index = index;
      _updateResults();
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  void _updateResults() {
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() {
      _results = _index?.search(_query.text, _scope) ?? [];
      _selection = null;
    });
  }

  void _open(SearchEntry entry, bool split) {
    if (split) {
      setState(() => _selection = entry);
    } else {
      widget.openEntry(context, entry);
    }
  }

  @override
  void dispose() {
    _query.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Search')),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final split = constraints.maxWidth >= 840;
            return Row(
              children: [
                Expanded(
                  flex: split ? 4 : 1,
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                        child: TextField(
                          controller: _query,
                          autofocus: true,
                          textInputAction: TextInputAction.search,
                          decoration: InputDecoration(
                            labelText: 'Name, skill, rule, or card ID',
                            prefixIcon: const Icon(Icons.search),
                            suffixIcon: _query.text.isEmpty ? null : IconButton(
                              tooltip: 'Clear search',
                              icon: const Icon(Icons.clear),
                              onPressed: () {
                                _query.clear();
                                _updateResults();
                              },
                            ),
                          ),
                          onChanged: (_) => _updateResults(),
                          onSubmitted: (_) {
                            if (_results.isNotEmpty) _open(_results.first, split);
                          },
                        ),
                      ),
                      SizedBox(
                        height: 50,
                        child: ListView(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          scrollDirection: Axis.horizontal,
                          children: [
                            for (final category in SearchCategory.values)
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: FilterChip(
                                  label: Text(category.label),
                                  selected: _scope.contains(category),
                                  onSelected: (selected) {
                                    selected ? _scope.add(category) : _scope.remove(category);
                                    _updateResults();
                                  },
                                ),
                              ),
                          ],
                        ),
                      ),
                      const Divider(height: 1),
                      Expanded(child: _buildResults(split)),
                    ],
                  ),
                ),
                if (split) ...[
                  const VerticalDivider(width: 1),
                  Expanded(
                    flex: 5,
                    child: switch (_selection) {
                      final SearchEntry entry => _SearchPreview(
                        key: ObjectKey(entry),
                        entry: entry,
                        open: () => widget.openEntry(context, entry),
                      ),
                      null => const Center(child: Text('Select a result to view its translation.')),
                    },
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildResults(bool split) {
    if (_failed) {
      return Center(
        child: TextButton.icon(
          icon: const Icon(Icons.refresh),
          label: const Text('Could not load the catalog. Retry'),
          onPressed: () {
            setState(() => _failed = false);
            _load();
          },
        ),
      );
    }
    if (_index == null) return const Center(child: CircularProgressIndicator());
    if (_results.isEmpty) {
      return Center(child: Text(_query.text.trim().isEmpty
          ? 'Search in English, Chinese, or pinyin.'
          : 'No matches. Try another keyword or clear a category filter.'));
    }
    return ListView.separated(
      controller: _scroll,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      itemCount: _results.length,
      separatorBuilder: (_, _) => const Divider(height: 1, indent: 16, endIndent: 16),
      itemBuilder: (context, index) {
        final entry = _results[index];
        return ListTile(
          selected: identical(entry, _selection),
          leading: entry.image == null ? null : _Thumbnail(path: entry.image!),
          title: Text(entry.english.isEmpty ? entry.chinese : entry.english),
          subtitle: Text([entry.chinese, entry.detail, entry.category.label]
              .where((value) => value.isNotEmpty).join(' · '), maxLines: 2, overflow: TextOverflow.ellipsis),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _open(entry, split),
        );
      },
    );
  }
}

class _SearchPreview extends StatelessWidget {
  const _SearchPreview({super.key, required this.entry, required this.open});

  final SearchEntry entry;
  final VoidCallback open;

  @override
  Widget build(BuildContext context) {
    final styles = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.all(28),
      children: [
        if (entry.image case final path?)
          Align(alignment: Alignment.centerLeft, child: _Thumbnail(path: path, width: 100, height: 134)),
        const SizedBox(height: 16),
        Text(entry.english, style: styles.headlineSmall),
        Text(entry.chinese, style: styles.titleMedium),
        if (entry.detail.isNotEmpty) Text(entry.detail),
        if (entry.definition.isNotEmpty) ...[
          const SizedBox(height: 20),
          SelectableText(entry.definition, style: styles.bodyLarge),
        ],
        if (entry.original.isNotEmpty) ...[
          const SizedBox(height: 14),
          SelectableText(entry.original, style: styles.bodyMedium),
        ],
        const SizedBox(height: 20),
        Align(alignment: Alignment.centerLeft, child: FilledButton(onPressed: open, child: const Text('Open full entry'))),
      ],
    );
  }
}

class _Thumbnail extends StatelessWidget {
  const _Thumbnail({required this.path, this.width = 32, this.height = 44});

  final String path;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) => Image.asset(
    path, width: width, height: height, fit: BoxFit.contain,
    errorBuilder: (_, _, _) => SizedBox(width: width, height: height, child: const Icon(Icons.image_outlined)),
  );
}

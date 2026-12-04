import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../features/search/domain/reference_search_index.dart';
import '../../reference_search_catalog.dart';
import 'web_language.dart';
import 'web_style.dart';

class WebSearchController extends ChangeNotifier {
  final field = TextEditingController();
  final focus = FocusNode();
  final scroll = ScrollController();

  ReferenceSearchIndex? _index;
  bool _loading = false;
  bool failed = false;
  bool _disposed = false;
  final scope = <SearchCategory>{};
  List<SearchEntry> results = [];
  int cursor = 0;
  static const rowHeight = 72.0;

  Future<void> load() async {
    if (_index != null || _loading) return;
    _loading = true;
    failed = false;
    notifyListeners();
    try {
      _index = await loadReferenceSearchIndex();
    } catch (_) {
      failed = true;
    } finally {
      _loading = false;
      if (!_disposed) update();
    }
  }

  bool get loading => _loading;

  void update() {
    results = _index?.search(field.text, scope) ?? [];
    cursor = 0;
    if (scroll.hasClients) scroll.jumpTo(0);
    notifyListeners();
  }

  void move(int delta) {
    if (results.isEmpty) return;
    cursor = (cursor + delta).clamp(0, results.length - 1);
    if (scroll.hasClients) {
      final top = cursor * rowHeight;
      final position = scroll.position;
      final bottomOffset = top + rowHeight - position.viewportDimension;
      if (top < position.pixels || bottomOffset > position.pixels) {
        scroll.jumpTo(
          (top < position.pixels ? top : bottomOffset).clamp(
            0.0,
            position.maxScrollExtent,
          ),
        );
      }
    }
    notifyListeners();
  }

  void choose(ValueChanged<SearchEntry> onOpen) {
    if (results.isNotEmpty) onOpen(results[cursor]);
  }

  @override
  void dispose() {
    _disposed = true;
    field.dispose();
    focus.dispose();
    scroll.dispose();
    super.dispose();
  }
}

class WebSearchField extends StatelessWidget {
  const WebSearchField({
    super.key,
    required this.search,
    required this.onOpen,
    this.hint = 'Search references',
    this.autofocus = true,
    this.onQueryChanged,
  });

  final WebSearchController search;
  final ValueChanged<SearchEntry> onOpen;
  final String hint;
  final bool autofocus;
  final VoidCallback? onQueryChanged;

  @override
  Widget build(BuildContext context) => Focus(
    canRequestFocus: false,
    onKeyEvent: (_, event) {
      if (event is KeyUpEvent || !search.field.value.composing.isCollapsed) {
        return KeyEventResult.ignored;
      }
      switch (event.logicalKey) {
        case LogicalKeyboardKey.arrowDown:
          search.move(1);
          return KeyEventResult.handled;
        case LogicalKeyboardKey.arrowUp:
          search.move(-1);
          return KeyEventResult.handled;
        default:
          return KeyEventResult.ignored;
      }
    },
    child: ListenableBuilder(
      listenable: search,
      builder: (context, child) => TextField(
        controller: search.field,
        focusNode: search.focus,
        autofocus: autofocus,
        decoration: InputDecoration(
          hintText: context.tr(hint),
          prefixIcon: const Icon(Icons.search),
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 10),
          suffixIcon: search.field.text.isEmpty
              ? null
              : IconButton(
                  tooltip: context.tr('Clear search'),
                  onPressed: () {
                    search.field.clear();
                    search.update();
                    search.focus.requestFocus();
                  },
                  icon: const Icon(Icons.clear),
                ),
        ),
        onChanged: (_) {
          search.update();
          onQueryChanged?.call();
        },
        onEditingComplete: () {},
        onSubmitted: (_) => search.choose(onOpen),
      ),
    ),
  );
}

class WebSearchResults extends StatefulWidget {
  const WebSearchResults({
    super.key,
    required this.search,
    required this.onOpen,
    this.selectedId,
    this.selectedCategory,
    this.selectedSkill,
  });

  final WebSearchController search;
  final ValueChanged<SearchEntry> onOpen;
  final String? selectedId;
  final SearchCategory? selectedCategory;
  final int? selectedSkill;

  @override
  State<WebSearchResults> createState() => _WebSearchResultsState();
}

class _WebSearchResultsState extends State<WebSearchResults> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.search.load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final search = widget.search;
    return ListenableBuilder(
      listenable: search,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          WebPaneTitle(
            'Search',
            subtitle: search.field.text.trim().isEmpty
                ? 'Use English, Chinese, pinyin, or an ID.'
                : context.results(search.results.length),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Wrap(
              spacing: 7,
              runSpacing: 3,
              children: [
                for (final category in SearchCategory.values)
                  FilterChip(
                    label: Text(context.tr(category.label)),
                    selected: search.scope.contains(category),
                    onSelected: (enabled) {
                      enabled
                          ? search.scope.add(category)
                          : search.scope.remove(category);
                      search.update();
                    },
                  ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(child: _results(search)),
        ],
      ),
    );
  }

  Widget _results(WebSearchController search) {
    if (search.loading) return const Center(child: CircularProgressIndicator());
    if (search.failed) {
      return Center(
        child: TextButton(
          onPressed: search.load,
          child: const WebLabel('Could not load search. Retry'),
        ),
      );
    }
    if (search.results.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Text(
            search.field.text.trim().isEmpty
                ? 'Type a name or keyword to look up a reference.'
                : 'No matches. Try another keyword or clear a filter.',
          ),
        ),
      );
    }
    return Scrollbar(
      controller: search.scroll,
      child: ListView.builder(
        controller: search.scroll,
        itemExtent: WebSearchController.rowHeight,
        itemCount: search.results.length,
        itemBuilder: (context, index) {
          final entry = search.results[index];
          final open =
              entry.id == widget.selectedId &&
              entry.category == widget.selectedCategory &&
              entry.skillIndex == widget.selectedSkill;
          final selected =
              open || (widget.selectedId == null && index == search.cursor);
          return ListTile(
            selected: selected,
            selectedTileColor: Theme.of(
              context,
            ).colorScheme.surfaceContainerHighest,
            leading: SizedBox(
              width: 37,
              height: 49,
              child: WebArtwork(entry.image),
            ),
            title: Text(
              context.name(entry.english, entry.chinese),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(
              [
                entry.detail,
                context.tr(entry.category.label),
              ].where((part) => part.isNotEmpty).join(' · '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: const Icon(Icons.chevron_right, size: 17),
            onTap: () => widget.onOpen(entry),
          );
        },
      ),
    );
  }
}

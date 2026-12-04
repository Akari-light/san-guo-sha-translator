import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/services/home_service.dart';
import '../../features/game_session/domain/models/game_session_room.dart';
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
  List<SearchEntry> _matches = [];
  Set<String> inPlay = {};
  double resultExtent = rowHeight;

  int count(SearchCategory? category) => category == null
      ? _matches.length
      : _matches.where((entry) => entry.category == category).length;

  SearchEntry? find(SearchCategory category, String id) => _index?.entries
      .where((entry) => entry.category == category && entry.id == id)
      .firstOrNull;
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
    _matches = _index?.search(field.text, const {}, inPlay: inPlay) ?? [];
    results = scope.isEmpty
        ? _matches
        : _matches.where((entry) => scope.contains(entry.category)).toList();
    cursor = 0;
    if (scroll.hasClients) scroll.jumpTo(0);
    notifyListeners();
  }

  void move(int delta) {
    if (results.isEmpty) return;
    cursor = (cursor + delta).clamp(0, results.length - 1);
    if (scroll.hasClients) {
      final top = cursor * resultExtent + (resultExtent == rowHeight ? 0 : 7);
      final position = scroll.position;
      final bottomOffset = top + resultExtent - position.viewportDimension;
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
          if (search.results.isEmpty) return KeyEventResult.ignored;
          search.move(1);
          return KeyEventResult.handled;
        case LogicalKeyboardKey.arrowUp:
          if (search.results.isEmpty) return KeyEventResult.ignored;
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
        onSubmitted: (_) {
          if (search.field.value.composing.isCollapsed) search.choose(onOpen);
        },
      ),
    ),
  );
}

class WebLookup extends StatefulWidget {
  const WebLookup({
    super.key,
    required this.search,
    required this.room,
    required this.onClose,
    required this.onOpen,
    required this.selectedId,
    required this.selectedCategory,
    required this.selectedSkill,
    required this.toolbarActions,
    this.reader,
  });

  final WebSearchController search;
  final GameSessionRoom? room;
  final VoidCallback onClose;
  final ValueChanged<SearchEntry> onOpen;
  final String? selectedId;
  final SearchCategory? selectedCategory;
  final int? selectedSkill;
  final List<Widget> toolbarActions;
  final Widget? reader;

  @override
  State<WebLookup> createState() => _WebLookupState();
}

class _WebLookupState extends State<WebLookup> {
  late final _recent = HomeService.instance.getRecentlyViewed();
  final _scopeFocus = FocusScopeNode(debugLabel: 'Reference lookup');

  WebSearchController get _search => widget.search;

  @override
  void initState() {
    super.initState();
    _search.inPlay = _inPlay();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _search.load();
      _search.update();
      if (widget.reader == null) _search.focus.requestFocus();
    });
  }

  @override
  void didUpdateWidget(WebLookup oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.reader != null && widget.reader == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _search.focus.requestFocus();
      });
    }
    final seats = _inPlay();
    if (seats.length != _search.inPlay.length ||
        !seats.containsAll(_search.inPlay)) {
      _search.inPlay = seats;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _search.update();
      });
    }
  }

  Set<String> _inPlay() => {
    for (final player in widget.room?.players ?? []) ?player.generalId,
  };

  @override
  void dispose() {
    _scopeFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, size) {
      final phone = size.maxWidth < 650;
      final reading = widget.reader != null;
      final split = reading && size.maxWidth >= 930;
      final theme = Theme.of(context);
      final colors = theme.colorScheme;
      final border = BorderRadius.circular(phone ? 0 : 24);
      final maxHeight = phone
          ? size.maxHeight
          : (size.maxHeight - 64).clamp(0.0, 800.0);
      return Stack(
        fit: StackFit.expand,
        children: [
          ModalBarrier(
            color: Colors.black54,
            semanticsLabel: context.tr('Close search'),
            onDismiss: widget.onClose,
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.topCenter,
              child: AnimatedContainer(
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 150),
                curve: Curves.easeOutCubic,
                margin: phone
                    ? EdgeInsets.zero
                    : const EdgeInsets.fromLTRB(18, 32, 18, 16),
                constraints: BoxConstraints(
                  maxWidth: split ? 1160 : 680,
                  maxHeight: maxHeight,
                ),
                decoration: BoxDecoration(
                  borderRadius: border,
                  boxShadow: phone
                      ? null
                      : const [
                          BoxShadow(
                            color: Color(0x66000000),
                            blurRadius: 38,
                            offset: Offset(0, 14),
                          ),
                        ],
                ),
                child: Material(
                  color: colors.surface,
                  borderRadius: border,
                  clipBehavior: Clip.antiAlias,
                  child: FocusScope(
                    node: _scopeFocus,
                    autofocus: true,
                    onKeyEvent: (_, event) {
                      if (event is KeyDownEvent &&
                          event.logicalKey == LogicalKeyboardKey.escape &&
                          _search.field.value.composing.isCollapsed) {
                        widget.onClose();
                        return KeyEventResult.handled;
                      }
                      return KeyEventResult.ignored;
                    },
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Positioned(
                          left: 0,
                          top: 0,
                          bottom: 0,
                          width: split ? 438 : null,
                          right: split ? null : 0,
                          child: Offstage(
                            offstage: reading && !split,
                            child: ExcludeFocus(
                              excluding: reading && !split,
                              child: _lookup(phone),
                            ),
                          ),
                        ),
                        if (reading)
                          Positioned(
                            left: split ? 438 : 0,
                            top: 0,
                            bottom: 0,
                            right: 0,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                border: split
                                    ? Border(
                                        left: BorderSide(
                                          color: theme.dividerColor,
                                        ),
                                      )
                                    : null,
                              ),
                              child: widget.reader,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    },
  );

  Widget _lookup(bool phone) => ListenableBuilder(
    listenable: _search,
    builder: (context, _) {
      final theme = Theme.of(context);
      final query = _search.field.text.trim();
      final rowExtent =
          92.0 * MediaQuery.textScalerOf(context).scale(1).clamp(1, 2);
      _search.resultExtent = rowExtent;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(phone ? 14 : 22, 15, 12, 10),
            child: Row(
              children: [
                Expanded(
                  child: WebSearchField(
                    search: _search,
                    onOpen: widget.onOpen,
                    hint: 'Search cards, generals, skills, and rules',
                    autofocus: false,
                  ),
                ),
                if (widget.reader == null) ...widget.toolbarActions,
                IconButton(
                  tooltip: context.tr(phone ? 'Cancel' : 'Close search'),
                  onPressed: widget.onClose,
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
          if (query.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
              child: Wrap(
                spacing: 6,
                runSpacing: 2,
                children: [
                  for (final category in [null, ...SearchCategory.values])
                    ChoiceChip(
                      visualDensity: VisualDensity.compact,
                      showCheckmark: false,
                      label: Text(
                        '${context.tr(category?.label ?? 'All')} ${_search.count(category)}',
                      ),
                      selected: category == null
                          ? _search.scope.isEmpty
                          : _search.scope.contains(category),
                      onSelected: (_) {
                        _search.scope.clear();
                        if (category != null) _search.scope.add(category);
                        _search.update();
                        _search.focus.requestFocus();
                      },
                    ),
                ],
              ),
            ),
          Divider(height: 1, color: theme.dividerColor),
          Expanded(
            child: _search.loading
                ? const Center(child: CircularProgressIndicator())
                : _search.failed
                ? Center(
                    child: TextButton(
                      onPressed: _search.load,
                      child: const WebLabel('Could not load search. Retry'),
                    ),
                  )
                : query.isEmpty
                ? _suggestions()
                : _search.results.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      context.tr(
                        'No matches. Try another keyword or clear a filter.',
                      ),
                    ),
                  )
                : Scrollbar(
                    controller: _search.scroll,
                    child: ListView.builder(
                      key: const PageStorageKey('lookup-results'),
                      controller: _search.scroll,
                      padding: const EdgeInsets.fromLTRB(10, 7, 10, 12),
                      itemExtent: rowExtent,
                      itemCount: _search.results.length,
                      itemBuilder: (context, i) {
                        final entry = _search.results[i];
                        return _result(
                          entry,
                          query,
                          cursor: i == _search.cursor,
                        );
                      },
                    ),
                  ),
          ),
          if (!phone && query.isNotEmpty)
            DecoratedBox(
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: theme.dividerColor)),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 8,
                ),
                child: Text(
                  context.tr('↑ ↓ Move   ↵ Open   Esc Close'),
                  style: theme.textTheme.labelSmall,
                ),
              ),
            ),
        ],
      );
    },
  );

  Widget _suggestions() => FutureBuilder(
    future: _recent,
    builder: (context, snapshot) {
      final assigned = [
        for (final player in widget.room?.orderedPlayers ?? [])
          if (_search.find(SearchCategory.generals, player.generalId ?? '')
              case final entry?)
            (entry: entry, player: player.displayName),
      ];
      final recent = [
        for (final card
            in snapshot.data?.cards.take(5) ?? const <RecentlyViewedCard>[])
          ?_search.find(
            card.isGeneral ? SearchCategory.generals : SearchCategory.cards,
            card.id,
          ),
      ];
      final examples = [
        for (final (category, id) in const [
          (SearchCategory.generals, 'MO_QUN003'),
          (SearchCategory.generals, 'LE006'),
          (SearchCategory.cards, 'weapon_twin_swords'),
          (SearchCategory.rules, 'flow_3_1_turn_flow'),
        ])
          ?_search.find(category, id),
      ];
      return ListView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 18),
        children: [
          if (assigned.isNotEmpty) ...[
            _label('In play'),
            for (final seat in assigned)
              _result(seat.entry, '', player: seat.player),
          ],
          if (recent.isNotEmpty) ...[
            _label('Recently viewed'),
            for (final entry in recent) _result(entry, ''),
          ],
          if (assigned.isEmpty && recent.isEmpty && examples.isNotEmpty) ...[
            _label('Try a lookup'),
            for (final entry in examples) _result(entry, ''),
          ],
        ],
      );
    },
  );

  Widget _label(String label) => Padding(
    padding: const EdgeInsets.fromLTRB(10, 10, 10, 4),
    child: Text(
      context.tr(label),
      style: Theme.of(context).textTheme.titleSmall,
    ),
  );

  String? _excerpt(SearchEntry entry, String query) {
    if (query.isEmpty) return null;
    final preferred = context.chinese ? entry.original : entry.definition;
    final other = context.chinese ? entry.definition : entry.original;
    for (final text in [preferred, other]) {
      final index = text.toLowerCase().indexOf(query.toLowerCase());
      if (index < 0) continue;
      final start = (index - 27).clamp(0, text.length);
      final end = (index + query.length + 67).clamp(start, text.length);
      return [
        if (start > 0) '…',
        text.substring(start, end).trim(),
        if (end < text.length) '…',
      ].join();
    }
    return null;
  }

  Widget _result(
    SearchEntry entry,
    String query, {
    bool cursor = false,
    String? player,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final open =
        entry.id == widget.selectedId &&
        entry.category == widget.selectedCategory &&
        entry.skillIndex == widget.selectedSkill;
    final owner = context.name(entry.ownerEnglish, entry.ownerChinese);
    final name = context.name(entry.english, entry.chinese);
    final edition = context.name(entry.editionEnglish, entry.editionChinese);
    final details = [
      ?player,
      context.tr(entry.category.label),
      if (edition.isNotEmpty)
        entry.category == SearchCategory.rules
            ? context.chapterName(edition)
            : edition,
      if (entry.category == SearchCategory.skills ||
          entry.category == SearchCategory.generals)
        entry.id
      else
        context.name(entry.detail, entry.detailChinese),
    ].where((part) => part.isNotEmpty).join(' · ');
    final excerpt = _excerpt(entry, query);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: BorderSide(color: cursor ? colors.primary : Colors.transparent),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Semantics(
        selected: open || cursor,
        child: Material(
          shape: shape,
          color: open
              ? colors.primaryContainer
              : cursor
              ? colors.surfaceContainerHighest
              : colors.surface,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => widget.onOpen(entry),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Row(
                children: [
                  SizedBox(
                    width: 46,
                    height: 60,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: entry.image == null
                          ? ColoredBox(
                              color: colors.surfaceContainerHighest,
                              child: Icon(
                                Icons.menu_book_outlined,
                                size: 22,
                                color: colors.onSurface,
                              ),
                            )
                          : WebArtwork(entry.image),
                    ),
                  ),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          owner.isEmpty ? name : '$name · $owner',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            height: 1.2,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          details,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                        if (excerpt != null)
                          Text(
                            excerpt,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall,
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(
                    cursor ? Icons.keyboard_return : Icons.chevron_right,
                    size: 18,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

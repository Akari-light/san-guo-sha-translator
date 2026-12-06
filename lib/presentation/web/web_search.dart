import 'package:flutter/foundation.dart';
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
  Set<String> inPlay = {};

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
    results = _index?.search(field.text, scope, inPlay: inPlay) ?? [];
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
    this.showShortcut = false,
    this.large = false,
  });

  final WebSearchController search;
  final ValueChanged<SearchEntry> onOpen;
  final String hint;
  final bool autofocus;
  final VoidCallback? onQueryChanged;
  final bool showShortcut;
  final bool large;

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
      listenable: Listenable.merge([search, search.focus]),
      builder: (context, _) {
        final theme = Theme.of(context);
        final colors = theme.colorScheme;
        final focused = search.focus.hasFocus;
        final ink = colors.onSurface;
        final tint = focused ? colors.primary : ink;
        return AnimatedContainer(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 160),
          decoration: ShapeDecoration(
            shape: StadiumBorder(
              side: BorderSide(
                color: focused
                    ? colors.primary.withValues(alpha: .75)
                    : Colors.transparent,
              ),
            ),
            gradient: LinearGradient(
              colors: [
                tint.withValues(alpha: focused ? .13 : .082),
                tint.withValues(alpha: focused ? .055 : .026),
                tint.withValues(alpha: focused ? .075 : .012),
              ],
              stops: const [0, .65, 1],
            ),
          ),
          child: TextField(
            controller: search.field,
            focusNode: search.focus,
            autofocus: autofocus,
            decoration: InputDecoration(
              hintText: context.tr(hint),
              hintStyle: TextStyle(color: colors.onSurfaceVariant),
              filled: false,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              isDense: true,
              contentPadding: EdgeInsets.symmetric(
                horizontal: 8,
                vertical: large ? 15 : 10,
              ),
              prefixIcon: Icon(
                Icons.search,
                size: 20,
                color: focused ? colors.primary : colors.onSurfaceVariant,
              ),
              prefixIconConstraints: const BoxConstraints(
                minWidth: 46,
                minHeight: 44,
              ),
              suffixIcon: search.field.text.isEmpty
                  ? (showShortcut ? _shortcut(theme) : null)
                  : IconButton(
                      tooltip: context.tr('Clear search'),
                      onPressed: () {
                        search.field.clear();
                        search.update();
                        search.focus.requestFocus();
                      },
                      icon: const Icon(Icons.close, size: 17),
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
        );
      },
    ),
  );

  Widget _shortcut(ThemeData theme) {
    final colors = theme.colorScheme;
    return Align(
      widthFactor: 1,
      heightFactor: 1,
      child: Padding(
        padding: const EdgeInsets.only(right: 11),
        child: DecoratedBox(
          decoration: ShapeDecoration(
            color: colors.onSurface.withValues(alpha: .075),
            shape: const StadiumBorder(),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            child: Text(
              theme.platform == TargetPlatform.macOS ? '⌘ K' : 'Ctrl K',
              style: theme.textTheme.labelSmall?.copyWith(
                color: colors.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class WebLiveSearch extends StatefulWidget {
  const WebLiveSearch({
    super.key,
    required this.search,
    required this.onOpen,
    required this.inPlay,
    this.large = false,
  });

  final WebSearchController search;
  final ValueChanged<SearchEntry> onOpen;
  final Set<String> inPlay;
  final bool large;

  @override
  State<WebLiveSearch> createState() => WebLiveSearchState();
}

class WebLiveSearchState extends State<WebLiveSearch> {
  final _portal = OverlayPortalController();
  final _anchor = LayerLink();
  final _region = Object();

  WebSearchController get _search => widget.search;

  @override
  void initState() {
    super.initState();
    _search.focus.addListener(_focused);
  }

  @override
  void didUpdateWidget(WebLiveSearch oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!setEquals(oldWidget.inPlay, widget.inPlay) && _portal.isShowing) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_portal.isShowing) return;
        _search.inPlay = widget.inPlay;
        _search.update();
      });
    }
  }

  @override
  void dispose() {
    _search.focus.removeListener(_focused);
    super.dispose();
  }

  void _focused() {
    if (!_search.focus.hasFocus) return;
    _search.inPlay = widget.inPlay;
    _search.update();
    _search.load();
    _portal.show();
  }

  void closeSearch() {
    if (_portal.isShowing) _portal.hide();
    if (_search.focus.hasFocus) _search.focus.unfocus();
  }

  void _open(SearchEntry entry) {
    closeSearch();
    _search.field.clear();
    _search.update();
    widget.onOpen(entry);
  }

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
    bindings: {const SingleActivator(LogicalKeyboardKey.escape): closeSearch},
    child: LayoutBuilder(
      builder: (context, size) => OverlayPortal(
        controller: _portal,
        overlayChildBuilder: (context) {
          final screen = MediaQuery.sizeOf(context);
          final narrowHeader = screen.width < 650 && !widget.large;
          return Positioned.fill(
            child: CompositedTransformFollower(
              link: _anchor,
              showWhenUnlinked: false,
              targetAnchor: Alignment.bottomLeft,
              offset: Offset(narrowHeader ? -36 : 0, 8),
              child: Align(
                alignment: Alignment.topLeft,
                child: SizedBox(
                  width: narrowHeader
                      ? screen.width - 20
                      : size.maxWidth.clamp(0.0, 760.0),
                  child: TextFieldTapRegion(
                    child: TapRegion(
                      groupId: _region,
                      child: _results(screen.height),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
        child: CompositedTransformTarget(
          link: _anchor,
          child: TapRegion(
            groupId: _region,
            onTapOutside: (_) {
              if (_portal.isShowing) closeSearch();
            },
            child: WebSearchField(
              search: _search,
              autofocus: false,
              large: widget.large,
              hint: size.maxWidth > 405 || widget.large
                  ? 'Search cards, generals, skills, and rules'
                  : 'Search',
              showShortcut: size.maxWidth > 405,
              onOpen: _open,
            ),
          ),
        ),
      ),
    ),
  );

  Widget _scopeButton(BuildContext context, SearchCategory? category) {
    final colors = Theme.of(context).colorScheme;
    final selected = category == null
        ? _search.scope.isEmpty
        : _search.scope.contains(category);
    return Semantics(
      selected: selected,
      child: TextButton(
        onPressed: () {
          _search.scope.clear();
          if (category != null) _search.scope.add(category);
          _search.focus.requestFocus();
          _search.update();
        },
        style: TextButton.styleFrom(
          shape: const StadiumBorder(),
          foregroundColor: selected
              ? colors.onPrimaryContainer
              : colors.onSurfaceVariant,
          backgroundColor: selected
              ? colors.primaryContainer
              : Colors.transparent,
          minimumSize: const Size(0, 36),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          visualDensity: VisualDensity.standard,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        child: WebLabel(category?.label ?? 'All'),
      ),
    );
  }

  Widget _results(double height) => ListenableBuilder(
    listenable: _search,
    builder: (context, _) {
      final colors = Theme.of(context).colorScheme;
      final hint = _search.failed
          ? 'Could not load search'
          : _search.field.text.trim().isEmpty
          ? 'Enter a card name, skill, or ID.'
          : 'No results';
      return Material(
        elevation: 9,
        color: colors.surfaceContainer,
        shadowColor: colors.shadow.withValues(alpha: .38),
        borderRadius: BorderRadius.circular(23),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(13, 8, 13, 6),
              child: Row(
                children: [
                  for (final category in [null, ...SearchCategory.values])
                    _scopeButton(context, category),
                ],
              ),
            ),
            const Divider(height: 1, indent: 16, endIndent: 16),
            if (_search.loading) const LinearProgressIndicator(),
            if (_search.results.isEmpty && !_search.loading)
              Padding(
                padding: const EdgeInsets.all(15),
                child: _search.failed
                    ? TextButton(onPressed: _search.load, child: WebLabel(hint))
                    : Text(context.tr(hint)),
              ),
            if (_search.results.isNotEmpty)
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: (height - 190).clamp(90, 380).toDouble(),
                ),
                child: ListView.builder(
                  shrinkWrap: true,
                  padding: EdgeInsets.zero,
                  controller: _search.scroll,
                  itemExtent: WebSearchController.rowHeight,
                  itemCount: _search.results.length,
                  itemBuilder: (context, index) {
                    final entry = _search.results[index];
                    final title = context.name(entry.english, entry.chinese);
                    final owner = context.name(
                      entry.ownerEnglish,
                      entry.ownerChinese,
                    );
                    final edition = context.name(
                      entry.editionEnglish,
                      entry.editionChinese,
                    );
                    final detail = context.name(
                      entry.detail,
                      entry.detailChinese,
                    );
                    final tint = switch (entry.category) {
                      SearchCategory.generals => WebTint.lavender,
                      SearchCategory.cards => WebTint.peach,
                      SearchCategory.skills => WebTint.amber,
                      SearchCategory.rules => WebTint.mint,
                    };
                    final icon = switch (entry.category) {
                      SearchCategory.generals => Icons.person_outline,
                      SearchCategory.cards => Icons.style_outlined,
                      SearchCategory.skills => Icons.bolt_outlined,
                      SearchCategory.rules => Icons.menu_book_outlined,
                    };
                    return ListTile(
                      selected: index == _search.cursor,
                      selectedTileColor: colors.primary.withValues(alpha: .10),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                      ),
                      minLeadingWidth: 38,
                      leading: ClipRRect(
                        borderRadius: BorderRadius.circular(
                          entry.image == null ? 20 : 6,
                        ),
                        child: SizedBox(
                          width: 36,
                          height: 46,
                          child: entry.image == null
                              ? ColoredBox(
                                  color: tint.surface(context),
                                  child: Icon(
                                    icon,
                                    size: 17,
                                    color: tint.ink(context),
                                  ),
                                )
                              : WebArtwork(entry.image),
                        ),
                      ),
                      title: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        [
                          owner,
                          edition,
                          detail,
                        ].where((v) => v.isNotEmpty).toSet().join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: SizedBox(
                        width: 18,
                        child: index == _search.cursor
                            ? Icon(
                                Icons.arrow_forward,
                                size: 16,
                                color: colors.primary,
                              )
                            : null,
                      ),
                      onTap: () => _open(entry),
                    );
                  },
                ),
              ),
          ],
        ),
      );
    },
  );
}

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show SliverConstraints;

import '../../core/models/expansion.dart';
import '../../core/theme/app_theme.dart';
import '../../features/generals/data/models/general_card.dart';
import '../../features/generals/data/repository/general_loader.dart';
import '../../features/generals/domain/general_filter.dart';
import '../../features/library/data/models/library_dto.dart';
import '../../features/library/data/repository/library_loader.dart';
import '../../features/library/domain/library_filter.dart';
import '../../features/search/domain/reference_search_index.dart';
import 'web_language.dart';
import 'web_style.dart';

typedef _GalleryItem = ({
  String id,
  String english,
  String chinese,
  String image,
  String group,
  String? detail,
});

typedef _GridGeometry = ({int columns, double stride, double start});
typedef _GalleryPosition = ({_GridGeometry geometry, double offset});

enum _Sort { defaultOrder, name, cardId, power }

class WebCatalogController extends ChangeNotifier {
  WebCatalogState? state;
  void refresh() => notifyListeners();
}

class WebCatalog extends StatefulWidget {
  const WebCatalog({
    super.key,
    required this.category,
    required this.selectedId,
    required this.onOpen,
    required this.controller,
  });

  final SearchCategory category;
  final String? selectedId;
  final ValueChanged<String> onOpen;
  final WebCatalogController controller;

  @override
  State<WebCatalog> createState() => WebCatalogState();
}

class WebCatalogState extends State<WebCatalog> {
  late Future<List<Object>> _items = _load();
  final _scroll = ScrollController();
  final _controlRevision = ValueNotifier(0);
  List<_GalleryItem> _shown = [];
  String? _filterAnchor;
  bool _filterChanged = false;
  double _anchorFraction = 0;

  int get _filterCount =>
      _groups.length + _expansions.length + _subtypes.length;
  final _groups = <String>{};
  final _expansions = <Expansion>{};
  final _subtypes = <String>{};
  _Sort _sort = _Sort.defaultOrder;
  bool _reversed = false;
  _GridGeometry? _grid;
  _GalleryPosition? _galleryPosition;
  _GalleryPosition? _restorePosition;
  bool _adjustScheduled = false;

  bool get _generals => widget.category == SearchCategory.generals;

  Future<List<Object>> _load() async =>
      _generals ? GeneralLoader().getGenerals() : LibraryLoader().getCards();

  @override
  void didUpdateWidget(WebCatalog oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selectedId == null && oldWidget.selectedId != null) {
      _restorePosition = _galleryPosition;
      _galleryPosition = null;
    }
  }

  @override
  void dispose() {
    widget.controller.state = null;
    _scroll.dispose();
    _controlRevision.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    widget.controller.state = this;
    _items.then((_) {
      if (mounted) widget.controller.refresh();
    });
  }

  Widget filters(BuildContext panelContext, {bool closeButton = false}) =>
      FutureBuilder<List<Object>>(
        future: _items,
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const SizedBox.shrink();
          return ListenableBuilder(
            listenable: _controlRevision,
            builder: (context, _) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _controls(snapshot.data!, _visible(snapshot.data!).length),
                if (closeButton)
                  FilledButton(
                    onPressed: () => Navigator.pop(panelContext),
                    child: Text(context.chinese ? '查看结果' : 'Show results'),
                  ),
              ],
            ),
          );
        },
      );

  void _change(VoidCallback change) {
    _galleryPosition = null;
    _filterAnchor = null;
    _filterChanged = true;
    if (_grid case final grid?
        when _scroll.hasClients &&
            _scroll.offset >= grid.start &&
            _shown.isNotEmpty) {
      final row = (_scroll.offset - grid.start) / grid.stride;
      final first = (row.floor() * grid.columns).clamp(0, _shown.length - 1);
      _filterAnchor = _shown[first].id;
      _anchorFraction = row % 1;
    }
    setState(change);
    _controlRevision.value++;
    widget.controller.refresh();
  }

  void _toggle<T>(Set<T> selected, T value) {
    if (!selected.remove(value)) selected.add(value);
  }

  List<_GalleryItem> _visible(List<Object> all) {
    if (_generals) {
      final order = switch (_sort) {
        _Sort.defaultOrder => GeneralSortOrder.none,
        _Sort.name =>
          _reversed ? GeneralSortOrder.nameZA : GeneralSortOrder.nameAZ,
        _Sort.cardId => GeneralSortOrder.serialNumber,
        _Sort.power =>
          _reversed
              ? GeneralSortOrder.powerLowest
              : GeneralSortOrder.powerHighest,
      };
      final result = GeneralFilterState(
        factions: _groups,
        expansions: _expansions,
        sortOrder: order,
      ).apply(all.cast<GeneralCard>());
      final ordered = _sort == _Sort.cardId && _reversed
          ? result.reversed
          : result;
      return [
        for (final card in [
          ...ordered.where((card) => card.faction != 'Utilities'),
          ...ordered.where((card) => card.faction == 'Utilities'),
        ])
          (
            id: card.id,
            english: card.nameEn,
            chinese: card.nameCn,
            image: card.imagePath,
            group: card.faction,
            detail: context.name(
              card.expansion.labelEn,
              card.expansion.labelCn,
            ),
          ),
      ];
    }
    final order = _sort == _Sort.name
        ? (_reversed ? LibrarySortOrder.nameZA : LibrarySortOrder.nameAZ)
        : LibrarySortOrder.none;
    return [
      for (final card in LibraryFilterState(
        categories: _groups,
        subcategories: _subtypes,
        sortOrder: order,
      ).apply(all.cast<LibraryDTO>()))
        (
          id: card.id,
          english: card.nameEn,
          chinese: card.nameCn,
          image: card.imagePath,
          group: card.categoryEn,
          detail: card.categoryEn,
        ),
    ];
  }

  Set<String> _subtypeOptions(List<LibraryDTO> cards) => {
    for (final card in cards)
      if (_groups.contains(card.categoryEn) &&
          (card.subCategoryEn?.isNotEmpty ?? false))
        card.subCategoryEn!,
  };

  Color _groupColor(String group) => _generals
      ? AppTheme.factionColor(group)
      : AppTheme.categoryColor(
          group,
          Theme.of(context).brightness == Brightness.dark,
        );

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
            child: const WebLabel('Could not load the catalog. Retry'),
          ),
        );
      }
      final all = snapshot.data ?? [];
      final visible = _visible(all);
      _shown = visible;
      final narrow = MediaQuery.sizeOf(context).width < 650;
      return Column(
        children: [
          if (narrow) _filterAccess(),
          Expanded(
            child: Scrollbar(
              controller: _scroll,
              child: CustomScrollView(
                controller: _scroll,
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(18, 20, 18, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.tr(_generals ? 'Generals' : 'Library'),
                            style: Theme.of(context).textTheme.displaySmall
                                ?.copyWith(
                                  fontFamily: 'Instrument Serif',
                                  fontWeight: FontWeight.w400,
                                ),
                          ),
                          Text(
                            context.chinese
                                ? '${visible.length} ${_generals ? '名武将' : '张卡牌'}'
                                : '${visible.length} ${_generals ? 'generals' : 'cards'}',
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (visible.isEmpty)
                    const SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(
                        child: WebLabel('No entries match these filters.'),
                      ),
                    )
                  else
                    SliverLayoutBuilder(
                      builder: (context, constraints) =>
                          _gallery(constraints, visible),
                    ),
                ],
              ),
            ),
          ),
        ],
      );
    },
  );

  Widget _filterAccess() => Align(
    alignment: Alignment.centerLeft,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(18, 6, 18, 3),
      child: OutlinedButton.icon(
        onPressed: () => showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          showDragHandle: true,
          builder: (sheetContext) => FractionallySizedBox(
            heightFactor: .82,
            child: SafeArea(
              child: SingleChildScrollView(
                child: filters(sheetContext, closeButton: true),
              ),
            ),
          ),
        ),
        icon: const Icon(Icons.tune, size: 19),
        label: Text(
          '${context.tr('Filters & sort')}${_filterCount == 0 ? '' : ' · $_filterCount'}',
        ),
      ),
    ),
  );

  Widget _controls(List<Object> all, int count) {
    final cards = _generals ? const <LibraryDTO>[] : all.cast<LibraryDTO>();
    final generals = _generals
        ? all.cast<GeneralCard>()
        : const <GeneralCard>[];
    final groups = {
      for (final card
          in _generals
              ? generals.map((e) => e.faction)
              : cards.map((e) => e.categoryEn))
        if (card.isNotEmpty) card,
    };
    final groupOrder = _generals
        ? const ['Wei', 'Shu', 'Wu', 'Qun', 'God', 'Utilities']
        : LibraryDTO.categoryOrder;
    final ordered = [
      ...groupOrder.where(groups.contains),
      ...groups.where((group) => !groupOrder.contains(group)),
    ];
    final expansionOptions = generals.map((card) => card.expansion).toSet();
    final subtypes = _subtypeOptions(cards).toList()..sort();
    final filtered =
        _groups.isNotEmpty || _expansions.isNotEmpty || _subtypes.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 14, 6, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: [
              Text(
                context.tr('Filters & sort'),
                style: Theme.of(context).textTheme.titleSmall,
              ),
              if (filtered || _sort != _Sort.defaultOrder)
                TextButton(
                  onPressed: () => _change(() {
                    _groups.clear();
                    _expansions.clear();
                    _subtypes.clear();
                    _sort = _Sort.defaultOrder;
                    _reversed = false;
                  }),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                  ),
                  child: Text(context.chinese ? '重置' : 'Reset'),
                ),
            ],
          ),
          const SizedBox(height: 10),
          _FilterRow(
            label: _generals ? 'Faction' : 'Category',
            children: [
              _chip(
                'All',
                _groups.isEmpty,
                () => _change(() {
                  _groups.clear();
                  _subtypes.clear();
                }),
                semantics: _generals ? 'All factions' : 'All categories',
              ),
              for (final group in ordered)
                _chip(
                  group,
                  _groups.contains(group),
                  () => _change(() {
                    _toggle(_groups, group);
                    _subtypes.retainAll(_subtypeOptions(cards));
                  }),
                  accent: _groupColor(group),
                ),
            ],
          ),
          if (_generals)
            _FilterRow(
              label: 'Expansion',
              children: [
                _chip(
                  'All',
                  _expansions.isEmpty,
                  () => _change(_expansions.clear),
                  semantics: 'All expansions',
                ),
                for (final expansion in Expansion.values.where(
                  expansionOptions.contains,
                ))
                  _chip(
                    context.name(expansion.labelEn, expansion.labelCn),
                    _expansions.contains(expansion),
                    () => _change(() => _toggle(_expansions, expansion)),
                  ),
              ],
            ),
          if (subtypes.isNotEmpty)
            _FilterRow(
              label: 'Subtype',
              children: [
                _chip(
                  'All',
                  _subtypes.isEmpty,
                  () => _change(_subtypes.clear),
                  semantics: 'All subtypes',
                ),
                for (final subtype in subtypes)
                  _chip(
                    subtype,
                    _subtypes.contains(subtype),
                    () => _change(() => _toggle(_subtypes, subtype)),
                  ),
              ],
            ),
          const Divider(height: 18),
          _FilterRow(
            label: 'Sort by',
            children: [
              _sortButton('Default', _Sort.defaultOrder),
              _sortButton('Name', _Sort.name),
              if (_generals) ...[
                _sortButton('Card ID', _Sort.cardId),
                _sortButton('Power', _Sort.power),
              ],
            ],
          ),
          const SizedBox(height: 6),
          Semantics(
            liveRegion: true,
            child: Text(
              context.chinese
                  ? '$count ${_generals ? '名武将' : '张卡牌'}'
                  : '$count ${_generals ? 'generals' : 'cards'}',
              style: Theme.of(context).textTheme.labelMedium,
            ),
          ),
        ],
      ),
    );
  }

  Widget _chip(
    String label,
    bool selected,
    VoidCallback onTap, {
    Color? accent,
    String? semantics,
  }) {
    final colors = Theme.of(context).colorScheme;
    return _filterOption(
      label: label,
      semantics: semantics,
      selected: selected,
      onTap: onTap,
      icon: selected ? Icons.check_box : Icons.check_box_outline_blank,
      color: selected ? colors.primary : accent,
    );
  }

  Widget _sortButton(String label, _Sort sort) {
    final active = _sort == sort;
    final down = _reversed != (sort == _Sort.power);
    return _filterOption(
      label: active && sort != _Sort.defaultOrder
          ? '$label ${down ? '↓' : '↑'}'
          : label,
      selected: active,
      icon: active ? Icons.radio_button_checked : Icons.radio_button_unchecked,
      onTap: () => _change(() {
        _reversed = active && sort != _Sort.defaultOrder && !_reversed;
        _sort = sort;
      }),
    );
  }

  Widget _filterOption({
    required String label,
    String? semantics,
    required bool selected,
    required IconData icon,
    required VoidCallback onTap,
    Color? color,
  }) => Semantics(
    selected: selected,
    child: TextButton.icon(
      onPressed: onTap,
      style: TextButton.styleFrom(
        foregroundColor: Theme.of(context).colorScheme.onSurface,
        alignment: Alignment.centerLeft,
        minimumSize: const Size(0, 34),
        padding: const EdgeInsets.symmetric(horizontal: 3),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      icon: Icon(icon, size: 15, color: color),
      label: Text(
        context.tr(label),
        semanticsLabel: semantics == null ? null : context.tr(semantics),
      ),
    ),
  );

  Widget _gallery(SliverConstraints constraints, List<_GalleryItem> items) {
    const gap = 14.0;
    final width = constraints.crossAxisExtent;
    final minWidth = width < 650 ? 145 : 200;
    final available = (width - 36).clamp(0.0, double.infinity);
    final columns = ((available + gap) / (minWidth + gap)).floor().clamp(1, 12);
    final cell = ((available - (columns - 1) * gap) / columns).clamp(
      0.0,
      240.0,
    );
    final inset = (width - cell * columns - gap * (columns - 1)) / 2;
    final artworkHeight = cell * 880 / 630;
    final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
    final extent = artworkHeight + (_generals ? 102 : 87) * scale.clamp(1, 3);
    _adjustScroll(
      columns: columns,
      stride: extent + gap,
      start: constraints.precedingScrollExtent,
      items: items,
    );
    return SliverPadding(
      padding: EdgeInsets.fromLTRB(inset, 0, inset, 76),
      sliver: SliverGrid.builder(
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: columns,
          mainAxisExtent: extent,
          mainAxisSpacing: gap,
          crossAxisSpacing: gap,
        ),
        itemCount: items.length,
        itemBuilder: (context, index) {
          final item = items[index];
          return _GalleryTile(
            item: item,
            general: _generals,
            accent: _groupColor(item.group),
            selected: widget.selectedId == item.id,
            onTap: () {
              if (_grid case final geometry? when widget.selectedId == null) {
                _galleryPosition = (geometry: geometry, offset: _scroll.offset);
              }
              widget.onOpen(item.id);
            },
          );
        },
      ),
    );
  }

  void _adjustScroll({
    required int columns,
    required double stride,
    required double start,
    required List<_GalleryItem> items,
  }) {
    final previous = _grid;
    final next = (columns: columns, stride: stride, start: start);
    _grid = next;
    if (_adjustScheduled || !_scroll.hasClients) return;
    final offset = _scroll.offset;
    final restore = _restorePosition;
    double? target = restore == null
        ? null
        : _offsetForGrid(restore.offset, restore.geometry, next);
    _restorePosition = null;
    if (_filterChanged) {
      _filterChanged = false;
      final index = items.indexWhere((item) => item.id == _filterAnchor);
      target = index < 0
          ? 0
          : start + (index ~/ columns + _anchorFraction) * stride;
      _filterAnchor = null;
    }
    if (target == null &&
        previous != null &&
        previous != next &&
        offset > previous.start) {
      target = _offsetForGrid(offset, previous, next);
    }
    if (target == null) return;
    final destination = target;
    _adjustScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _adjustScheduled = false;
      if (mounted && _scroll.hasClients) {
        _scroll.jumpTo(
          destination.clamp(0.0, _scroll.position.maxScrollExtent),
        );
      }
    });
  }

  double _offsetForGrid(
    double offset,
    _GridGeometry previous,
    _GridGeometry next,
  ) {
    if (offset <= previous.start) return offset.clamp(0.0, next.start);
    final row = (offset - previous.start) / previous.stride;
    final firstItem = row.floor() * previous.columns;
    return next.start + (firstItem ~/ next.columns + (row % 1)) * next.stride;
  }
}

class _FilterRow extends StatelessWidget {
  const _FilterRow({required this.label, required this.children});
  final String label;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Divider(height: 17),
      Text(context.tr(label), style: Theme.of(context).textTheme.labelMedium),
      const SizedBox(height: 3),
      Wrap(spacing: 8, children: children),
    ],
  );
}

class _GalleryTile extends StatelessWidget {
  const _GalleryTile({
    required this.item,
    required this.general,
    required this.selected,
    required this.accent,
    required this.onTap,
  });
  final _GalleryItem item;
  final bool general;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final name = context.name(item.english, item.chinese);
    final caption = general || !context.chinese;
    return Semantics(
      label: caption ? null : name,
      selected: selected,
      child: Material(
        color: selected
            ? colors.primaryContainer
            : Color.alphaBlend(accent.withValues(alpha: .12), colors.surface),
        shape: RoundedRectangleBorder(
          side: BorderSide(
            color: selected ? colors.primary : accent.withValues(alpha: .45),
          ),
          borderRadius: BorderRadius.circular(14),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AspectRatio(
                aspectRatio: 630 / 880,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    WebArtwork(
                      item.image,
                      fit: BoxFit.contain,
                      fallbackLabel: caption ? null : name,
                      alignment: Alignment.center,
                    ),
                    Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: onTap,
                        excludeFromSemantics: true,
                        canRequestFocus: false,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border(bottom: BorderSide(color: accent, width: 3)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(10, 7, 10, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.tr(item.detail ?? item.group),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            letterSpacing: .5,
                          ),
                        ),
                        if (caption) ...[
                          const SizedBox(height: 4),
                          Text(
                            name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontFamily: 'Instrument Serif',
                              fontWeight: FontWeight.w400,
                              height: 1.13,
                            ),
                          ),
                        ],
                        const Spacer(),
                        Row(
                          children: [
                            if (general)
                              Expanded(
                                child: Text(
                                  context.chinese
                                      ? context.tr(item.group)
                                      : item.chinese,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.labelSmall,
                                ),
                              ),
                            if (general)
                              Text(item.id, style: theme.textTheme.labelSmall),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

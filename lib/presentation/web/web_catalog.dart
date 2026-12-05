import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show SliverConstraints;

import '../../core/models/expansion.dart';
import '../../core/services/pin_service.dart';
import '../../core/theme/app_theme.dart';
import '../../features/generals/data/models/general_card.dart';
import '../../features/generals/data/repository/general_loader.dart';
import '../../features/generals/domain/general_filter.dart';
import '../../features/library/data/models/library_dto.dart';
import '../../features/library/data/repository/library_loader.dart';
import '../../features/library/domain/library_filter.dart';
import '../../features/search/domain/reference_search_index.dart';
import 'web_language.dart';
import 'web_pin_button.dart';
import 'web_style.dart';

typedef _GalleryItem = ({
  String id,
  String english,
  String chinese,
  String image,
  String group,
  Expansion? expansion,
});

typedef _GridGeometry = ({int columns, double stride, double start});
typedef _GalleryPosition = ({_GridGeometry geometry, double offset});

enum _Sort { defaultOrder, name, cardId, power }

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
  static const _filterWidth = 240.0;
  static const _filterGap = 18.0;
  static const _desktopTileWidth = 185.0;
  static const _tileGap = 14.0;
  static const _minInlineWidth =
      _filterWidth + _filterGap + 3 * _desktopTileWidth + 2 * _tileGap;

  late Future<List<Object>> _items = _load();
  final _scroll = ScrollController();
  final _showBackToTop = ValueNotifier(false);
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
  void initState() {
    super.initState();
    _scroll.addListener(_updateBackToTop);
  }

  void _updateBackToTop() {
    _showBackToTop.value = _scroll.hasClients && _scroll.offset > 240;
  }

  void _backToTop() {
    if (!_scroll.hasClients) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _scroll.jumpTo(0);
    } else {
      _scroll.animateTo(
        0,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOutCubic,
      );
    }
  }

  Widget _backToTopControl({required bool compact}) => ValueListenableBuilder(
    valueListenable: _showBackToTop,
    builder: (context, show, _) {
      if (!show) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(left: 8),
        child: compact
            ? IconButton.outlined(
                onPressed: _backToTop,
                tooltip: context.tr('Back to top'),
                icon: const Icon(Icons.vertical_align_top, size: 19),
              )
            : OutlinedButton.icon(
                onPressed: _backToTop,
                icon: const Icon(Icons.vertical_align_top, size: 19),
                label: const WebLabel('Back to top'),
              ),
      );
    },
  );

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
    _scroll.dispose();
    _showBackToTop.dispose();
    _controlRevision.dispose();
    super.dispose();
  }

  void _openFilters(List<Object> entries) {
    showGeneralDialog<void>(
      context: context,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      barrierDismissible: true,
      pageBuilder: (dialogContext, _, _) => SafeArea(
        child: LayoutBuilder(
          builder: (context, bounds) {
            final sheet = bounds.maxWidth < 650;
            return Align(
              alignment: sheet ? Alignment.bottomCenter : Alignment.centerLeft,
              child: SizedBox(
                width: sheet ? bounds.maxWidth : 320,
                height: sheet ? null : bounds.maxHeight,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: bounds.maxHeight * (sheet ? .86 : 1),
                  ),
                  child: ListenableBuilder(
                    listenable: _controlRevision,
                    builder: (context, _) => _filterPanel(
                      entries,
                      resultCount: _visible(entries).length,
                      sheet: sheet,
                      onClose: () => Navigator.of(dialogContext).pop(),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
      transitionBuilder: (context, animation, _, child) {
        final sheet = MediaQuery.sizeOf(context).width < 650;
        return SlideTransition(
          position: Tween(
            begin: sheet ? const Offset(0, 1) : const Offset(-1, 0),
            end: Offset.zero,
          ).animate(animation.drive(CurveTween(curve: Curves.easeOutCubic))),
          child: child,
        );
      },
    );
  }

  Widget _filterPanel(
    List<Object> entries, {
    required int resultCount,
    bool sheet = false,
    VoidCallback? onClose,
  }) {
    final theme = Theme.of(context);
    final modal = onClose != null;
    final corners = !modal
        ? BorderRadius.circular(15)
        : sheet
        ? const BorderRadius.vertical(top: Radius.circular(19))
        : const BorderRadius.horizontal(right: Radius.circular(19));

    return Material(
      color: theme.colorScheme.surface,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: theme.dividerColor),
        borderRadius: corners,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
            child: Wrap(
              spacing: 8,
              runSpacing: 2,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        context.tr('Filters & sort'),
                        style: theme.textTheme.titleSmall,
                      ),
                    ),
                    _resultCount(resultCount),
                  ],
                ),
                if (_filterCount > 0)
                  TextButton(
                    onPressed: () => _change(() {
                      _groups.clear();
                      _expansions.clear();
                      _subtypes.clear();
                    }),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                    ),
                    child: const WebLabel('Clear filters'),
                  ),
              ],
            ),
          ),
          const Divider(height: 1),
          Flexible(
            fit: modal && !sheet ? FlexFit.tight : FlexFit.loose,
            child: SingleChildScrollView(
              primary: false,
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
              child: _controls(entries),
            ),
          ),
          if (onClose != null) ...[
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.all(12),
              child: FilledButton(
                onPressed: onClose,
                child: const WebLabel('Show results'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _resultCount(int count) {
    final theme = Theme.of(context);
    return Semantics(
      liveRegion: true,
      child: Text(
        context.results(count),
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }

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
            expansion: card.expansion,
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
          expansion: null,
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
      return LayoutBuilder(
        builder: (context, size) {
          final gutter = size.maxWidth >= 900 ? 34.0 : 16.0;
          final wide = size.maxWidth - 2 * gutter >= _minInlineWidth;
          final theme = Theme.of(context);
          final tint = _generals ? WebTint.lavender : WebTint.peach;
          return Padding(
            padding: EdgeInsets.only(left: gutter),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(0, 18, gutter, 13),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Semantics(
                              header: true,
                              child: Text(
                                context.tr(_generals ? 'Generals' : 'Library'),
                                style: wide
                                    ? theme.textTheme.displaySmall
                                    : theme.textTheme.headlineMedium,
                              ),
                            ),
                            if (!wide) ...[
                              const SizedBox(height: 4),
                              _resultCount(visible.length),
                            ],
                          ],
                        ),
                      ),
                      if (!wide)
                        OutlinedButton.icon(
                          onPressed: () => _openFilters(all),
                          icon: const Icon(Icons.tune, size: 18),
                          label: Text(
                            context.tr('Filters & sort') +
                                (_filterCount > 0 ? ' · $_filterCount' : ''),
                          ),
                        ),
                      if (visible.isNotEmpty)
                        _backToTopControl(compact: size.maxWidth < 650),
                    ],
                  ),
                ),
                Divider(height: 1, endIndent: gutter),
                const SizedBox(height: 11),
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (wide) ...[
                        SizedBox(
                          width: _filterWidth,
                          child: _filterPanel(all, resultCount: visible.length),
                        ),
                        const SizedBox(width: _filterGap),
                      ],
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (_filterCount > 0)
                              Padding(
                                padding: EdgeInsets.only(right: gutter),
                                child: _activeFilters(all, tint),
                              ),
                            Expanded(
                              child: Scrollbar(
                                controller: _scroll,
                                scrollbarOrientation: ScrollbarOrientation.right,
                                child: ScrollConfiguration(
                                  behavior: ScrollConfiguration.of(context)
                                      .copyWith(scrollbars: false),
                                  child: CustomScrollView(
                                    key: PageStorageKey(widget.category),
                                    controller: _scroll,
                                    slivers: [
                                      SliverPadding(
                                        padding: EdgeInsets.only(right: gutter),
                                        sliver: visible.isEmpty
                                            ? const SliverFillRemaining(
                                                hasScrollBody: false,
                                                child: Center(
                                                  child: WebLabel(
                                                    'No entries match these filters.',
                                                  ),
                                                ),
                                              )
                                            : SliverLayoutBuilder(
                                                builder: (context, constraints) =>
                                                    _gallery(
                                                      constraints,
                                                      visible,
                                                      desktopTiles: wide,
                                                    ),
                                              ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      );
    },
  );

  Widget _activeFilters(List<Object> entries, WebTint tint) {
    final selections = <(String, VoidCallback)>[
      for (final group in _groups)
        (
          context.tr(group),
          () => _change(() {
            _groups.remove(group);
            if (!_generals) {
              _subtypes.retainAll(_subtypeOptions(entries.cast<LibraryDTO>()));
            }
          }),
        ),
      for (final expansion in _expansions)
        (
          context.name(expansion.labelEn, expansion.labelCn),
          () => _change(() => _expansions.remove(expansion)),
        ),
      for (final subtype in _subtypes)
        (context.tr(subtype), () => _change(() => _subtypes.remove(subtype))),
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final (name, remove) in selections)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: InputChip(
                  label: Text(name),
                  deleteIcon: const Icon(Icons.close, size: 15),
                  deleteButtonTooltipMessage: context.chinese
                      ? '移除 $name'
                      : 'Remove $name',
                  backgroundColor: tint.surface(context),
                  labelStyle: TextStyle(color: tint.ink(context)),
                  onDeleted: remove,
                  shape: const StadiumBorder(),
                  side: BorderSide.none,
                  visualDensity: VisualDensity.compact,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _controls(List<Object> all) {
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _FilterRow(
          label: 'Sort by',
          columns: 2,
          children: [
            _sortButton('Default', _Sort.defaultOrder),
            _sortButton('Name', _Sort.name),
            if (_generals) ...[
              _sortButton('Card ID', _Sort.cardId),
              _sortButton('Power', _Sort.power),
            ],
          ],
        ),
        const Divider(height: 21),
        _FilterRow(
          label: _generals ? 'Faction' : 'Category',
          columns: 2,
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
        if (_generals) ...[
          const Divider(height: 21),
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
                  expansion: expansion,
                ),
            ],
          ),
        ],
        if (subtypes.isNotEmpty) ...[
          const Divider(height: 21),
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
        ],
      ],
    );
  }

  Widget _chip(
    String label,
    bool selected,
    VoidCallback onTap, {
    Color? accent,
    String? semantics,
    Expansion? expansion,
  }) {
    return _filterOption(
      label: label,
      semantics: semantics,
      selected: selected,
      onTap: onTap,
      indicator: selected ? Icons.check : null,
      accent: accent,
      expansion: expansion,
    );
  }

  Widget _sortButton(String label, _Sort sort) {
    final active = _sort == sort;
    final down = _reversed != (sort == _Sort.power);
    final showDirection = active && sort != _Sort.defaultOrder;
    return _filterOption(
      label: label,
      semantics: showDirection
          ? "${context.tr(label)}, ${context.tr(down ? 'Descending' : 'Ascending')}"
          : null,
      selected: active,
      indicator: showDirection
          ? (down ? Icons.arrow_downward : Icons.arrow_upward)
          : active
          ? Icons.check
          : null,
      onTap: () => _change(() {
        _reversed = active && sort != _Sort.defaultOrder && !_reversed;
        _sort = sort;
      }),
    );
  }

  Widget _filterOption({
    required String label,
    required bool selected,
    required VoidCallback onTap,
    String? semantics,
    IconData? indicator,
    Color? accent,
    Expansion? expansion,
  }) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      selected: selected,
      child: TextButton(
        onPressed: onTap,
        style: TextButton.styleFrom(
          foregroundColor: selected ? colors.onPrimaryContainer : colors.onSurface,
          backgroundColor: selected
              ? colors.primaryContainer
              : colors.surfaceContainer,
          alignment: Alignment.centerLeft,
          minimumSize: const Size(0, 44),
          visualDensity: VisualDensity.standard,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        child: Row(
          children: [
            if (expansion != null) ...[
              _ExpansionFilterToken(expansion: expansion),
              const SizedBox(width: 8),
            ] else if (accent != null) ...[
              Icon(Icons.circle, size: 7, color: accent),
              const SizedBox(width: 5),
            ],
            Expanded(
              child: Text(
                context.tr(label),
                semanticsLabel: semantics == null ? null : context.tr(semantics),
              ),
            ),
            if (indicator != null) ...[
              const SizedBox(width: 3),
              Icon(indicator, size: 15),
            ],
          ],
        ),
      ),
    );
  }

  Widget _gallery(
    SliverConstraints constraints,
    List<_GalleryItem> items, {
    required bool desktopTiles,
  }) {
    const gap = _tileGap;
    final width = constraints.crossAxisExtent;
    final minWidth = desktopTiles || width >= 650 ? _desktopTileWidth : 135;
    final available = width;
    final columns = ((available + gap) / (minWidth + gap)).floor().clamp(1, 12);
    final cell = ((available - (columns - 1) * gap) / columns).clamp(
      0.0,
      240.0,
    );
    final inset = (width - cell * columns - gap * (columns - 1)) / 2;
    final artworkHeight = cell * 880 / 630;
    final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
    final extent = artworkHeight + (_generals ? 70 : 79) * scale.clamp(1, 3);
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
  const _FilterRow({
    required this.label,
    required this.children,
    this.columns = 1,
  });

  final String label;
  final List<Widget> children;
  final int columns;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Semantics(
        header: true,
        child: Text(
          context.tr(label),
          style: Theme.of(context).textTheme.labelLarge,
        ),
      ),
      const SizedBox(height: 7),
      for (var index = 0; index < children.length; index += columns) ...[
        if (index > 0) const SizedBox(height: 5),
        if (columns == 1)
          children[index]
        else
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: children[index]),
                const SizedBox(width: 5),
                Expanded(
                  child: index + 1 < children.length
                      ? children[index + 1]
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
      ],
    ],
  );
}

class _ExpansionFilterToken extends StatelessWidget {
  const _ExpansionFilterToken({required this.expansion});

  final Expansion expansion;

  @override
  Widget build(BuildContext context) {
    final color = AppTheme.expansionColor(expansion);
    return ExcludeSemantics(
      child: Container(
        constraints: const BoxConstraints(minWidth: 27, minHeight: 25),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: const Color(0xff191919),
          border: Border.all(color: color.withValues(alpha: .55)),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          expansion.badge,
          style: TextStyle(
            color: color,
            fontSize: expansion.badge.length == 1 ? 13 : 10,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }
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
    final expansion = item.expansion;
    final pinType = general ? PinType.general : PinType.library;
    final expansionName = expansion == null
        ? null
        : context.name(expansion.labelEn, expansion.labelCn);
    final nameStyle = theme.textTheme.titleMedium?.copyWith(
      fontWeight: FontWeight.w700,
      height: 1.13,
    );
    return Material(
      color: selected
          ? colors.primaryContainer
          : Color.alphaBlend(accent.withValues(alpha: .055), colors.surface),
      shape: RoundedRectangleBorder(
        side: BorderSide(
          color: selected ? colors.primary : accent.withValues(alpha: .45),
        ),
        borderRadius: BorderRadius.circular(14),
      ),
      elevation: 1,
      shadowColor: colors.shadow.withValues(alpha: .15),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Semantics(
            button: true,
            selected: selected,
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
                        border: Border(
                          bottom: BorderSide(color: accent, width: 2.5),
                        ),
                      ),
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(10, 7, 10, general ? 6 : 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (expansion != null)
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Flexible(
                                    child: Padding(
                                      padding: const EdgeInsets.only(top: 3),
                                      child: Text(
                                        name,
                                        semanticsLabel: '$name, $expansionName',
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: nameStyle,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Tooltip(
                                    message: expansionName!,
                                    excludeFromSemantics: true,
                                    child: ExcludeSemantics(
                                      child: DecoratedBox(
                                        decoration: BoxDecoration(
                                          color: const Color(0xff191919),
                                          border: Border.all(
                                            color: Colors.white54,
                                            width: .5,
                                          ),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 9,
                                            vertical: 5,
                                          ),
                                          child: Text(
                                            expansion.badge,
                                            style: theme.textTheme.labelSmall?.copyWith(
                                              color: accent,
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                              height: 1.1,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              )
                            else ...[
                              Text(
                                name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: nameStyle,
                              ),
                              const SizedBox(height: 6),
                              DecoratedBox(
                                decoration: BoxDecoration(
                                  color: Color.alphaBlend(
                                    accent.withValues(alpha: .15),
                                    colors.surfaceContainer,
                                  ),
                                  borderRadius: BorderRadius.circular(5),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  child: Text(
                                    context.tr(item.group),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: colors.onSurface,
                                      fontWeight: FontWeight.w600,
                                      height: 1.1,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                            if (general) ...[
                              const Spacer(),
                              Align(
                                alignment: Alignment.centerRight,
                                child: Text(
                                  item.id,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    height: 1.1,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            top: 2,
            right: 2,
            child: WebPinButton(
              key: ValueKey((item.id, pinType)),
              id: item.id,
              type: pinType,
              artworkLabel: name,
            ),
          ),
        ],
      ),
    );
  }
}

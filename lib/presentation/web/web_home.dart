import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../core/services/home_service.dart';
import '../../core/theme/app_theme.dart';
import '../../features/game_session/application/game_session_controller.dart';
import '../../features/generals/data/models/general_card.dart';
import '../../features/generals/data/repository/general_loader.dart';
import '../../features/search/domain/reference_search_index.dart';
import 'web_language.dart';
import 'web_navigation.dart';
import 'web_style.dart';

class WebHome extends StatefulWidget {
  const WebHome({
    super.key,
    required this.room,
    required this.onEntry,
    required this.onGenerals,
    required this.onLibrary,
    required this.onCodex,
    required this.onRoom,
    required this.onJoin,
    required this.onInPlay,
  });

  final GameSessionController? room;
  final void Function(SearchCategory, String) onEntry;
  final VoidCallback onGenerals;
  final VoidCallback onLibrary;
  final VoidCallback onCodex;
  final VoidCallback onRoom;
  final VoidCallback onJoin;
  final ValueChanged<String> onInPlay;

  @override
  State<WebHome> createState() => _WebHomeState();
}

class _WebHomeState extends State<WebHome> {
  final _home = HomeService.instance;
  late final _generals = GeneralLoader().getGenerals();
  late final StreamSubscription<dynamic> _pinsChanged;
  late final StreamSubscription<void> _recentChanged;
  late Future<PinnedCards> _pins;
  bool _clearingPins = false;
  late Future<RecentlyViewed> _recent;
  final _historyScroll = ScrollController();
  final _historyKey = GlobalKey();
  final _historyEdges = ValueNotifier((previous: false, next: false));

  @override
  void initState() {
    super.initState();
    _pins = _home.getPinnedCards();
    _recent = _home.getRecentlyViewed();
    _pinsChanged = _home.changes.listen((_) {
      if (mounted) setState(() => _pins = _home.getPinnedCards());
    });
    _recentChanged = _home.recentChanges.listen((_) {
      if (mounted) setState(() => _recent = _home.getRecentlyViewed());
    });
  }

  @override
  void dispose() {
    _historyScroll.dispose();
    _historyEdges.dispose();
    _pinsChanged.cancel();
    _recentChanged.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.room ?? const AlwaysStoppedAnimation(null),
    builder: (context, _) => _homeLayout(),
  );

  Widget _homeLayout() => LayoutBuilder(
    builder: (context, size) {
      final wide = size.maxWidth >= 828;
      final narrow = size.maxWidth < 650;
      final active = widget.room?.room != null;
      final gutter = WebFrame.homeGutter(size.maxWidth);
      return ListView(
        padding: EdgeInsets.fromLTRB(gutter, narrow ? 14 : 22, gutter, 34),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: WebFrame.homeMaxWidth),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _browse(narrow: narrow),
                  const SizedBox(height: 22),
                  if (wide && active)
                    _withRoom(_historySection())
                  else ...[
                    if (active) ...[_session(), const SizedBox(height: 22)],
                    _historySection(),
                  ],
                  const SizedBox(height: 22),
                  if (wide && !active && widget.room != null)
                    _withRoom(_pinned())
                  else ...[
                    _pinned(),
                    if (!active && widget.room != null) ...[
                      const SizedBox(height: 22),
                      _session(),
                    ],
                  ],
                ],
              ),
            ),
          ),
        ],
      );
    },
  );

  Widget _withRoom(Widget references) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(flex: 7, child: references),
      const SizedBox(width: 28),
      Expanded(flex: 3, child: _session()),
    ],
  );

  Widget _browse({required bool narrow}) {
    final generals = _BrowseLink(
      title: 'Browse generals',
      icon: Icons.person_outline,
      tint: WebTint.lavender,
      artwork: const WebArtwork(
        'assets/images/web_general_banner.webp',
        fit: BoxFit.cover,
        alignment: Alignment(.45, -.15),
      ),
      onTap: widget.onGenerals,
    );
    final library = _BrowseLink(
      title: 'Browse cards',
      icon: Icons.style_outlined,
      tint: WebTint.peach,
      artwork: const _LibraryBannerArtwork(),
      onTap: widget.onLibrary,
    );
    final codex = _BrowseLink(
      title: 'Find a rule',
      icon: Icons.menu_book_outlined,
      tint: WebTint.lavender,
      rulebook: true,
      compact: narrow,
      onTap: widget.onCodex,
    );
    return Column(
      children: [
        Row(
          children: [
            Expanded(flex: narrow ? 1 : 11, child: generals),
            const SizedBox(width: 12),
            Expanded(flex: narrow ? 1 : 10, child: library),
            if (!narrow) ...[
              const SizedBox(width: 12),
              Expanded(flex: 8, child: codex),
            ],
          ],
        ),
        if (narrow) ...[const SizedBox(height: 8), codex],
      ],
    );
  }

  Widget _session() {
    final controller = widget.room!;
    final room = controller.room;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final muted = colors.onSurfaceVariant;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: colors.outlineVariant)),
        gradient: room == null
            ? null
            : LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  colors.primary.withValues(alpha: .12),
                  colors.primary.withValues(alpha: 0),
                ],
              ),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(room == null ? 0 : 14, 13, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.groups_outlined, size: 21, color: colors.primary),
                const SizedBox(width: 9),
                Expanded(child: _heading('Room')),
              ],
            ),
            const SizedBox(height: 12),
            if (room == null)
              Text(context.tr('No active room'), style: TextStyle(color: muted))
            else ...[
              Text(
                '${context.roomCode(room.roomCode)} · ${context.playerCount(room.players.length)}',
                style: theme.textTheme.labelLarge?.copyWith(color: muted),
              ),
              const SizedBox(height: 9),
              FutureBuilder<List<GeneralCard>>(
                future: _generals,
                builder: (context, snapshot) {
                  final byId = {
                    for (final card in snapshot.data ?? <GeneralCard>[])
                      card.id: card,
                  };
                  return Column(
                    children: [
                      if (snapshot.connectionState == ConnectionState.waiting)
                        const LinearProgressIndicator(),
                      for (final seat in room.orderedPlayers)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: _roomSeat(
                            general: byId[seat.generalId],
                            skin: byId[seat.skinId],
                            player: seat.displayName,
                            generalId: seat.generalId,
                            presence: context.tr(seat.presence.name),
                            coordinator:
                                seat.playerId == room.coordinatorPlayerId,
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
            if (controller.busy || controller.connection.isRecovering)
              const LinearProgressIndicator(),
            if ((controller.error ?? controller.connection.message)
                case final message?)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Semantics(
                  liveRegion: true,
                  child: Text(context.tr(message)),
                ),
              ),
            const SizedBox(height: 9),
            Wrap(
              spacing: 7,
              runSpacing: 6,
              children: [
                if (room != null)
                  _roomAction(
                    'Open room',
                    widget.onRoom,
                    primary: true,
                  )
                else ...[
                  _roomAction('Create room', widget.onRoom, primary: true),
                  _roomAction('Join room', widget.onJoin),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _roomAction(
    String label,
    VoidCallback onPressed, {
    bool primary = false,
  }) => primary
      ? FilledButton(onPressed: onPressed, child: WebLabel(label))
      : TextButton(onPressed: onPressed, child: WebLabel(label));

  Widget _roomSeat({
    required GeneralCard? general,
    required GeneralCard? skin,
    required String player,
    required String? generalId,
    required String presence,
    required bool coordinator,
  }) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surface.withValues(alpha: .70),
      borderRadius: BorderRadius.circular(10),
      child: ListTile(
        dense: true,
        minLeadingWidth: 32,
        horizontalTitleGap: 8,
        contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        leading: ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: SizedBox(
            width: 31,
            height: 42,
            child: WebArtwork((skin ?? general)?.imagePath),
          ),
        ),
        title: Text(
          [
            player,
            if (coordinator) context.tr('Coordinator'),
            presence,
          ].join(' · '),
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        subtitle: Text(
          general == null
              ? generalId ?? context.tr('Choosing a general')
              : context.name(general.nameEn, general.nameCn),
          style: theme.textTheme.titleSmall,
        ),
        trailing: general == null
            ? null
            : const Icon(Icons.chevron_right, size: 17),
        onTap: general == null ? null : () => widget.onInPlay(general.id),
      ),
    );
  }

  Widget _heading(String label) => Semantics(
    header: true,
    child: Text(
      context.tr(label),
      style: Theme.of(context).textTheme.titleLarge?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -.45,
      ),
    ),
  );

  Widget _historySection() => FutureBuilder<RecentlyViewed>(
    key: _historyKey,
    future: _recent,
    builder: (context, snapshot) => _history(snapshot),
  );

  Future<void> _confirmClearPins() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const WebLabel('Clear all pins?'),
        content: const WebLabel(
          'This removes all pinned generals and Library cards from Home.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const WebLabel('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const WebLabel('Clear pins'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    setState(() => _clearingPins = true);
    try {
      await _home.clearAll();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: WebLabel('Could not clear pins.')),
        );
      }
    } finally {
      if (mounted) setState(() => _clearingPins = false);
    }
  }

  Widget _pinned() => FutureBuilder<PinnedCards>(
    future: _pins,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: () => setState(() => _pins = _home.getPinnedCards()),
            child: const WebLabel('Could not load references. Retry'),
          ),
        );
      }
      final pins = snapshot.data;
      if (pins == null || pins.isEmpty) return const SizedBox.shrink();
      final cards = [
        ...pins.generals.map(RecentlyViewedCard.fromGeneral),
        ...pins.library.map(RecentlyViewedCard.fromLibrary),
      ];
      const spacing = 16.0;
      return LayoutBuilder(
        builder: (context, bounds) {
          final width = bounds.maxWidth < 530
              ? bounds.maxWidth
              : (bounds.maxWidth - spacing) / 2;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(child: _heading('Pinned')),
                  TextButton(
                    onPressed: _clearingPins ? null : _confirmClearPins,
                    style: TextButton.styleFrom(
                      foregroundColor: Theme.of(context)
                          .colorScheme
                          .onSurfaceVariant,
                    ),
                    child: const WebLabel('Clear pins'),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: spacing,
                runSpacing: 4,
                children: [
                  for (final card in cards)
                    SizedBox(width: width, child: _pinnedRow(card)),
                ],
              ),
            ],
          );
        },
      );
    },
  );

  Widget _pinnedRow(RecentlyViewedCard card) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final muted = theme.textTheme.labelMedium?.copyWith(
      color: colors.onSurfaceVariant,
    );
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _openReference(card),
        child: Container(
          height: MediaQuery.textScalerOf(context).scale(62),
          padding: const EdgeInsets.symmetric(horizontal: 5),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: colors.outlineVariant)),
          ),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(5),
                child: SizedBox(
                  width: 34,
                  height: 47,
                  child: WebArtwork(card.imagePath),
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.name(card.nameEn, card.nameCn),
                      style: theme.textTheme.titleSmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            _edition(card),
                            style: muted,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (card.isGeneral) ...[
                          const SizedBox(width: 7),
                          Flexible(
                            child: Text(
                              card.id,
                              style: muted,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(Icons.chevron_right, size: 17, color: colors.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }

  Widget _history(AsyncSnapshot<RecentlyViewed> snapshot) => LayoutBuilder(
    builder: (context, constraints) {
      final theme = Theme.of(context);
      final cards = snapshot.data?.cards ?? [];
      final cardWidth = (constraints.maxWidth / 4.7).clamp(111.0, 150.0);
      final scale = MediaQuery.textScalerOf(context);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _heading('Recently viewed'),
          const SizedBox(height: 9),
          if (snapshot.hasError)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () =>
                    setState(() => _recent = _home.getRecentlyViewed()),
                child: const WebLabel('Could not load references. Retry'),
              ),
            )
          else if (!snapshot.hasData)
            const LinearProgressIndicator()
          else if (cards.isEmpty)
            Container(
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface.withValues(alpha: .56),
                border: Border.all(color: theme.dividerColor),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Text(
                context.tr('Open a card and it will appear here.'),
                style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
              ),
            )
          else
            Semantics(
              label: context.tr('Recently viewed'),
              container: true,
              child: SizedBox(
                height: cardWidth * 880 / 630 + scale.scale(82) + 17,
                child: _historyStrip(cards, cardWidth),
              ),
            ),
        ],
      );
    },
  );

  Widget _historyStrip(
    List<RecentlyViewedCard> cards,
    double cardWidth,
  ) => NotificationListener<ScrollMetricsNotification>(
    onNotification: (notification) {
      _updateHistoryEdges(notification.metrics);
      return false;
    },
    child: NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        _updateHistoryEdges(notification.metrics);
        return false;
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          Listener(
            onPointerSignal: _wheelHistory,
            child: ListView.separated(
              key: const PageStorageKey('web-recent-cards'),
              controller: _historyScroll,
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.only(bottom: 12),
              itemCount: cards.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, index) => SizedBox(
                width: cardWidth,
                child: _collectionCard(cards[index]),
              ),
            ),
          ),
          ValueListenableBuilder(
            valueListenable: _historyEdges,
            builder: (context, edges, _) => Stack(
              fit: StackFit.expand,
              children: [
                if (edges.previous)
                  _historyEdge(previous: true, cardWidth: cardWidth),
                if (edges.next)
                  _historyEdge(previous: false, cardWidth: cardWidth),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  void _updateHistoryEdges(ScrollMetrics metrics) {
    final edges = (
      previous: metrics.extentBefore > 1,
      next: metrics.extentAfter > 1,
    );
    if (edges == _historyEdges.value) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_historyScroll.hasClients) return;
      final position = _historyScroll.position;
      _historyEdges.value = (
        previous: position.extentBefore > 1,
        next: position.extentAfter > 1,
      );
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  Widget _historyEdge({required bool previous, required double cardWidth}) {
    final background = Theme.of(context).scaffoldBackgroundColor;
    return Positioned(
      left: previous ? 0 : null,
      right: previous ? null : 0,
      top: 0,
      bottom: 12,
      width: 48,
      child: Stack(
        fit: StackFit.expand,
        children: [
          IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: previous ? Alignment.centerLeft : Alignment.centerRight,
                  end: previous ? Alignment.centerRight : Alignment.centerLeft,
                  colors: [background, background.withValues(alpha: 0)],
                ),
              ),
            ),
          ),
          Center(
            child: Material(
              color: background.withValues(alpha: .94),
              borderRadius: BorderRadius.circular(8),
              child: IconButton(
                tooltip: context.tr(
                  previous ? 'Previous recent cards' : 'Next recent cards',
                ),
                onPressed: () {
                  if (!_historyScroll.hasClients) return;
                  final page = _historyScroll.position.viewportDimension;
                  final stride = cardWidth + 10;
                  final delta = page > stride ? page - stride : page;
                  _scrollHistory(previous ? -delta : delta);
                },
                icon: Icon(previous ? Icons.chevron_left : Icons.chevron_right),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _wheelHistory(PointerSignalEvent event) {
    if (event is! PointerScrollEvent ||
        !_historyScroll.hasClients ||
        event.scrollDelta.dy.abs() <= event.scrollDelta.dx.abs()) {
      return;
    }
    final position = _historyScroll.position;
    final target = (position.pixels + event.scrollDelta.dy).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if (target == position.pixels) return;
    // Leave the page's vertical scroll in charge at either end of the shelf.
    GestureBinding.instance.pointerSignalResolver.register(event, (_) {
      if (_historyScroll.hasClients) _historyScroll.jumpTo(target);
    });
  }

  void _scrollHistory(double delta) {
    if (!_historyScroll.hasClients) return;
    final target = (_historyScroll.offset + delta).clamp(
      0.0,
      _historyScroll.position.maxScrollExtent,
    );
    if (MediaQuery.disableAnimationsOf(context)) {
      _historyScroll.jumpTo(target);
    } else {
      _historyScroll.animateTo(
        target,
        duration: const Duration(milliseconds: 190),
        curve: Curves.easeOut,
      );
    }
  }

  void _openReference(RecentlyViewedCard card) => widget.onEntry(
    card.isGeneral ? SearchCategory.generals : SearchCategory.cards,
    card.id,
  );

  String _edition(RecentlyViewedCard card) => switch (card.general) {
    final general? => context.name(
      general.expansion.labelEn,
      general.expansion.labelCn,
    ),
    null => context.name(card.libraryCard!.categoryEn, card.libraryCard!.categoryCn),
  };

  Widget _collectionCard(RecentlyViewedCard card) {
    final theme = Theme.of(context);
    final general = card.general;
    final accent = general != null
        ? AppTheme.factionColor(general.faction)
        : AppTheme.categoryColor(
            card.libraryCard!.categoryEn,
            theme.brightness == Brightness.dark,
          );
    return Material(
      color: theme.colorScheme.surface,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: theme.dividerColor),
        borderRadius: BorderRadius.circular(13),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openReference(card),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AspectRatio(
              aspectRatio: 630 / 880,
              child: WebArtwork(card.imagePath),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 5, 8, 2),
              child: Text(
                _edition(card),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 1),
              child: Text(
                context.name(card.nameEn, card.nameCn),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall,
              ),
            ),
            const Spacer(),
            if (general != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 4),
                child: Text(
                  card.id,
                  textAlign: TextAlign.end,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            SizedBox(height: 2.5, child: ColoredBox(color: accent)),
          ],
        ),
      ),
    );
  }
}

class _LibraryBannerArtwork extends StatelessWidget {
  const _LibraryBannerArtwork();

  // The source crop follows the illustration inside the printed card frame.
  static const _illustration = ClipRect(
    child: Align(
      alignment: Alignment(0, .65),
      widthFactor: .86,
      heightFactor: .64,
      child: SizedBox(
        width: 630,
        height: 880,
        child: WebArtwork(
          'assets/images/library/basic_kill.webp',
          fit: BoxFit.fill,
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, space) {
      final artworkWidth = (space.maxHeight * 1.5).clamp(0.0, space.maxWidth);
      return Stack(
        fit: StackFit.expand,
        children: [
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Colors.transparent, Color(0x55b08b6e)],
              ),
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: SizedBox(
              width: artworkWidth,
              height: space.maxHeight,
              child: ShaderMask(
                blendMode: BlendMode.dstIn,
                shaderCallback: (rect) => const LinearGradient(
                  colors: [Colors.transparent, Colors.black87, Colors.black],
                  stops: [0, .52, .9],
                ).createShader(rect),
                child: const FittedBox(
                  fit: BoxFit.cover,
                  alignment: Alignment(0, -.35),
                  clipBehavior: Clip.hardEdge,
                  child: _illustration,
                ),
              ),
            ),
          ),
        ],
      );
    },
  );
}

class _BrowseLink extends StatelessWidget {
  const _BrowseLink({
    required this.title,
    required this.icon,
    required this.tint,
    required this.onTap,
    this.artwork,
    this.compact = false,
    this.rulebook = false,
  });

  final String title;
  final IconData icon;
  final WebTint tint;
  final VoidCallback onTap;
  final Widget? artwork;
  final bool compact;
  final bool rulebook;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, size) {
      final narrow = MediaQuery.sizeOf(context).width < 650;
      final ink = tint.ink(context);
      final theme = Theme.of(context);
      final badge = CircleAvatar(
        radius: narrow ? 14 : 17,
        backgroundColor: theme.colorScheme.surface.withValues(alpha: .64),
        child: Icon(icon, size: narrow ? 16 : 20, color: ink),
      );
      return Semantics(
        button: true,
        child: Material(
          color: tint.surface(context),
          borderRadius: BorderRadius.circular(narrow ? 14 : 18),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Stack(
              children: [
                if (artwork case final artwork?)
                  Positioned.fill(
                    left: size.maxWidth * .34,
                    child: ShaderMask(
                      blendMode: BlendMode.dstIn,
                      shaderCallback: (rect) => const LinearGradient(
                        colors: [
                          Colors.transparent,
                          Colors.black54,
                          Colors.black,
                        ],
                        stops: [0, .46, .86],
                      ).createShader(rect),
                      child: artwork,
                    ),
                  )
                else if (rulebook)
                  Positioned.fill(
                    left: size.maxWidth * .36,
                    child: IgnorePointer(
                      child: CustomPaint(
                        painter: _RulebookPainter(theme.colorScheme.primary),
                      ),
                    ),
                  ),
                Padding(
                  padding: EdgeInsets.all(narrow ? 10 : 14),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: compact
                          ? 24
                          : narrow
                          ? 66
                          : 88,
                    ),
                    child: compact
                        ? Row(
                            children: [
                              badge,
                              const SizedBox(width: 8),
                              _label(theme, context, ink),
                            ],
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              badge,
                              SizedBox(height: narrow ? 9 : 17),
                              _label(theme, context, ink),
                            ],
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );

  Widget _label(ThemeData theme, BuildContext context, Color ink) => Wrap(
    spacing: 6,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      Text(
        context.tr(title),
        style: theme.textTheme.titleMedium?.copyWith(
          color: ink,
          fontWeight: FontWeight.w700,
        ),
      ),
      Icon(Icons.arrow_forward, color: ink, size: 15),
    ],
  );
}

class _RulebookPainter extends CustomPainter {
  const _RulebookPainter(this.ink);

  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    final spread = Size(156, 82);
    final scale = (size.height / 92).clamp(.58, 1.35);
    canvas.save();
    canvas.translate(size.width * .60, size.height * .59);
    canvas.scale(scale);
    canvas.rotate(-.12);
    canvas.translate(-spread.width / 2, -spread.height / 2);
    final bounds = Offset.zero & spread;

    for (var layer = 3; layer >= 0; layer--) {
      final step = layer * 4.0;
      final book = Path()
        ..moveTo(step, 12 + step)
        ..quadraticBezierTo(37, -3 + step, 78, 16 + step)
        ..quadraticBezierTo(117, -3 + step, 156 - step, 12 + step)
        ..lineTo(156 - step, 66 + step)
        ..quadraticBezierTo(116, 52 + step, 78, 74 + step)
        ..quadraticBezierTo(37, 52 + step, step, 66 + step)
        ..close();
      canvas.drawPath(
        book,
        Paint()
          ..shader = LinearGradient(
            colors: [ink.withValues(alpha: 0), ink.withValues(alpha: .26 - layer * .035)],
            stops: const [.05, .75],
          ).createShader(bounds),
      );
      canvas.drawPath(
        book,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..shader = LinearGradient(
            colors: [ink.withValues(alpha: 0), ink.withValues(alpha: .65)],
          ).createShader(bounds),
      );
    }
    final details = Paint()
      ..color = ink.withValues(alpha: .50)
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.25;
    canvas.drawLine(const Offset(78, 17), const Offset(78, 74), details);
    for (var i = 0; i < 4; i++) {
      final y = 26 + i * 8.0;
      canvas.drawLine(Offset(91, y), Offset(i == 3 ? 119 : 143, y - 5), details);
    }
    final ribbon = Path()
      ..moveTo(123, 8)
      ..lineTo(135, 8)
      ..lineTo(135, 41)
      ..lineTo(129, 37)
      ..lineTo(123, 42)
      ..close();
    canvas.drawPath(ribbon, Paint()..color = ink.withValues(alpha: .83));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_RulebookPainter oldDelegate) => ink != oldDelegate.ink;
}

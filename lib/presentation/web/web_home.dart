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
  late Future<RecentlyViewed> _recent;
  final _historyScroll = ScrollController();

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
    _pinsChanged.cancel();
    _recentChanged.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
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
                  if (wide)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 7, child: _references()),
                        if (widget.room != null) ...[
                          const SizedBox(width: 20),
                          Expanded(flex: 3, child: _session()),
                        ],
                      ],
                    )
                  else ...[
                    if (active) ...[_session(), const SizedBox(height: 16)],
                    _references(),
                    if (!active && widget.room != null) ...[
                      const SizedBox(height: 16),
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

  Widget _browse({required bool narrow}) {
    final generals = _BrowseLink(
      title: 'Browse generals',
      icon: Icons.person_outline,
      tint: WebTint.lavender,
      artwork: 'assets/images/web_general_banner.webp',
      artworkAlignment: const Alignment(.45, -.15),
      onTap: widget.onGenerals,
    );
    final library = _BrowseLink(
      title: 'Browse cards',
      icon: Icons.style_outlined,
      tint: WebTint.peach,
      artwork: 'assets/images/library/tool_acedia.webp',
      artworkQuarterTurns: 1,
      artworkAlignment: Alignment.topCenter,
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
    final colors = Theme.of(context).colorScheme;
    final ink = WebTint.mint.ink(context);
    return Material(
      color: WebTint.mint.surface(context),
      borderRadius: BorderRadius.circular(19),
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: colors.surface.withValues(alpha: .60),
                  child: Icon(Icons.groups_outlined, size: 20, color: ink),
                ),
                const SizedBox(width: 10),
                Text(
                  context.tr('Room'),
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(color: ink),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (room == null)
              Text(context.tr('No active room'), style: TextStyle(color: ink))
            else ...[
              Text(
                '${context.roomCode(room.roomCode)} · ${context.playerCount(room.players.length)}',
                style: Theme.of(
                  context,
                ).textTheme.labelLarge?.copyWith(color: ink),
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
                    icon: Icons.arrow_forward,
                  )
                else ...[
                  _roomAction('Create room', widget.onRoom),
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
    IconData? icon,
  }) => TextButton(
    onPressed: onPressed,
    style: TextButton.styleFrom(
      backgroundColor: Theme.of(context).colorScheme.surface,
      foregroundColor: WebTint.mint.ink(context),
      minimumSize: const Size(0, 38),
      padding: const EdgeInsets.symmetric(horizontal: 10),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        WebLabel(label),
        if (icon != null) ...[const SizedBox(width: 5), Icon(icon, size: 16)],
      ],
    ),
  );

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

  Widget _references() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      FutureBuilder<RecentlyViewed>(
        future: _recent,
        builder: (context, snapshot) => _history(snapshot),
      ),
      FutureBuilder<PinnedCards>(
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
          return Padding(
            padding: const EdgeInsets.only(top: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.tr('Pinned'),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 9),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final card in [
                      ...pins.generals.map(RecentlyViewedCard.fromGeneral),
                      ...pins.library.map(RecentlyViewedCard.fromLibrary),
                    ])
                      SizedBox(width: 128, child: _collectionCard(card)),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    ],
  );

  Widget _history(AsyncSnapshot<RecentlyViewed> snapshot) => LayoutBuilder(
    builder: (context, constraints) {
      final theme = Theme.of(context);
      final cards = snapshot.data?.cards ?? [];
      final cardWidth = (constraints.maxWidth / 4.7).clamp(111.0, 150.0);
      final hasOverflow =
          cards.length * (cardWidth + 10) - 10 > constraints.maxWidth;
      final scale = MediaQuery.textScalerOf(context);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    context.tr('Recently viewed'),
                    style: theme.textTheme.titleLarge,
                  ),
                ),
              ),
              if (hasOverflow) ...[
                IconButton.outlined(
                  tooltip: context.tr('Previous recent cards'),
                  onPressed: () => _scrollHistory(-cardWidth - 10),
                  icon: const Icon(Icons.chevron_left, size: 18),
                ),
                IconButton.outlined(
                  tooltip: context.tr('Next recent cards'),
                  onPressed: () => _scrollHistory(cardWidth + 10),
                  icon: const Icon(Icons.chevron_right, size: 18),
                ),
              ],
            ],
          ),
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
                height: cardWidth * 880 / 630 + scale.scale(68) + 17,
                child: Scrollbar(
                  controller: _historyScroll,
                  thumbVisibility: hasOverflow,
                  child: Listener(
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
                        child: _collectionCard(cards[index], stretch: true),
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

  Widget _collectionCard(RecentlyViewedCard card, {bool stretch = false}) {
    final theme = Theme.of(context);
    final general = card.general;
    final accent = general != null
        ? AppTheme.factionColor(general.faction)
        : AppTheme.categoryColor(
            card.libraryCard!.categoryEn,
            theme.brightness == Brightness.dark,
          );
    final edition = general != null
        ? context.name(general.expansion.labelEn, general.expansion.labelCn)
        : context.name(
            card.libraryCard!.categoryEn,
            card.libraryCard!.categoryCn,
          );
    return Material(
      color: theme.colorScheme.surface,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: theme.dividerColor),
        borderRadius: BorderRadius.circular(13),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => widget.onEntry(
          card.isGeneral ? SearchCategory.generals : SearchCategory.cards,
          card.id,
        ),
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
                edition,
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
            if (stretch) const Spacer() else const SizedBox(height: 7),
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

class _BrowseLink extends StatelessWidget {
  const _BrowseLink({
    required this.title,
    required this.icon,
    required this.tint,
    required this.onTap,
    this.artwork,
    this.artworkAlignment = Alignment.center,
    this.artworkQuarterTurns = 0,
    this.compact = false,
    this.rulebook = false,
  });

  final String title;
  final IconData icon;
  final WebTint tint;
  final VoidCallback onTap;
  final String? artwork;
  final Alignment artworkAlignment;
  final int artworkQuarterTurns;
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
                if (artwork case final image?)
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
                      child: RotatedBox(
                        quarterTurns: artworkQuarterTurns,
                        child: WebArtwork(
                          image,
                          fit: BoxFit.cover,
                          alignment: artworkAlignment,
                        ),
                      ),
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

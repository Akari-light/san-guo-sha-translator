import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/services/home_service.dart';
import '../../core/theme/app_theme.dart';
import '../../features/game_session/application/game_session_controller.dart';
import '../../features/game_session/domain/models/game_session_room.dart';
import '../../features/generals/data/models/general_card.dart';
import '../../features/generals/data/repository/general_loader.dart';
import '../../features/search/domain/reference_search_index.dart';
import 'web_language.dart';
import 'web_style.dart';

class WebHome extends StatefulWidget {
  const WebHome({
    super.key,
    required this.room,
    required this.onEntry,
    required this.onGenerals,
    required this.onLibrary,
    required this.onRoom,
    required this.onJoin,
    required this.onInPlay,
  });

  final GameSessionController? room;
  final void Function(SearchCategory, String) onEntry;
  final VoidCallback onGenerals;
  final VoidCallback onLibrary;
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
      final wide = size.maxWidth >= 790;
      final phone = MediaQuery.sizeOf(context).width < 650;
      final theme = Theme.of(context);
      final session = _session(widget.room?.room);
      return ListView(
        padding: EdgeInsets.fromLTRB(
          wide ? 42 : 18,
          wide ? 35 : 19,
          wide ? 42 : 18,
          30,
        ),
        children: [
          Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1160),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Image.asset(
                          'assets/images/logo.png',
                          width: phone ? 52 : 72,
                          height: phone ? 52 : 72,
                          fit: BoxFit.cover,
                        ),
                      ),
                      const SizedBox(width: 17),
                      Expanded(
                        child: Text(
                          context.tr('San Guo Sha'),
                          style: phone
                              ? theme.textTheme.headlineSmall
                              : theme.textTheme.displaySmall,
                        ),
                      ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 6, bottom: 19),
                    child: Wrap(
                      spacing: 10,
                      children: [
                        TextButton.icon(
                          onPressed: widget.onGenerals,
                          icon: const Icon(Icons.people_outline, size: 17),
                          label: const WebLabel('Generals'),
                        ),
                        TextButton.icon(
                          onPressed: widget.onLibrary,
                          icon: const Icon(Icons.style_outlined, size: 17),
                          label: const WebLabel('Library'),
                        ),
                      ],
                    ),
                  ),
                  Divider(height: 1, color: theme.dividerColor),
                  const SizedBox(height: 19),
                  if (wide)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 6, child: _references()),
                        const SizedBox(width: 34),
                        Expanded(flex: 4, child: session),
                      ],
                    )
                  else ...[
                    session,
                    const SizedBox(height: 27),
                    _references(),
                  ],
                ],
              ),
            ),
          ),
        ],
      );
    },
  );

  Widget _session(GameSessionRoom? room) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    if (widget.room == null) return const SizedBox.shrink();
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border.all(color: colors.outlineVariant),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              children: [
                Text(
                  context.tr('Current session'),
                  style: theme.textTheme.titleLarge,
                ),
                if (room != null)
                  TextButton.icon(
                    onPressed: widget.onRoom,
                    icon: const Icon(Icons.arrow_outward, size: 15),
                    label: const WebLabel('Open room'),
                  ),
              ],
            ),
            if (room == null)
              Wrap(
                spacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const WebLabel('No active room'),
                  TextButton(
                    onPressed: widget.onRoom,
                    child: const WebLabel('Create room'),
                  ),
                  TextButton(
                    onPressed: widget.onJoin,
                    child: const WebLabel('Join room'),
                  ),
                ],
              )
            else ...[
              Text(
                '${context.roomCode(room.roomCode)} · ${context.playerCount(room.players.length)}',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 10),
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
                        const LinearProgressIndicator()
                      else if (snapshot.hasError)
                        const WebLabel('Could not load the room’s generals.'),
                      for (final seat in room.orderedPlayers) ...[
                        const Divider(height: 1),
                        if (byId[seat.generalId] case final general?)
                          _row(
                            RecentlyViewedCard.fromGeneral(general),
                            player: seat.displayName,
                          )
                        else
                          ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 6,
                            ),
                            leading: const SizedBox(
                              width: 38,
                              height: 50,
                              child: Center(child: Icon(Icons.person_outline)),
                            ),
                            title: Text(seat.displayName),
                            subtitle: Text(
                              seat.generalId ??
                                  context.tr('Choosing a general'),
                            ),
                          ),
                      ],
                    ],
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _references() => FutureBuilder<PinnedCards>(
    future: _pins,
    builder: (context, pinsSnapshot) => FutureBuilder<RecentlyViewed>(
      future: _recent,
      builder: (context, recentSnapshot) {
        final pins = pinsSnapshot.data;
        final recent = recentSnapshot.data?.cards ?? [];
        final cards = [
          if (pins != null) ...[
            ...pins.generals.map(RecentlyViewedCard.fromGeneral),
            ...pins.library.map(RecentlyViewedCard.fromLibrary),
          ],
        ];
        if (pinsSnapshot.hasData &&
            recentSnapshot.hasData &&
            cards.isEmpty &&
            recent.isEmpty) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.chinese ? '你的资料' : 'Your references',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const Divider(),
              Text(
                context.chinese
                    ? '固定的卡牌和最近查看的内容将显示在这里。'
                    : 'Pinned cards and recently viewed references appear here.',
              ),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _section(
              'Pinned',
              'Pin a card or general to keep it here.',
              cards,
              pinsSnapshot.connectionState == ConnectionState.waiting &&
                  !pinsSnapshot.hasData,
              failed: pinsSnapshot.hasError,
              retry: () => setState(() => _pins = _home.getPinnedCards()),
            ),
            const SizedBox(height: 26),
            _section(
              'Recently viewed',
              'Cards and generals you read will appear here.',
              recent,
              recentSnapshot.connectionState == ConnectionState.waiting &&
                  !recentSnapshot.hasData,
              failed: recentSnapshot.hasError,
              retry: () => setState(() => _recent = _home.getRecentlyViewed()),
              action: recent.isNotEmpty
                  ? TextButton(
                      onPressed: _home.clearRecentlyViewed,
                      child: const WebLabel('Clear'),
                    )
                  : null,
            ),
          ],
        );
      },
    ),
  );

  Widget _section(
    String title,
    String empty,
    List<RecentlyViewedCard> cards,
    bool loading, {
    required bool failed,
    required VoidCallback retry,
    Widget? action,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          Expanded(
            child: Text(
              context.tr(title),
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          if (title == 'Recently viewed' && cards.isNotEmpty) ...[
            IconButton(
              tooltip: context.chinese ? '向左滚动' : 'Scroll left',
              onPressed: () => _scrollHistory(-240),
              icon: const Icon(Icons.chevron_left),
            ),
            IconButton(
              tooltip: context.chinese ? '向右滚动' : 'Scroll right',
              onPressed: () => _scrollHistory(240),
              icon: const Icon(Icons.chevron_right),
            ),
          ],
          ?action,
        ],
      ),
      const Divider(),
      if (loading)
        const LinearProgressIndicator()
      else if (failed)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: retry,
            child: const WebLabel('Could not load references. Retry'),
          ),
        )
      else if (cards.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Text(context.tr(empty)),
        )
      else if (title == 'Pinned')
        LayoutBuilder(
          builder: (context, size) {
            final width = size.maxWidth < 400 ? 132.0 : 155.0;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final card in cards)
                  SizedBox(width: width, child: _collectionCard(card)),
              ],
            );
          },
        )
      else
        SizedBox(
          height: 204,
          child: Scrollbar(
            thumbVisibility: true,
            controller: _historyScroll,
            child: ListView.separated(
              controller: _historyScroll,
              scrollDirection: Axis.horizontal,
              itemCount: cards.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (context, index) => SizedBox(
                width: 100,
                child: _collectionCard(cards[index], compact: true),
              ),
            ),
          ),
        ),
    ],
  );

  void _scrollHistory(double delta) {
    if (!_historyScroll.hasClients) return;
    _historyScroll.animateTo(
      (_historyScroll.offset + delta).clamp(
        0,
        _historyScroll.position.maxScrollExtent,
      ),
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
    );
  }

  Widget _collectionCard(RecentlyViewedCard card, {bool compact = false}) {
    final theme = Theme.of(context);
    final accent = card.general != null
        ? AppTheme.factionColor(card.general!.faction)
        : AppTheme.categoryColor(
            card.libraryCard!.categoryEn,
            theme.brightness == Brightness.dark,
          );
    return Material(
      color: Color.alphaBlend(
        accent.withValues(alpha: .12),
        theme.colorScheme.surface,
      ),
      shape: RoundedRectangleBorder(
        side: BorderSide(color: accent.withValues(alpha: .55)),
        borderRadius: BorderRadius.circular(12),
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
              child: WebArtwork(card.imagePath, fit: BoxFit.contain),
            ),
            Padding(
              padding: EdgeInsets.all(compact ? 6 : 10),
              child: Text(
                context.name(card.nameEn, card.nameCn),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: compact
                    ? theme.textTheme.labelMedium
                    : theme.textTheme.titleSmall,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(RecentlyViewedCard card, {String? player}) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
    leading: SizedBox(width: 38, height: 50, child: WebArtwork(card.imagePath)),
    title: Text(context.name(card.nameEn, card.nameCn)),
    subtitle: player == null ? null : Text(player),
    trailing: const Icon(Icons.arrow_outward, size: 16),
    onTap: player != null
        ? () => widget.onInPlay(card.id)
        : () => widget.onEntry(
            card.isGeneral ? SearchCategory.generals : SearchCategory.cards,
            card.id,
          ),
  );
}

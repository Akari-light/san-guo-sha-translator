import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/services/home_service.dart';
import '../../features/game_session/application/game_session_controller.dart';
import '../../features/game_session/domain/models/game_session_room.dart';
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
    required this.onRoom,
    required this.onJoin,
    required this.onSearch,
    required this.onInPlay,
  });

  final GameSessionController? room;
  final void Function(SearchCategory, String) onEntry;
  final VoidCallback onGenerals;
  final VoidCallback onLibrary;
  final VoidCallback onRoom;
  final VoidCallback onJoin;
  final VoidCallback onSearch;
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
                  Text(
                    context.tr('San Guo Sha'),
                    style: phone
                        ? theme.textTheme.headlineSmall
                        : theme.textTheme.displaySmall,
                  ),
                  if (!phone) ...[
                    const SizedBox(height: 16),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 690),
                        child: WebSearchButton(
                          narrow: false,
                          onPressed: widget.onSearch,
                        ),
                      ),
                    ),
                  ],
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

  Widget _references() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      FutureBuilder(
        future: _pins,
        builder: (context, snapshot) {
          final pins = snapshot.data;
          return _section(
            'Pinned',
            'Pin a card or general to keep it here.',
            [
              if (pins != null) ...[
                ...pins.generals.map(RecentlyViewedCard.fromGeneral),
                ...pins.library.map(RecentlyViewedCard.fromLibrary),
              ],
            ],
            snapshot.connectionState == ConnectionState.waiting && pins == null,
            failed: snapshot.hasError,
            retry: () => setState(() => _pins = _home.getPinnedCards()),
          );
        },
      ),
      const SizedBox(height: 26),
      FutureBuilder(
        future: _recent,
        builder: (context, snapshot) => _section(
          'Recently viewed',
          'Cards and generals you read will appear here.',
          snapshot.data?.cards ?? [],
          snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData,
          failed: snapshot.hasError,
          retry: () => setState(() => _recent = _home.getRecentlyViewed()),
          action: snapshot.data?.isNotEmpty == true
              ? TextButton(
                  onPressed: _home.clearRecentlyViewed,
                  child: const WebLabel('Clear'),
                )
              : null,
        ),
      ),
    ],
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
      else
        LayoutBuilder(
          builder: (context, size) {
            final columns = size.maxWidth >= 540 ? 2 : 1;
            return Wrap(
              spacing: 12,
              children: [
                for (final card in cards)
                  SizedBox(
                    width: (size.maxWidth - (columns - 1) * 12) / columns,
                    child: _row(card),
                  ),
              ],
            );
          },
        ),
    ],
  );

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

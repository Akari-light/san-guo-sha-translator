import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/services/home_service.dart';
import '../../features/game_session/application/game_session_controller.dart';
import '../../features/generals/data/repository/general_loader.dart';
import '../../features/search/domain/reference_search_index.dart';
import 'web_style.dart';

class WebHome extends StatefulWidget {
  const WebHome({
    super.key,
    required this.room,
    required this.onEntry,
    required this.onGenerals,
    required this.onLibrary,
    required this.onRoom,
  });

  final GameSessionController? room;
  final void Function(SearchCategory, String) onEntry;
  final VoidCallback onGenerals;
  final VoidCallback onLibrary;
  final VoidCallback onRoom;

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
      final wide = size.maxWidth >= 850;
      final room = widget.room;
      final inPlay = room == null
          ? const SizedBox.shrink()
          : ListenableBuilder(
              listenable: room,
              builder: (context, _) => _inPlay(room),
            );
      return ListView(
        padding: EdgeInsets.all(wide ? 36 : 18),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1240),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _BrowseBanner(
                    onGenerals: widget.onGenerals,
                    onLibrary: widget.onLibrary,
                  ),
                  const SizedBox(height: 30),
                  if (wide)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: _references()),
                        const SizedBox(width: 36),
                        SizedBox(width: 285, child: inPlay),
                      ],
                    )
                  else ...[
                    inPlay,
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
                  child: const Text('Clear'),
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
            child: Text(title, style: Theme.of(context).textTheme.titleLarge),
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
            child: const Text('Could not load references. Retry'),
          ),
        )
      else if (cards.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Text(empty),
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
    title: Text(card.nameEn),
    subtitle: Text([card.nameCn, ?player].join(' · ')),
    trailing: const Icon(Icons.arrow_outward, size: 16),
    onTap: () => widget.onEntry(
      card.isGeneral ? SearchCategory.generals : SearchCategory.cards,
      card.id,
    ),
  );

  Widget _inPlay(GameSessionController controller) {
    final room = controller.room;
    return Padding(
      padding: const EdgeInsets.only(bottom: 26),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('In play', style: Theme.of(context).textTheme.titleLarge),
          const Divider(),
          if (room != null)
            FutureBuilder(
              future: _generals,
              builder: (context, snapshot) {
                final cards = {
                  for (final card in snapshot.data ?? []) card.id: card,
                };
                final assigned = room.orderedPlayers.where(
                  (player) => cards.containsKey(player.generalId),
                );
                if (assigned.isEmpty) {
                  return const Text('No generals selected yet.');
                }
                return Column(
                  children: [
                    for (final player in assigned)
                      _row(
                        RecentlyViewedCard.fromGeneral(
                          cards[player.generalId]!,
                        ),
                        player: player.displayName,
                      ),
                  ],
                );
              },
            )
          else
            const Text(
              'Open a room to keep the table’s generals within reach.',
            ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: widget.onRoom,
              icon: const Icon(Icons.groups_outlined),
              label: Text(
                room == null ? 'Open room' : 'View room ${room.roomCode}',
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BrowseBanner extends StatelessWidget {
  const _BrowseBanner({required this.onGenerals, required this.onLibrary});

  final VoidCallback onGenerals;
  final VoidCallback onLibrary;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, size) {
      final wide = size.maxWidth >= 580;
      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: ColoredBox(
          color: const Color(0xff25352c),
          child: Stack(
            children: [
              if (wide)
                Positioned(
                  top: 0,
                  bottom: 0,
                  right: 0,
                  width: size.maxWidth * .47,
                  child: const WebArtwork(
                    'assets/images/generals/JX_SHU001.webp',
                    fit: BoxFit.cover,
                  ),
                ),
              if (wide)
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          const Color(0xff25352c),
                          const Color(0xff25352c),
                          const Color(0xff25352c).withValues(alpha: 0.02),
                        ],
                        stops: const [0, .53, 1],
                      ),
                    ),
                  ),
                ),
              Padding(
                padding: EdgeInsets.all(wide ? 36 : 20),
                child: SizedBox(
                  width: wide ? size.maxWidth * .53 : null,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'San Guo Sha\nreference',
                        style: Theme.of(context).textTheme.displaySmall
                            ?.copyWith(
                              color: const Color(0xfffcf9f3),
                              fontSize: wide ? 44 : 34,
                            ),
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'Card translations, general skills, and rules for the table.',
                        style: TextStyle(color: Color(0xffede7da)),
                      ),
                      const SizedBox(height: 24),
                      Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        children: [
                          FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xffa34432),
                              foregroundColor: Colors.white,
                            ),
                            onPressed: onGenerals,
                            child: const Text('Browse generals'),
                          ),
                          OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(color: Color(0xffaab4a5)),
                              foregroundColor: const Color(0xfffcf9f3),
                            ),
                            onPressed: onLibrary,
                            child: const Text('Browse cards'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

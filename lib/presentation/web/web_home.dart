import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/services/home_service.dart';
import '../../features/game_session/application/game_session_controller.dart';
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
    required this.onInPlay,
  });

  final GameSessionController? room;
  final void Function(SearchCategory, String) onEntry;
  final VoidCallback onGenerals;
  final VoidCallback onLibrary;
  final VoidCallback onRoom;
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
      final wide = size.maxWidth >= 850;
      final room = widget.room;
      final active = room?.room != null;
      final browse = _BrowseLinks(
        onGenerals: widget.onGenerals,
        onLibrary: widget.onLibrary,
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
                  Text(
                    context.tr('San Guo Sha'),
                    style: Theme.of(context).textTheme.displaySmall?.copyWith(
                      fontSize: wide ? 55 : 37,
                    ),
                  ),
                  const SizedBox(height: 20),
                  if (active) _inPlay(room!),
                  if (!active) ...[browse, const SizedBox(height: 32)],
                  _references(),
                  if (active) ...[const SizedBox(height: 28), browse],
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

  Widget _inPlay(GameSessionController controller) {
    final room = controller.room!;
    return Padding(
      padding: const EdgeInsets.only(bottom: 26),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  context.tr('In play'),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              TextButton.icon(
                onPressed: widget.onRoom,
                icon: const Icon(Icons.groups_outlined),
                label: Text(context.roomCode(room.roomCode)),
              ),
            ],
          ),
          const Divider(),
          FutureBuilder(
            future: _generals,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const LinearProgressIndicator();
              }
              if (snapshot.hasError) {
                return const WebLabel('Could not load the room’s generals.');
              }
              final cards = {
                for (final card in snapshot.data ?? []) card.id: card,
              };
              final assigned = room.orderedPlayers.where(
                (player) => cards.containsKey(player.generalId),
              );
              if (assigned.isEmpty) {
                return const WebLabel('No generals selected yet.');
              }
              return LayoutBuilder(
                builder: (context, size) {
                  final columns = (size.maxWidth / 270).floor().clamp(1, 4);
                  final width = (size.maxWidth - 12 * (columns - 1)) / columns;
                  return Wrap(
                    spacing: 12,
                    children: [
                      for (final player in assigned)
                        SizedBox(
                          width: width,
                          child: _row(
                            RecentlyViewedCard.fromGeneral(
                              cards[player.generalId]!,
                            ),
                            player: player.displayName,
                          ),
                        ),
                    ],
                  );
                },
              );
            },
          ),
        ],
      ),
    );
  }
}

class _BrowseLinks extends StatelessWidget {
  const _BrowseLinks({required this.onGenerals, required this.onLibrary});

  final VoidCallback onGenerals;
  final VoidCallback onLibrary;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, size) {
      final sideBySide = size.maxWidth >= 640;
      final width = sideBySide ? (size.maxWidth - 16) / 2 : size.maxWidth;
      return Wrap(
        spacing: 16,
        runSpacing: 12,
        children: [
          SizedBox(
            width: width,
            child: _BrowseLink(
              title: 'Browse generals',
              image: 'assets/images/generals/JX_SHU001.webp',
              alignment: const Alignment(0, -.38),
              height: sideBySide ? 225 : 112,
              onTap: onGenerals,
            ),
          ),
          SizedBox(
            width: width,
            child: _BrowseLink(
              title: 'Browse cards',
              image: 'assets/images/library/basic_kill.webp',
              alignment: const Alignment(0, -.1),
              height: sideBySide ? 225 : 112,
              onTap: onLibrary,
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
    required this.image,
    required this.alignment,
    required this.height,
    required this.onTap,
  });

  final String title;
  final String image;
  final Alignment alignment;
  final double height;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final background = theme.brightness == Brightness.dark
        ? colors.surface
        : colors.primaryContainer;
    return Material(
      color: background,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: theme.dividerColor),
      ),
      child: SizedBox(
        height: height,
        child: LayoutBuilder(
          builder: (context, size) => Stack(
            fit: StackFit.expand,
            children: [
              Positioned(
                top: 0,
                right: 0,
                bottom: 0,
                width: size.maxWidth * .61,
                child: WebArtwork(
                  image,
                  fit: BoxFit.cover,
                  alignment: alignment,
                ),
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      background,
                      background,
                      background.withValues(alpha: 0),
                    ],
                    stops: const [0, .40, .92],
                  ),
                ),
              ),
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: onTap,
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: SizedBox(
                        width: size.maxWidth * .54,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: height > 120
                                  ? theme.textTheme.headlineSmall
                                  : theme.textTheme.titleMedium,
                            ),
                            const SizedBox(height: 7),
                            Icon(
                              Icons.arrow_outward,
                              size: 19,
                              color: colors.onPrimaryContainer,
                            ),
                          ],
                        ),
                      ),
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

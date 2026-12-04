import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../features/game_session/application/game_session_controller.dart';
import '../../features/game_session/domain/models/game_session_room.dart';
import '../../features/generals/data/models/general_card.dart';
import '../../features/generals/data/repository/general_loader.dart';
import '../../features/search/domain/reference_search_index.dart';
import '../../reference_search_catalog.dart';
import 'web_style.dart';

class WebRoom extends StatefulWidget {
  const WebRoom({
    super.key,
    required this.controller,
    required this.invite,
    required this.selectedId,
    required this.onOpen,
  });

  final GameSessionController? controller;
  final String? invite;
  final String? selectedId;
  final ValueChanged<String> onOpen;

  @override
  State<WebRoom> createState() => _WebRoomState();
}

class _WebRoomState extends State<WebRoom> {
  final _name = TextEditingController();
  late final _invite = TextEditingController(text: widget.invite ?? '');
  late final _generals = GeneralLoader().getGenerals();
  bool _showJoin = false;

  @override
  void dispose() {
    _name.dispose();
    _invite.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final room = widget.controller;
    if (room == null) {
      return const Center(child: Text('Rooms are unavailable on this server.'));
    }
    return ListenableBuilder(
      listenable: room,
      builder: (context, _) => switch (room.room) {
        final active? => _roster(room, active),
        null => _launcher(room),
      },
    );
  }

  Widget _launcher(GameSessionController controller) {
    final join = _showJoin || _invite.text.isNotEmpty;
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Align(
          alignment: Alignment.topLeft,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  join ? 'Join a room' : 'Play together',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 7),
                const Text(
                  'Share the generals in play with everyone at the table.',
                ),
                const SizedBox(height: 20),
                TextField(
                  controller: _name,
                  maxLength: 40,
                  textInputAction: join
                      ? TextInputAction.next
                      : TextInputAction.done,
                  decoration: const InputDecoration(labelText: 'Display name'),
                  onSubmitted: !join && !controller.busy
                      ? (_) => _create(controller)
                      : null,
                ),
                if (join) ...[
                  const SizedBox(height: 10),
                  TextField(
                    controller: _invite,
                    decoration: const InputDecoration(labelText: 'Invite link'),
                    onSubmitted: controller.busy
                        ? null
                        : (_) => _join(controller),
                  ),
                ],
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton(
                      onPressed: controller.busy
                          ? null
                          : () =>
                                join ? _join(controller) : _create(controller),
                      child: Text(join ? 'Join room' : 'Create room'),
                    ),
                    TextButton(
                      onPressed: controller.busy
                          ? null
                          : () => setState(() {
                              _showJoin = !join;
                              if (join) _invite.clear();
                              controller.clearError();
                            }),
                      child: Text(
                        join ? 'Create a room instead' : 'Use an invite link',
                      ),
                    ),
                  ],
                ),
                ..._status(controller),
              ],
            ),
          ),
        ),
      ],
    );
  }

  void _create(GameSessionController controller) =>
      controller.createRoom(_name.text);
  void _join(GameSessionController controller) =>
      controller.joinByInvite(_invite.text, _name.text);

  Widget _roster(GameSessionController controller, GameSessionRoom room) {
    final mutations =
        !controller.busy && controller.connection.allowsRoomMutations;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        WebPaneTitle(
          'Room ${room.roomCode}',
          subtitle: room.players.length == 1
              ? '1 player'
              : '${room.players.length} players',
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Wrap(
            spacing: 8,
            runSpacing: 5,
            children: [
              FilledButton.tonalIcon(
                onPressed: mutations ? () => _pickGeneral(controller) : null,
                icon: const Icon(Icons.person_search_outlined),
                label: const Text('Choose my general'),
              ),
              OutlinedButton.icon(
                onPressed: () => _showInvite(room),
                icon: const Icon(Icons.qr_code_2),
                label: const Text('Invite'),
              ),
              PopupMenuButton<_RoomAction>(
                tooltip: 'Room options',
                onSelected: (action) {
                  switch (action) {
                    case _RoomAction.clear:
                      controller.clearMyGeneral();
                    case _RoomAction.leave:
                      _leave(controller);
                  }
                },
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: _RoomAction.clear,
                    enabled: mutations,
                    child: const Text('Clear my general'),
                  ),
                  PopupMenuItem(
                    value: _RoomAction.leave,
                    enabled: !controller.busy,
                    child: const Text('Leave room'),
                  ),
                ],
              ),
            ],
          ),
        ),
        ..._status(controller),
        const SizedBox(height: 12),
        const Divider(height: 1),
        Expanded(
          child: FutureBuilder(
            future: _generals,
            builder: (context, snapshot) {
              final byId = {
                for (final general in snapshot.data ?? <GeneralCard>[])
                  general.id: general,
              };
              return ListView.separated(
                padding: const EdgeInsets.symmetric(vertical: 8),
                itemCount: room.players.length,
                separatorBuilder: (_, _) =>
                    const Divider(height: 1, indent: 16, endIndent: 16),
                itemBuilder: (context, index) {
                  final player = room.orderedPlayers[index];
                  final general = byId[player.generalId];
                  return ListTile(
                    selected:
                        general != null && widget.selectedId == general.id,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 6,
                    ),
                    leading: SizedBox(
                      width: 38,
                      height: 48,
                      child: WebArtwork(general?.imagePath),
                    ),
                    title: Text(player.displayName),
                    subtitle: Text(
                      [
                        if (general != null)
                          '${general.nameEn} · ${general.nameCn}'
                        else if (player.generalId != null)
                          player.generalId!
                        else
                          'Choosing a general',
                        if (player.playerId == room.coordinatorPlayerId)
                          'Coordinator',
                        player.presence.name,
                      ].join(' · '),
                    ),
                    trailing: general == null
                        ? null
                        : const Icon(Icons.chevron_right),
                    onTap: general == null
                        ? null
                        : () => widget.onOpen(general.id),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  List<Widget> _status(GameSessionController room) => [
    if (room.busy || room.connection.isRecovering)
      const LinearProgressIndicator(),
    if ((room.error ?? room.connection.message) case final message?)
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: Semantics(liveRegion: true, child: Text(message)),
      ),
  ];

  Future<void> _pickGeneral(GameSessionController controller) async {
    final selected = await showDialog<String>(
      context: context,
      builder: (context) => const _GeneralPicker(),
    );
    if (mounted &&
        selected != null &&
        controller.connection.allowsRoomMutations) {
      final assigned = await controller.setMyGeneral(selected);
      if (mounted && assigned) widget.onOpen(selected);
    }
  }

  Future<void> _showInvite(GameSessionRoom room) => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Invite players'),
      content: SizedBox(
        width: 320,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            QrImageView(
              data: room.invitePayload,
              size: 150,
              backgroundColor: Colors.white,
            ),
            const SizedBox(height: 12),
            SelectableText(room.invitePayload),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Done'),
        ),
        FilledButton.icon(
          onPressed: () async {
            final messenger = ScaffoldMessenger.of(context);
            try {
              await Clipboard.setData(ClipboardData(text: room.invitePayload));
              messenger.showSnackBar(
                const SnackBar(content: Text('Invite link copied.')),
              );
            } catch (_) {
              messenger.showSnackBar(
                const SnackBar(
                  content: Text('Select the invite link to copy it.'),
                ),
              );
            }
          },
          icon: const Icon(Icons.copy, size: 17),
          label: const Text('Copy invite link'),
        ),
      ],
    ),
  );

  Future<void> _leave(GameSessionController controller) async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Leave this room?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Leave room'),
          ),
        ],
      ),
    );
    if (mounted && leave == true) await controller.leaveRoom();
  }
}

enum _RoomAction { clear, leave }

class _GeneralPicker extends StatefulWidget {
  const _GeneralPicker();

  @override
  State<_GeneralPicker> createState() => _GeneralPickerState();
}

class _GeneralPickerState extends State<_GeneralPicker> {
  Future<ReferenceSearchIndex> _index = loadReferenceSearchIndex();
  String _query = '';

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Choose my general'),
    content: SizedBox(
      width: 460,
      height: 390,
      child: Column(
        children: [
          TextField(
            autofocus: true,
            decoration: const InputDecoration(hintText: 'Name, pinyin, or ID'),
            onChanged: (query) => setState(() => _query = query),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: FutureBuilder(
              future: _index,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(
                    child: TextButton(
                      onPressed: () =>
                          setState(() => _index = loadReferenceSearchIndex()),
                      child: const Text('Could not load generals. Retry'),
                    ),
                  );
                }
                final index = snapshot.data;
                if (index == null) {
                  return const Center(child: CircularProgressIndicator());
                }
                final entries = _query.trim().isEmpty
                    ? index.entries
                          .where(
                            (entry) =>
                                entry.category == SearchCategory.generals,
                          )
                          .toList()
                    : index.search(_query, {SearchCategory.generals});
                if (entries.isEmpty) {
                  return const Center(child: Text('No matching generals.'));
                }
                return ListView.builder(
                  itemCount: entries.length,
                  itemBuilder: (context, index) {
                    final entry = entries[index];
                    return ListTile(
                      leading: SizedBox(
                        width: 35,
                        height: 45,
                        child: WebArtwork(entry.image),
                      ),
                      title: Text(entry.english),
                      subtitle: Text(entry.chinese),
                      onTap: () => Navigator.of(context).pop(entry.id),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Cancel'),
      ),
    ],
  );
}

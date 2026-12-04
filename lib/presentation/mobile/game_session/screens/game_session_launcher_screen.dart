import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'package:sgs_sha/features/game_session/domain/contracts/game_session_repository.dart';
import 'package:sgs_sha/features/game_session/application/game_session_controller.dart';
import 'package:sgs_sha/presentation/mobile/game_session/widgets/game_session_widgets.dart';

class GameSessionLauncherScreen extends StatefulWidget {
  const GameSessionLauncherScreen({super.key, required this.controller, this.initialInvite, this.onSearch});

  final GameSessionController controller;
  final String? initialInvite;
  final void Function(BuildContext)? onSearch;

  @override
  State<GameSessionLauncherScreen> createState() =>
      _GameSessionLauncherScreenState();
}

class _GameSessionLauncherScreenState extends State<GameSessionLauncherScreen> {
  final _displayNameController = TextEditingController();
  late final _inviteController = TextEditingController(text: widget.initialInvite);

  @override
  void dispose() {
    _displayNameController.dispose();
    _inviteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final inviteText = _inviteController.text.trim();
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Game Session'), actions: [
        if (widget.onSearch != null)
          IconButton(tooltip: 'Search', icon: const Icon(Icons.search), onPressed: () => widget.onSearch!(context)),
      ]),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 40),
        children: [
          Text(
            'Share the general you are playing with everyone at the table.',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            controller.mode == GameSessionMode.online
                ? 'Create a room or open an invite to play across different networks.'
                : 'Join the same Wi-Fi or hotspot, then scan the QR code or paste the room invite.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.hintColor,
              height: 1.5,
            ),
          ),
          if (controller.pendingSelection != null) ...[
            const SizedBox(height: 16),
            SessionSurface(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    const Icon(Icons.person_search_rounded),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Pending selection: ${controller.pendingSelection!.generalId}',
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (controller.room != null) ...[
            const SizedBox(height: 18),
            SessionSurface(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SessionSectionTitle('Current Room'),
                    const SizedBox(height: 12),
                    Text(
                      'You already have an active Game Session open on this device.',
                      style: theme.textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Room ${controller.room!.roomCode}',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.8,
                      ),
                    ),
                    const SizedBox(height: 14),
                    SessionActionButton(
                      label: 'Open current room',
                      icon: Icons.meeting_room_rounded,
                      primary: true,
                      onPressed: controller.showRoom,
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (controller.room == null) ...[
            const SizedBox(height: 18),
            if (controller.modes.length > 1) ...[
              SegmentedButton<GameSessionMode>(
                segments: [for (final mode in controller.modes)
                  ButtonSegment(value: mode, label: Text(mode.label))],
                selected: {controller.mode},
                onSelectionChanged: controller.busy ? null : (modes) => controller.selectMode(modes.single),
              ),
              const SizedBox(height: 18),
            ],
            SessionSurface(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SessionSectionTitle('Player'),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _displayNameController,
                      decoration: const InputDecoration(
                        labelText: 'Display name',
                        hintText: 'Enter your name',
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            SessionSurface(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SessionSectionTitle('Create'),
                    const SizedBox(height: 12),
                    SessionActionButton(
                      label: controller.busy ? 'Creating...' : 'Create room',
                      icon: Icons.add_circle_outline,
                      primary: true,
                      onPressed: controller.busy
                          ? null
                          : () => controller.createRoom(
                              _displayNameController.text,
                            ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            SessionSurface(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SessionSectionTitle('Join'),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _inviteController,
                      decoration: const InputDecoration(
                        labelText: 'Room invite',
                        hintText:
                            'Paste the host room invite text if scanning is unavailable',
                      ),
                      minLines: 3,
                      maxLines: 5,
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        if (!kIsWeb) SessionActionButton(
                          label: 'Scan QR',
                          icon: Icons.qr_code_scanner,
                          onPressed: controller.busy
                              ? null
                              : () => controller.showScanner(
                                  displayName: _displayNameController.text,
                                ),
                        ),
                        SessionActionButton(
                          label: controller.busy ? 'Joining...' : 'Join room',
                          icon: Icons.login_rounded,
                          primary: true,
                          onPressed: controller.busy || inviteText.isEmpty
                              ? null
                              : () => controller.joinByInvite(
                                  inviteText,
                                  _displayNameController.text,
                                ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
          if ((controller.error ?? controller.connection.message) case final String message) ...[
            const SizedBox(height: 16),
            Text(
              message,
              style: TextStyle(
                color: theme.colorScheme.error,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';

import 'package:sgs_sha/features/game_session/domain/contracts/game_session_repository.dart';
import 'package:sgs_sha/features/game_session/domain/models/pending_session_selection.dart';
import 'package:sgs_sha/features/game_session/application/game_session_controller.dart';
import 'game_session_launcher_screen.dart';
import 'platform_room_qr_scanner.dart';
import 'game_session_room_screen.dart';

class GameSessionShellScreen extends StatefulWidget {
  const GameSessionShellScreen({
    super.key,
    required this.repository,
    this.pendingSelection,
    this.initialInvite,
    this.onSearch,
  });

  final GameSessionRepository repository;
  final PendingSessionSelection? pendingSelection;
  final String? initialInvite;
  final void Function(BuildContext)? onSearch;

  @override
  State<GameSessionShellScreen> createState() => _GameSessionShellScreenState();
}

class _GameSessionShellScreenState extends State<GameSessionShellScreen> {
  late final GameSessionController _controller;

  @override
  void initState() {
    super.initState();
    _controller = GameSessionController(
      repository: widget.repository,
      pendingSelection: widget.pendingSelection,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        if (_controller.page == GameSessionPage.room && _controller.room != null) {
          return GameSessionRoomScreen(controller: _controller, onSearch: widget.onSearch);
        }
        if (_controller.page == GameSessionPage.scanner) {
          return GameSessionQrScannerScreen(controller: _controller);
        }
        return GameSessionLauncherScreen(controller: _controller, initialInvite: widget.initialInvite, onSearch: widget.onSearch);
      },
    );
  }
}

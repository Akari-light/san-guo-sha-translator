import 'package:flutter/widgets.dart';

import '../../features/game_session/domain/contracts/game_session_repository.dart';
import '../../features/game_session/domain/models/pending_session_selection.dart';

class GameSessionScope extends InheritedWidget {
  const GameSessionScope({
    super.key,
    required this.repository,
    required this.open,
    required super.child,
  });

  final GameSessionRepository? repository;
  final Future<void> Function(BuildContext, PendingSessionSelection?) open;

  static GameSessionScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<GameSessionScope>();

  @override
  bool updateShouldNotify(GameSessionScope oldWidget) =>
      repository != oldWidget.repository || open != oldWidget.open;
}

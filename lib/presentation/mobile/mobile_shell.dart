import 'package:flutter/material.dart';

import '../../core/navigation/game_session_scope.dart';
import '../../core/theme/app_theme.dart';
import '../../features/game_session/domain/contracts/game_session_repository.dart';
import '../../features/game_session/domain/models/pending_session_selection.dart';
import 'game_session/screens/game_session_shell_screen.dart';
import 'mobile_app.dart';
import 'navigation/app_router.dart';
import 'navigation/mobile_reference_search.dart';

class PlatformShell extends StatelessWidget {
  const PlatformShell({
    super.key,
    required this.repository,
    required this.mode,
    required this.onTheme,
  });

  final GameSessionRepository? repository;
  final ThemeMode mode;
  final ValueChanged<ThemeMode> onTheme;

  Future<void> _openRoom(
    BuildContext context,
    PendingSessionSelection? selection,
  ) async {
    final rooms = repository;
    if (rooms == null) return;
    await Navigator.of(context).push(
      detailRoute(
        GameSessionShellScreen(
          repository: rooms,
          pendingSelection: selection,
          onSearch: openReferenceSearch,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: '殺',
    debugShowCheckedModeBanner: false,
    theme: AppTheme.lightTheme,
    darkTheme: AppTheme.darkTheme,
    themeMode: mode,
    builder: (context, child) => GameSessionScope(
      repository: repository,
      open: _openRoom,
      child: child!,
    ),
    home: SplashScreen(themeMode: mode, onThemeChanged: onTheme),
  );
}

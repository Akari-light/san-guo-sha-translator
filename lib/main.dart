import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'core/theme/app_theme.dart';

import 'core/navigation/game_session_scope.dart';
import 'features/game_session/data/repositories/platform_room_repository.dart';
import 'features/game_session/data/repositories/online_room_repository.dart';
import 'features/game_session/data/repositories/room_mode_repository.dart';
import 'features/game_session/domain/models/pending_session_selection.dart';
import 'presentation/mobile/mobile_app.dart';
import 'presentation/mobile/game_session/screens/game_session_shell_screen.dart';
import 'presentation/mobile/navigation/app_router.dart';
import 'presentation/web/web_app.dart';
import 'presentation/mobile/navigation/mobile_reference_search.dart';

const _configuredRoomOrigin = String.fromEnvironment('SHA_ROOM_ORIGIN');

RoomModeRepository? _createRoomRepository() {
  final source = kIsWeb ? Uri.base : Uri.tryParse(_configuredRoomOrigin);
  final validOrigin =
      source != null &&
      source.hasAuthority &&
      (source.scheme == 'https' ||
          (source.scheme == 'http' &&
              const {'localhost', '127.0.0.1'}.contains(source.host)));
  final online = validOrigin
      ? OnlineRoomRepository(Uri.parse(source.origin))
      : null;
  final local = nativeRoomRepository;
  return online == null && local == null
      ? null
      : RoomModeRepository(online: online, local: local);
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kIsWeb) SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  final prefs = await SharedPreferences.getInstance();
  final savedTheme = prefs.getString('theme_mode') ?? 'system';

  runApp(MainApp(initialTheme: _parseTheme(savedTheme)));
}

ThemeMode _parseTheme(String theme) {
  switch (theme) {
    case 'light':
      return ThemeMode.light;
    case 'dark':
      return ThemeMode.dark;
    default:
      return ThemeMode.system;
  }
}

class MainApp extends StatefulWidget {
  final ThemeMode initialTheme;
  const MainApp({super.key, required this.initialTheme});

  @override
  State<MainApp> createState() => _MainAppState();
}

class _MainAppState extends State<MainApp> with WidgetsBindingObserver {
  late ThemeMode _themeMode;
  late final _roomRepository = _createRoomRepository();

  @override
  void initState() {
    super.initState();
    _themeMode = widget.initialTheme;
    WidgetsBinding.instance.addObserver(this);
    unawaited(_roomRepository?.resume());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      unawaited(_roomRepository?.suspend());
    } else if (state == AppLifecycleState.resumed) {
      unawaited(_roomRepository?.resume());
    }
  }

  Future<void> _updateTheme(ThemeMode mode) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('theme_mode', mode.name);
    if (mounted) setState(() => _themeMode = mode);
  }

  Future<void> _openRoom(
    BuildContext context,
    PendingSessionSelection? selection,
  ) async {
    final repository = _roomRepository;
    if (repository == null) return;
    await Navigator.of(context).push(
      detailRoute(
        GameSessionShellScreen(
          repository: repository,
          pendingSelection: selection,
          onSearch: openReferenceSearch,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (kIsWeb) {
      return WebApp(
        repository: _roomRepository,
        mode: _themeMode,
        onTheme: _updateTheme,
      );
    }
    return MaterialApp(
      title: '殺',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: _themeMode,
      builder: (context, child) => GameSessionScope(
        repository: _roomRepository,
        open: _openRoom,
        child: child!,
      ),
      home: SplashScreen(themeMode: _themeMode, onThemeChanged: _updateTheme),
    );
  }
}

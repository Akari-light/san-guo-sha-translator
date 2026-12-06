import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/services/home_service.dart';
import '../../features/game_session/application/game_session_controller.dart';
import '../../features/game_session/domain/contracts/game_session_repository.dart';
import '../../features/search/domain/reference_search_index.dart';
import 'web_language.dart';
import 'web_catalog.dart';
import 'web_codex.dart';
import 'web_home.dart';
import 'web_navigation.dart';
import 'web_reader.dart';
import 'web_room.dart';
import 'web_search.dart';
import 'web_style.dart';

class PlatformShell extends StatefulWidget {
  const PlatformShell({
    super.key,
    required this.repository,
    required this.mode,
    required this.onTheme,
  });

  final GameSessionRepository? repository;
  final ThemeMode mode;
  final ValueChanged<ThemeMode> onTheme;

  @override
  State<PlatformShell> createState() => _PlatformShellState();
}

class _PlatformShellState extends State<PlatformShell> {
  static const _languageKey = 'web.chinese';
  bool _chinese = false;
  bool _languageChanged = false;

  @override
  void initState() {
    super.initState();
    unawaited(_restoreLanguage());
  }

  Future<void> _restoreLanguage() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted && !_languageChanged && prefs.getBool(_languageKey) == true) {
      setState(() => _chinese = true);
    }
  }

  Future<void> _toggleLanguage() async {
    setState(() {
      _languageChanged = true;
      _chinese = !_chinese;
    });
    final prefs = await SharedPreferences.getInstance();
    if (mounted) await prefs.setBool(_languageKey, _chinese);
  }

  late final String? _invite = Uri.base.queryParameters.containsKey('room')
      ? Uri.base.removeFragment().toString()
      : null;
  late final _parser = WebRouteParser(hasInvite: _invite != null);
  late final _router = WebRouteDelegate(
    (context, location, navigate) => _Workspace(
      location: location,
      navigate: navigate,
      room: _room,
      invite: _invite,
      mode: widget.mode,
      onTheme: widget.onTheme,
      onLanguage: _toggleLanguage,
    ),
  );
  late final _backDispatcher = RootBackButtonDispatcher();
  late final _routeInformation = WebRouteInformationProvider();
  late final _room = switch (widget.repository) {
    final repository? => GameSessionController(repository: repository),
    _ => null,
  };

  @override
  void didUpdateWidget(PlatformShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.mode != widget.mode) _router.refresh();
  }

  @override
  void dispose() {
    _routeInformation.dispose();
    _router.dispose();
    _room?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp.router(
    onGenerateTitle: (context) => 'SHA · ${context.tr('San Guo Sha')}',
    locale: Locale(_chinese ? 'zh' : 'en'),
    supportedLocales: const [Locale('en'), Locale('zh')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    debugShowCheckedModeBanner: false,
    theme: webTheme(Brightness.light),
    darkTheme: webTheme(Brightness.dark),
    themeMode: widget.mode,
    routeInformationProvider: _routeInformation,
    routeInformationParser: _parser,
    routerDelegate: _router,
    backButtonDispatcher: _backDispatcher,
  );
}

class _Workspace extends StatefulWidget {
  const _Workspace({
    required this.location,
    required this.navigate,
    required this.room,
    required this.invite,
    required this.mode,
    required this.onTheme,
    required this.onLanguage,
  });

  final WebLocation location;
  final ValueChanged<WebLocation> navigate;
  final GameSessionController? room;
  final String? invite;
  final VoidCallback onLanguage;
  final ThemeMode mode;
  final ValueChanged<ThemeMode> onTheme;

  @override
  State<_Workspace> createState() => _WorkspaceState();
}

class _WorkspaceState extends State<_Workspace> {
  final _search = WebSearchController();
  final _searchKey = GlobalKey<WebLiveSearchState>();
  final _visited = <WebSection>{};
  final _inPlay = ValueNotifier<Set<String>>({});
  bool _roomActive = false;
  final _codexJump = ValueNotifier<WebCodexJump?>(null);

  WebLocation get _location => widget.location;
  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_handleSearchShortcut);
    widget.room?.addListener(_roomChanged);
    _updateInPlay();
    _roomActive = widget.room?.room != null;
    _visit(_location);
    _track(_location);
  }

  @override
  void didUpdateWidget(_Workspace oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.room != widget.room) {
      oldWidget.room?.removeListener(_roomChanged);
      widget.room?.addListener(_roomChanged);
      _roomActive = widget.room?.room != null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _updateInPlay();
      });
    }
    if (!oldWidget.location.sameLocation(_location)) {
      final next = _location;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _location.sameLocation(next)) {
          _searchKey.currentState?.closeSearch();
        }
      });
      _visit(next);
      if (!oldWidget.location.sameEntry(next)) _track(next);
    }
  }

  void _roomChanged() {
    final active = widget.room?.room != null;
    if (_roomActive != active) setState(() => _roomActive = active);
    _updateInPlay();
  }

  void _updateInPlay() {
    final ids = {
      for (final player in widget.room?.room?.players ?? const [])
        if (player.generalId case final String id) id,
    };
    if (!setEquals(ids, _inPlay.value)) _inPlay.value = ids;
  }

  void _visit(WebLocation location) {
    if (location.id == null ||
        location.section == WebSection.codex ||
        location.section == WebSection.room) {
      _visited.add(location.section);
    }
  }

  void _track(WebLocation location) {
    final id = location.id;
    if (id == null) return;
    final home = HomeService.instance;
    switch (location.category) {
      case SearchCategory.generals || SearchCategory.skills:
        unawaited(home.recordGeneralView(id));
      case SearchCategory.cards:
        unawaited(home.recordLibraryView(id));
      case SearchCategory.rules || null:
        break;
    }
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleSearchShortcut);
    widget.room?.removeListener(_roomChanged);
    _inPlay.dispose();
    _search.dispose();
    _codexJump.dispose();
    super.dispose();
  }

  void _navigate(WebSection section) => widget.navigate(WebLocation(section));

  void _entry(WebSection section, String id, {int? skill}) =>
      widget.navigate(WebLocation(section, id: id, skillIndex: skill));

  void _openSearch(SearchEntry entry) => _entry(
    WebLocation.destination(entry.category),
    entry.id,
    skill: entry.skillIndex,
  );

  void _focusSearch() => _search.focus.requestFocus();

  bool _handleSearchShortcut(KeyEvent event) {
    final keyboard = HardwareKeyboard.instance;
    if (event is! KeyDownEvent ||
        event.logicalKey != LogicalKeyboardKey.keyK ||
        (ModalRoute.of(context)?.isCurrent == false) ||
        !_search.field.value.composing.isCollapsed ||
        !(keyboard.isControlPressed || keyboard.isMetaPressed)) {
      return false;
    }
    _focusSearch();
    return true;
  }

  @override
  Widget build(BuildContext context) => WebFrame(
    section: _location.section,
    onNavigate: _navigate,
    mode: widget.mode,
    onTheme: widget.onTheme,
    onLanguage: widget.onLanguage,
    roomActive: _roomActive,
    search: ValueListenableBuilder(
      valueListenable: _inPlay,
      builder: (context, inPlay, _) => WebLiveSearch(
        key: _searchKey,
        search: _search,
        large: _location.section == WebSection.home,
        onOpen: _openSearch,
        inPlay: inPlay,
      ),
    ),
    child: _content(),
  );

  Widget _reader(WebLocation location, VoidCallback? back) => WebReader(
    key: ValueKey((location.section, location.id)),
    location: location,
    onBack: back,
    onCard: (id) => _entry(WebSection.library, id),
    onGeneral: (id) => _entry(WebSection.generals, id),
    onRuleIndex: (rule, chapterOnly) {
      _codexJump.value = (rule: rule, chapterOnly: chapterOnly);
      _navigate(WebSection.codex);
    },
    onEdition: (id) => _entry(location.section, id),
    onSkill: (index) => _entry(
      location.section,
      location.id!,
      skill: index,
    ),
  );

  static const _introRule = 'flow_3_1_turn_flow';

  Widget _content() {
    final controller = widget.room;
    return ListenableBuilder(
      listenable: _location.section == WebSection.room && controller != null
          ? controller
          : const AlwaysStoppedAnimation(null),
      builder: (context, _) => _layout(),
    );
  }

  Widget _layout() => LayoutBuilder(
    builder: (context, size) {
      final location = _location;
      final section = location.section;
      final isRoom = section == WebSection.room;
      final room = isRoom ? widget.room?.room : null;
      final isCodex = section == WebSection.codex;
      final read =
          location.id != null &&
          (!isRoom || room != null);
      final wide = size.maxWidth >= 820;
      final split = wide && (isCodex || (isRoom && room != null));
      final firstGeneral = isRoom
          ? room?.orderedPlayers
                .where((player) => player.generalId != null)
                .firstOrNull
                ?.generalId
          : null;

      final reading = read
          ? location
          : split && isCodex
          ? const WebLocation(
              WebSection.codex,
              id: _introRule,
            )
          : split && firstGeneral != null
          ? WebLocation(
              WebSection.room,
              id: firstGeneral,
            )
          : null;
      final heading = isCodex || isRoom;
      final gutter = heading ? (wide ? 26.0 : 14.0) : 0.0;
      final gap = split ? 16.0 : 0.0;
      final contentWidth = size.maxWidth - gutter * 2;
      final outlineWidth = !split
          ? contentWidth
          : (contentWidth * .32).clamp(272.0, isRoom ? 390.0 : 344.0);
      final colors = Theme.of(context).colorScheme;

      Widget panel(Widget child) => Material(
        color: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(17),
          side: BorderSide(color: colors.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: child,
      );

      return Padding(
        padding: EdgeInsets.symmetric(horizontal: gutter),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (heading && (!read || split))
              WebSectionHeading(
                title: section.label,
                icon: section.icon,
                tint: isRoom ? WebTint.mint : WebTint.lavender,
                status: isRoom && room != null
                    ? '${context.roomCode(room.roomCode)} · ${context.playerCount(room.players.length)}'
                    : null,
              ),
            if (isRoom && !split && read && room != null)
              WebRoomSeatStrip(
                room: room,
                selectedId: reading?.id,
                onOpen: (id) =>
                    _entry(WebSection.room, id),
              ),
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Positioned(
                    left: 0,
                    top: 0,
                    bottom: 0,
                    width: outlineWidth,
                    child: Offstage(
                      offstage: read && !split,
                      child: ExcludeFocus(
                        excluding: read && !split,
                        child: IndexedStack(
                          index: section.index,
                          sizing: StackFit.expand,
                          children: [
                            for (final tab in WebSection.values)
                              if (_visited.contains(tab))
                                TickerMode(
                                  enabled: tab == section,
                                  child:
                                      tab == WebSection.codex ||
                                          tab == WebSection.room
                                      ? panel(
                                          _destination(
                                            tab,
                                            defaultId: tab == section
                                                ? reading?.id
                                                : null,
                                          ),
                                        )
                                      : _destination(tab),
                                )
                              else
                                const SizedBox.shrink(),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (reading != null || split)
                    Positioned(
                      top: 0,
                      right: 0,
                      bottom: 0,
                      left: split ? outlineWidth + gap : 0,
                      child: reading == null
                          ? panel(
                              Center(
                                child: Text(
                                  context.chinese
                                      ? '入座后在名单中选择一名武将。'
                                      : 'Choose a general from the roster to see their skills.',
                                ),
                              ),
                            )
                          : heading
                          ? panel(
                              _reader(
                                reading,
                                read ? () => _navigate(section) : null,
                              ),
                            )
                          : _reader(reading, () => _navigate(section)),
                    ),
                ],
              ),
            ),
            if (heading) SizedBox(height: wide ? 18 : 8),
          ],
        ),
      );
    },
  );

  Widget _destination(WebSection tab, {String? defaultId}) {
    final selected = tab == _location.section
        ? _location.id ?? defaultId
        : null;
    return switch (tab) {
      WebSection.home => WebHome(
        room: widget.room,
        onEntry: (category, id) => _entry(
          category == SearchCategory.generals
              ? WebSection.generals
              : WebSection.library,
          id,
        ),
        onGenerals: () => _navigate(WebSection.generals),
        onLibrary: () => _navigate(WebSection.library),
        onCodex: () => _navigate(WebSection.codex),
        onRoom: () => _navigate(WebSection.room),
        onJoin: () =>
            widget.navigate(const WebLocation(WebSection.room, joinRoom: true)),
        onInPlay: (id) => _entry(WebSection.room, id),
      ),
      WebSection.generals => WebCatalog(
        category: SearchCategory.generals,
        selectedId: selected,
        onOpen: (id) => _entry(tab, id),
      ),
      WebSection.library => WebCatalog(
        category: SearchCategory.cards,
        selectedId: selected,
        onOpen: (id) => _entry(tab, id),
      ),
      WebSection.codex => WebCodex(
        jump: _codexJump,
        selectedId: tab == _location.section ? _location.id : null,
        onOpen: (id) => _entry(tab, id),
      ),
      WebSection.room => WebRoom(
        controller: widget.room,
        invite: widget.invite,
        joinRoom: _location.joinRoom,
        selectedId: selected,
        onOpen: (id) => _entry(tab, id),
      ),
    };
  }
}

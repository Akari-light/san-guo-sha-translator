import 'dart:async';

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
  final _visited = <WebSection>{};

  WebLocation get _location => widget.location;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_handleSearchShortcut);
    _track(_location);
  }

  @override
  void didUpdateWidget(_Workspace oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.location.uri != _location.uri) _track(_location);
  }

  void _track(WebLocation location) {
    _visited.add(location.section);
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
    _search.dispose();
    super.dispose();
  }

  void _navigate(WebSection section) => widget.navigate(WebLocation(section));

  void _entry(
    WebSection section,
    SearchCategory category,
    String id, {
    int? skill,
  }) => widget.navigate(
    WebLocation(section, category: category, id: id, skillIndex: skill),
  );

  void _openSearch(SearchEntry entry) => _entry(
    WebSection.search,
    entry.category,
    entry.id,
    skill: entry.skillIndex,
  );

  void _focusSearch() {
    if (_location.section != WebSection.search) {
      _navigate(WebSection.search);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _location.section == WebSection.search) {
          _search.focus.requestFocus();
        }
      });
    } else {
      if (_location.id != null && MediaQuery.sizeOf(context).width < 900) {
        _navigate(WebSection.search);
      }
      _search.focus.requestFocus();
    }
  }

  bool _handleSearchShortcut(KeyEvent event) {
    final keyboard = HardwareKeyboard.instance;
    if (event is! KeyDownEvent ||
        event.logicalKey != LogicalKeyboardKey.keyK ||
        !(keyboard.isControlPressed || keyboard.isMetaPressed)) {
      return false;
    }
    _focusSearch();
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.room;
    return ListenableBuilder(
      listenable: controller ?? const AlwaysStoppedAnimation(null),
      builder: (context, _) => WebFrame(
        section: _location.section,
        onNavigate: _navigate,
        mode: widget.mode,
        onTheme: widget.onTheme,
        onLanguage: widget.onLanguage,
        roomActive: controller?.room != null,
        searchAction: _focusSearch,
        searchField: _location.section == WebSection.search
            ? WebSearchField(search: _search, onOpen: _openSearch)
            : null,
        child: _content(),
      ),
    );
  }

  Widget _content() => LayoutBuilder(
    builder: (context, size) {
      final section = _location.section;
      final read =
          _location.id != null &&
          _location.category != null &&
          (section != WebSection.room || widget.room?.room != null);
      final catalog =
          section == WebSection.generals || section == WebSection.library;
      final split =
          size.maxWidth >= (catalog ? 930 : 800) &&
          section != WebSection.home &&
          (!catalog || read) &&
          (section != WebSection.room || widget.room?.room != null);
      final width = size.maxWidth;
      final outlineWidth = !split
          ? width
          : switch (section) {
              WebSection.codex => width >= 1100 ? 370.0 : 300.0,
              WebSection.search ||
              WebSection.room => width >= 1100 ? 425.0 : 340.0,
              _ => width * .55,
            };
      return Stack(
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
                          child: _destination(
                            tab,
                            compact: catalog && split && tab == section,
                          ),
                        )
                      else
                        const SizedBox.shrink(),
                  ],
                ),
              ),
            ),
          ),
          if (split)
            Positioned(
              left: outlineWidth,
              top: 0,
              bottom: 0,
              child: const VerticalDivider(width: 1),
            ),
          if (read || split)
            Positioned(
              top: 0,
              right: 0,
              bottom: 0,
              left: split ? outlineWidth + 1 : 0,
              child: read
                  ? WebReader(
                      key: ValueKey((
                        section,
                        _location.category,
                        _location.id,
                      )),
                      location: _location,
                      onBack: () => _navigate(section),
                      onSkill: (index) => _entry(
                        section,
                        _location.category!,
                        _location.id!,
                        skill: index,
                      ),
                    )
                  : const Center(
                      child: WebLabel(
                        'Select an entry to read its translation.',
                      ),
                    ),
            ),
        ],
      );
    },
  );

  Widget _destination(WebSection tab, {required bool compact}) {
    final selected = tab == _location.section ? _location.id : null;
    return switch (tab) {
      WebSection.home => WebHome(
        room: widget.room,
        onEntry: (category, id) => _entry(
          category == SearchCategory.generals
              ? WebSection.generals
              : WebSection.library,
          category,
          id,
        ),
        onGenerals: () => _navigate(WebSection.generals),
        onLibrary: () => _navigate(WebSection.library),
        onRoom: () => _navigate(WebSection.room),
        onInPlay: (id) => _entry(WebSection.room, SearchCategory.generals, id),
      ),
      WebSection.generals => WebCatalog(
        category: SearchCategory.generals,
        compact: compact,
        selectedId: selected,
        onOpen: (id) => _entry(tab, SearchCategory.generals, id),
      ),
      WebSection.library => WebCatalog(
        category: SearchCategory.cards,
        compact: compact,
        selectedId: selected,
        onOpen: (id) => _entry(tab, SearchCategory.cards, id),
      ),
      WebSection.codex => WebCodex(
        selectedId: selected,
        onOpen: (id) => _entry(tab, SearchCategory.rules, id),
      ),
      WebSection.room => WebRoom(
        controller: widget.room,
        invite: widget.invite,
        selectedId: selected,
        onOpen: (id) => _entry(tab, SearchCategory.generals, id),
      ),
      WebSection.search => WebSearchResults(
        search: _search,
        onOpen: _openSearch,
        selectedId: selected,
        selectedCategory: _location.category,
        selectedSkill: _location.skillIndex,
      ),
    };
  }
}

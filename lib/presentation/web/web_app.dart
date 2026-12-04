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
  final _generalsFilter = WebCatalogController();
  final _libraryFilter = WebCatalogController();
  final _codexJump = ValueNotifier<WebCodexJump?>(null);

  WebLocation get _location => widget.location;
  bool get _lookingUp => _location.section == WebSection.search;
  WebLocation get _baseLocation => !_lookingUp
      ? _location
      : WebLocation.parse(_location.from ?? Uri(path: '/'));
  FocusNode? _returnFocus;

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
    if (oldWidget.location.section == WebSection.search && !_lookingUp) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_lookingUp && _returnFocus?.context != null) {
          _returnFocus?.requestFocus();
        }
      });
    }
  }

  void _track(WebLocation location) {
    _visited.add(location.section);
    if (location.section == WebSection.search) {
      _visited.add(_baseLocation.section);
    }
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
    _codexJump.dispose();
    _generalsFilter.dispose();
    _libraryFilter.dispose();
    super.dispose();
  }

  void _navigate(WebSection section) => widget.navigate(WebLocation(section));

  void _entry(
    WebSection section,
    SearchCategory category,
    String id, {
    int? skill,
  }) => widget.navigate(
    WebLocation(
      section,
      category: category,
      id: id,
      skillIndex: skill,
      from: section == WebSection.search ? _location.from : null,
    ),
  );

  void _openSearch(SearchEntry entry) => _entry(
    WebSection.search,
    entry.category,
    entry.id,
    skill: entry.skillIndex,
  );

  void _closeSearch() => widget.navigate(_baseLocation);

  void _backToResults() =>
      widget.navigate(WebLocation(WebSection.search, from: _location.from));

  void _focusSearch() {
    if (!_lookingUp) {
      _returnFocus = FocusManager.instance.primaryFocus;
      widget.navigate(WebLocation(WebSection.search, from: _location.uri));
    } else if (_location.id != null && MediaQuery.sizeOf(context).width < 930) {
      _backToResults();
    } else {
      _search.focus.requestFocus();
    }
  }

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
  Widget build(BuildContext context) {
    final controller = widget.room;
    return ListenableBuilder(
      listenable: controller ?? const AlwaysStoppedAnimation(null),
      builder: (context, _) => Stack(
        fit: StackFit.expand,
        children: [
          ExcludeSemantics(
            excluding: _lookingUp,
            child: ExcludeFocus(
              excluding: _lookingUp,
              child: WebFrame(
                section: _baseLocation.section,
                onNavigate: _navigate,
                mode: widget.mode,
                onTheme: widget.onTheme,
                onLanguage: widget.onLanguage,
                roomActive: controller?.room != null,
                searchAction: _focusSearch,
                filters: switch (_baseLocation.section) {
                  WebSection.generals => _generalsFilter,
                  WebSection.library => _libraryFilter,
                  _ => null,
                },
                child: _content(),
              ),
            ),
          ),
          if (_lookingUp)
            WebLookup(
              search: _search,
              room: controller?.room,
              onClose: _closeSearch,
              onOpen: _openSearch,
              selectedId: _location.id,
              selectedCategory: _location.category,
              selectedSkill: _location.skillIndex,
              toolbarActions: _preferences,
              reader: _location.id != null && _location.category != null
                  ? _reader(_location, _backToResults)
                  : null,
            ),
        ],
      ),
    );
  }

  List<Widget> get _preferences => [
    WebLanguageToggle(onPressed: widget.onLanguage),
    WebAppearance(mode: widget.mode, onTheme: widget.onTheme),
  ];

  Widget _reader(WebLocation location, VoidCallback back) => WebReader(
    key: ValueKey((location.section, location.category, location.id)),
    location: location,
    onBack: back,
    toolbarActions: location.section == WebSection.search
        ? _preferences
        : const [],
    onRuleIndex: (rule, chapterOnly) {
      _codexJump.value = (rule: rule, chapterOnly: chapterOnly);
      _navigate(WebSection.codex);
    },
    onEdition: (id) => _entry(location.section, SearchCategory.generals, id),
    onSkill: (index) => _entry(
      location.section,
      location.category!,
      location.id!,
      skill: index,
    ),
  );

  Widget _content() => LayoutBuilder(
    builder: (context, size) {
      final location = _baseLocation;
      final section = location.section;
      final read =
          location.id != null &&
          location.category != null &&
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
                  ? _reader(location, () => _navigate(section))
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
    final selected = tab == _baseLocation.section ? _baseLocation.id : null;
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
        onJoin: () =>
            widget.navigate(const WebLocation(WebSection.room, joinRoom: true)),
        onSearch: _focusSearch,
        onInPlay: (id) => _entry(WebSection.room, SearchCategory.generals, id),
      ),
      WebSection.generals => WebCatalog(
        controller: _generalsFilter,
        category: SearchCategory.generals,
        compact: compact,
        selectedId: selected,
        onOpen: (id) => _entry(tab, SearchCategory.generals, id),
      ),
      WebSection.library => WebCatalog(
        controller: _libraryFilter,
        category: SearchCategory.cards,
        compact: compact,
        selectedId: selected,
        onOpen: (id) => _entry(tab, SearchCategory.cards, id),
      ),
      WebSection.codex => WebCodex(
        jump: _codexJump,
        selectedId: selected,
        onOpen: (id) => _entry(tab, SearchCategory.rules, id),
      ),
      WebSection.room => WebRoom(
        controller: widget.room,
        invite: widget.invite,
        joinRoom: _baseLocation.joinRoom,
        selectedId: selected,
        onOpen: (id) => _entry(tab, SearchCategory.generals, id),
      ),
      WebSection.search => const SizedBox.shrink(),
    };
  }
}

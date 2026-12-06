import 'package:flutter/material.dart';
import 'web_language.dart';
import 'web_style.dart';

import '../../features/search/domain/reference_search_index.dart';

enum WebSection {
  home('Home', Icons.home_outlined),
  generals('Generals', Icons.person_outline),
  library('Library', Icons.style_outlined),
  codex('Codex', Icons.menu_book_outlined),
  room('Room', Icons.groups_outlined);

  const WebSection(this.label, this.icon);
  final String label;
  final IconData icon;
}

class WebLocation {
  const WebLocation(
    this.section, {
    this.id,
    this.skillIndex,
    this.joinRoom = false,
  });

  final WebSection section;
  final String? id;
  final int? skillIndex;
  final bool joinRoom;

  SearchCategory? get category => id == null
      ? null
      : switch (section) {
          WebSection.generals || WebSection.room => SearchCategory.generals,
          WebSection.library => SearchCategory.cards,
          WebSection.codex => SearchCategory.rules,
          WebSection.home => null,
        };

  Uri get uri => Uri(
    pathSegments: [
      '',
      if (section != WebSection.home) section.name,
      if (section == WebSection.room && id != null) 'generals',
      ?id,
    ],
    queryParameters: skillIndex == null && !joinRoom
        ? null
        : {
            if (skillIndex != null) 'skill': '$skillIndex',
            if (joinRoom) 'join': '1',
          },
  );

  static WebSection destination(SearchCategory category) => switch (category) {
    SearchCategory.generals || SearchCategory.skills => WebSection.generals,
    SearchCategory.cards => WebSection.library,
    SearchCategory.rules => WebSection.codex,
  };

  bool sameEntry(WebLocation other) =>
      category == other.category && id == other.id;

  bool sameLocation(WebLocation other) =>
      section == other.section &&
      id == other.id &&
      skillIndex == other.skillIndex &&
      joinRoom == other.joinRoom;

  static WebLocation parse(Uri uri) {
    final segments = uri.pathSegments.where((part) => part.isNotEmpty).toList();
    final skill = int.tryParse(uri.queryParameters['skill'] ?? '');
    if (segments.firstOrNull == 'search') {
      final category = segments.length == 3
          ? SearchCategory.values.asNameMap()[segments[1]]
          : null;
      if (category != null) {
        final section = destination(category);
        return WebLocation(
          section,
          id: segments[2],
          skillIndex: section == WebSection.generals ? skill : null,
        );
      }
      final source = Uri.tryParse(uri.queryParameters['from'] ?? '');
      if (source != null &&
          !source.hasScheme &&
          !source.hasAuthority &&
          source.path.startsWith('/') &&
          !source.path.startsWith('//') &&
          source.pathSegments.where((part) => part.isNotEmpty).firstOrNull !=
              'search') {
        return parse(source);
      }
      return const WebLocation(WebSection.home);
    }

    final section =
        WebSection.values.asNameMap()[segments.firstOrNull] ?? WebSection.home;
    final itemId = switch ((section, segments)) {
      (WebSection.generals, [_, 'generals' || 'skills', final id]) => id,
      (WebSection.library, [_, 'cards', final id]) => id,
      (WebSection.codex, [_, 'rules', final id]) => id,
      (WebSection.room, [_, 'generals' || 'skills', final id]) => id,
      (WebSection.generals || WebSection.library || WebSection.codex,
        [_, final id]) => id,
      _ => null,
    };
    return WebLocation(
      section,
      id: itemId,
      joinRoom: section == WebSection.room && uri.queryParameters['join'] == '1',
      skillIndex: itemId != null &&
              (section == WebSection.generals || section == WebSection.room)
          ? skill
          : null,
    );
  }
}

class WebRouteInformationProvider extends PlatformRouteInformationProvider {
  WebRouteInformationProvider()
    : super(
        initialRouteInformation: RouteInformation(
          uri: Uri.parse(
            WidgetsBinding.instance.platformDispatcher.defaultRouteName,
          ),
        ),
      );

  @override
  void routerReportsNewRouteInformation(
    RouteInformation routeInformation, {
    RouteInformationReportingType type = RouteInformationReportingType.none,
  }) {
    // An incoming bookmark resolves to the current history entry.
    final incoming = value.uri;
    final canonicalized = type == RouteInformationReportingType.none &&
        incoming != routeInformation.uri &&
        WebLocation.parse(incoming).uri == routeInformation.uri;
    super.routerReportsNewRouteInformation(
      routeInformation,
      type: canonicalized ? RouteInformationReportingType.neglect : type,
    );
  }
}

class WebRouteParser extends RouteInformationParser<WebLocation> {
  WebRouteParser({required this.hasInvite});

  final bool hasInvite;
  bool _first = true;

  @override
  Future<WebLocation> parseRouteInformation(
    RouteInformation routeInformation,
  ) async {
    final location = WebLocation.parse(routeInformation.uri);
    final showInvite =
        _first && hasInvite && location.section == WebSection.home;
    _first = false;
    return showInvite ? const WebLocation(WebSection.room) : location;
  }

  @override
  RouteInformation restoreRouteInformation(WebLocation configuration) =>
      RouteInformation(uri: configuration.uri);
}

class WebRouteDelegate extends RouterDelegate<WebLocation>
    with ChangeNotifier, PopNavigatorRouterDelegateMixin<WebLocation> {
  WebRouteDelegate(this.builder);

  final Widget Function(BuildContext, WebLocation, ValueChanged<WebLocation>)
  builder;

  @override
  final navigatorKey = GlobalKey<NavigatorState>();

  WebLocation _location = const WebLocation(WebSection.home);

  @override
  WebLocation get currentConfiguration => _location;

  void refresh() => notifyListeners();

  void _go(BuildContext context, WebLocation location) {
    if (_location.sameLocation(location)) return;
    Router.navigate(context, () {
      _location = location;
      notifyListeners();
    });
  }

  @override
  Future<void> setNewRoutePath(WebLocation configuration) async {
    _location = configuration;
  }

  @override
  Widget build(BuildContext context) => Navigator(
    key: navigatorKey,
    pages: [
      MaterialPage<void>(
        key: const ValueKey('workspace'),
        child: Builder(
          builder: (context) =>
              builder(context, _location, (next) => _go(context, next)),
        ),
      ),
    ],
    onDidRemovePage: (_) {},
  );
}

class WebFrame extends StatelessWidget {
  const WebFrame({
    super.key,
    required this.section,
    required this.onNavigate,
    required this.mode,
    required this.onTheme,
    required this.child,
    required this.onLanguage,
    this.search,
    this.roomActive = false,
  });

  final WebSection section;
  final ValueChanged<WebSection> onNavigate;
  final ThemeMode mode;
  final ValueChanged<ThemeMode> onTheme;
  final Widget child;
  final VoidCallback onLanguage;
  final Widget? search;
  final bool roomActive;

  static const primarySections = [
    WebSection.home,
    WebSection.generals,
    WebSection.library,
    WebSection.codex,
    WebSection.room,
  ];
  static const sidebarWidth = 208.0;
  static const railWidth = 72.0;
  static const homeMaxWidth = 1390.0;
  static double homeGutter(double width) => width < 650 ? 16 : 42;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, size) {
      final narrow = size.maxWidth < 650;
      final expanded = size.maxWidth >= 1160;
      final colors = Theme.of(context).colorScheme;
      return Scaffold(
        bottomNavigationBar: narrow
            ? Material(
                color: colors.surface,
                child: SafeArea(
                  top: false,
                  child: Row(
                    children: [
                      for (final item in primarySections)
                        Expanded(
                          child: Semantics(
                            selected: section == item,
                            child: InkWell(
                              onTap: () => onNavigate(item),
                              child: SizedBox(
                                height: 62,
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Badge(
                                      isLabelVisible: item == WebSection.room &&
                                          roomActive,
                                      child: Icon(
                                        item.icon,
                                        size: 21,
                                        color: section == item
                                            ? colors.primary
                                            : colors.onSurfaceVariant,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      context.tr(item.label),
                                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                        color: section == item
                                            ? colors.primary
                                            : colors.onSurfaceVariant,
                                        fontWeight: section == item ? FontWeight.w700 : null,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              )
            : null,
        body: Row(
          children: [
            SizedBox(
              width: narrow
                  ? 0
                  : expanded
                  ? sidebarWidth
                  : railWidth,
              child: narrow
                  ? null
                  : _Navigation(
                      section: section,
                      expanded: expanded,
                      roomActive: roomActive,
                      onNavigate: onNavigate,
                    ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _header(narrow: narrow, colors: colors),
                  const Divider(height: 1),
                  Expanded(
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Positioned.fill(
                          child: IgnorePointer(child: _background(context)),
                        ),
                        child,
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    },
  );

  Widget _background(BuildContext context) {
    if (section == WebSection.home) {
      return Stack(
        children: [
          _homeWash(const Color(0x285c5aaf), const Alignment(-.75, -1)),
          _homeWash(const Color(0x22bf795e), const Alignment(.64, -.85)),
        ],
      );
    }
    final background = Theme.of(context).scaffoldBackgroundColor;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: const Alignment(.2, -1),
          radius: .82,
          colors: [
            Color.alphaBlend(
              WebTint.lavender.surface(context).withValues(alpha: .26),
              background,
            ),
            background,
          ],
        ),
      ),
    );
  }

  Widget _header({required bool narrow, required ColorScheme colors}) {
    final home = section == WebSection.home && search != null;
    final barHeight = narrow ? 56.0 : 67.0;
    return Material(
      color: colors.surface,
      child: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, size) {
            final inset = ((size.maxWidth - homeMaxWidth) / 2)
                .clamp(homeGutter(size.maxWidth), double.infinity);
            return SizedBox(
              height: barHeight + (home && narrow ? 62 : 0),
              child: Stack(
                children: [
                  Positioned(
                    top: 0,
                    left: narrow ? 10 : 24,
                    right: narrow ? 10 : 24,
                    height: barHeight,
                    child: Row(
                      children: [
                        if (narrow) ...[
                          const _BrandMark(),
                          const SizedBox(width: 10),
                        ],
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 720),
                              child: !home
                                  ? search ?? WebLabel(section.label)
                                  : narrow
                                  ? WebLabel(section.label)
                                  : null,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        WebLanguageToggle(onPressed: onLanguage),
                        ExcludeSemantics(
                          child: Text(
                            '|',
                            style: TextStyle(color: colors.onSurfaceVariant),
                          ),
                        ),
                        WebAppearance(mode: mode, onTheme: onTheme),
                      ],
                    ),
                  ),
                  if (home)
                    Positioned(
                      top: narrow ? barHeight + 2 : 8,
                      left: narrow ? 16 : inset,
                      right: narrow ? 16 : inset.clamp(132.0, double.infinity),
                      child: search!,
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _homeWash(Color color, Alignment center) => Positioned(
    top: 0,
    left: 0,
    right: 0,
    height: 430,
    child: DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: center,
          radius: 1.1,
          colors: [color, color.withValues(alpha: 0)],
        ),
      ),
    ),
  );
}

class _BrandMark extends StatelessWidget {
  const _BrandMark();

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(8),
    child: Image.asset('assets/images/logo.png', width: 36, height: 36),
  );
}

class WebLanguageToggle extends StatelessWidget {
  const WebLanguageToggle({super.key, required this.onPressed});
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: onPressed,
    style: TextButton.styleFrom(
      foregroundColor: Theme.of(context).colorScheme.onSurface,
      minimumSize: const Size(44, 44),
      padding: const EdgeInsets.symmetric(horizontal: 6),
    ),
    child: Text(
      context.chinese ? 'EN' : '中文',
      semanticsLabel: context.chinese ? '切换到英文' : 'Switch to Chinese',
    ),
  );
}

class WebAppearance extends StatelessWidget {
  const WebAppearance({super.key, required this.mode, required this.onTheme});
  final ThemeMode mode;
  final ValueChanged<ThemeMode> onTheme;

  @override
  Widget build(BuildContext context) => PopupMenuButton<ThemeMode>(
    tooltip: context.tr('Appearance'),
    icon: Icon(
      Theme.of(context).brightness == Brightness.dark
          ? Icons.light_mode_outlined
          : Icons.dark_mode_outlined,
    ),
    onSelected: onTheme,
    itemBuilder: (context) => [
      for (final (value, label) in const [
        (ThemeMode.system, 'System'),
        (ThemeMode.light, 'Light'),
        (ThemeMode.dark, 'Dark'),
      ])
        CheckedPopupMenuItem(
          value: value,
          checked: mode == value,
          child: Text(context.tr(label)),
        ),
    ],
  );
}

class _Navigation extends StatelessWidget {
  const _Navigation({
    required this.section,
    required this.expanded,
    required this.onNavigate,
    required this.roomActive,
  });

  final WebSection section;
  final bool expanded;
  final ValueChanged<WebSection> onNavigate;
  final bool roomActive;

  @override
  Widget build(BuildContext context) {
    const revision = String.fromEnvironment('SHA_BUILD_REVISION');
    const channel = String.fromEnvironment('SHA_CHANNEL');
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Material(
      color: colors.surface,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(right: BorderSide(color: theme.dividerColor)),
        ),
        child: SafeArea(
          child: ListView(
            padding: EdgeInsets.symmetric(
              horizontal: expanded ? 14 : 9,
              vertical: 17,
            ),
            children: [
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => onNavigate(WebSection.home),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 5,
                    horizontal: 8,
                  ),
                  child: Row(
                    children: [
                      const _BrandMark(),
                      if (expanded) ...[
                        const SizedBox(width: 12),
                        Flexible(
                          child: Text(
                            'SGS',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              for (final item in WebFrame.primarySections)
                Padding(
                  padding: const EdgeInsets.only(bottom: 5),
                  child: expanded
                      ? ListTile(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          dense: true,
                          minTileHeight: 45,
                          leading: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              DecoratedBox(
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: section == item
                                      ? colors.primary
                                      : Colors.transparent,
                                ),
                                child: const SizedBox.square(dimension: 5),
                              ),
                              const SizedBox(width: 10),
                              Icon(item.icon, size: 20),
                            ],
                          ),
                          title: Text(
                            context.tr(item.label),
                            style: section == item
                                ? const TextStyle(fontWeight: FontWeight.w700)
                                : null,
                          ),
                          trailing: item == WebSection.room && roomActive
                              ? Icon(
                                  Icons.circle,
                                  size: 8,
                                  color: colors.primary,
                                  semanticLabel: context.tr('Active room'),
                                )
                              : null,
                          selected: section == item,
                          selectedColor: colors.primary,
                          onTap: () => onNavigate(item),
                        )
                      : IconButton(
                          tooltip: item == WebSection.room && roomActive
                              ? context.tr('Room (active)')
                              : context.tr(item.label),
                          isSelected: section == item,
                          style: IconButton.styleFrom(
                            shape: const CircleBorder(),
                            backgroundColor: section == item
                                ? colors.primary.withValues(alpha: .12)
                                : null,
                          ),
                          onPressed: () => onNavigate(item),
                          icon: Icon(item.icon),
                        ),
                ),
              if (revision.isNotEmpty && channel != 'production')
                IconButton(
                  tooltip: context.tr('Build information'),
                  icon: const Icon(Icons.info_outline),
                  onPressed: () => showAboutDialog(
                    context: context,
                    applicationName: 'SHA',
                    applicationVersion: '$channel · $revision',
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

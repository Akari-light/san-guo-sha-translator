import 'package:flutter/material.dart';
import 'web_language.dart';
import 'web_catalog.dart';

import '../../features/search/domain/reference_search_index.dart';

enum WebSection {
  home('Home', Icons.home_outlined),
  generals('Generals', Icons.person_outline),
  library('Library', Icons.style_outlined),
  codex('Codex', Icons.menu_book_outlined),
  room('Room', Icons.groups_outlined),
  search('Search', Icons.search);

  const WebSection(this.label, this.icon);
  final String label;
  final IconData icon;
}

class WebLocation {
  const WebLocation(
    this.section, {
    this.category,
    this.id,
    this.skillIndex,
    this.from,
    this.joinRoom = false,
  });

  final WebSection section;
  final SearchCategory? category;
  final String? id;
  final int? skillIndex;
  final Uri? from;
  final bool joinRoom;

  Uri get uri => Uri(
    pathSegments: [
      '',
      if (section != WebSection.home || id != null) section.name,
      if (category != null) category!.name,
      ?id,
    ],
    queryParameters: skillIndex == null && from == null && !joinRoom
        ? null
        : {
            if (skillIndex != null) 'skill': '$skillIndex',
            if (from != null) 'from': from.toString(),
            if (joinRoom) 'join': '1',
          },
  );

  static WebLocation parse(Uri uri) {
    final segments = uri.pathSegments.where((part) => part.isNotEmpty).toList();
    final section =
        WebSection.values.asNameMap()[segments.firstOrNull] ?? WebSection.home;
    final category = segments.length >= 3
        ? SearchCategory.values.asNameMap()[segments[1]]
        : null;
    final source = Uri.tryParse(uri.queryParameters['from'] ?? '');
    return WebLocation(
      section,
      from:
          section == WebSection.search &&
              source != null &&
              !source.hasScheme &&
              !source.hasAuthority &&
              source.path.startsWith('/') &&
              source.pathSegments.firstOrNull != 'search'
          ? source
          : null,
      joinRoom:
          section == WebSection.room && uri.queryParameters['join'] == '1',
      category: category,
      id: category == null ? null : segments[2],
      skillIndex: int.tryParse(uri.queryParameters['skill'] ?? ''),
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
    if (_location.uri == location.uri) return;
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
    this.searchAction,
    this.roomActive = false,
    this.filters,
  });

  final WebSection section;
  final ValueChanged<WebSection> onNavigate;
  final ThemeMode mode;
  final ValueChanged<ThemeMode> onTheme;
  final Widget child;
  final VoidCallback onLanguage;
  final VoidCallback? searchAction;
  final bool roomActive;
  final WebCatalogController? filters;

  static const primarySections = [
    WebSection.home,
    WebSection.generals,
    WebSection.library,
    WebSection.codex,
  ];
  static const sidebarWidth = 210.0;
  static const railWidth = 72.0;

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
                                    DecoratedBox(
                                      decoration: BoxDecoration(
                                        color: section == item
                                            ? colors.primaryContainer
                                            : Colors.transparent,
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 15,
                                          vertical: 4,
                                        ),
                                        child: Icon(item.icon, size: 21),
                                      ),
                                    ),
                                    Text(
                                      context.tr(item.label),
                                      style: Theme.of(
                                        context,
                                      ).textTheme.labelSmall,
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
                      filters: filters,
                    ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Material(
                    color: colors.surface,
                    child: SafeArea(
                      bottom: false,
                      child: SizedBox(
                        height: narrow ? 62 : 72,
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: narrow ? 10 : 24,
                          ),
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
                                    constraints: const BoxConstraints(
                                      maxWidth: 720,
                                    ),
                                    child: !narrow && section == WebSection.home
                                        ? const SizedBox.shrink()
                                        : WebSearchButton(
                                            narrow: narrow,
                                            onPressed:
                                                searchAction ??
                                                () => onNavigate(
                                                  WebSection.search,
                                                ),
                                          ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              if (narrow)
                                IconButton(
                                  tooltip: roomActive
                                      ? context.tr('Room (active)')
                                      : context.tr('Room'),
                                  isSelected: section == WebSection.room,
                                  onPressed: () => onNavigate(WebSection.room),
                                  icon: Badge(
                                    isLabelVisible: roomActive,
                                    child: const Icon(Icons.groups_outlined),
                                  ),
                                ),
                              WebLanguageToggle(onPressed: onLanguage),
                              WebAppearance(mode: mode, onTheme: onTheme),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const Divider(height: 1),
                  Expanded(child: child),
                ],
              ),
            ),
          ],
        ),
      );
    },
  );
}

class _BrandMark extends StatelessWidget {
  const _BrandMark();

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.primary,
      borderRadius: BorderRadius.circular(11),
    ),
    child: const SizedBox(
      width: 36,
      height: 36,
      child: Center(
        child: Text('殺', style: TextStyle(color: Colors.white, fontSize: 20)),
      ),
    ),
  );
}

class WebSearchButton extends StatelessWidget {
  const WebSearchButton({
    super.key,
    required this.onPressed,
    required this.narrow,
  });

  final VoidCallback onPressed;
  final bool narrow;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return FilledButton.tonal(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: theme.scaffoldBackgroundColor,
        foregroundColor: theme.colorScheme.onSurface,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        side: BorderSide(color: theme.dividerColor),
        minimumSize: const Size(0, 44),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      child: Row(
        children: [
          const Icon(Icons.search, size: 21),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              context.tr(
                narrow ? 'Search' : 'Search cards, generals, skills, and rules',
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (!narrow)
            DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(6),
                color: theme.colorScheme.surfaceContainerHighest,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                child: Text(
                  theme.platform == TargetPlatform.macOS ? '⌘ K' : 'Ctrl K',
                  style: theme.textTheme.labelSmall,
                ),
              ),
            ),
        ],
      ),
    );
  }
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
      context.chinese ? '中文' : 'EN',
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
      mode == ThemeMode.dark ? Icons.dark_mode_outlined : Icons.contrast,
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
    this.filters,
  });

  final WebSection section;
  final bool expanded;
  final ValueChanged<WebSection> onNavigate;
  final bool roomActive;
  final WebCatalogController? filters;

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
                        Text('SHA', style: theme.textTheme.titleLarge),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              for (final item in [...WebFrame.primarySections, WebSection.room])
                Padding(
                  padding: const EdgeInsets.only(bottom: 5),
                  child: expanded
                      ? ListTile(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          leading: Icon(item.icon, size: 21),
                          title: Text(context.tr(item.label)),
                          trailing: item == WebSection.room && roomActive
                              ? Icon(
                                  Icons.circle,
                                  size: 8,
                                  color: colors.primary,
                                  semanticLabel: context.tr('Active room'),
                                )
                              : null,
                          selected: section == item,
                          selectedColor: colors.onPrimaryContainer,
                          selectedTileColor: colors.primaryContainer,
                          onTap: () => onNavigate(item),
                        )
                      : IconButton(
                          tooltip: item == WebSection.room && roomActive
                              ? context.tr('Room (active)')
                              : context.tr(item.label),
                          isSelected: section == item,
                          style: IconButton.styleFrom(
                            backgroundColor: section == item
                                ? colors.primaryContainer
                                : null,
                          ),
                          onPressed: () => onNavigate(item),
                          icon: Icon(item.icon),
                        ),
                ),
              if (filters != null)
                ListenableBuilder(
                  listenable: filters!,
                  builder: (context, _) {
                    final state = filters!.state;
                    if (state == null || !state.mounted)
                      return const SizedBox.shrink();
                    if (expanded) return state.filters(context);
                    return IconButton(
                      tooltip: context.tr('Filters & sort'),
                      icon: const Icon(Icons.tune),
                      onPressed: () => showDialog<void>(
                        context: context,
                        builder: (dialogContext) => Dialog(
                          alignment: Alignment.centerLeft,
                          insetPadding: const EdgeInsets.only(
                            left: 72,
                            right: 16,
                            top: 24,
                            bottom: 24,
                          ),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 420),
                            child: SingleChildScrollView(
                              child: state.filters(
                                dialogContext,
                                closeButton: true,
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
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

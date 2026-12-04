import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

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
  const WebLocation(this.section, {this.category, this.id, this.skillIndex});

  final WebSection section;
  final SearchCategory? category;
  final String? id;
  final int? skillIndex;

  Uri get uri => Uri(
    pathSegments: [
      '',
      if (section != WebSection.home || id != null) section.name,
      if (category != null) category!.name,
      if (id != null) id!,
    ],
    queryParameters: skillIndex == null ? null : {'skill': '$skillIndex'},
  );

  static WebLocation parse(Uri uri) {
    final segments = uri.pathSegments.where((part) => part.isNotEmpty).toList();
    final section =
        WebSection.values.asNameMap()[segments.firstOrNull] ?? WebSection.home;
    final category = segments.length >= 3
        ? SearchCategory.values.asNameMap()[segments[1]]
        : null;
    return WebLocation(
      section,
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
    this.searchField,
    this.searchAction,
    this.roomActive = false,
  });

  final WebSection section;
  final ValueChanged<WebSection> onNavigate;
  final ThemeMode mode;
  final ValueChanged<ThemeMode> onTheme;
  final Widget child;
  final Widget? searchField;
  final VoidCallback? searchAction;
  final bool roomActive;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, size) {
      final narrow = size.maxWidth < 650;
      final expanded = size.maxWidth >= 1160;
      final navigation = _Navigation(
        section: section,
        expanded: expanded || narrow,
        roomActive: roomActive,
        onNavigate: onNavigate,
      );
      return CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.keyK, control: true):
              _search,
          const SingleActivator(LogicalKeyboardKey.keyK, meta: true): _search,
        },
        child: Focus(
          autofocus: true,
          child: Scaffold(
            drawer: narrow ? Drawer(child: navigation) : null,
            body: Row(
              children: [
                if (!narrow)
                  SizedBox(width: expanded ? 202 : 64, child: navigation),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Material(
                        color: Theme.of(context).colorScheme.surface,
                        child: SafeArea(
                          bottom: false,
                          child: SizedBox(
                            height: 65,
                            child: Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: narrow ? 8 : 20,
                              ),
                              child: Row(
                                children: [
                                  if (narrow)
                                    Builder(
                                      builder: (context) => IconButton(
                                        tooltip: 'Open navigation',
                                        onPressed: Scaffold.of(
                                          context,
                                        ).openDrawer,
                                        icon: const Icon(Icons.menu),
                                      ),
                                    )
                                  else ...[
                                    Text(
                                      section.label,
                                      style: Theme.of(
                                        context,
                                      ).textTheme.titleSmall,
                                    ),
                                    const SizedBox(width: 24),
                                  ],
                                  Expanded(
                                    child: Align(
                                      alignment: Alignment.centerLeft,
                                      child: ConstrainedBox(
                                        constraints: const BoxConstraints(
                                          maxWidth: 640,
                                        ),
                                        child:
                                            searchField ??
                                            _SearchButton(
                                              onPressed: _search,
                                              narrow: narrow,
                                            ),
                                      ),
                                    ),
                                  ),
                                  PopupMenuButton<ThemeMode>(
                                    tooltip: 'Appearance',
                                    icon: Icon(
                                      mode == ThemeMode.dark
                                          ? Icons.dark_mode_outlined
                                          : Icons.contrast,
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
                                          child: Text(label),
                                        ),
                                    ],
                                  ),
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
          ),
        ),
      );
    },
  );

  void _search() {
    if (searchAction != null) {
      searchAction!();
    } else {
      onNavigate(WebSection.search);
    }
  }
}

class _SearchButton extends StatelessWidget {
  const _SearchButton({required this.onPressed, required this.narrow});

  final VoidCallback onPressed;
  final bool narrow;

  @override
  Widget build(BuildContext context) => OutlinedButton(
    onPressed: onPressed,
    style: OutlinedButton.styleFrom(
      padding: const EdgeInsets.symmetric(horizontal: 13),
      minimumSize: const Size(0, 42),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    ),
    child: Row(
      children: [
        const Icon(Icons.search, size: 19),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            narrow ? 'Search' : 'Search cards, generals, skills, and rules',
          ),
        ),
        if (!narrow)
          Text(
            Theme.of(context).platform == TargetPlatform.macOS
                ? '⌘ K'
                : 'Ctrl K',
            style: Theme.of(context).textTheme.labelMedium,
          ),
      ],
    ),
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
    final narrow = MediaQuery.sizeOf(context).width < 650;
    return Theme(
      data: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorSchemeSeed: const Color(0xffb3c2ad),
      ),
      child: Material(
        color: const Color(0xff233229),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ListTile(
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: expanded ? 12 : 0,
                  ),
                  leading: const SizedBox(
                    width: 46,
                    child: Center(
                      child: Text('殺', style: TextStyle(fontSize: 26)),
                    ),
                  ),
                  title: expanded
                      ? const Text(
                          'SHA',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        )
                      : null,
                  subtitle: expanded ? const Text('San Guo Sha') : null,
                  onTap: () {
                    if (narrow) Navigator.of(context).pop();
                    onNavigate(WebSection.home);
                  },
                ),
                const SizedBox(height: 18),
                for (final item in WebSection.values.where(
                  (item) => item != WebSection.search,
                ))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: expanded
                        ? ListTile(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            leading: Icon(item.icon),
                            title: Text(item.label),
                            trailing: item == WebSection.room && roomActive
                                ? const Icon(
                                    Icons.circle,
                                    size: 8,
                                    semanticLabel: 'Active room',
                                  )
                                : null,
                            selected: section == item,
                            selectedTileColor: const Color(0xff3c5042),
                            onTap: () {
                              if (narrow) Navigator.of(context).pop();
                              onNavigate(item);
                            },
                          )
                        : IconButton(
                            tooltip: item == WebSection.room && roomActive
                                ? 'Room (active)'
                                : item.label,
                            isSelected: section == item,
                            style: IconButton.styleFrom(
                              backgroundColor: section == item
                                  ? const Color(0xff3c5042)
                                  : null,
                            ),
                            onPressed: () => onNavigate(item),
                            icon: Icon(item.icon),
                          ),
                  ),
                const Spacer(),
                if (revision.isNotEmpty && channel != 'production')
                  Builder(
                    builder: (context) => IconButton(
                      alignment: expanded
                          ? Alignment.centerLeft
                          : Alignment.center,
                      tooltip: 'Build information',
                      icon: const Icon(Icons.info_outline),
                      onPressed: () => showAboutDialog(
                        context: context,
                        applicationName: 'SHA',
                        applicationVersion: '$channel · $revision',
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

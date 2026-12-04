import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/services/pin_service.dart';
import '../../core/widgets/inline_suit_text.dart';
import '../../features/codex/data/models/codex_entry_dto.dart';
import '../../features/codex/data/repository/codex_loader.dart';
import '../../features/generals/data/models/general_card.dart';
import '../../features/generals/data/repository/general_loader.dart';
import '../../features/library/data/models/library_dto.dart';
import '../../features/library/data/repository/library_loader.dart';
import '../../features/search/domain/reference_search_index.dart';
import '../shared/codex_rule_block_widget.dart';
import 'web_navigation.dart';
import 'web_style.dart';

class WebReader extends StatefulWidget {
  const WebReader({
    super.key,
    required this.location,
    this.onBack,
    this.onSkill,
  });

  final WebLocation location;
  final VoidCallback? onBack;
  final ValueChanged<int>? onSkill;

  @override
  State<WebReader> createState() => _WebReaderState();
}

class _WebReaderState extends State<WebReader> {
  late Future<Object?> _entry = _load();
  final _scroll = ScrollController();
  bool _chinese = false;

  Future<Object?> _load() async {
    final id = widget.location.id!;
    return switch (widget.location.category) {
      SearchCategory.generals ||
      SearchCategory.skills => GeneralLoader().findById(id),
      SearchCategory.cards => LibraryLoader().findById(id),
      SearchCategory.rules =>
        (await CodexLoader.instance.getAll())
            .where((entry) => entry.id == id)
            .firstOrNull,
      null => null,
    };
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surface,
      child: FutureBuilder(
        future: _entry,
        builder: (context, snapshot) {
          final entry = snapshot.data;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                child: Row(
                  children: [
                    if (widget.onBack != null)
                      TextButton.icon(
                        onPressed: widget.onBack,
                        icon: const Icon(Icons.arrow_back, size: 18),
                        label: const Text('Back'),
                      ),
                    const Spacer(),
                    if (entry != null)
                      TextButton(
                        onPressed: () => setState(() => _chinese = !_chinese),
                        child: Text(_chinese ? 'English' : '中文'),
                      ),
                    if (entry is GeneralCard || entry is LibraryDTO)
                      _PinButton(
                        id: widget.location.id!,
                        type: entry is GeneralCard
                            ? PinType.general
                            : PinType.library,
                      ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: switch (snapshot.connectionState) {
                  ConnectionState.waiting => const Center(
                    child: CircularProgressIndicator(),
                  ),
                  _ when snapshot.hasError => Center(
                    child: TextButton(
                      onPressed: () => setState(() => _entry = _load()),
                      child: const Text('Could not load this reference. Retry'),
                    ),
                  ),
                  _ when entry == null => const Center(
                    child: Text('Reference unavailable.'),
                  ),
                  _ => Scrollbar(
                    controller: _scroll,
                    child: ListView(
                      controller: _scroll,
                      padding: const EdgeInsets.fromLTRB(22, 22, 22, 32),
                      children: [
                        Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 700),
                            child: SelectionArea(child: _content(entry)),
                          ),
                        ),
                      ],
                    ),
                  ),
                },
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _content(Object? entry) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: switch (entry) {
      GeneralCard general => _general(general),
      LibraryDTO card => _card(card),
      CodexEntryDTO rule => _rule(rule),
      _ => const [],
    },
  );

  String _text(String en, String cn) =>
      _chinese && cn.isNotEmpty || en.isEmpty ? cn : en;

  Widget _heading(String value) => Padding(
    padding: const EdgeInsets.only(top: 18, bottom: 8),
    child: Text(value, style: Theme.of(context).textTheme.titleLarge),
  );

  Widget _body(String value) => Padding(
    padding: const EdgeInsets.only(bottom: 9),
    child: InlineSuitText(
      text: value,
      style: Theme.of(context).textTheme.bodyLarge,
      isDark: Theme.of(context).brightness == Brightness.dark,
    ),
  );

  Widget _header(String en, String cn, String meta, {String? image}) {
    final text = Theme.of(context).textTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (image != null) ...[
          Builder(
            builder: (context) {
              final view = MediaQuery.sizeOf(context).width;
              final width = view < 550
                  ? 104.0
                  : view < 1300
                  ? 139.0
                  : 158.0;
              return SizedBox(
                width: width,
                height: width * 880 / 630,
                child: Tooltip(
                  message: 'View full artwork',
                  child: Material(
                    clipBehavior: Clip.antiAlias,
                    borderRadius: BorderRadius.circular(10),
                    child: InkWell(
                      onTap: () => showDialog<void>(
                        context: context,
                        builder: (context) =>
                            _ArtworkViewer(path: image, title: _text(en, cn)),
                      ),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          WebArtwork(image, alignment: Alignment.center),
                          Positioned(
                            right: 6,
                            bottom: 6,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: Colors.black87,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Padding(
                                padding: EdgeInsets.all(6),
                                child: Icon(
                                  Icons.open_in_full,
                                  size: 15,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
          const SizedBox(width: 14),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(meta, style: text.labelMedium),
              const SizedBox(height: 3),
              Text(_text(en, cn), style: text.headlineSmall),
              if (en.isNotEmpty && cn.isNotEmpty)
                Text(_chinese ? en : cn, style: text.titleMedium),
            ],
          ),
        ),
      ],
    );
  }

  List<Widget> _general(GeneralCard card) {
    final index = widget.location.skillIndex;
    final highlighted =
        index != null && index >= 0 && index < card.skills.length
        ? index
        : null;
    return [
      _header(
        card.nameEn,
        card.nameCn,
        [card.faction, card.expansion.labelEn, '${card.health} HP'].join(' · '),
        image: card.imagePath,
      ),
      if (card.skills.isNotEmpty) _heading(_chinese ? '技能' : 'Skills'),
      if (highlighted != null) _skill(card, highlighted, highlighted: true),
      for (final (index, _) in card.skills.indexed)
        if (index != highlighted) _skill(card, index),
      if (card.referenceTokens.isNotEmpty) ...[
        _heading(_chinese ? '标记' : 'Tokens'),
        for (final token in card.referenceTokens) ...[
          Text(
            _text(token['name_en'] ?? '', token['name_cn'] ?? ''),
            style: Theme.of(context).textTheme.titleSmall,
          ),
        ],
      ],
      ..._faq(card.faq),
    ];
  }

  Widget _skill(GeneralCard card, int index, {bool highlighted = false}) {
    final skill = card.skills[index];
    final theme = Theme.of(context);
    final kind = _chinese ? skill.skillType.labelCn : skill.skillType.labelEn;
    final details = [
      if (!_chinese && skill.nameCn.isNotEmpty) skill.nameCn,
      if (kind.isNotEmpty) kind,
    ].join(' · ');
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: EdgeInsets.all(highlighted ? 12 : 0),
      decoration: highlighted
          ? BoxDecoration(
              color: theme.colorScheme.surfaceContainerLow,
              border: Border(
                left: BorderSide(width: 3, color: theme.colorScheme.primary),
              ),
            )
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _text(skill.nameEn, skill.nameCn),
                  style: theme.textTheme.titleMedium,
                ),
              ),
              if (!highlighted && widget.onSkill != null)
                IconButton(
                  tooltip: 'Open ${_text(skill.nameEn, skill.nameCn)}',
                  onPressed: () => widget.onSkill!(index),
                  icon: const Icon(Icons.link, size: 18),
                  visualDensity: VisualDensity.compact,
                ),
            ],
          ),
          if (details.isNotEmpty)
            Text(details, style: theme.textTheme.labelMedium),
          const SizedBox(height: 5),
          _body(_text(skill.descriptionEn, skill.descriptionCn)),
        ],
      ),
    );
  }

  List<Widget> _card(LibraryDTO card) => [
    _header(
      card.nameEn,
      card.nameCn,
      [
        _text(card.categoryEn, card.categoryCn),
        if (card.range case final range?) 'Range $range',
      ].join(' · '),
      image: card.imagePath,
    ),
    _heading(_chinese ? '效果' : 'Effect'),
    for (final effect
        in _chinese && card.effectCn.isNotEmpty || card.effectEn.isEmpty
            ? card.effectCn
            : card.effectEn)
      _body(effect),
    ..._faq(card.faq),
  ];

  List<Widget> _faq(List<Map<String, String>> entries) => [
    if (entries.isNotEmpty) _heading(_chinese ? '常见问题' : 'FAQ'),
    for (final entry in entries) ...[
      Text(
        _text(entry['q_en'] ?? '', entry['q_cn'] ?? ''),
        style: Theme.of(context).textTheme.titleSmall,
      ),
      _body(_text(entry['a_en'] ?? '', entry['a_cn'] ?? '')),
    ],
  ];

  List<Widget> _rule(CodexEntryDTO entry) => [
    _header(
      entry.termEn.isEmpty ? entry.sectionTitleEn : entry.termEn,
      entry.termCn.isEmpty ? entry.sectionTitleCn : entry.termCn,
      entry.sectionNum,
    ),
    const SizedBox(height: 18),
    if (_text(entry.definitionEn, entry.definitionCn).isNotEmpty)
      _body(_text(entry.definitionEn, entry.definitionCn)),
    for (final block in entry.rules)
      CodexRuleBlockWidget(
        block: block,
        chapter: entry.chapter,
        showChinese: _chinese,
        isDark: Theme.of(context).brightness == Brightness.dark,
      ),
    for (final row in entry.roleDistribution) ...[
      _heading(_chinese ? '${row.players} 人' : '${row.players} players'),
      for (final option in row.options)
        _body(
          _chinese
              ? '主公 ${option.lord} · 忠臣 ${option.loyalist} · 反贼 ${option.rebel} · 内奸 ${option.spy}'
              : 'Lord ${option.lord} · Loyalist ${option.loyalist} · Rebel ${option.rebel} · Spy ${option.spy}',
        ),
    ],
    for (final role in entry.roles) ...[
      _heading(_text(role.roleEn, role.roleCn)),
      _body(_text(role.goalEn, role.goalCn)),
      if (role.hasTips) _body(_text(role.tipsEn, role.tipsCn)),
    ],
  ];
}

class _PinButton extends StatefulWidget {
  const _PinButton({required this.id, required this.type});
  final String id;
  final PinType type;

  @override
  State<_PinButton> createState() => _PinButtonState();
}

class _PinButtonState extends State<_PinButton> {
  bool? _pinned;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final pinned = await PinService.instance.isPinned(widget.id, widget.type);
      if (mounted) setState(() => _pinned = pinned);
    } catch (_) {
      if (mounted) _showError();
    }
  }

  void _showError() => ScaffoldMessenger.of(
    context,
  ).showSnackBar(const SnackBar(content: Text('Could not update the pin.')));

  Future<void> _toggle() async {
    setState(() => _saving = true);
    try {
      final pinned = await PinService.instance.toggle(widget.id, widget.type);
      if (mounted) setState(() => _pinned = pinned);
    } catch (_) {
      if (mounted) _showError();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: _pinned == true ? 'Unpin' : 'Pin to Home',
    onPressed: _saving || _pinned == null ? null : _toggle,
    icon: Icon(_pinned == true ? Icons.push_pin : Icons.push_pin_outlined),
  );
}

class _ArtworkViewer extends StatefulWidget {
  const _ArtworkViewer({required this.path, required this.title});
  final String path;
  final String title;

  @override
  State<_ArtworkViewer> createState() => _ArtworkViewerState();
}

class _ArtworkViewerState extends State<_ArtworkViewer> {
  final _transform = TransformationController();

  @override
  void dispose() {
    _transform.dispose();
    super.dispose();
  }

  void _zoom(double factor, Size viewport) {
    final current = _transform.value;
    final scale = current.getMaxScaleOnAxis();
    final target = (scale * factor).clamp(1.0, 4.0);
    final center = viewport.center(Offset.zero);
    final imagePoint = _transform.toScene(center);
    _transform.value = target == 1 ? Matrix4.identity() : Matrix4.identity()
      ..setEntry(0, 0, target)
      ..setEntry(1, 1, target)
      ..setEntry(0, 3, center.dx - target * imagePoint.dx)
      ..setEntry(1, 3, center.dy - target * imagePoint.dy);
  }

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
    bindings: {
      const SingleActivator(LogicalKeyboardKey.escape): () =>
          Navigator.of(context).pop(),
    },
    child: Dialog(
      insetPadding: const EdgeInsets.all(12),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        width: 810,
        height: 860,
        child: LayoutBuilder(
          builder: (context, constraints) {
            const toolbar = 56.0;
            final viewport = Size(
              constraints.maxWidth,
              (constraints.maxHeight - toolbar).clamp(0, double.infinity),
            );
            return Column(
              children: [
                SizedBox(
                  height: toolbar,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 16, right: 6),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            widget.title,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        IconButton(
                          onPressed: () => _zoom(.8, viewport),
                          tooltip: 'Zoom out',
                          icon: const Icon(Icons.zoom_out),
                        ),
                        IconButton(
                          onPressed: () =>
                              _transform.value = Matrix4.identity(),
                          tooltip: 'Reset zoom',
                          icon: const Icon(Icons.fit_screen),
                        ),
                        IconButton(
                          onPressed: () => _zoom(1.25, viewport),
                          tooltip: 'Zoom in',
                          icon: const Icon(Icons.zoom_in),
                        ),
                        IconButton(
                          autofocus: true,
                          onPressed: () => Navigator.of(context).pop(),
                          tooltip: 'Close artwork',
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: ColoredBox(
                    color: Colors.black87,
                    child: InteractiveViewer(
                      maxScale: 4,
                      trackpadScrollCausesScale: true,
                      transformationController: _transform,
                      child: SizedBox.expand(
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: WebArtwork(
                            widget.path,
                            alignment: Alignment.center,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    ),
  );
}

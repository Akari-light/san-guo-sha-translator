import 'package:flutter/material.dart';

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
    this.generalAction,
  });

  final WebLocation location;
  final VoidCallback? onBack;
  final Widget Function(GeneralCard)? generalAction;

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
          SizedBox(width: 76, height: 98, child: WebArtwork(image)),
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
      if (widget.generalAction case final action?) action(card),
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
          _body(
            _text(token['description_en'] ?? '', token['description_cn'] ?? ''),
          ),
        ],
      ],
      ..._faq(card.faq),
    ];
  }

  Widget _skill(GeneralCard card, int index, {bool highlighted = false}) {
    final skill = card.skills[index];
    final theme = Theme.of(context);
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
          Text(
            _text(skill.nameEn, skill.nameCn),
            style: theme.textTheme.titleMedium,
          ),
          Text(
            [
              if (!_chinese && skill.nameCn.isNotEmpty) skill.nameCn,
              _chinese ? skill.skillType.labelCn : skill.skillType.labelEn,
            ].join(' · '),
            style: theme.textTheme.labelMedium,
          ),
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

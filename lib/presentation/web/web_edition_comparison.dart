import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/models/expansion.dart';
import '../../core/models/skill_dto.dart';
import '../../core/widgets/inline_suit_text.dart';
import '../../features/generals/data/models/general_card.dart';
import 'web_health_pips.dart';
import 'web_language.dart';
import 'web_style.dart';

typedef _SkillPair = ({SkillDTO? left, SkillDTO? right});

class WebEditionComparison extends StatefulWidget {
  const WebEditionComparison({
    super.key,
    required this.card,
    required this.editions,
    required this.bilingual,
  });

  final GeneralCard card;
  final List<GeneralCard> editions;
  final bool bilingual;

  @override
  State<WebEditionComparison> createState() => _WebEditionComparisonState();
}

class _WebEditionComparisonState extends State<WebEditionComparison> {
  final _scroll = ScrollController();
  late GeneralCard _left = widget.card;
  late GeneralCard _right = _defaultEdition();
  late List<_SkillPair> _pairs = _pairSkills(_left.skills, _right.skills);

  GeneralCard _defaultEdition() {
    final others = widget.editions.where((card) => card.id != widget.card.id);
    return others.where((card) => card.expansion == Expansion.standard).firstOrNull ??
        others.where((card) => card.expansion == widget.card.expansion).firstOrNull ??
        others.first;
  }

  void _select(GeneralCard card, bool left) {
    setState(() {
      if (left) {
        _left = card;
      } else {
        _right = card;
      }
      _pairs = _pairSkills(_left.skills, _right.skills);
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final changed = _pairs.where((pair) => !_identical(pair)).toList();
    final shared = _pairs.where(_identical).toList();
    final stats = _statRows();
    return Dialog.fullscreen(
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.escape): () => Navigator.of(context).pop(),
        },
        child: Scaffold(
          appBar: AppBar(
            leading: IconButton(
              autofocus: true,
              tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.close),
            ),
            title: Text(context.chinese ? '对比版本' : 'Compare editions'),
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1080),
              child: LayoutBuilder(
                builder: (context, size) {
                  final wide = size.maxWidth >= 720;
                  final gutter = wide ? 24.0 : 14.0;
                  return Column(
                    children: [
                      Padding(
                        padding: EdgeInsets.fromLTRB(gutter, 6, gutter, 10),
                        child: _columns(_editionHeader(true), _editionHeader(false)),
                      ),
                      Expanded(
                        child: SelectionArea(
                          child: Scrollbar(
                            controller: _scroll,
                            child: ListView(
                              controller: _scroll,
                              padding: EdgeInsets.fromLTRB(gutter, 4, gutter, 26),
                              children: [
                                if (stats.isNotEmpty) ...[
                                  _section(context.chinese ? '数值差异' : 'Stat differences'),
                                  ...stats,
                                  const SizedBox(height: 14),
                                ],
                                if (changed.isNotEmpty)
                                  _section(context.chinese ? '技能差异' : 'Skill differences'),
                                for (final pair in changed) _skillRow(pair, wide),
                                if (stats.isEmpty && changed.isEmpty)
                                  Text(context.chinese
                                      ? '这两个版本的技能与数值相同。'
                                      : 'These editions have identical skills and stats.'),
                                if (shared.isNotEmpty)
                                  ExpansionTile(
                                    title: Text(
                                      context.chinese ? '共有技能 (${shared.length})' : 'Shared skills (${shared.length})',
                                      style: theme.textTheme.titleMedium,
                                    ),
                                    children: [
                                      for (final pair in shared)
                                        _surface(
                                          theme.colorScheme.surface,
                                          _skillBody(pair.left!, null, WebTint.amber, shared: true),
                                        ),
                                    ],
                                  ),
                              ],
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
        ),
      ),
    );
  }

  Widget _columns(Widget left, Widget right) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [Expanded(child: left), const SizedBox(width: 10), Expanded(child: right)],
  );

  Widget _section(String title) => Padding(
    padding: const EdgeInsets.only(bottom: 9),
    child: Semantics(
      header: true,
      child: Text(title, style: Theme.of(context).textTheme.titleLarge),
    ),
  );

  Widget _surface(Color color, Widget child) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(bottom: 8),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(18)),
    child: child,
  );

  Widget _editionHeader(bool left) {
    final edition = left ? _left : _right;
    final other = left ? _right : _left;
    final tint = left ? WebTint.lavender : WebTint.peach;
    final theme = Theme.of(context);
    String title(GeneralCard card) => context.name(card.nameEn, card.nameCn);
    String expansion(GeneralCard card) =>
        context.name(card.expansion.labelEn, card.expansion.labelCn);
    return _surface(
      tint.surface(context),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: SizedBox(width: 36, height: 49, child: WebArtwork(edition.imagePath)),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title(edition), style: theme.textTheme.titleSmall),
                    Text(expansion(edition), style: theme.textTheme.labelMedium),
                    Text(edition.id, style: theme.textTheme.labelSmall),
                  ],
                ),
              ),
            ],
          ),
          PopupMenuButton<GeneralCard>(
            initialValue: edition,
            tooltip: context.chinese ? '更换版本' : 'Change edition',
            onSelected: (card) => _select(card, left),
            itemBuilder: (_) => [
              for (final card in widget.editions)
                if (card.id != other.id)
                  PopupMenuItem(
                    value: card,
                    child: Text('${expansion(card)} · ${title(card)} · ${card.id}'),
                  ),
            ],
            child: Padding(
              padding: const EdgeInsets.only(top: 9, bottom: 4),
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    context.chinese ? '更换版本' : 'Change edition',
                    style: theme.textTheme.labelLarge?.copyWith(color: tint.ink(context)),
                  ),
                  Icon(Icons.expand_more, size: 17, color: tint.ink(context)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _statRows() {
    final theme = Theme.of(context);
    String gender(GeneralCard card) => switch (card.gender) {
      'Male' => context.chinese ? '男' : 'Male',
      'Female' => context.chinese ? '女' : 'Female',
      _ => card.gender.isEmpty ? '—' : card.gender,
    };
    String faction(GeneralCard card) => context.name(card.faction, card.factionCn);
    return [
      if (_left.health != _right.health)
        _surface(
          theme.colorScheme.surface,
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.chinese ? '体力' : 'Health',
                style: theme.textTheme.labelLarge,
              ),
              const SizedBox(height: 5),
              _columns(
                _left.health > 0 ? WebHealthPips(_left.health) : const Text('—'),
                _right.health > 0 ? WebHealthPips(_right.health) : const Text('—'),
              ),
            ],
          ),
        ),
      for (final (label, left, right) in [
        (context.chinese ? '战力' : 'Power', '${_left.powerIndex}/5', '${_right.powerIndex}/5'),
        (context.chinese ? '势力' : 'Faction', faction(_left), faction(_right)),
        (context.chinese ? '性别' : 'Gender', gender(_left), gender(_right)),
      ])
        if (left != right)
          _surface(
            theme.colorScheme.surface,
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: theme.textTheme.labelLarge),
                const SizedBox(height: 5),
                _columns(
                  Text(left, style: TextStyle(color: WebTint.lavender.ink(context))),
                  Text(right, style: TextStyle(color: WebTint.peach.ink(context))),
                ),
              ],
            ),
          ),
    ];
  }

  Widget _skillRow(_SkillPair pair, bool wide) {
    final skill = pair.left ?? pair.right!;
    final left = _skillSide(_left, pair.left, pair.right, WebTint.lavender);
    final right = _skillSide(_right, pair.right, pair.left, WebTint.peach);
    return _surface(
      Theme.of(context).colorScheme.surfaceContainer,
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              context.name(skill.nameEn, skill.nameCn),
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          const SizedBox(height: 9),
          if (wide) _columns(left, right) else ...[left, right],
        ],
      ),
    );
  }

  Widget _skillSide(GeneralCard card, SkillDTO? skill, SkillDTO? other, WebTint tint) =>
      _surface(
        tint.surface(context),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(card.id, style: Theme.of(context).textTheme.labelMedium?.copyWith(color: tint.ink(context))),
            const SizedBox(height: 5),
            if (skill == null)
              Text(context.chinese ? '此版本无该技能' : 'Absent in this edition')
            else ...[
              if (other == null)
                Text(context.chinese ? '此版本独有' : 'Exclusive to this edition'),
              _skillBody(skill, other, tint),
            ],
          ],
        ),
      );

  Widget _skillBody(
    SkillDTO skill,
    SkillDTO? other,
    WebTint tint, {
    bool shared = false,
  }) {
    final theme = Theme.of(context);
    final chinese = context.chinese;
    final primary = chinese ? skill.descriptionCn : skill.descriptionEn;
    final alternate = chinese ? skill.descriptionEn : skill.descriptionCn;
    final otherPrimary = chinese ? other?.descriptionCn : other?.descriptionEn;
    final otherAlternate = chinese ? other?.descriptionEn : other?.descriptionCn;
    final showAlternate = alternate.isNotEmpty &&
        (widget.bilingual || primary.isEmpty ||
            (primary == otherPrimary && alternate != otherAlternate));
    final style = theme.textTheme.bodyMedium!.copyWith(height: 1.55);
    final highlight = style.copyWith(
      fontWeight: FontWeight.w700,
      backgroundColor: tint.ink(context).withValues(alpha: .17),
    );
    Widget diff(String text, String? against) => Text.rich(
      TextSpan(children: [
        for (final part in _changedPhrases(text, against))
          ...buildInlineSuitSpans(
            text: part.text,
            style: part.changed ? highlight : style,
            isDark: theme.brightness == Brightness.dark,
          ),
      ]),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (shared ||
            (other != null && (skill.nameEn != other.nameEn || skill.nameCn != other.nameCn)))
          Text(context.name(skill.nameEn, skill.nameCn), style: theme.textTheme.titleSmall),
        if (other != null &&
            (chinese ? skill.nameEn != other.nameEn : skill.nameCn != other.nameCn))
          Text(chinese ? skill.nameEn : skill.nameCn, style: theme.textTheme.labelMedium),
        if (skill.skillType != SkillType.active ||
            (other != null && other.skillType != skill.skillType))
          Text(
            skill.skillType == SkillType.active
                ? (chinese ? '主动技' : 'Active')
                : context.name(skill.skillType.labelEn, skill.skillType.labelCn),
            style: theme.textTheme.labelMedium?.copyWith(color: tint.ink(context)),
          ),
        const SizedBox(height: 5),
        if (primary.isNotEmpty) diff(primary, otherPrimary),
        if (showAlternate) ...[
          if (primary.isNotEmpty) const SizedBox(height: 8),
          diff(alternate, otherAlternate),
        ],
      ],
    );
  }
}

List<_SkillPair> _pairSkills(List<SkillDTO> left, List<SkillDTO> right) {
  final matches = <int, int>{};
  bool sameName(String a, String b) =>
      a.trim().isNotEmpty && a.trim().toLowerCase() == b.trim().toLowerCase();

  void match(bool Function(SkillDTO, SkillDTO) same) {
    final available = right.indexed.where((item) => !matches.containsValue(item.$1)).toList();
    final source = left.indexed.where((item) => !matches.containsKey(item.$1)).toList();
    for (final (i, skill) in source) {
      final candidates = available.where((item) => same(skill, item.$2)).toList();
      if (candidates.length != 1) continue;
      final (j, candidate) = candidates.single;
      if (source.where((item) => same(item.$2, candidate)).length == 1) matches[i] = j;
    }
  }

  match((a, b) => a.id.isNotEmpty && a.id != 'inline' && a.id == b.id);
  match((a, b) => sameName(a.nameCn, b.nameCn) || sameName(a.nameEn, b.nameEn));
  return [
    for (final (i, skill) in left.indexed)
      (left: skill, right: switch (matches[i]) { final j? => right[j], null => null }),
    for (final (j, skill) in right.indexed)
      if (!matches.containsValue(j)) (left: null, right: skill),
  ];
}

bool _identical(_SkillPair pair) {
  final a = pair.left;
  final b = pair.right;
  return a != null && b != null &&
      a.nameEn == b.nameEn && a.nameCn == b.nameCn &&
      a.skillType == b.skillType &&
      a.descriptionEn == b.descriptionEn && a.descriptionCn == b.descriptionCn;
}

final _comparisonToken = RegExp(
  r'[A-Za-z0-9]+(?:[’\x27-][A-Za-z0-9]+)*|\s+|[^\s]',
  unicode: true,
);

/// Align words and Chinese characters while keeping the complete source text.
List<({String text, bool changed})> _changedPhrases(String text, String? against) {
  if (against == null || text == against) return [(text: text, changed: false)];
  List<String> tokens(String value) =>
      _comparisonToken.allMatches(value).map((match) => match.group(0)!).toList();
  final a = tokens(text);
  final b = tokens(against);
  final width = b.length + 1;
  final size = (a.length + 1) * width;
  if (size > 250000) return [(text: text, changed: true)];
  final longest = Uint16List(size);
  bool same(int i, int j) => a[i] == b[j] && a[i].trim().isNotEmpty;
  for (var i = a.length - 1; i >= 0; i--) {
    for (var j = b.length - 1; j >= 0; j--) {
      final offset = i * width + j;
      final skipA = longest[offset + width];
      final skipB = longest[offset + 1];
      longest[offset] = same(i, j)
          ? longest[offset + width + 1] + 1
          : (skipA > skipB ? skipA : skipB);
    }
  }
  final changed = List<bool>.filled(a.length, true);
  var i = 0;
  var j = 0;
  while (i < a.length && j < b.length) {
    final offset = i * width + j;
    if (same(i, j)) {
      changed[i++] = false;
      j++;
    } else if (longest[offset + width] >= longest[offset + 1]) {
      i++;
    } else {
      j++;
    }
  }
  final phrases = <({String text, bool changed})>[];
  final phrase = StringBuffer();
  var inChange = false;
  for (var index = 0; index < a.length; index++) {
    final next = a[index].trim().isEmpty
        ? inChange && index + 1 < a.length && changed[index + 1]
        : changed[index];
    if (inChange != next && phrase.isNotEmpty) {
      phrases.add((text: phrase.toString(), changed: inChange));
      phrase.clear();
    }
    inChange = next;
    phrase.write(a[index]);
  }
  if (phrase.isNotEmpty) phrases.add((text: phrase.toString(), changed: inChange));
  return phrases;
}

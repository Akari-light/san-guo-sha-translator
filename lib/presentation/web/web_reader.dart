import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/services/pin_service.dart';
import '../../core/models/skill_dto.dart';
import '../../core/theme/app_theme.dart';
import '../../features/codex/data/models/codex_entry_dto.dart';
import '../../features/codex/data/repository/codex_loader.dart';
import '../../features/generals/data/models/general_card.dart';
import '../../features/generals/data/repository/general_loader.dart';
import '../../features/library/data/models/library_dto.dart';
import '../../features/library/data/repository/library_loader.dart';
import '../../features/search/domain/reference_search_index.dart';
import '../../features/reference/domain/card_game_terms.dart';
import '../../features/reference/services/resolver_service.dart';
import '../shared/reference_text.dart';
import '../shared/codex_rule_block_widget.dart';
import 'web_language.dart';
import 'web_pin_button.dart';
import 'web_game_terms.dart';
import 'web_navigation.dart';
import 'web_style.dart';

class WebReader extends StatefulWidget {
  const WebReader({
    super.key,
    required this.location,
    this.onBack,
    this.onSkill,
    this.onEdition,
    this.onRuleIndex,
    this.onCard,
  });

  final WebLocation location;
  final VoidCallback? onBack;
  final ValueChanged<int>? onSkill;
  final ValueChanged<String>? onEdition;
  final void Function(CodexEntryDTO, bool)? onRuleIndex;
  final ValueChanged<String>? onCard;

  @override
  State<WebReader> createState() => _WebReaderState();
}

class _WebReaderState extends State<WebReader> {
  late Future<Object?> _entry = _load();
  final _scroll = ScrollController();
  final _skillKeys = <int, GlobalKey>{};
  final _rulingKeys = <int, GlobalKey>{};
  final _effectsKey = GlobalKey();
  var _gameTerms = <CardGameTerm>[];
  final _rulingControllers = <int, ExpansibleController>{};
  int? _lastTarget;
  bool _jumped = false;
  bool _bilingual = false;
  bool _showTerms = false;
  bool _showEditions = false;
  List<GeneralCard> _editions = const [];
  bool get _chinese => context.chinese;

  Color get _ochre => Theme.of(context).brightness == Brightness.dark
      ? const Color(0xFFD4B895)
      : const Color(0xFF70501C);

  Future<Object?> _load() async {
    final id = widget.location.id!;
    if (widget.location.category == SearchCategory.generals) {
      final loader = GeneralLoader();
      final card = await loader.findById(id);
      if (card != null) {
        _editions = await loader.getVariants(card.standardId);
        _gameTerms = cardGameTerms(card.id, [
          for (final (index, skill) in card.skills.indexed)
            (
              label: (skill.nameEn, skill.nameCn),
              en: switch (skill.skillType) {
                SkillType.locked => 'Locked Skill. ${skill.descriptionEn}',
                SkillType.lord => 'Lord Skill. ${skill.descriptionEn}',
                _ => skill.descriptionEn,
              },
              cn: '${skill.skillType.labelCn} ${skill.descriptionCn}',
              anchor: 'skill:$index',
            ),
          ..._rulingSources(card.faq),
        ]);
      }
      return card;
    }
    if (widget.location.category == SearchCategory.cards) {
      final card = await LibraryLoader().findById(id);
      if (card != null) {
        _gameTerms = cardGameTerms(id, [
          (
            label: ('Card effect', '效果'),
            en: card.effectEn.join('\n'),
            cn: card.effectCn.join('\n'),
            anchor: 'effect',
          ),
          ..._rulingSources(card.faq),
        ]);
      }
      return card;
    }
    return switch (widget.location.category) {
      SearchCategory.generals || SearchCategory.skills || SearchCategory.cards => null,
      SearchCategory.rules =>
        (await CodexLoader.instance.getAll())
            .where((entry) => entry.id == id)
            .firstOrNull,
      null => null,
    };
  }

  Iterable<GameTermSource> _rulingSources(List<Map<String, String>> entries) =>
      entries.indexed.map((item) {
        final (index, ruling) = item;
        return (
          label: (ruling['q_en'] ?? '', ruling['q_cn'] ?? ''),
          en: ruling['a_en'] ?? '',
          cn: ruling['a_cn'] ?? '',
          anchor: 'ruling:$index',
        );
      });

  void _openTermSource(String anchor) {
    final parts = anchor.split(':');
    final index = parts.length == 2 ? int.tryParse(parts[1]) : null;
    if (parts.first == 'skill' && index != null && widget.onSkill != null &&
        widget.location.skillIndex != index) {
      widget.onSkill!(index);
      return;
    }
    final key = switch (parts.first) {
      'skill' => _skillKeys[index],
      'ruling' => _rulingKeys[index],
      _ => _effectsKey,
    };
    if (parts.first == 'ruling' && index != null) {
      _rulingControllers[index]?.expand();
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final destination = key?.currentContext;
      if (mounted && destination != null) {
        Scrollable.ensureVisible(destination, alignment: .05);
      }
    });
  }

  @override
  void dispose() {
    for (final controller in _rulingControllers.values) {
      controller.dispose();
    }
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.scaffoldBackgroundColor,
      child: FutureBuilder(
        future: _entry,
        builder: (context, snapshot) {
          final entry = snapshot.data;
          if (entry is GeneralCard) _revealSkill(entry);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.onBack != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 3, 12, 0),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton.icon(
                      onPressed: widget.onBack,
                      icon: const Icon(Icons.arrow_back, size: 17),
                      label: const WebLabel('Back'),
                    ),
                  ),
                ),
              Expanded(
                child: switch (snapshot.connectionState) {
                  ConnectionState.waiting => const Center(
                    child: CircularProgressIndicator(),
                  ),
                  _ when snapshot.hasError => Center(
                    child: TextButton(
                      onPressed: () => setState(() => _entry = _load()),
                      child: const WebLabel(
                        'Could not load this reference. Retry',
                      ),
                    ),
                  ),
                  _ when entry == null => const Center(
                    child: WebLabel('Reference unavailable.'),
                  ),
                  _ => _readEntry(entry),
                },
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _readEntry(Object entry) => LayoutBuilder(
    builder: (context, size) {
      final roomOrCodex =
          widget.location.section == WebSection.room ||
          widget.location.section == WebSection.codex;
      final gutter = size.maxWidth < 650 ? 15.0 : 24.0;
      final artwork = switch (entry) {
        GeneralCard card => (
          card.imagePath,
          _text(card.nameEn, card.nameCn),
        ),
        LibraryDTO card => (
          card.imagePath,
          _text(card.nameEn, card.nameCn),
        ),
        _ => null,
      };
      final keepPortraitVisible =
          artwork != null && size.maxWidth >= 765 && size.maxHeight >= 320;
      final portraitWidth = (size.maxWidth * .25).clamp(178.0, 268.0);
      final artworkWidth = (size.maxHeight - 86) * 630 / 880;
      return Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: roomOrCodex ? 980 : 1220),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: gutter),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (keepPortraitVisible) ...[
                  SizedBox(
                    width: portraitWidth > artworkWidth
                        ? artworkWidth
                        : portraitWidth,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 13),
                      child: _portrait(artwork.$1, artwork.$2),
                    ),
                  ),
                  const SizedBox(width: 24),
                ],
                Expanded(
                  child: Scrollbar(
                    controller: _scroll,
                    child: ListView(
                      controller: _scroll,
                      padding: const EdgeInsets.fromLTRB(0, 13, 10, 24),
                      children: [
                        SelectionArea(
                          child: _content(
                            entry,
                            pinnedPortrait: keepPortraitVisible,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );

  Widget _content(Object entry, {required bool pinnedPortrait}) =>
      switch (entry) {
        GeneralCard general => _general(
          general,
          pinnedPortrait: pinnedPortrait,
        ),
        LibraryDTO card => _card(card, pinnedPortrait: pinnedPortrait),
        CodexEntryDTO rule => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: _rule(rule),
        ),
        _ => const SizedBox.shrink(),
      };

  String _text(String en, String cn) =>
      _chinese && cn.isNotEmpty || en.isEmpty ? cn : en;

  void _revealSkill(GeneralCard card) {
    final target = widget.location.skillIndex;
    if (target == _lastTarget && _jumped) return;
    _lastTarget = target;
    _jumped = true;
    if (target == null || target < 0 || target >= card.skills.length) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final destination = _skillKeys[target]?.currentContext;
      if (mounted &&
          destination != null &&
          target == widget.location.skillIndex) {
        Scrollable.ensureVisible(
          destination,
          alignment: .02,
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 180),
        );
      }
    });
  }

  Widget _heading(String value) => Builder(
    builder: (context) {
      final theme = Theme.of(context);
      return Padding(
        padding: const EdgeInsets.only(top: 25, bottom: 13),
        child: Semantics(
          header: true,
          label: value,
          excludeSemantics: true,
          child: Text(value, style: theme.textTheme.titleLarge),
        ),
      );
    },
  );

  Widget _body(
    String value, {
    GeneralCard? general,
    bool references = false,
    bool? chineseText,
    bool emphasis = false,
  }) => Builder(
    builder: (context) {
      final theme = Theme.of(context);
      final style = theme.textTheme.bodyLarge?.copyWith(
        height: 1.58,
        fontWeight: emphasis ? FontWeight.w700 : FontWeight.w400,
        color: emphasis ? _ochre : null,
        letterSpacing: 0,
      );
      return Padding(
        padding: const EdgeInsets.only(bottom: 9),
        child: ReferenceText(
          text: value,
          style: style,
          isDark: theme.brightness == Brightness.dark,
          isChineseText: chineseText ?? _chinese,
          linkBuilder: !references && general == null
              ? null
              : (text, chinese) => Builder(
                  builder: (anchor) {
                    void open() =>
                        _openReference(anchor, text, chinese, general);
                    return Semantics(
                      button: true,
                      label: text,
                      onTap: open,
                      excludeSemantics: true,
                      child: InkWell(
                        onTap: open,
                        child: Text(
                          text,
                          style: style?.copyWith(
                            color: theme.colorScheme.primary,
                            decoration: TextDecoration.underline,
                            decorationStyle: TextDecorationStyle.dotted,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      );
    },
  );

  static final _timing = RegExp(
    r'(?:(?:Once|Twice) per (?:Preparation|Judgment|Draw|Play|Discard|End) Phase(?:[:,])?|'
    r'(?:At the (?:start|end) of|During|Before|After|When) [^,.，。:：\n]{2,105}[,.:]|'
    r'(?:Preparation|Judgment|Draw|Play|Discard|End) Phase[:.]|'
    r'[^，。；：\n]{0,16}(?:阶段限[一二两兩三四\d]+次|階段限[一二两兩三四\d]+次|'
    r'阶段开始时|階段開始時|阶段结束时|階段結束時|游戏开始时|遊戲開始時)[，。：]?|'
    r'(?:出牌阶段|出牌階段)[，。：])',
    caseSensitive: false,
  );
  static final _skillPrefix = RegExp(
    r'^(?:(?:[A-Za-z -]+ Skill)(?:, [A-Za-z -]+ Skill)*[:：]|'
    r'(?:锁定技|鎖定技|限定技|觉醒技|覺醒技|主公技|转换技|轉換技)[，、：])\s*',
  );
  static final _options = RegExp(
    r'(?<=[：:；;\n])\s*(?=\d+[.、]\s*(?!\d))',
  );

  Widget _playableText(
    String text, {
    GeneralCard? general,
    bool? chineseText,
    bool secondary = false,
  }) {
    Widget line(String value, {bool emphasis = false}) => _body(
      value,
      general: general,
      references: true,
      chineseText: chineseText,
      emphasis: emphasis,
    );

    final start = _skillPrefix.matchAsPrefix(text)?.end ?? 0;
    final timing = _timing.matchAsPrefix(text, start);
    final timingEnd = timing?.end ?? 0;
    final paragraphs = text.substring(timingEnd).split(_options);
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (timing != null) line(text.substring(0, timingEnd), emphasis: true),
        for (final (index, paragraph) in paragraphs.indexed)
          if (paragraph.trim().isNotEmpty)
            Padding(
              padding: EdgeInsetsDirectional.only(start: index == 0 ? 0 : 14),
              child: line(paragraph.trim()),
            ),
      ],
    );
    return secondary
        ? DecoratedBox(
            decoration: BoxDecoration(
              border: BorderDirectional(
                start: BorderSide(color: Theme.of(context).dividerColor, width: 2),
              ),
            ),
            child: Padding(
              padding: const EdgeInsetsDirectional.only(start: 12, top: 3),
              child: content,
            ),
          )
        : content;
  }

  Future<void> _openReference(
    BuildContext anchor,
    String text,
    bool chinese,
    GeneralCard? general,
  ) async {
    final bare = text.substring(1, text.length - 1);
    if (text.startsWith('〖') && general != null) {
      final index = general.skills.indexWhere(
        (skill) =>
            (chinese ? skill.nameCn : skill.nameEn).toLowerCase() ==
            bare.toLowerCase(),
      );
      if (index >= 0) {
        widget.onSkill?.call(index);
        return;
      }
    }
    final originalLocation = widget.location.uri;
    final resolved = await ResolverService().resolve(
      text,
      isChinese: chinese,
      skillContext: general?.skills ?? const [],
    );
    if (!mounted ||
        !anchor.mounted ||
        widget.location.uri != originalLocation) {
      return;
    }
    final ref = resolved.where((ref) => ref.id != null).firstOrNull;
    final source = text.startsWith('「')
        ? general?.skills
              .where(
                (skill) => (chinese ? skill.descriptionCn : skill.descriptionEn)
                    .contains(text),
              )
              .firstOrNull
        : null;
    final menuTheme = Theme.of(anchor);
    final navigator = Navigator.of(anchor);
    final overlay = navigator.overlay!.context.findRenderObject()! as RenderBox;
    final target = anchor.findRenderObject()! as RenderBox;
    final origin = target.localToGlobal(Offset.zero, ancestor: overlay);
    final position = RelativeRect.fromSize(
      Rect.fromLTWH(
        origin.dx,
        origin.dy + target.size.height,
        target.size.width,
        0,
      ),
      overlay.size,
    );
    final name = ref == null ? bare : _text(ref.nameEn, ref.nameCn);
    final image = ref?.imagePath;
    final id = await showMenu<String>(
      context: anchor,
      position: position,
      constraints: BoxConstraints(
        maxWidth: (overlay.size.width - 24).clamp(0, 380).toDouble(),
      ),
      items: [
        PopupMenuItem<String>(
          enabled: false,
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
          child: DefaultTextStyle(
            style: menuTheme.textTheme.bodyMedium!,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (image != null) ...[
                      SizedBox(width: 39, height: 55, child: WebArtwork(image)),
                      const SizedBox(width: 10),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (ref != null)
                            Text(
                              _text(ref.categoryEn ?? '', ref.categoryCn ?? ''),
                            ),
                          Text(
                            name,
                            style: menuTheme.textTheme.titleLarge?.copyWith(
                              color: menuTheme.colorScheme.onSurface,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 9),
                if (ref case final reference?) ...[
                  if (reference.range case final range?)
                    Text(_chinese ? '攻击范围 $range' : 'Range $range'),
                  for (final line
                      in _chinese
                          ? reference.effectCn ??
                                reference.effectEn ??
                                const <String>[]
                          : reference.effectEn ??
                                reference.effectCn ??
                                const <String>[])
                    _body(line),
                  if (reference.descriptionEn != null ||
                      reference.descriptionCn != null)
                    _body(
                      _text(
                        reference.descriptionEn ?? '',
                        reference.descriptionCn ?? '',
                      ),
                    ),
                ] else if (source != null)
                  _body(_text(source.descriptionEn, source.descriptionCn))
                else
                  const WebLabel('Reference unavailable.'),
              ],
            ),
          ),
        ),
        if (ref?.type == ReferenceType.libraryCard && widget.onCard != null)
          PopupMenuItem<String>(
            value: ref!.id,
            child: Text(_chinese ? '查看$name的裁定 →' : 'Read $name rulings →'),
          ),
        const PopupMenuItem<String>(child: WebLabel('Close')),
      ],
    );
    if (mounted && id != null && originalLocation == widget.location.uri) {
      widget.onCard?.call(id);
    }
  }

  Widget _header(
    String en,
    String cn,
    List<String> meta, {
    String? image,
    String? id,
    Color? accent,
  }) => LayoutBuilder(
    builder: (context, size) {
      final theme = Theme.of(context);
      final colors = theme.colorScheme;
      final width = size.maxWidth >= 490 ? 106.0 : 76.0;
      return DecoratedBox(
        decoration: BoxDecoration(
          color: Color.alphaBlend(
            (accent ?? colors.primary).withValues(alpha: .065),
            colors.surface,
          ),
          border: Border.all(color: colors.outlineVariant),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Padding(
          padding: EdgeInsets.all(size.maxWidth >= 490 ? 16 : 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              if (image != null) ...[
                SizedBox(
                  width: width,
                  height: width * 880 / 630,
                  child: Tooltip(
                    message: context.tr('View full artwork'),
                    child: Material(
                      clipBehavior: Clip.antiAlias,
                      borderRadius: BorderRadius.circular(8),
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
                            const Positioned(
                              right: 4,
                              bottom: 4,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: Colors.black87,
                                  borderRadius: BorderRadius.all(
                                    Radius.circular(5),
                                  ),
                                ),
                                child: Padding(
                                  padding: EdgeInsets.all(5),
                                  child: Icon(
                                    Icons.open_in_full,
                                    size: 13,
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
                ),
                const SizedBox(width: 15),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (id != null) _tag(id),
                    if (id != null) const SizedBox(height: 6),
                    Semantics(
                      header: true,
                      label: _text(en, cn),
                      excludeSemantics: true,
                      child: Text(
                        _text(en, cn),
                        style:
                            (size.maxWidth >= 490
                                    ? theme.textTheme.headlineMedium
                                    : theme.textTheme.headlineSmall)
                                ?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  height: 1.12,
                                ),
                      ),
                    ),
                    const SizedBox(height: 9),
                    Wrap(
                      spacing: 9,
                      runSpacing: 3,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        for (final item in meta.where(
                          (value) => value.isNotEmpty,
                        ))
                          Text(item, style: theme.textTheme.labelMedium),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    },
  );

  Widget _tag(String text, [BuildContext? styleContext]) {
    final theme = Theme.of(styleContext ?? context);
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: theme.colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        child: Text(text, style: theme.textTheme.labelSmall),
      ),
    );
  }

  Widget _general(GeneralCard card, {required bool pinnedPortrait}) =>
      _cardLayout(
        pinnedPortrait: pinnedPortrait,
        pinType: PinType.general,
        en: card.nameEn,
        cn: card.nameCn,
        image: card.imagePath,
        id: card.id,
        accent: AppTheme.factionColor(card.faction),
        tint: switch (card.faction) {
          'Shu' => WebTint.peach,
          'Wu' => WebTint.mint,
          'God' => WebTint.amber,
          _ => WebTint.lavender,
        },
        metadata: [
          _text(card.expansion.labelEn, card.expansion.labelCn),
          _text(card.faction, card.factionCn),
          if (card.health > 0)
            _chinese ? '${card.health} 点体力' : '${card.health} HP',
        ],
        tools: _readerTools(card),
        editions: _showEditions ? _editionChoices(card) : null,
        heading: _chinese ? '技能' : 'Skills & abilities',
        paragraphs: [
          for (final (index, _) in card.skills.indexed) _skill(card, index),
        ],
        tail: [
          if (card.referenceTokens.isNotEmpty) ...[
            _heading(context.tr('Tokens')),
            for (final token in card.referenceTokens)
              Text(_text(token['name_en'] ?? '', token['name_cn'] ?? '')),
          ],
          ..._faq(card.faq),
        ],
      );

  Widget _cardLayout({
    required bool pinnedPortrait,
    required PinType pinType,
    required String en,
    required String cn,
    required String image,
    required String id,
    required Color accent,
    required WebTint tint,
    required List<String> metadata,
    required String heading,
    required List<Widget> paragraphs,
    required List<Widget> tail,
    Widget? tools,
    Widget? editions,
  }) => LayoutBuilder(
    builder: (context, constraints) {
      final theme = Theme.of(context);
      final width = constraints.maxWidth;
      final wide = pinnedPortrait;
      final sideTerms = width >= 780;
      final colors = theme.colorScheme;
      final art = SizedBox(width: 82, child: _portrait(image, _text(en, cn)));
      final identity = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(
              _text(en, cn),
              style: theme.textTheme.displaySmall?.copyWith(
                fontSize: wide ? 51 : (width >= 450 ? 39 : 30),
                fontWeight: FontWeight.w800,
                letterSpacing: wide ? -1.8 : -.7,
                height: 1.04,
              ),
            ),
          ),
          if (cn.isNotEmpty && en.isNotEmpty && en != cn) ...[
            const SizedBox(height: 5),
            Text(
              _chinese ? en : cn,
              style: theme.textTheme.titleMedium?.copyWith(color: colors.onSurfaceVariant),
            ),
          ],
          const SizedBox(height: 9),
          Wrap(
            spacing: 9,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (metadata.isNotEmpty)
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: Color.alphaBlend(
                      accent.withValues(alpha: .14),
                      colors.surface,
                    ),
                    borderRadius: BorderRadius.circular(30),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.circle, size: 6, color: accent),
                        const SizedBox(width: 5),
                        Text(metadata.first, style: theme.textTheme.labelSmall),
                      ],
                    ),
                  ),
                ),
              for (final item in metadata.skip(1).toSet().difference({metadata.first}))
                Text(item, style: theme.textTheme.labelMedium),
              Text(
                id,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colors.onSurfaceVariant,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ],
      );
      final terms = WebGameTerms(
        terms: _gameTerms,
        onSource: _openTermSource,
        onClose: () => setState(() => _showTerms = false),
      );
      final termsButton = Semantics(
        toggled: _showTerms,
        child: TextButton.icon(
          onPressed: () => setState(() => _showTerms = !_showTerms),
          style: TextButton.styleFrom(foregroundColor: _ochre),
          icon: const Icon(Icons.menu_book_outlined, size: 18),
          label: Text(_chinese ? '游戏术语' : 'Game terms'),
        ),
      );
      final reading = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            children: [
              Text(
                heading,
                key: _effectsKey,
                style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
              ),
              if (_gameTerms.isNotEmpty) termsButton,
            ],
          ),
          const SizedBox(height: 10),
          if (_showTerms && !sideTerms)
            Padding(padding: const EdgeInsets.only(bottom: 16), child: terms),
          if (pinType == PinType.library && paragraphs.isNotEmpty)
            Container(
              padding: const EdgeInsets.fromLTRB(18, 17, 18, 9),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: LinearGradient(
                  colors: [
                    Color.alphaBlend(accent.withValues(alpha: .11), colors.surface),
                    colors.surface,
                  ],
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: paragraphs,
              ),
            )
          else
            ...paragraphs,
          ...tail,
        ],
      );
      final toolsRow = Wrap(
        spacing: 3,
        runSpacing: 2,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          WebPinButton(key: ValueKey((id, pinType)), id: id, type: pinType),
          TextButton.icon(
            onPressed: () => setState(() => _bilingual = !_bilingual),
            icon: Icon(_bilingual ? Icons.check : Icons.translate, size: 16),
            label: Text(_chinese ? '双语' : 'Bilingual'),
          ),
          ?tools,
        ],
      );
      final content = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              gradient: LinearGradient(
                colors: [
                  Color.alphaBlend(
                    tint.ink(context).withValues(alpha: .095),
                    tint.surface(context),
                  ),
                  theme.scaffoldBackgroundColor,
                ],
                stops: const [0, .94],
              ),
            ),
            child: Padding(
              padding: EdgeInsets.all(wide ? 19 : 12),
              child: wide
                  ? identity
                  : Row(
                      children: [
                        art,
                        const SizedBox(width: 13),
                        Expanded(child: identity),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 4),
          toolsRow,
          ?editions,
          const SizedBox(height: 17),
          if (_showTerms && sideTerms)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: reading),
                const SizedBox(width: 20),
                SizedBox(width: 285, child: terms),
              ],
            )
          else
            reading,
        ],
      );
      return content;
    },
  );

  Widget _portrait(String image, String title) => Tooltip(
    message: context.tr('View full artwork'),
    child: Material(
      clipBehavior: Clip.antiAlias,
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        onTap: () => showDialog<void>(
          context: context,
          builder: (context) => _ArtworkViewer(path: image, title: title),
        ),
        child: AspectRatio(
          aspectRatio: 630 / 880,
          child: WebArtwork(image, alignment: Alignment.center),
        ),
      ),
    ),
  );

  Widget? _readerTools(GeneralCard card) {
    if (_editions.length < 2) return null;
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        OutlinedButton.icon(
          onPressed: () => setState(() => _showEditions = !_showEditions),
          icon: Icon(_showEditions ? Icons.expand_less : Icons.expand_more),
          label: Text(
            _chinese
                ? '版本 (${_editions.length})'
                : 'Editions (${_editions.length})',
          ),
        ),
        TextButton.icon(
          onPressed: () => _compareEditions(card, _editions),
          icon: const Icon(Icons.compare_arrows, size: 19),
          label: Text(_chinese ? '对比版本' : 'Compare editions'),
        ),
      ],
    );
  }

  Widget _editionChoices(GeneralCard card) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: _editionPicker(_editions, card.id, (id) {
      setState(() => _showEditions = false);
      if (id != card.id) widget.onEdition?.call(id);
    }),
  );

  Widget _editionPicker(
    List<GeneralCard> editions,
    String selected,
    ValueChanged<String> onPick, {
    String? omit,
  }) => LayoutBuilder(
    builder: (context, size) {
      final theme = Theme.of(context);
      final columns = (size.maxWidth / 145).floor().clamp(2, 5);
      return Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final edition in editions)
            if (edition.id != omit)
              SizedBox(
                width: (size.maxWidth - (columns - 1) * 8) / columns,
                child: Material(
                  clipBehavior: Clip.antiAlias,
                  shape: RoundedRectangleBorder(
                    side: BorderSide(
                      color: edition.id == selected
                          ? theme.colorScheme.primary
                          : theme.dividerColor,
                      width: edition.id == selected ? 2 : 1,
                    ),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Semantics(
                    selected: edition.id == selected,
                    child: InkWell(
                      onTap: () => onPick(edition.id),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SizedBox(
                            height: 63,
                            child: WebArtwork(
                              edition.imagePath,
                              fit: BoxFit.cover,
                              alignment: const Alignment(0, -.6),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.all(9),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _text(
                                    edition.expansion.labelEn,
                                    edition.expansion.labelCn,
                                  ),
                                  style: theme.textTheme.titleSmall,
                                ),
                                Text(
                                  edition.id,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    fontFamily: 'monospace',
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  edition.skills
                                      .take(2)
                                      .map(
                                        (skill) =>
                                            _text(skill.nameEn, skill.nameCn),
                                      )
                                      .join(' · '),
                                  style: theme.textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
        ],
      );
    },
  );

  Future<void> _compareEditions(
    GeneralCard card,
    List<GeneralCard> editions,
  ) async {
    var first = card;
    var second = editions.firstWhere((edition) => edition.id != card.id);
    var phoneColumn = 0;
    int? changing = 1;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog.fullscreen(
        child: StatefulBuilder(
          builder: (context, update) => LayoutBuilder(
            builder: (context, size) {
              final wide = size.maxWidth >= 760;
              final theme = Theme.of(context);
              final editionsInView = [first, second];
              final shared = first.skills
                  .where(
                    (skill) => second.skills.any(
                      (other) =>
                          skill.id == other.id &&
                          skill.descriptionEn == other.descriptionEn &&
                          skill.descriptionCn == other.descriptionCn,
                    ),
                  )
                  .toList();
              Widget heading(int index) {
                final edition = editionsInView[index];
                final tint = index == 0 ? WebTint.lavender : WebTint.peach;
                return DecoratedBox(
                  decoration: BoxDecoration(
                    color: tint.surface(context),
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(9),
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: SizedBox(
                            width: 52,
                            height: 72,
                            child: WebArtwork(edition.imagePath),
                          ),
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _text(edition.nameEn, edition.nameCn),
                                style: theme.textTheme.titleLarge,
                              ),
                              Text(
                                '${_text(edition.expansion.labelEn, edition.expansion.labelCn)} · ${edition.id} · ${edition.health} HP',
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: tint.ink(context),
                                ),
                              ),
                              TextButton(
                                onPressed: () => update(
                                  () => changing = changing == index
                                      ? null
                                      : index,
                                ),
                                child: Text(
                                  _chinese ? '更换版本' : 'Change edition',
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }

              Widget list(GeneralCard edition) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final skill in edition.skills.where(
                    (skill) => !shared.any((other) => other.id == skill.id),
                  ))
                    _compareSkill(skill),
                ],
              );
              return Scaffold(
                appBar: AppBar(
                  leading: BackButton(
                    onPressed: () => Navigator.pop(dialogContext),
                  ),
                  title: Text(
                    _chinese ? '对比版本' : 'Compare editions',
                    style: theme.textTheme.headlineSmall,
                  ),
                ),
                body: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1100),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(22, 8, 22, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (!wide)
                            SegmentedButton<int>(
                              segments: [
                                for (final (index, edition)
                                    in editionsInView.indexed)
                                  ButtonSegment(
                                    value: index,
                                    label: Text(edition.id),
                                  ),
                              ],
                              selected: {phoneColumn},
                              onSelectionChanged: (selected) => update(() {
                                phoneColumn = selected.first;
                                changing = null;
                              }),
                            ),
                          if (wide)
                            Row(
                              children: [
                                Expanded(child: heading(0)),
                                const SizedBox(width: 22),
                                Expanded(child: heading(1)),
                              ],
                            )
                          else
                            heading(phoneColumn),
                          const Divider(height: 12),
                          Expanded(
                            child: SelectionArea(
                              child: ListView(
                                children: [
                                  if (changing != null)
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 8),
                                      child: Text(
                                        _chinese ? '选择版本' : 'Choose an edition',
                                        style: theme.textTheme.titleMedium,
                                      ),
                                    ),
                                  if (changing case final column?)
                                    _editionPicker(
                                      editions,
                                      editionsInView[column].id,
                                      (id) => update(() {
                                        final picked = editions.firstWhere(
                                          (edition) => edition.id == id,
                                        );
                                        if (column == 0) {
                                          first = picked;
                                        } else {
                                          second = picked;
                                        }
                                        changing = null;
                                      }),
                                      omit: editionsInView[1 - column].id,
                                    ),
                                  _heading(
                                    _chinese
                                        ? '各版本独有技能'
                                        : 'Skills unique to each edition',
                                  ),
                                  if (wide)
                                    Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Expanded(child: list(first)),
                                        const SizedBox(width: 22),
                                        Expanded(child: list(second)),
                                      ],
                                    )
                                  else
                                    list(editionsInView[phoneColumn]),
                                  _heading(_chinese ? '共有技能' : 'Shared skills'),
                                  if (shared.isEmpty)
                                    Text(
                                      _chinese
                                          ? '这两个版本没有共有技能。'
                                          : 'These editions share no skill entries.',
                                    ),
                                  for (final skill in shared)
                                    _compareSkill(skill),
                                  const SizedBox(height: 30),
                                ],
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
        ),
      ),
    );
  }

  Widget _compareSkill(SkillDTO skill) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Material(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(15, 14, 15, 9),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _text(skill.nameEn, skill.nameCn),
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
            ),
            const SizedBox(height: 4),
            _body(_text(skill.descriptionEn, skill.descriptionCn)),
            if (_bilingual)
              _body(_chinese ? skill.descriptionEn : skill.descriptionCn),
          ],
        ),
      ),
    ),
  );

  Widget _skill(GeneralCard card, int index) => Builder(
    builder: (context) {
      final skill = card.skills[index];
      final theme = Theme.of(context);
      final colors = theme.colorScheme;
      final kind = _chinese ? skill.skillType.labelCn : skill.skillType.labelEn;
      final selected = widget.location.skillIndex == index;
      final accent = AppTheme.factionColor(card.faction);
      final skillTypeColor = _ochre;
      return Container(
        key: _skillKeys.putIfAbsent(index, GlobalKey.new),
        margin: const EdgeInsets.only(bottom: 11),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              Color.alphaBlend(
                accent.withValues(alpha: selected ? .20 : .095),
                colors.surface,
              ),
              colors.surface.withValues(alpha: .48),
            ],
          ),
          border: selected ? Border.all(color: accent.withValues(alpha: .65)) : null,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(17, 10, 10, 11),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 3,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Semantics(
                          header: true,
                          child: Text(
                            _text(skill.nameEn, skill.nameCn),
                            style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                          ),
                        ),
                        if (skill.nameCn.isNotEmpty && !_chinese)
                          Text(skill.nameCn, style: theme.textTheme.bodyMedium),
                        if (kind.isNotEmpty)
                          Text(
                            kind,
                            style: theme.textTheme.labelMedium?.copyWith(color: skillTypeColor),
                          ),
                      ],
                    ),
                  ),
                  if (widget.onSkill != null)
                    IconButton(
                      tooltip: _chinese
                          ? '定位到${skill.nameCn}'
                          : 'Jump to ${skill.nameEn}',
                      onPressed: () {
                        if (selected) {
                          _jumped = false;
                          _revealSkill(card);
                        } else {
                          widget.onSkill!(index);
                        }
                      },
                      icon: const Icon(Icons.link, size: 18),
                    ),
                ],
              ),
              const SizedBox(height: 7),
              _playableText(
                _text(skill.descriptionEn, skill.descriptionCn),
                general: card,
              ),
              if (_bilingual &&
                  skill.descriptionEn.isNotEmpty &&
                  skill.descriptionCn.isNotEmpty)
                _playableText(
                  _chinese ? skill.descriptionEn : skill.descriptionCn,
                  general: card,
                  chineseText: !_chinese,
                  secondary: true,
                ),
            ],
          ),
        ),
      );
    },
  );

  Widget _card(LibraryDTO card, {required bool pinnedPortrait}) => _cardLayout(
    pinnedPortrait: pinnedPortrait,
    pinType: PinType.library,
    en: card.nameEn,
    cn: card.nameCn,
    id: card.id,
    image: card.imagePath,
    accent: AppTheme.categoryColor(
      card.categoryEn,
      Theme.of(context).brightness == Brightness.dark,
    ),
    metadata: [
      _text(card.categoryEn, card.categoryCn),
      if (card.range case final range?)
        _chinese ? '攻击范围 $range' : 'Range $range',
    ],
    tint: switch (card.categoryEn) {
      'Basic' => WebTint.mint,
      'Weapon' => WebTint.peach,
      'Treasure' || 'Divine Treasury' => WebTint.amber,
      _ => WebTint.lavender,
    },
    heading: _chinese ? '效果' : 'Card effect',
    paragraphs: [
      for (
        var index = 0;
        index < card.effectEn.length || index < card.effectCn.length;
        index++
      ) ...[
        if (index < (_chinese ? card.effectCn : card.effectEn).length)
          _playableText(
            (_chinese ? card.effectCn : card.effectEn)[index],
          )
        else
          _playableText(
            (_chinese ? card.effectEn : card.effectCn)[index],
            chineseText: !_chinese,
          ),
        if (_bilingual &&
            index < card.effectEn.length &&
            index < card.effectCn.length)
          _playableText(
            (_chinese ? card.effectEn : card.effectCn)[index],
            chineseText: !_chinese,
            secondary: true,
          ),
      ],
    ],
    tail: _faq(card.faq),
  );

  List<Widget> _faq(List<Map<String, String>> entries) => [
    if (entries.isNotEmpty) _heading(_chinese ? '常见问答' : 'FAQ & rulings'),
    for (final (index, entry) in entries.indexed) ...[
      const Divider(height: 1),
      ExpansionTile(
        key: _rulingKeys.putIfAbsent(index, GlobalKey.new),
        controller: _rulingControllers.putIfAbsent(index, ExpansibleController.new),
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(bottom: 12),
        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        shape: const Border(),
        collapsedShape: const Border(),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _text(entry['q_en'] ?? '', entry['q_cn'] ?? ''),
              style: const TextStyle(fontWeight: FontWeight.w600, height: 1.35),
            ),
            if (_bilingual)
              Text(
                _chinese ? entry['q_en'] ?? '' : entry['q_cn'] ?? '',
                style: const TextStyle(fontSize: 13),
              ),
          ],
        ),
        children: [
          _body(_text(entry['a_en'] ?? '', entry['a_cn'] ?? '')),
          if (_bilingual)
            _body(_chinese ? entry['a_en'] ?? '' : entry['a_cn'] ?? ''),
        ],
      ),
    ],
  ];

  List<Widget> _rule(CodexEntryDTO entry) => [
    if (widget.onRuleIndex != null)
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            TextButton(
              onPressed: () => widget.onRuleIndex!(entry, true),
              child: Text(context.chapterName(entry.chapter)),
            ),
            const Icon(Icons.chevron_right, size: 15),
            TextButton(
              onPressed: () => widget.onRuleIndex!(entry, false),
              child: Text(
                '${entry.sectionNum} ${_text(entry.sectionTitleEn, entry.sectionTitleCn)}',
              ),
            ),
          ],
        ),
      ),
    _header(
      entry.termEn.isEmpty ? entry.sectionTitleEn : entry.termEn,
      entry.termCn.isEmpty ? entry.sectionTitleCn : entry.termCn,
      [entry.sectionNum],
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
                          tooltip: context.tr('Zoom out'),
                          icon: const Icon(Icons.zoom_out),
                        ),
                        IconButton(
                          onPressed: () =>
                              _transform.value = Matrix4.identity(),
                          tooltip: context.tr('Reset zoom'),
                          icon: const Icon(Icons.fit_screen),
                        ),
                        IconButton(
                          onPressed: () => _zoom(1.25, viewport),
                          tooltip: context.tr('Zoom in'),
                          icon: const Icon(Icons.zoom_in),
                        ),
                        IconButton(
                          autofocus: true,
                          onPressed: () => Navigator.of(context).pop(),
                          tooltip: context.tr('Close artwork'),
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

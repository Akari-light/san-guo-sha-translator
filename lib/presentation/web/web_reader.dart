import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/services/pin_service.dart';
import '../../core/models/expansion.dart';
import '../../core/models/skill_dto.dart';
import '../../core/theme/app_theme.dart';
import '../../features/codex/data/models/codex_entry_dto.dart';
import '../../features/codex/data/repository/codex_loader.dart';
import '../../features/generals/data/models/general_card.dart';
import '../../features/generals/data/models/skin_dto.dart';
import '../../features/generals/data/repository/skin_loader.dart';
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
import 'web_edition_comparison.dart';
import 'web_general_profile.dart';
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
    this.onGeneral,
  });

  final WebLocation location;
  final VoidCallback? onBack;
  final ValueChanged<int>? onSkill;
  final ValueChanged<String>? onEdition;
  final void Function(CodexEntryDTO, bool)? onRuleIndex;
  final ValueChanged<String>? onCard;
  final ValueChanged<String>? onGeneral;

  @override
  State<WebReader> createState() => _WebReaderState();
}

class _WebReaderState extends State<WebReader> {
  late Future<Object?> _entry = _load();
  final _scroll = ScrollController();
  final _skillKeys = <int, GlobalKey>{};
  final _collapsedSkills = <int>{};
  bool _showFaq = false;
  final _rulingKeys = <int, GlobalKey>{};
  final _effectsKey = GlobalKey();
  final _faqKey = GlobalKey();
  final _referencesKey = GlobalKey();
  final _references = <bool, Future<List<ResolvedReference>>>{};
  Future<List<SkinDTO>>? _skins;
  SkinDTO? _skin;
  var _gameTerms = <CardGameTerm>[];
  final _rulingControllers = <int, ExpansibleController>{};
  int? _lastTarget;
  bool _jumped = false;
  bool _bilingual = false;
  bool _showTerms = false;
  bool _showEditions = false;
  List<GeneralCard> _editions = const [];
  bool get _chinese => context.chinese;

  Future<Object?> _load() async {
    final id = widget.location.id!;
    if (widget.location.category == SearchCategory.generals) {
      final loader = GeneralLoader();
      final card = await loader.findById(id);
      if (card != null) {
        _skins = SkinLoader().getSkinsForBase(card.id);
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
    final isGeneral = widget.location.category == SearchCategory.generals;
    if (parts.first == 'skill' && index != null && widget.onSkill != null &&
        widget.location.skillIndex != index) {
      widget.onSkill!(index);
      return;
    }

    final ruling = parts.first == 'ruling';
    if (index == null && (ruling || parts.first == 'skill')) return;
    if (isGeneral) {
      setState(() {
        _showFaq = ruling;
        if (!ruling) _collapsedSkills.remove(index);
      });
    }
    final key = switch (parts.first) {
      'skill' => _skillKeys.putIfAbsent(index!, GlobalKey.new),
      'ruling' => _rulingKeys.putIfAbsent(index!, GlobalKey.new),
      _ => _effectsKey,
    };
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final destination = key.currentContext;
      if (!mounted || destination == null) return;
      if (ruling) _rulingControllers[index]?.expand();
      _jumpTo(key);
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
          _skin?.imagePath ?? card.imagePath,
          _text(card.nameEn, card.nameCn),
          false,
        ),
        LibraryDTO card => (
          card.imagePath,
          _text(card.nameEn, card.nameCn),
          card.isHorizontal,
        ),
        _ => null,
      };
      final keepPortraitVisible =
          artwork != null && size.maxWidth >= 765 && size.maxHeight >= 320;
      final portraitWidth = (size.maxWidth * .25).clamp(178.0, 268.0);
      final artworkWidth = (size.maxHeight * .49) * 630 / 880;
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
                    width: portraitWidth,
                    child: SingleChildScrollView(
                      primary: false,
                      padding: const EdgeInsets.only(top: 13, bottom: 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: artwork.$3 ? portraitWidth : artworkWidth,
                            ),
                            child: _portrait(artwork.$1, artwork.$2, horizontal: artwork.$3),
                          ),
                          if (entry is GeneralCard) _generalProfile(entry),
                        ],
                      ),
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
    _showFaq = false;
    _collapsedSkills.remove(target);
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

  Widget _librarySectionHeading(
    String label, {
    Key? key,
    required IconData icon,
    required WebTint tint,
  }) {
    final ink = tint.ink(context);
    return Semantics(
      key: key,
      header: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ExcludeSemantics(
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: tint.surface(context),
              ),
              child: SizedBox.square(
                dimension: 32,
                child: Icon(icon, color: ink, size: 17),
              ),
            ),
          ),
          const SizedBox(width: 9),
          Flexible(
            child: Text(
              label,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                color: ink,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _body(
    String value, {
    GeneralCard? general,
    bool references = false,
    bool? chineseText,
    bool emphasis = false,
    TextStyle? textStyle,
    double bottomPadding = 9,
  }) => Builder(
    builder: (context) {
      final theme = Theme.of(context);
      final style = textStyle ?? theme.textTheme.bodyLarge?.copyWith(
        height: 1.58,
        fontWeight: emphasis ? FontWeight.w700 : FontWeight.w400,
        color: emphasis ? theme.colorScheme.primary : null,
        letterSpacing: 0,
      );
      return Padding(
        padding: EdgeInsets.only(bottom: bottomPadding),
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

  static const _phaseTiming =
      r'At game start[,:]|'
      r'(?:At the (?:start|end) of|During) (?:\w+ )?(?:Preparation|Judgment|Draw|Play|Discard|End) Phase[,:]|'
      r'(?:游戏开始时|遊戲開始時|(?:准备|準備|判定|摸牌|出牌|弃牌|棄牌|结束|結束)'
      r'(?:阶段(?:开始时|结束时)|階段(?:開始時|結束時)))[，：]';

  static final _timing = RegExp(
    '(?:$_phaseTiming|'
    r'(?:Once|Twice) per (?:Preparation|Judgment|Draw|Play|Discard|End) Phase(?:[:,])?|'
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

    Iterable<Widget> formatBlock(String block) sync* {
      final timing = general == null
          ? _timing.matchAsPrefix(block, _skillPrefix.matchAsPrefix(block)?.end ?? 0)
          : null;
      final timingEnd = timing?.end ?? 0;
      if (timing != null) {
        yield Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.only(top: 4, end: 8),
              child: ExcludeSemantics(
                child: Icon(
                  Icons.schedule,
                  size: 16,
                  color: WebTint.mint.ink(context),
                ),
              ),
            ),
            Expanded(child: line(block.substring(0, timingEnd), emphasis: true)),
          ],
        );
      }
      final paragraphs = block.substring(timingEnd).split(_options);
      for (final (index, paragraph) in paragraphs.indexed) {
        if (paragraph.trim().isEmpty) continue;
        yield Padding(
          padding: EdgeInsetsDirectional.only(start: index == 0 ? 0 : 14),
          child: line(paragraph.trim()),
        );
      }
    }

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: formatBlock(text).toList(),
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
    GeneralCard? general, {
    ResolvedReference? reference,
  }) async {
    final bare = text.substring(1, text.length - 1);
    if (reference == null && text.startsWith('〖') && general != null) {
      final index = general.skills.indexWhere(
        (skill) =>
            (chinese ? skill.nameCn : skill.nameEn).toLowerCase() ==
            bare.toLowerCase(),
      );
      if (index >= 0) {
        _openTermSource('skill:$index');
        return;
      }
    }
    final originalLocation = widget.location.uri;
    final resolved = reference == null
        ? await ResolverService().resolve(
            text,
            isChinese: chinese,
            skillContext: general?.skillReferenceContext ?? const [],
          )
        : [reference];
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
        if (ref != null && _referencePage(ref) != null)
          PopupMenuItem<String>(
            value: ref.id,
            child: Text(_chinese ? '查看$name' : 'Open $name'),
          ),
        const PopupMenuItem<String>(child: WebLabel('Close')),
      ],
    );
    if (mounted && id != null && originalLocation == widget.location.uri) {
      if (ref != null) _referencePage(ref)?.call(id);
    }
  }

  ValueChanged<String>? _referencePage(ResolvedReference ref) => switch (ref.type) {
    ReferenceType.libraryCard => widget.onCard,
    ReferenceType.token => widget.onGeneral,
    ReferenceType.skill => null,
  };

  void _jumpTo(GlobalKey key) {
    final target = key.currentContext;
    if (target == null) return;
    Scrollable.ensureVisible(
      target,
      alignment: .02,
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 180),
    );
  }

  Widget _generalProfile(GeneralCard card) => WebGeneralProfile(
    card: card,
    skins: _skins,
    skin: _skin,
    onSkin: (skin) => setState(() => _skin = skin),
  );

  Future<List<ResolvedReference>> _resolveReferences(Object card, bool chinese) {
    final resolver = ResolverService();
    return switch (card) {
      GeneralCard general => resolver.resolveGeneralSkills(
        general.skills,
        isChinese: chinese,
        referenceTokens: general.referenceTokens,
        referenceSkills: general.referenceSkills,
      ),
      LibraryDTO library => resolver.resolveLibraryEffects(
        chinese ? library.effectCn : library.effectEn,
        isChinese: chinese,
      ),
      _ => Future.value(const <ResolvedReference>[]),
    };
  }

  Widget _referenceSection(Object card) => Column(
    key: _referencesKey,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (card is GeneralCard)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Semantics(
            header: true,
            child: Text(
              _chinese ? '引用' : 'References',
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
        )
      else
        Padding(
          padding: const EdgeInsets.only(top: 27, bottom: 12),
          child: _librarySectionHeading(
            _chinese ? '引用' : 'References',
            icon: Icons.link_rounded,
            tint: WebTint.lavender,
          ),
        ),
      FutureBuilder(
        key: ValueKey(_chinese),
        future: _references.putIfAbsent(
          _chinese,
          () => _resolveReferences(card, _chinese),
        ),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                onPressed: () => setState(() => _references.remove(_chinese)),
                child: Text(_chinese ? '无法加载引用。重试' : 'Could not load references. Retry'),
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Align(
              alignment: AlignmentDirectional.centerStart,
              child: Padding(
                padding: EdgeInsets.all(10),
                child: SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            );
          }
          final refs = snapshot.data!;
          if (refs.isEmpty) return Text(_chinese ? '暂无引用。' : 'No references on this card.');
          return Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final reference in refs)
                _referenceChip(reference, card is GeneralCard ? card : null),
            ],
          );
        },
      ),
    ],
  );

  Widget _referenceChip(ResolvedReference reference, GeneralCard? general) {
    final name = _text(reference.nameEn, reference.nameCn);
    final destination = _referencePage(reference);
    final id = reference.id;
    final icon = switch (reference.type) {
      ReferenceType.libraryCard => Icons.style_outlined,
      ReferenceType.skill => Icons.auto_awesome_rounded,
      ReferenceType.token => Icons.local_offer_rounded,
    };
    final passive = reference.type == ReferenceType.token && id == null;
    return Builder(
      builder: (anchor) {
        void open() {
          if (destination != null && id != null) {
            destination(id);
            return;
          }
          final index = general?.skills.indexWhere((skill) {
            final sameId = id != null && id != 'inline' && id == skill.id;
            return sameId || (
              skill.nameCn == reference.nameCn && skill.nameEn == reference.nameEn
            );
          }) ?? -1;
          if (index >= 0) {
            _openTermSource('skill:$index');
          } else {
            _openReference(
              anchor,
              '〖$name〗',
              _chinese,
              general,
              reference: reference,
            );
          }
        }

        final theme = Theme.of(anchor);
        if (general == null) {
          return passive
              ? Chip(label: Text(name), avatar: Icon(icon, size: 16))
              : OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: theme.colorScheme.primary,
                  ),
                  label: Text(name),
                  icon: Icon(icon, size: 16),
                  onPressed: open,
                );
        }

        final colors = theme.colorScheme;
        final dark = theme.brightness == Brightness.dark;
        final token = reference.type == ReferenceType.token;
        final accent = switch (reference.type) {
          ReferenceType.libraryCard => AppTheme.categoryColor(reference.categoryEn ?? '', dark),
          ReferenceType.skill => colors.secondary,
          ReferenceType.token => AppTheme.referenceTokenText(dark),
        };
        final ink = token ? accent : Color.alphaBlend(
          accent.withValues(alpha: dark ? .84 : .62),
          colors.onSurface,
        );
        final fill = token ? AppTheme.referenceTokenFill(dark) : Colors.transparent;
        final shape = RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(token ? 9 : 24),
          side: BorderSide(
            color: token
                ? AppTheme.referenceTokenBorder(dark)
                : accent.withValues(alpha: .62),
          ),
        );
        final label = Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (reference.type != ReferenceType.libraryCard) ...[
              Icon(icon, size: 15, color: ink),
              const SizedBox(width: 6),
            ],
            Flexible(
              child: Text(
                token ? '「$name」' : name,
                style: theme.textTheme.labelLarge?.copyWith(color: ink),
              ),
            ),
            if (!passive && reference.type != ReferenceType.skill) ...[
              const SizedBox(width: 3),
              Icon(Icons.chevron_right, size: 16, color: ink),
            ],
          ],
        );
        if (passive) {
          return Material(
            color: fill,
            shape: shape,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              child: label,
            ),
          );
        }
        return TextButton(
          style: TextButton.styleFrom(
            foregroundColor: ink,
            backgroundColor: fill,
            shape: shape,
            side: shape.side,
            minimumSize: const Size(0, 37),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          ),
          onPressed: open,
          child: label,
        );
      },
    );
  }

  Widget _general(GeneralCard card, {required bool pinnedPortrait}) =>
      _cardLayout(
        pinnedPortrait: pinnedPortrait,
        pinType: PinType.general,
        en: card.nameEn,
        cn: card.nameCn,
        image: _skin?.imagePath ?? card.imagePath,
        id: card.id,
        accent: AppTheme.factionColor(card.faction),
        tint: WebTint.lavender,
        metadata: const [],
        general: card,
        heading: _chinese ? '技能' : 'Skills & abilities',
        paragraphs: const [],
        faq: card.faq,
        references: _referenceSection(card),
      );

  Widget _generalHeader(GeneralCard card, {required bool pinnedPortrait}) =>
      LayoutBuilder(
        builder: (context, constraints) {
          final theme = Theme.of(context);
          final colors = theme.colorScheme;
          final faction = AppTheme.factionColor(card.faction);
          final name = card.nameCn.isEmpty ? card.nameEn : card.nameCn;
          final subtitle = card.nameEn;
          return DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(-.36, -.28),
                radius: .31,
                colors: [
                  faction.withValues(alpha: .17),
                  faction.withValues(alpha: 0),
                ],
              ),
            ),
            child: Padding(
              padding: EdgeInsets.all(constraints.maxWidth >= 520 ? 20 : 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (!pinnedPortrait) ...[
                        SizedBox(
                          width: constraints.maxWidth < 380 ? 62 : 86,
                          child: _portrait(_skin?.imagePath ?? card.imagePath, name),
                        ),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 12,
                              runSpacing: 6,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Semantics(
                                  header: true,
                                  child: Text(
                                    name,
                                    style: theme.textTheme.headlineLarge?.copyWith(
                                      fontSize: constraints.maxWidth >= 520 ? 46 : 32,
                                      fontWeight: FontWeight.w800,
                                      height: 1.16,
                                    ),
                                  ),
                                ),
                                _expansionToken(card.expansion),
                              ],
                            ),
                            if (subtitle.isNotEmpty && subtitle != name)
                              Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text(
                                  subtitle,
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    color: colors.onSurfaceVariant,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),

                          ],
                        ),
                      ),
                      const SizedBox(width: 4),
                      WebPinButton(
                        key: ValueKey(card.id),
                        id: card.id,
                        type: PinType.general,
                      ),
                    ],
                  ),
                  if (!pinnedPortrait) _generalProfile(card),
                  const SizedBox(height: 10),
                  const Divider(height: 1),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      _bilingualButton(),
                      if (_editions.length > 1)
                        Semantics(
                          expanded: _showEditions,
                          child: TextButton.icon(
                            onPressed: () => setState(() => _showEditions = !_showEditions),
                            icon: Icon(
                              _showEditions ? Icons.expand_less : Icons.expand_more,
                              size: 17,
                            ),
                            label: Text(
                              _chinese
                                  ? '版本 (${_editions.length})'
                                  : 'Editions (${_editions.length})',
                            ),
                          ),
                        ),
                    ],
                  ),
                  if (_showEditions && _editions.length > 1) _editionChoices(card),
                ],
              ),
            ),
          );
        },
      );

  Widget _bilingualButton() => Semantics(
    toggled: _bilingual,
    child: TextButton.icon(
      onPressed: () => setState(() => _bilingual = !_bilingual),
      icon: Icon(_bilingual ? Icons.check : Icons.translate, size: 16),
      label: Text(_chinese ? '双语' : 'Bilingual'),
    ),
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
    required List<Map<String, String>> faq,
    required Widget references,
    bool horizontal = false,
    GeneralCard? general,
  }) => LayoutBuilder(
    builder: (context, constraints) {
      final theme = Theme.of(context);
      final width = constraints.maxWidth;
      final wide = pinnedPortrait;
      final sideTerms = width >= 780;
      final colors = theme.colorScheme;
      final art = SizedBox(
        width: horizontal ? (width >= 330 ? 115 : 90) : 82,
        child: _portrait(image, _text(en, cn), horizontal: horizontal),
      );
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
              for (final item in metadata.skip(1).toSet())
                if (item != metadata.firstOrNull)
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
          style: TextButton.styleFrom(
            foregroundColor: WebTint.lavender.ink(context),
          ),
          icon: const Icon(Icons.menu_book_outlined, size: 18),
          label: Text(_chinese ? '游戏术语' : 'Game terms'),
        ),
      );
      final reading = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (general != null)
            _generalTabs(general, termsButton)
          else
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              children: [
                _librarySectionHeading(
                  heading,
                  key: _effectsKey,
                  icon: Icons.style_outlined,
                  tint: WebTint.mint,
                ),
                if (_gameTerms.isNotEmpty) termsButton,
              ],
            ),
          const SizedBox(height: 10),
          if (_showTerms && !sideTerms)
            Padding(padding: const EdgeInsets.only(bottom: 16), child: terms),
          if (general != null) ...[
            if (_showFaq)
              ..._faq(faq, showHeading: false, general: general)
            else
              for (final (index, _) in general.skills.indexed)
                _skill(general, index),
            const Divider(height: 25),
          ] else if (paragraphs.isNotEmpty)
            DecoratedBox(
              decoration: BoxDecoration(
                border: BorderDirectional(
                  start: BorderSide(
                    color: WebTint.mint.ink(context).withValues(alpha: .65),
                    width: 2,
                  ),
                ),
              ),
              child: Padding(
                padding: const EdgeInsetsDirectional.only(start: 14, top: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: paragraphs,
                ),
              ),
            ),
          if (general == null) ..._faq(faq),
          references,
        ],
      );
      final toolsRow = Wrap(
        spacing: 3,
        runSpacing: 2,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          WebPinButton(key: ValueKey((id, pinType)), id: id, type: pinType),
          _bilingualButton(),
        ],
      );
      final content = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (general != null)
            _generalHeader(general, pinnedPortrait: pinnedPortrait)
          else ...[
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(-.36, -.28),
                  radius: .31,
                  colors: [
                    tint.ink(context).withValues(alpha: .14),
                    tint.ink(context).withValues(alpha: 0),
                  ],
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
            const SizedBox(height: 6),
            toolsRow,
          ],
          if (general == null)
            Wrap(
              spacing: 3,
              children: [
                if (faq.isNotEmpty)
                  TextButton.icon(
                    onPressed: () => _jumpTo(_faqKey),
                    icon: const Icon(Icons.question_answer_outlined, size: 16),
                    label: Text(_chinese ? '常见问答 (${faq.length})' : 'FAQ (${faq.length})'),
                  ),
                TextButton.icon(
                  onPressed: () => _jumpTo(_referencesKey),
                  icon: const Icon(Icons.link, size: 17),
                  label: Text(_chinese ? '引用' : 'References'),
                ),
              ],
            ),
          const SizedBox(height: 12),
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

  Widget _portrait(String image, String title, {bool horizontal = false}) => Tooltip(
    message: context.tr('View full artwork'),
    child: Material(
      clipBehavior: Clip.antiAlias,
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        onTap: () => showDialog<void>(
          context: context,
          builder: (context) => _ArtworkViewer(path: image, title: title, horizontal: horizontal),
        ),
        child: AspectRatio(
          aspectRatio: horizontal ? 880 / 630 : 630 / 880,
          child: RotatedBox(
            quarterTurns: horizontal ? 1 : 0,
            child: WebArtwork(image, alignment: Alignment.center),
          ),
        ),
      ),
    ),
  );

  Widget _expansionToken(Expansion expansion) {
    final label = _text(expansion.labelEn, expansion.labelCn);
    final theme = Theme.of(context);
    final color = AppTheme.expansionColor(expansion);
    return Tooltip(
      message: label,
      child: ExcludeSemantics(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: const Color(0xff191919),
            border: Border.all(color: color.withValues(alpha: .60)),
            borderRadius: BorderRadius.circular(7),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Text(
              expansion.badge,
              style: theme.textTheme.labelMedium?.copyWith(
                color: color,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _editionChoices(GeneralCard card) => LayoutBuilder(
    builder: (context, size) {
      final theme = Theme.of(context);
      const gap = 18.0;
      final columns = size.maxWidth >= 540 ? 2 : 1;
      final itemWidth = (size.maxWidth - gap * (columns - 1)) / columns;
      return Padding(
        padding: const EdgeInsets.only(top: 10, bottom: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Divider(height: 1),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    _chinese ? '切换版本' : 'Switch edition',
                    style: theme.textTheme.titleSmall,
                  ),
                ),
                TextButton.icon(
                  onPressed: () => _compareEditions(card, _editions),
                  icon: const Icon(Icons.compare_arrows, size: 18),
                  label: Text(_chinese ? '对比版本' : 'Compare editions'),
                ),
              ],
            ),
            Wrap(
              spacing: gap,
              children: [
                for (final edition in _editions)
                  SizedBox(
                    width: itemWidth,
                    child: _editionOption(edition, active: edition.id == card.id),
                  ),
              ],
            ),
          ],
        ),
      );
    },
  );

  Widget _editionOption(GeneralCard edition, {required bool active}) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final skills = edition.skills
        .take(2)
        .map((skill) => _text(skill.nameEn, skill.nameCn))
        .join(' · ');
    return Semantics(
      button: true,
      selected: active,
      child: Material(
        type: MaterialType.transparency,
        child: Ink(
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: colors.outlineVariant.withValues(alpha: .55)),
            ),

          ),
          child: InkWell(
            onTap: () {
              setState(() => _showEditions = false);
              if (!active) widget.onEdition?.call(edition.id);
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
              child: Row(
                children: [
                  ClipOval(
                    child: SizedBox.square(
                      dimension: 43,
                      child: WebArtwork(
                        edition.imagePath,
                        fit: BoxFit.cover,
                        alignment: const Alignment(0, -.50),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _text(edition.expansion.labelEn, edition.expansion.labelCn),
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: active ? colors.primary : null,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          edition.id,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colors.onSurfaceVariant,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        if (skills.isNotEmpty)
                          Text(
                            skills,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (active) ...[
                    const SizedBox(width: 6),
                    Tooltip(
                      message: _chinese ? '当前版本' : 'Current edition',
                      excludeFromSemantics: true,
                      child: Icon(Icons.check_circle_outline, color: colors.primary, size: 18),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _compareEditions(GeneralCard card, List<GeneralCard> editions) =>
      showDialog<void>(
        context: context,
        builder: (context) => WebEditionComparison(
          card: card,
          editions: editions,
          bilingual: _bilingual,
        ),
      );

  Widget _generalTabs(GeneralCard card, Widget termsButton) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final accent = Color.alphaBlend(
      AppTheme.factionColor(card.faction).withValues(
        alpha: theme.brightness == Brightness.dark ? .75 : .42,
      ),
      colors.onSurface,
    );
    Widget tab(String label, bool faq) {
      final selected = _showFaq == faq;
      return Semantics(
        selected: selected,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: selected ? accent : Colors.transparent,
                width: 3,
              ),
            ),
          ),
          child: TextButton(
            onPressed: () => setState(() => _showFaq = faq),
            style: TextButton.styleFrom(
              foregroundColor: selected ? accent : colors.onSurfaceVariant,
            ),
            child: Text(label),
          ),
        ),
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: colors.outlineVariant)),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        children: [
          Wrap(
            spacing: 10,
            children: [
              tab(_chinese ? '技能' : 'Skills', false),
              if (card.faq.isNotEmpty)
                tab(
                  _chinese ? '常见问答 (${card.faq.length})' : 'FAQ (${card.faq.length})',
                  true,
                ),
            ],
          ),
          if (_gameTerms.isNotEmpty) termsButton,
        ],
      ),
    );
  }

  Widget _skill(GeneralCard card, int index) {
    final skill = card.skills[index];
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final kind = _chinese ? skill.skillType.labelCn : skill.skillType.labelEn;
    final name = _text(skill.nameEn, skill.nameCn);
    final alternate = _chinese ? skill.nameEn : skill.nameCn;
    final selected = widget.location.skillIndex == index;
    final expanded = !_collapsedSkills.contains(index);
    final accent = skill.skillType.hasBadge
        ? AppTheme.skillTypeColor(skill.skillType)
        : colors.outlineVariant;
    final typeInk = Color.alphaBlend(
      accent.withValues(alpha: theme.brightness == Brightness.dark ? .80 : .40),
      colors.onSurface,
    );
    const outerRadius = BorderRadius.all(Radius.circular(18));
    const innerShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(17)),
    );
    return Container(
      key: _skillKeys.putIfAbsent(index, GlobalKey.new),
      margin: const EdgeInsets.only(bottom: 12),
      padding: EdgeInsets.all(selected ? 2 : 1),
      decoration: BoxDecoration(
        borderRadius: outerRadius,
        gradient: LinearGradient(
          colors: [selected ? colors.primary : accent, colors.outlineVariant],
          stops: const [0, .85],
        ),
      ),
      child: Material(
        shape: innerShape,
        clipBehavior: Clip.antiAlias,
        color: colors.surface,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Semantics(
                    expanded: expanded,
                    child: InkWell(
                      onTap: () => setState(() {
                        if (expanded) {
                          _collapsedSkills.add(index);
                        } else {
                          _collapsedSkills.remove(index);
                        }
                      }),
                      child: Padding(
                        padding: const EdgeInsetsDirectional.fromSTEB(15, 12, 8, 12),
                        child: Row(
                          children: [
                            Expanded(
                              child: Wrap(
                                spacing: 8,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    name,
                                    style: theme.textTheme.titleMedium?.copyWith(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  if (_bilingual && alternate.isNotEmpty && alternate != name)
                                    Text(
                                      alternate,
                                      style: theme.textTheme.bodyMedium?.copyWith(
                                        color: colors.onSurfaceVariant,
                                      ),
                                    ),
                                  if (kind.isNotEmpty)
                                    DecoratedBox(
                                      decoration: BoxDecoration(
                                        color: Color.alphaBlend(
                                          accent.withValues(alpha: .13),
                                          colors.surface,
                                        ),
                                        border: Border.all(color: accent.withValues(alpha: .55)),
                                        borderRadius: BorderRadius.circular(7),
                                      ),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                        child: Text(
                                          kind,
                                          style: theme.textTheme.labelMedium?.copyWith(color: typeInk),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Icon(expanded ? Icons.expand_less : Icons.expand_more, size: 18),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                if (widget.onSkill != null)
                  IconButton(
                    tooltip: _chinese ? '定位到$name' : 'Jump to $name',
                    onPressed: () => _openTermSource('skill:$index'),
                    icon: const Icon(Icons.link, size: 18),
                  ),
              ],
            ),
            if (expanded)
              Padding(
                padding: const EdgeInsets.fromLTRB(15, 0, 15, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Divider(height: 13),
                    _playableText(
                      _text(skill.descriptionEn, skill.descriptionCn),
                      general: card,
                      chineseText: _chinese
                          ? skill.descriptionCn.isNotEmpty
                          : skill.descriptionEn.isEmpty,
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
          ],
        ),
      ),
    );
  }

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
      if (card.subCategoryEn != null || card.subCategoryCn != null)
        _text(card.subCategoryEn ?? '', card.subCategoryCn ?? ''),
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
    faq: card.faq,
    references: _referenceSection(card),
    horizontal: card.isHorizontal,
  );

  List<Widget> _faq(
    List<Map<String, String>> entries, {
    bool showHeading = true,
    GeneralCard? general,
  }) => [
    if (showHeading && entries.isNotEmpty)
      Padding(
        key: _faqKey,
        padding: const EdgeInsets.only(top: 27, bottom: 12),
        child: _librarySectionHeading(
          _chinese ? '常见问答' : 'FAQ & rulings',
          icon: Icons.question_answer_outlined,
          tint: WebTint.peach,
        ),
      ),
    for (final (index, entry) in entries.indexed) ...[
      const Divider(height: 1),
      ExpansionTile(
        key: _rulingKeys.putIfAbsent(index, GlobalKey.new),
        controller: _rulingControllers.putIfAbsent(index, ExpansibleController.new),
        leading: Icon(
          Icons.question_answer_outlined,
          color: WebTint.peach.ink(context),
          size: 19,
        ),
        tilePadding: const EdgeInsets.symmetric(horizontal: 8),
        childrenPadding: const EdgeInsetsDirectional.fromSTEB(16, 0, 12, 12),
        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        shape: const Border(),
        collapsedShape: const Border(),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _body(
              _text(entry['q_en'] ?? '', entry['q_cn'] ?? ''),
              general: general,
              bottomPadding: 0,
              textStyle: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
                height: 1.35,
              ),
            ),
            if (_bilingual)
              _body(
                _chinese ? entry['q_en'] ?? '' : entry['q_cn'] ?? '',
                general: general,
                chineseText: !_chinese,
                bottomPadding: 0,
                textStyle: const TextStyle(fontSize: 13),
              ),
          ],
        ),
        children: [
          _body(
            _text(entry['a_en'] ?? '', entry['a_cn'] ?? ''),
            general: general,
          ),
          if (_bilingual)
            _body(
              _chinese ? entry['a_en'] ?? '' : entry['a_cn'] ?? '',
              general: general,
              chineseText: !_chinese,
            ),
        ],
      ),
    ],
  ];

  List<Widget> _rule(CodexEntryDTO entry) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final colors = theme.colorScheme;
    final accent = AppTheme.codexChapterAccent(entry.chapter, dark);
    final title = _text(
      entry.termEn.isEmpty ? entry.sectionTitleEn : entry.termEn,
      entry.termCn.isEmpty ? entry.sectionTitleCn : entry.termCn,
    );
    final timeline = entry.id == 'flow_3_1_turn_flow';
    final definition = _text(entry.definitionEn, entry.definitionCn);
    return [
      Container(
        padding: const EdgeInsets.fromLTRB(16, 9, 16, 16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: LinearGradient(
            colors: [
              Color.alphaBlend(accent.withValues(alpha: .12), colors.surface),
              theme.scaffoldBackgroundColor,
            ],
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (widget.onRuleIndex != null)
              Wrap(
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
                      textAlign: TextAlign.start,
                    ),
                  ),
                ],
              )
            else
              Text(entry.sectionNum, style: theme.textTheme.labelLarge),
            Semantics(
              header: true,
              child: Text(
                title,
                style: theme.textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  height: 1.12,
                ),
              ),
            ),
            if (definition.isNotEmpty) ...[
              const SizedBox(height: 11),
              _body(definition, references: true),
            ],
          ],
        ),
      ),
      const SizedBox(height: 15),
      if (entry.roleDistribution.isNotEmpty) _roleDistribution(entry),
      for (final block in entry.rules)
        Container(
          padding: const EdgeInsets.fromLTRB(13, 9, 6, 2),
          decoration: BoxDecoration(
            border: BorderDirectional(
              start: BorderSide(
                color: timeline ? accent.withValues(alpha: .58) : colors.outlineVariant,
                width: timeline ? 2 : 1,
              ),
              bottom: BorderSide(color: colors.outlineVariant.withValues(alpha: .5)),
            ),
          ),
          child: CodexRuleBlockWidget(
            block: block,
            chapter: entry.chapter,
            showChinese: _chinese,
            isDark: dark,
            readingStyle: theme.textTheme.bodyLarge?.copyWith(height: 1.55),
            examplesLabel: _chinese ? '示例' : 'Examples',
          ),
        ),
      for (final role in entry.roles) ...[
        _heading(_text(role.roleEn, role.roleCn)),
        _body(_text(role.goalEn, role.goalCn)),
        if (role.hasTips) _body(_text(role.tipsEn, role.tipsCn)),
      ],
    ];
  }

  Widget _roleDistribution(CodexEntryDTO entry) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    Widget cell(String text, {bool heading = false}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 2),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: heading
            ? theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w800)
            : theme.textTheme.bodyMedium?.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Table(
          defaultVerticalAlignment: TableCellVerticalAlignment.middle,
          border: TableBorder(
            horizontalInside: BorderSide(color: colors.outlineVariant),
          ),
          children: [
            TableRow(
              decoration: BoxDecoration(
                color: Color.alphaBlend(
                  const Color(0xFFC08E3A).withValues(alpha: .15),
                  colors.surface,
                ),
              ),
              children: [
                for (final label in _chinese
                    ? const ['人数', '主公', '忠臣', '反贼', '内奸']
                    : const ['Players', 'Lord', 'Loyalist', 'Rebel', 'Spy'])
                  cell(label, heading: true),
              ],
            ),
            for (final (i, group) in entry.roleDistribution.indexed)
              for (final (j, option) in group.options.indexed)
                TableRow(
                  decoration: BoxDecoration(
                    color: i.isEven ? colors.surface : colors.surfaceContainer,
                  ),
                  children: [
                    cell(j == 0 ? '${group.players}' : ''),
                    cell('${option.lord}'),
                    cell('${option.loyalist}'),
                    cell('${option.rebel}'),
                    cell('${option.spy}'),
                  ],
                ),
          ],
        ),
      ),
    );
  }

}

class _ArtworkViewer extends StatefulWidget {
  const _ArtworkViewer({required this.path, required this.title, required this.horizontal});
  final String path;
  final String title;
  final bool horizontal;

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
                          child: RotatedBox(
                            quarterTurns: widget.horizontal ? 1 : 0,
                            child: WebArtwork(widget.path, alignment: Alignment.center),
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

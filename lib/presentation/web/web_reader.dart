import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/services/pin_service.dart';
import '../../core/theme/app_theme.dart';
import '../../features/codex/data/models/codex_entry_dto.dart';
import '../../features/codex/data/repository/codex_loader.dart';
import '../../features/generals/data/models/general_card.dart';
import '../../features/generals/data/repository/general_loader.dart';
import '../../features/library/data/models/library_dto.dart';
import '../../features/library/data/repository/library_loader.dart';
import '../../features/search/domain/reference_search_index.dart';
import '../../features/reference/services/resolver_service.dart';
import '../shared/reference_text.dart';
import '../shared/codex_rule_block_widget.dart';
import 'web_language.dart';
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
    this.toolbarActions = const [],
  });

  final WebLocation location;
  final VoidCallback? onBack;
  final ValueChanged<int>? onSkill;
  final ValueChanged<String>? onEdition;
  final void Function(CodexEntryDTO, bool)? onRuleIndex;
  final List<Widget> toolbarActions;

  @override
  State<WebReader> createState() => _WebReaderState();
}

class _WebReaderState extends State<WebReader> {
  late Future<Object?> _entry = _load();
  final _scroll = ScrollController();
  final _skillKeys = <int, GlobalKey>{};
  int? _lastTarget;
  bool _jumped = false;
  bool _bilingual = false;
  bool _showTerms = false;
  GeneralCard? _compare;
  late final _allGenerals = GeneralLoader().getGenerals();
  bool get _chinese => context.chinese;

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
          if (entry is GeneralCard) _revealSkill(entry);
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
                        label: const WebLabel('Back'),
                      ),
                    const Spacer(),
                    ...widget.toolbarActions,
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
                      child: const WebLabel(
                        'Could not load this reference. Retry',
                      ),
                    ),
                  ),
                  _ when entry == null => const Center(
                    child: WebLabel('Reference unavailable.'),
                  ),
                  _ => Scrollbar(
                    controller: _scroll,
                    child: ListView(
                      controller: _scroll,
                      padding: const EdgeInsets.fromLTRB(22, 22, 22, 32),
                      children: [
                        Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 676),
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

  Widget _heading(String value) {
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
  }

  Widget _body(String value, {GeneralCard? general, bool references = false}) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: ReferenceText(
        text: value,
        style: theme.textTheme.bodyLarge?.copyWith(
          height: 1.58,
          fontWeight: FontWeight.w400,
          letterSpacing: 0,
        ),
        isDark: theme.brightness == Brightness.dark,
        isChineseText: _chinese,
        onReferenceTap: !references && general == null
            ? null
            : (text, chinese) => _openReference(text, chinese, general),
      ),
    );
  }

  Future<void> _openReference(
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
    if (!mounted || widget.location.uri != originalLocation) return;
    final source = text.startsWith('「')
        ? general?.skills
              .where(
                (skill) => (chinese ? skill.descriptionCn : skill.descriptionEn)
                    .contains(text),
              )
              .firstOrNull
        : null;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(bare),
        content: SizedBox(
          width: 400,
          child: SingleChildScrollView(
            child: SelectionArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final ref in resolved.where(
                    (ref) => ref.id != null,
                  )) ...[
                    Text(
                      context.name(ref.nameEn, ref.nameCn),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    if (ref.range case final range?)
                      Text(context.chinese ? '攻击范围 $range' : 'Range $range'),
                    for (final line
                        in context.chinese
                            ? ref.effectCn ?? ref.effectEn ?? const <String>[]
                            : ref.effectEn ?? ref.effectCn ?? const <String>[])
                      _body(line),
                    if (ref.descriptionEn != null || ref.descriptionCn != null)
                      _body(
                        context.name(
                          ref.descriptionEn ?? '',
                          ref.descriptionCn ?? '',
                        ),
                      ),
                  ],
                  if (resolved.every((ref) => ref.id == null))
                    if (source != null) ...[
                      Text(
                        context.name(source.nameEn, source.nameCn),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      _body(
                        context.name(
                          source.descriptionEn,
                          source.descriptionCn,
                        ),
                      ),
                    ] else
                      const WebLabel('Reference unavailable.'),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const WebLabel('Close'),
          ),
        ],
      ),
    );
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

  Widget _tag(String text) {
    final theme = Theme.of(context);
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

  List<Widget> _general(GeneralCard card) => [
    _header(
      card.nameEn,
      card.nameCn,
      [
        context.name(card.faction, card.factionCn),
        context.name(card.expansion.labelEn, card.expansion.labelCn),
        if (card.health > 0)
          _chinese ? '${card.health} 点体力' : '${card.health} HP',
      ],
      id: card.id,
      image: card.imagePath,
      accent: AppTheme.factionColor(card.faction),
    ),
    _readerTools(card),
    if (_compare case final other?) _comparison(card, other),
    if (_showTerms)
      _terms(card)
    else ...[
      if (card.skills.isNotEmpty) _heading(context.tr('Skills')),
      if (card.skills.length > 3 && widget.onSkill != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Wrap(
            spacing: 7,
            runSpacing: 3,
            children: [
              for (final (index, skill) in card.skills.indexed)
                ActionChip(
                  label: Text(_text(skill.nameEn, skill.nameCn)),
                  onPressed: () {
                    if (index == widget.location.skillIndex) {
                      _jumped = false;
                      _revealSkill(card);
                    } else {
                      widget.onSkill!(index);
                    }
                  },
                ),
            ],
          ),
        ),
      for (final (index, _) in card.skills.indexed) _skill(card, index),
      if (card.referenceTokens.isNotEmpty) ...[
        _heading(context.tr('Tokens')),
        for (final token in card.referenceTokens)
          Text(
            _text(token['name_en'] ?? '', token['name_cn'] ?? ''),
            style: Theme.of(context).textTheme.titleSmall,
          ),
      ],
      ..._faq(card.faq),
    ],
  ];

  Widget _readerTools(GeneralCard card) => FutureBuilder<List<GeneralCard>>(
    future: _allGenerals,
    builder: (context, snapshot) {
      final editions = (snapshot.data ?? <GeneralCard>[])
          .where(
            (other) =>
                card.standardId.isNotEmpty &&
                other.standardId == card.standardId,
          )
          .toList();
      return Padding(
        padding: const EdgeInsets.only(top: 16, bottom: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (editions.length > 1) ...[
              Text(
                _chinese ? '选择版本' : 'Rules version',
                style: Theme.of(context).textTheme.labelLarge,
              ),
              const SizedBox(height: 6),
              DropdownButtonFormField<String>(
                initialValue: card.id,
                isExpanded: true,
                decoration: const InputDecoration(isDense: true),
                items: [
                  for (final edition in editions)
                    DropdownMenuItem(
                      value: edition.id,
                      child: Text(
                        '${context.name(edition.expansion.labelEn, edition.expansion.labelCn)} · ${context.name(edition.nameEn, edition.nameCn)} · ${edition.id}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (id) {
                  if (id != null && id != card.id) widget.onEdition?.call(id);
                },
              ),
              TextButton.icon(
                onPressed: () async {
                  final id = await showDialog<String>(
                    context: context,
                    builder: (context) => SimpleDialog(
                      title: Text(_chinese ? '选择对比版本' : 'Compare editions'),
                      children: [
                        for (final edition in editions.where(
                          (e) => e.id != card.id,
                        ))
                          SimpleDialogOption(
                            onPressed: () => Navigator.pop(context, edition.id),
                            child: Text(
                              '${context.name(edition.expansion.labelEn, edition.expansion.labelCn)} · ${context.name(edition.nameEn, edition.nameCn)} · ${edition.id}',
                            ),
                          ),
                      ],
                    ),
                  );
                  if (mounted && id != null) {
                    setState(
                      () => _compare = editions.firstWhere((e) => e.id == id),
                    );
                  }
                },
                icon: const Icon(Icons.compare_arrows),
                label: Text(_chinese ? '对比版本' : 'Compare editions'),
              ),
            ],
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                FilterChip(
                  label: Text(_chinese ? '双语' : 'Bilingual'),
                  selected: _bilingual,
                  onSelected: (value) => setState(() => _bilingual = value),
                ),
                ChoiceChip(
                  label: Text(_chinese ? '技能' : 'Skills'),
                  selected: !_showTerms,
                  onSelected: (_) => setState(() => _showTerms = false),
                ),
                ChoiceChip(
                  label: Text(_chinese ? '游戏术语' : 'Game terms'),
                  selected: _showTerms,
                  onSelected: (_) => setState(() => _showTerms = true),
                ),
              ],
            ),
          ],
        ),
      );
    },
  );

  Widget _comparison(GeneralCard card, GeneralCard other) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                _chinese ? '版本对比' : 'Edition comparison',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            IconButton(
              tooltip: context.tr('Close'),
              onPressed: () => setState(() => _compare = null),
              icon: const Icon(Icons.close),
            ),
          ],
        ),
        LayoutBuilder(
          builder: (context, size) {
            Widget column(GeneralCard edition) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '${context.name(edition.expansion.labelEn, edition.expansion.labelCn)} · ${edition.id}',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                for (final skill in edition.skills) ...[
                  const SizedBox(height: 12),
                  Text(
                    _text(skill.nameEn, skill.nameCn),
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  _body(_text(skill.descriptionEn, skill.descriptionCn)),
                  if (_bilingual)
                    _body(_chinese ? skill.descriptionEn : skill.descriptionCn),
                ],
              ],
            );
            return size.maxWidth >= 600
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: column(card)),
                      const SizedBox(width: 20),
                      Expanded(child: column(other)),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      column(card),
                      const Divider(height: 32),
                      column(other),
                    ],
                  );
          },
        ),
        const Divider(height: 24),
      ],
    ),
  );

  Widget _terms(GeneralCard card) => _termList(
    ResolverService().resolveGeneralSkills(card.skills, isChinese: _chinese),
  );

  Widget _libraryTerms(LibraryDTO card) => _termList(
    ResolverService().resolveLibraryEffects(
      _chinese ? card.effectCn : card.effectEn,
      isChinese: _chinese,
    ),
  );

  Widget _termList(Future<List<ResolvedReference>> future) =>
      FutureBuilder<List<ResolvedReference>>(
        future: future,
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            if (snapshot.hasError)
              return const WebLabel('Reference unavailable.');
            return const LinearProgressIndicator();
          }
          if (snapshot.data!.isEmpty) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Text(_chinese ? '没有相关术语。' : 'No referenced terms.'),
            );
          }
          return Column(
            children: [
              for (final ref in snapshot.data!)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(context.name(ref.nameEn, ref.nameCn)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _openReference(
                    ref.type == ReferenceType.skill
                        ? '〖${context.name(ref.nameEn, ref.nameCn)}〗'
                        : ref.type == ReferenceType.token
                        ? '「${context.name(ref.nameEn, ref.nameCn)}」'
                        : _chinese
                        ? '【${ref.nameCn}】'
                        : '[${ref.nameEn}]',
                    _chinese,
                    null,
                  ),
                ),
            ],
          );
        },
      );

  Widget _skill(GeneralCard card, int index) {
    final skill = card.skills[index];
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final kind = _chinese ? skill.skillType.labelCn : skill.skillType.labelEn;
    final selected = widget.location.skillIndex == index;
    return Column(
      key: _skillKeys.putIfAbsent(index, GlobalKey.new),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Divider(height: 1),
        const SizedBox(height: 12),
        AnimatedContainer(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 160),
          padding: const EdgeInsets.only(left: 10, right: 1),
          decoration: BoxDecoration(
            color: selected ? colors.primaryContainer : null,
            border: Border(
              left: BorderSide(
                width: 3,
                color: selected ? colors.primary : Colors.transparent,
              ),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 9,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Semantics(
                      header: true,
                      label: _text(skill.nameEn, skill.nameCn),
                      excludeSemantics: true,
                      child: Text(
                        _text(skill.nameEn, skill.nameCn),
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (kind.isNotEmpty) _tag(kind),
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
        ),
        const SizedBox(height: 7),
        _body(_text(skill.descriptionEn, skill.descriptionCn), general: card),
        if (_bilingual &&
            skill.descriptionEn.isNotEmpty &&
            skill.descriptionCn.isNotEmpty)
          _body(
            _chinese ? skill.descriptionEn : skill.descriptionCn,
            general: card,
          ),
        const SizedBox(height: 16),
      ],
    );
  }

  List<Widget> _card(LibraryDTO card) => [
    _header(
      card.nameEn,
      card.nameCn,
      [
        _text(card.categoryEn, card.categoryCn),
        if (card.range case final range?)
          _chinese ? '攻击范围 $range' : 'Range $range',
      ],
      image: card.imagePath,
      accent: AppTheme.categoryColor(
        card.categoryEn,
        Theme.of(context).brightness == Brightness.dark,
      ),
    ),
    Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Wrap(
        spacing: 8,
        children: [
          FilterChip(
            label: Text(_chinese ? '双语' : 'Bilingual'),
            selected: _bilingual,
            onSelected: (value) => setState(() => _bilingual = value),
          ),
          ChoiceChip(
            label: Text(_chinese ? '效果' : 'Effect'),
            selected: !_showTerms,
            onSelected: (_) => setState(() => _showTerms = false),
          ),
          ChoiceChip(
            label: Text(_chinese ? '游戏术语' : 'Game terms'),
            selected: _showTerms,
            onSelected: (_) => setState(() => _showTerms = true),
          ),
        ],
      ),
    ),
    if (_showTerms)
      _libraryTerms(card)
    else ...[
      _heading(_chinese ? '效果' : 'Effect'),
      const Divider(height: 1),
      const SizedBox(height: 13),
      for (
        var i = 0;
        i <
            (card.effectEn.length > card.effectCn.length
                ? card.effectEn.length
                : card.effectCn.length);
        i++
      ) ...[
        if (i < (_chinese ? card.effectCn : card.effectEn).length)
          _body((_chinese ? card.effectCn : card.effectEn)[i], references: true)
        else if (i < (_chinese ? card.effectEn : card.effectCn).length)
          _body(
            (_chinese ? card.effectEn : card.effectCn)[i],
            references: true,
          ),
        if (_bilingual && i < card.effectEn.length && i < card.effectCn.length)
          _body(
            (_chinese ? card.effectEn : card.effectCn)[i],
            references: true,
          ),
      ],
      ..._faq(card.faq),
    ],
  ];

  List<Widget> _faq(List<Map<String, String>> entries) => [
    if (entries.isNotEmpty)
      _heading(
        _chinese ? '常见问题 · ${entries.length}' : 'FAQ · ${entries.length}',
      ),
    for (final (index, entry) in entries.indexed) ...[
      const Divider(height: 1),
      ExpansionTile(
        key: ValueKey(index),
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
              style: Theme.of(
                context,
              ).textTheme.titleSmall?.copyWith(height: 1.35),
            ),
            if (_bilingual)
              Text(
                _chinese ? entry['q_en'] ?? '' : entry['q_cn'] ?? '',
                style: Theme.of(context).textTheme.bodySmall,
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

  void _showError() => ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(content: WebLabel('Could not update the pin.')),
  );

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
    tooltip: context.tr(_pinned == true ? 'Unpin' : 'Pin to Home'),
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

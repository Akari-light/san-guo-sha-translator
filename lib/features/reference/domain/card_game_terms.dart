/// A term points to the exact part of the current printing that explains why
/// it matters. The reader supplies the same bilingual sources in either locale.
typedef GameTermSource = ({
  (String, String) label,
  String en,
  String cn,
  String anchor,
});

typedef CardGameTerm = ({
  String nameEn,
  String nameCn,
  String detailEn,
  String detailCn,
  GameTermSource source,
});

const _topics = [
  (
    r'\blast resort\b|背水',
    'Last Resort',
    '背水',
    'You can choose Last Resort only if you can carry out its consequence. Resolve the other listed options in order before applying that consequence.',
    '能够执行背水的后果时才可选择背水。依次执行其余选项，再执行背水的后果。',
  ),
  (
    r'\bcooperation\b|协力|協力',
    'Cooperation',
    '协力',
    'Choose a shared goal with another character: deal at least 4 damage, draw at least 8 cards, discard cards of all four suits, or use or play cards of all four suits. Combine your progress until the skill’s deadline. If you meet the goal, resolve the reward specified by the skill.',
    '与另一名角色选择一项共同目标：合计造成至少4点伤害、摸至少8张牌、弃置四种花色的牌，或使用或打出四种花色的牌。在技能规定的时限内合计进度，达成后结算该技能的协力奖励。',
  ),
  (
    r'\b(?:use or play|played in response during (?:a )?\[duel\])|\[duel\].{0,40}played|使用或打出|决斗.{0,16}打出|決鬥.{0,16}打出',
    'Use / Play',
    '使用 / 打出',
    'Using a card starts its use resolution. Playing a card supplies it when an effect asks for it, without starting use resolution. For example, you use [Dodge] against [Kill], and play [Kill] during a [Duel].',
    '使用牌会进行使用结算；打出牌是按规则或效果的要求提供牌，不进行使用结算。例如，应对【杀】时使用【闪】；结算【决斗】时打出【杀】。',
  ),
  (
    r'\b(?:lose|loses|losing|lost) (?:\d+ |[xyz] )?hp\b|失去.{0,8}点体力|失去.{0,8}點體力',
    'HP / damage',
    '体力 / 伤害',
    'Losing HP does not create a damage event, so it does not trigger skills that require taking damage. Recovery stops at your Max HP.',
    '失去体力不会产生伤害事件，因此不会触发要求受到伤害的技能。回复体力不能使体力值超过体力上限。',
  ),
  (
    r'\battack range\b|\bdistance (?:to|from|between|restriction|limit|\d)\b|攻击范围|攻擊範圍|距离|距離',
    'Distance / Attack Range',
    '距离 / 攻击范围',
    'Distance is measured between two characters. Attack Range is how far your [Kill] can normally reach. Cards and skills can modify them.',
    '距离是两名角色之间的距离。攻击范围决定你的【杀】通常能指定多远的目标。牌和技能可以改变它们。',
  ),
  (
    r'\blocked skill\b|锁定技|鎖定技',
    'Locked Skill',
    '锁定技',
    'Apply a Locked Skill when its conditions are met. Follow the full skill text to determine exactly what happens.',
    '满足条件时须执行锁定技。具体操作以完整的技能描述为准。',
  ),
  (
    r'\blord skill\b|主公技',
    'Lord Skill',
    '主公技',
    'In Identity mode, you can use a Lord Skill when you are the Lord. Follow the rules of the selected mode.',
    '身份模式中，角色为主公时可以使用主公技。其他模式按该模式的规则执行。',
  ),
  (
    r'\b(?:substitute|replace and keep)\b|代替.{0,8}判定|替换.{0,8}判定|替換.{0,8}判定',
    'Substitute / Replace and keep',
    '代替 / 替换',
    'In both cases the new card takes the old card’s place. Substitute moves the old card to the Discard Pile. Replace and keep adds it to your hand.',
    '两种操作都将新牌置入旧牌所在的区域。代替时，旧牌置入弃牌堆；替换时，旧牌加入你的手牌。',
  ),
  (
    r'\b(?:show (?:it|them|your hand|a card|the card|\d+ cards)|reveal (?:it|them|the top|a card|the card|\d+ cards))\b|展示.{0,8}(?:手牌|张牌|張牌)|亮出.{0,8}(?:牌|堆顶|堆頂)',
    'Show / Reveal',
    '展示 / 亮出',
    'A shown card returns to its prior visibility after everyone sees it. A revealed card stays face up. A card revealed from the top of the Draw Pile moves into the Processing Zone.',
    '展示的牌供所有人查看后恢复原来的可见状态。亮出的牌保持正面朝上；从牌堆顶亮出的牌置入处理区。',
  ),
  (
    r'\bhand limit\b|手牌上限',
    'Hand Limit',
    '手牌上限',
    'Your Hand Limit is normally your current HP. In your Discard Phase, discard down to that limit. Follow any card or skill effects that change it.',
    '手牌上限通常等于当前体力值。弃牌阶段将手牌弃至该上限。牌或技能可以改变上限。',
  ),
];


final _matchers = [
  for (final topic in _topics) RegExp(topic.$1, caseSensitive: false),
];

List<CardGameTerm> cardGameTerms(
  String cardId,
  List<GameTermSource> sources,
) {
  final result = <CardGameTerm>[];
  void add(GameTermSource source, String en, String cn, String body, String text) {
    result.add((
      nameEn: en,
      nameCn: cn,
      detailEn: body,
      detailCn: text,
      source: source,
    ));
  }

  // These explanations already live on their source printing.
  for (final source in sources) {
    switch ((cardId, source.label.$1)) {
      case ('MO_QUN003', 'What is Demonization?'):
        add(source, 'Demonization', '入魔', source.en, source.cn);
      case ('MO_QUN003', 'What is an 「Alluring」 card?'):
        add(source, 'Alluring cards', '「倾世」牌', source.en, source.cn);
      case ('LE006', 'Berserk Rage') when source.en.contains('「Fury」'):
        add(source, 'Fury', '「暴怒」', source.en, source.cn);
    }
  }

  for (final (index, (_, en, cn, detailEn, detailCn)) in _topics.indexed) {
    // Basic Kill's English response wording is still under translation QA.
    if (cardId == 'basic_kill' && en == 'Use / Play') continue;
    final matcher = _matchers[index];
    final source = sources.where((source) {
      return matcher.hasMatch(source.en) || matcher.hasMatch(source.cn);
    }).firstOrNull;
    if (source != null) add(source, en, cn, detailEn, detailCn);
  }
  return result;
}

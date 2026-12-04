import 'package:flutter/material.dart';

import 'web_language.dart';

const _topics = [
  (
    'Last Resort',
    '背水',
    'You can choose Last Resort only if you can carry out its consequence. Resolve the other listed options in order before applying that consequence.',
    '能够执行背水的后果时才可选择背水。依次执行其余选项，再执行背水的后果。',
  ),
  (
    'Cooperation',
    '协力',
    'Choose a shared goal with another character: deal at least 4 damage, draw at least 8 cards, discard cards of all four suits, or use or play cards of all four suits. Combine your progress until the skill’s deadline. If you meet the goal, resolve the reward specified by the skill.',
    '与另一名角色选择一项共同目标：合计造成至少4点伤害、摸至少8张牌、弃置四种花色的牌，或使用或打出四种花色的牌。在技能规定的时限内合计进度，达成后结算该技能的协力奖励。',
  ),
  (
    'Use / Play',
    '使用 / 打出',
    'Using a card starts its use resolution. Playing a card supplies it when an effect asks for it, without starting use resolution. For example, you use [Dodge] against [Kill], and play [Kill] during a [Duel].',
    '使用牌会进行使用结算；打出牌是按规则或效果的要求提供牌，不进行使用结算。例如，应对【杀】时使用【闪】；结算【决斗】时打出【杀】。',
  ),
  (
    'HP / damage',
    '体力 / 伤害',
    'Losing HP does not create a damage event, so it does not trigger skills that require taking damage. Recovery stops at your Max HP.',
    '失去体力不会产生伤害事件，因此不会触发要求受到伤害的技能。回复体力不能使体力值超过体力上限。',
  ),
  (
    'Distance / Attack Range',
    '距离 / 攻击范围',
    'Distance is measured between two characters. Attack Range is how far your [Kill] can normally reach. Cards and skills can modify them.',
    '距离是两名角色之间的距离。攻击范围决定你的【杀】通常能指定多远的目标。牌和技能可以改变它们。',
  ),
  (
    'Locked Skill',
    '锁定技',
    'Apply a Locked Skill when its conditions are met. Follow the full skill text to determine exactly what happens.',
    '满足条件时须执行锁定技。具体操作以完整的技能描述为准。',
  ),
  (
    'Lord Skill',
    '主公技',
    'In Identity mode, you can use a Lord Skill when you are the Lord. Follow the rules of the selected mode.',
    '身份模式中，角色为主公时可以使用主公技。其他模式按该模式的规则执行。',
  ),
  (
    'Substitute / Replace and keep',
    '代替 / 替换',
    'In both cases the new card takes the old card’s place. Substitute moves the old card to the Discard Pile. Replace and keep adds it to your hand.',
    '两种操作都将新牌置入旧牌所在的区域。代替时，旧牌置入弃牌堆；替换时，旧牌加入你的手牌。',
  ),
  (
    'Show / Reveal',
    '展示 / 亮出',
    'A shown card returns to its prior visibility after everyone sees it. A revealed card stays face up. A card revealed from the top of the Draw Pile moves into the Processing Zone.',
    '展示的牌供所有人查看后恢复原来的可见状态。亮出的牌保持正面朝上；从牌堆顶亮出的牌置入处理区。',
  ),
  (
    'Hand Limit',
    '手牌上限',
    'Your Hand Limit is normally your current HP. In your Discard Phase, discard down to that limit. Follow any card or skill effects that change it.',
    '手牌上限通常等于当前体力值。弃牌阶段将手牌弃至该上限。牌或技能可以改变上限。',
  ),
];

/// Topic selection follows the reference companion's reading guide.
class WebGameTerms extends StatelessWidget {
  const WebGameTerms({super.key, required this.onClose});

  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      color: theme.colorScheme.surfaceContainer,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: theme.dividerColor),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 9),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    context.chinese ? '用语说明' : 'A little clarity',
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  onPressed: onClose,
                  tooltip: context.chinese ? '关闭游戏术语' : 'Close game terms',
                  icon: const Icon(Icons.close, size: 20),
                ),
              ],
            ),
            for (final (en, cn, explanation, chinese) in _topics) ...[
              const Divider(height: 1),
              ExpansionTile(
                key: PageStorageKey('game-term-$en'),
                tilePadding: EdgeInsets.zero,
                childrenPadding: const EdgeInsets.fromLTRB(8, 0, 10, 12),
                shape: const Border(),
                collapsedShape: const Border(),
                title: Text('$en  $cn', style: theme.textTheme.bodyMedium),
                children: [
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(context.chinese ? chinese : explanation),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

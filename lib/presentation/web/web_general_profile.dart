import 'package:flutter/material.dart';

import '../../features/generals/data/models/general_card.dart';
import '../../features/generals/data/models/skin_dto.dart';
import 'web_language.dart';
import 'web_style.dart';

class WebGeneralProfile extends StatelessWidget {
  const WebGeneralProfile({
    super.key,
    required this.card,
    required this.skins,
    required this.skin,
    required this.onSkin,
  });

  final GeneralCard card;
  final Future<List<SkinDTO>>? skins;
  final SkinDTO? skin;
  final ValueChanged<SkinDTO?> onSkin;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final gender = switch (card.gender) {
      'Female' => context.chinese ? '女' : 'Female',
      'Male' => context.chinese ? '男' : 'Male',
      _ => card.gender,
    };
    final traits = context.chinese
        ? (card.traitsCn.isNotEmpty ? card.traitsCn : card.traitsEn)
        : (card.traitsEn.isNotEmpty ? card.traitsEn : card.traitsCn);
    final isGeneral = card.health > 0 || card.gender.isNotEmpty;
    if (!isGeneral && traits.isEmpty && skins == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 11, bottom: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isGeneral)
            Wrap(
              spacing: 16,
              runSpacing: 8,
              children: [
                if (card.health > 0)
                  _stat(
                    context,
                    context.chinese ? '体力' : 'Health',
                    context.chinese ? '${card.health} 点' : '${card.health} HP',
                    [
                      for (var i = 0; i < card.health; i++)
                        const Icon(Icons.circle, size: 9, color: Color(0xFFE15D62)),
                    ],
                  ),
                _stat(
                  context,
                  context.chinese ? '战力' : 'Power',
                  '${card.powerIndex.toStringAsFixed(card.powerIndex % 1 == 0 ? 0 : 1)}/5',
                  [
                    for (var i = 0; i < 5; i++)
                      Icon(
                        card.powerIndex >= i + 1
                            ? Icons.star_rounded
                            : card.powerIndex >= i + .5
                            ? Icons.star_half_rounded
                            : Icons.star_outline_rounded,
                        size: 16,
                        color: WebTint.amber.ink(context),
                      ),
                  ],
                ),
                if (gender.isNotEmpty)
                  _stat(context, context.chinese ? '性别' : 'Gender', gender, const []),
              ],
            ),
          if (traits.isNotEmpty) ...[
            if (isGeneral) const SizedBox(height: 10),
            _label(context, context.chinese ? '特征' : 'Traits'),
            const SizedBox(height: 5),
            Wrap(
              spacing: 5,
              runSpacing: 5,
              children: [
                for (final trait in traits)
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      child: Text(trait, style: theme.textTheme.labelMedium),
                    ),
                  ),
              ],
            ),
          ],
          FutureBuilder(
            future: skins,
            builder: (context, snapshot) {
              final options = snapshot.data;
              if (options == null || options.isEmpty) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.only(top: 11),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _label(context, context.chinese ? '皮肤' : 'Skins'),
                    const SizedBox(height: 5),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        _skinTile(context, null),
                        for (final option in options) _skinTile(context, option),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _label(BuildContext context, String label) {
    final theme = Theme.of(context);
    return Text(
      label,
      style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
    );
  }

  Widget _stat(BuildContext context, String label, String value, List<Widget> icons) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _label(context, label),
          const SizedBox(height: 3),
          Wrap(
            spacing: 4,
            runSpacing: 2,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (icons.isNotEmpty)
                ExcludeSemantics(child: Wrap(spacing: 2, children: icons)),
              Text(value, style: Theme.of(context).textTheme.labelLarge),
            ],
          ),
        ],
      );

  Widget _skinTile(BuildContext context, SkinDTO? option) {
    final theme = Theme.of(context);
    final selected = option?.id == skin?.id;
    final label = option == null
        ? (context.chinese ? '原版插画' : 'Base artwork')
        : context.name(option.nameEn, option.nameCn);
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      onTap: () => onSkin(option),
      child: Tooltip(
        message: label,
        child: Material(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
            side: BorderSide(
              color: selected ? theme.colorScheme.primary : theme.dividerColor,
              width: selected ? 2 : 1,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => onSkin(option),
            child: SizedBox(
              width: 42,
              height: 54,
              child: Padding(
                padding: const EdgeInsets.all(2),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(5),
                  child: WebArtwork(option?.imagePath ?? card.imagePath, fit: BoxFit.cover),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

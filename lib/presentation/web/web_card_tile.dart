import 'package:flutter/material.dart';

import '../../core/models/expansion.dart';
import '../../core/services/pin_service.dart';
import '../../core/theme/app_theme.dart';
import '../../features/generals/data/models/general_card.dart';
import '../../features/library/data/models/library_dto.dart';
import 'web_language.dart';
import 'web_pin_button.dart';
import 'web_style.dart';

class WebCardTileData {
  const WebCardTileData._({
    required this.id,
    required this.english,
    required this.chinese,
    required this.image,
    required this.group,
    this.expansion,
  });

  WebCardTileData.fromGeneral(GeneralCard card)
    : this._(
        id: card.id,
        english: card.nameEn,
        chinese: card.nameCn,
        image: card.imagePath,
        group: card.faction,
        expansion: card.expansion,
      );

  WebCardTileData.fromLibrary(LibraryDTO card)
    : this._(
        id: card.id,
        english: card.nameEn,
        chinese: card.nameCn,
        image: card.imagePath,
        group: card.categoryEn,
      );

  final String id;
  final String english;
  final String chinese;
  final String image;
  final String group;
  final Expansion? expansion;
}

class WebCardTile extends StatelessWidget {
  const WebCardTile({
    super.key,
    required this.item,
    required this.onTap,
    this.selected = false,
  });

  final WebCardTileData item;
  final VoidCallback onTap;
  final bool selected;

  static const artworkAspectRatio = 630 / 880;

  static double heightFor(
    double width,
    TextScaler textScaler, {
    required bool general,
  }) {
    final textScale = (textScaler.scale(16) / 16).clamp(1, 3);
    return width / artworkAspectRatio + (general ? 70 : 79) * textScale;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final name = context.name(item.english, item.chinese);
    final expansion = item.expansion;
    final general = expansion != null;
    final pinType = general ? PinType.general : PinType.library;
    final accent = general
        ? AppTheme.factionColor(item.group)
        : AppTheme.categoryColor(
            item.group,
            theme.brightness == Brightness.dark,
          );
    final expansionName = expansion == null
        ? null
        : context.name(expansion.labelEn, expansion.labelCn);
    final nameStyle = theme.textTheme.titleMedium?.copyWith(
      fontWeight: FontWeight.w700,
      height: 1.13,
    );
    return Material(
      color: selected
          ? colors.primaryContainer
          : Color.alphaBlend(accent.withValues(alpha: .055), colors.surface),
      shape: RoundedRectangleBorder(
        side: BorderSide(
          color: selected ? colors.primary : accent.withValues(alpha: .45),
        ),
        borderRadius: BorderRadius.circular(14),
      ),
      elevation: 1,
      shadowColor: colors.shadow.withValues(alpha: .15),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Semantics(
            button: true,
            selected: selected,
            child: InkWell(
              onTap: onTap,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AspectRatio(
                    aspectRatio: artworkAspectRatio,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        WebArtwork(
                          item.image,
                          fit: BoxFit.contain,
                          alignment: Alignment.center,
                        ),
                        Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: onTap,
                            excludeFromSemantics: true,
                            canRequestFocus: false,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        border: Border(
                          bottom: BorderSide(color: accent, width: 2.5),
                        ),
                      ),
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(10, 7, 10, general ? 6 : 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (expansion != null)
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Flexible(
                                    child: Padding(
                                      padding: const EdgeInsets.only(top: 3),
                                      child: Text(
                                        name,
                                        semanticsLabel: '$name, $expansionName',
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: nameStyle,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Tooltip(
                                    message: expansionName!,
                                    excludeFromSemantics: true,
                                    child: ExcludeSemantics(
                                      child: DecoratedBox(
                                        decoration: BoxDecoration(
                                          color: const Color(0xff191919),
                                          border: Border.all(
                                            color: Colors.white54,
                                            width: .5,
                                          ),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 9,
                                            vertical: 5,
                                          ),
                                          child: Text(
                                            expansion.badge,
                                            style: theme.textTheme.labelSmall?.copyWith(
                                              color: accent,
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                              height: 1.1,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              )
                            else ...[
                              Text(
                                name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: nameStyle,
                              ),
                              const SizedBox(height: 6),
                              DecoratedBox(
                                decoration: BoxDecoration(
                                  color: Color.alphaBlend(
                                    accent.withValues(alpha: .15),
                                    colors.surfaceContainer,
                                  ),
                                  borderRadius: BorderRadius.circular(5),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  child: Text(
                                    context.tr(item.group),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: colors.onSurface,
                                      fontWeight: FontWeight.w600,
                                      height: 1.1,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                            if (general) ...[
                              const Spacer(),
                              Align(
                                alignment: Alignment.centerRight,
                                child: Text(
                                  item.id,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    height: 1.1,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            top: 2,
            right: 2,
            child: WebPinButton(
              key: ValueKey((item.id, pinType)),
              id: item.id,
              type: pinType,
              artworkLabel: name,
            ),
          ),
        ],
      ),
    );
  }
}

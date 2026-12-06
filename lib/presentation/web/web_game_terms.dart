import 'package:flutter/material.dart';

import '../../features/reference/domain/card_game_terms.dart';
import 'web_language.dart';

class WebGameTerms extends StatelessWidget {
  const WebGameTerms({
    super.key,
    required this.terms,
    required this.onClose,
    required this.onSource,
  });

  final List<CardGameTerm> terms;
  final VoidCallback onClose;
  final ValueChanged<String> onSource;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final ochre = theme.brightness == Brightness.dark
        ? const Color(0xFFD4B895)
        : const Color(0xFF70501C);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Color.alphaBlend(
          const Color(0xFFC08E3A).withValues(alpha: .11),
          colors.surface,
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    context.chinese ? '游戏术语' : 'Game terms',
                    style: theme.textTheme.titleMedium?.copyWith(color: ochre),
                    semanticsLabel: context.chinese ? '卡牌相关术语' : 'Terms for this card',
                  ),
                ),
                IconButton(
                  onPressed: onClose,
                  tooltip: context.chinese ? '关闭游戏术语' : 'Close game terms',
                  icon: const Icon(Icons.close, size: 19),
                ),
              ],
            ),
            for (final term in terms) ...[
              const Divider(height: 14),
              Semantics(
                container: true,
                header: true,
                child: Text(
                  context.name(term.nameEn, term.nameCn),
                  style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              const SizedBox(height: 5),
              Text(
                context.name(term.detailEn, term.detailCn),
                style: theme.textTheme.bodyMedium?.copyWith(height: 1.55),
              ),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton(
                  onPressed: () => onSource(term.source.anchor),
                  child: Text(
                    context.name(term.source.label.$1, term.source.label.$2),
                    textAlign: TextAlign.start,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

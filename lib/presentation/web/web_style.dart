import 'package:flutter/material.dart';

import 'web_language.dart';

import '../../core/theme/app_theme.dart';

ThemeData webTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final mobile = dark ? AppTheme.darkTheme : AppTheme.lightTheme;
  final base = mobile.colorScheme;
  final colors = base.copyWith(
    primary: dark ? const Color(0xff8bc7f4) : base.primary,
    onPrimary: dark ? const Color(0xff07324c) : base.onPrimary,
    surfaceContainerLow: base.surface,
    surfaceContainerHighest: Color.alphaBlend(
      base.primary.withValues(alpha: dark ? .20 : .10),
      base.surface,
    ),
    outlineVariant: dark ? const Color(0xff454545) : base.outlineVariant,
    primaryContainer: Color.alphaBlend(
      base.primary.withValues(alpha: dark ? .27 : .11),
      base.surface,
    ),
    onPrimaryContainer: base.onSurface,
    secondaryContainer: Color.alphaBlend(
      base.primary.withValues(alpha: dark ? .23 : .10),
      base.surface,
    ),
    onSecondaryContainer: base.onSurface,
  );
  final text = mobile.textTheme;
  final focusColor = dark ? const Color(0xff79baff) : colors.primary;
  return mobile.copyWith(
    colorScheme: colors,
    dividerColor: colors.outlineVariant,
    focusColor: focusColor.withValues(alpha: .30),
    textTheme: text.copyWith(
      displaySmall: text.displaySmall?.copyWith(
        fontWeight: FontWeight.w800,
        letterSpacing: -1.7,
        height: 1.06,
      ),
      headlineSmall: text.headlineSmall?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -.5,
      ),
      titleLarge: text.titleLarge?.copyWith(fontWeight: FontWeight.w700),
      bodyLarge: text.bodyLarge?.copyWith(height: 1.55),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: colors.surfaceContainerLow,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: colors.outlineVariant),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: focusColor, width: 2),
      ),
    ),
  );
}

class WebArtwork extends StatelessWidget {
  const WebArtwork(
    this.path, {
    super.key,
    this.fit = BoxFit.contain,
    this.fallbackLabel,
    this.alignment = Alignment.topCenter,
  });
  final String? path;
  final BoxFit fit;
  final String? fallbackLabel;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    Widget fallback({bool missing = false}) => ColoredBox(
      color: Theme.of(context).colorScheme.surfaceContainerLow,
      child: Center(
        child: missing && fallbackLabel != null
            ? Padding(
                padding: const EdgeInsets.all(8),
                child: Text(fallbackLabel!, textAlign: TextAlign.center),
              )
            : const Icon(Icons.style_outlined),
      ),
    );
    return path == null
        ? fallback(missing: true)
        : Image.asset(
            path!,
            fit: fit,
            alignment: alignment,
            excludeFromSemantics: true,
            frameBuilder: (context, child, frame, synchronous) =>
                frame != null || synchronous ? child : fallback(),
            errorBuilder: (_, _, _) => fallback(missing: true),
          );
  }
}

class WebPaneTitle extends StatelessWidget {
  const WebPaneTitle(this.title, {super.key, this.subtitle});
  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(22, 22, 22, 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.tr(title),
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        if (subtitle != null) Text(subtitle!),
      ],
    ),
  );
}

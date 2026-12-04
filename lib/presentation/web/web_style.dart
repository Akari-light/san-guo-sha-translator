import 'package:flutter/material.dart';

ThemeData webTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final colors =
      ColorScheme.fromSeed(
        seedColor: const Color(0xffa34432),
        brightness: brightness,
      ).copyWith(
        primary: dark ? const Color(0xffffad96) : const Color(0xff963e2e),
        onPrimary: dark ? const Color(0xff3a160e) : Colors.white,
        surface: dark ? const Color(0xff1e2421) : const Color(0xfffcf9f3),
        surfaceContainerLow: dark
            ? const Color(0xff242c27)
            : const Color(0xfff3eee3),
        surfaceContainerHighest: dark
            ? const Color(0xff353e37)
            : const Color(0xffeee6d8),
        outlineVariant: dark
            ? const Color(0xff47524a)
            : const Color(0xffded5c6),
        onSurface: dark ? const Color(0xfff1ede4) : const Color(0xff252b26),
        onSurfaceVariant: dark
            ? const Color(0xffc2c9be)
            : const Color(0xff555c50),
      );
  final theme = ThemeData(useMaterial3: true, colorScheme: colors);
  return theme.copyWith(
    scaffoldBackgroundColor: colors.surface,
    dividerColor: colors.outlineVariant,
    textTheme: theme.textTheme.copyWith(
      displaySmall: theme.textTheme.displaySmall?.copyWith(
        fontFamily: 'Georgia',
        fontFamilyFallback: const ['Times New Roman'],
        fontSize: 40,
        height: 1.13,
      ),
      bodyLarge: theme.textTheme.bodyLarge?.copyWith(height: 1.55),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: colors.surfaceContainerLow,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: colors.outlineVariant),
      ),
    ),
  );
}

class WebArtwork extends StatelessWidget {
  const WebArtwork(this.path, {super.key, this.fit = BoxFit.contain});
  final String? path;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    Widget fallback() => ColoredBox(
      color: Theme.of(context).colorScheme.surfaceContainerLow,
      child: const Center(child: Icon(Icons.style_outlined)),
    );
    return path == null
        ? fallback()
        : Image.asset(
            path!,
            fit: fit,
            alignment: Alignment.topCenter,
            excludeFromSemantics: true,
            frameBuilder: (context, child, frame, synchronous) =>
                frame != null || synchronous ? child : fallback(),
            errorBuilder: (_, _, _) => fallback(),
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
        Text(title, style: Theme.of(context).textTheme.headlineSmall),
        if (subtitle != null) Text(subtitle!),
      ],
    ),
  );
}

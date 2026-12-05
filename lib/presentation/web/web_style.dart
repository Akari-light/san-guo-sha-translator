import 'package:flutter/material.dart';

import 'web_language.dart';

import '../../core/theme/app_theme.dart';

/// Tinted surfaces used for browse, room, and card metadata.
enum WebTint {
  lavender(
    Color(0xffe2e7fb),
    Color(0xff332d4b),
    Color(0xff32336d),
    Color(0xffddd6ff),
  ),
  peach(
    Color(0xfff9e3da),
    Color(0xff3b2c29),
    Color(0xff763c2b),
    Color(0xffffd5c4),
  ),
  mint(
    Color(0xffdcefe8),
    Color(0xff253d36),
    Color(0xff215e4f),
    Color(0xffb4ebd6),
  ),
  amber(
    Color(0xfff7ecd4),
    Color(0xff403729),
    Color(0xff785113),
    Color(0xffffe1a1),
  );

  const WebTint(this.light, this.dark, this.lightInk, this.darkInk);
  final Color light;
  final Color dark;
  final Color lightInk;
  final Color darkInk;

  Color surface(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;
  Color ink(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? darkInk : lightInk;
}

ThemeData webTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final mobile = dark ? AppTheme.darkTheme : AppTheme.lightTheme;
  final background = dark ? const Color(0xff1e1e1e) : const Color(0xfff7f7f8);
  final surface = dark ? const Color(0xff252526) : Colors.white;
  final edge = dark ? const Color(0xff414652) : const Color(0xffd6dbe1);
  final textColor = dark ? const Color(0xfff5f6fa) : const Color(0xff15181e);
  final muted = dark ? const Color(0xffc1c9d6) : const Color(0xff535d69);
  final action = dark ? const Color(0xff8bc7f4) : const Color(0xff005b9c);
  final selection = dark ? const Color(0xff21394c) : const Color(0xffe9f4fd);
  final colors = mobile.colorScheme.copyWith(
    primary: action,
    onPrimary: dark ? const Color(0xff07324c) : Colors.white,
    surface: surface,
    onSurface: textColor,
    onSurfaceVariant: muted,
    surfaceContainerLowest: background,
    surfaceContainerLow: surface,
    surfaceContainer: dark ? const Color(0xff2a2a2b) : const Color(0xfff0f2f7),
    surfaceContainerHigh: dark
        ? const Color(0xff34363c)
        : const Color(0xffebedf2),
    surfaceContainerHighest: dark
        ? const Color(0xff3e424c)
        : const Color(0xffe3e7ee),
    outline: muted,
    outlineVariant: edge,
    primaryContainer: selection,
    onPrimaryContainer: action,
    secondaryContainer: selection,
    onSecondaryContainer: textColor,
  );
  final text = mobile.textTheme.apply(
    bodyColor: textColor,
    displayColor: textColor,
  );
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(11));
  final focus = dark ? const Color(0xff8bc7f4) : const Color(0xff007acc);
  final inputBorder = OutlineInputBorder(
    borderRadius: BorderRadius.circular(13),
    borderSide: BorderSide(color: edge),
  );
  return mobile.copyWith(
    scaffoldBackgroundColor: background,
    canvasColor: background,
    colorScheme: colors,
    dividerColor: edge,
    focusColor: focus.withValues(alpha: .25),
    textTheme: text.copyWith(
      displaySmall: text.displaySmall?.copyWith(
        fontWeight: FontWeight.w800,
        letterSpacing: -1.8,
        height: 1.05,
      ),
      headlineMedium: text.headlineMedium?.copyWith(
        fontWeight: FontWeight.w800,
        letterSpacing: -1.2,
      ),
      headlineSmall: text.headlineSmall?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -.55,
      ),
      titleLarge: text.titleLarge?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -.5,
      ),
      bodyLarge: text.bodyLarge?.copyWith(height: 1.55),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(shape: shape),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: shape,
        side: BorderSide(color: edge),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    ),
    cardTheme: CardThemeData(
      color: surface,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(13),
        side: BorderSide(color: edge),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: surface,
      hintStyle: TextStyle(color: muted),
      enabledBorder: inputBorder,
      border: inputBorder,
      focusedBorder: inputBorder.copyWith(
        borderSide: BorderSide(color: focus, width: 2),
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

class WebSectionHeading extends StatelessWidget {
  const WebSectionHeading({
    super.key,
    required this.title,
    required this.icon,
    required this.tint,
    this.status,
  });

  final String title;
  final IconData icon;
  final WebTint tint;
  final String? status;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final compact = MediaQuery.sizeOf(context).width < 650;
    return Padding(
      padding: EdgeInsets.only(
        top: compact ? 13 : 20,
        bottom: compact ? 11 : 15,
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: compact ? 20 : 25,
            backgroundColor: tint.surface(context),
            child: Icon(
              icon,
              color: tint.ink(context),
              size: compact ? 20 : 25,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    context.tr(title),
                    style: compact
                        ? theme.textTheme.headlineSmall
                        : theme.textTheme.displaySmall,
                  ),
                ),
                if (status case final value?)
                  Text(
                    value,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

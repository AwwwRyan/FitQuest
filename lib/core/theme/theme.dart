import 'package:flutter/material.dart';

import 'tokens.dart';

TextStyle _t(String family, double size, double weight, [double? height]) =>
    TextStyle(
      fontFamily: family,
      fontSize: size,
      fontWeight: FontWeight.values[((weight / 100).round() - 1).clamp(0, 8)],
      fontVariations: [FontVariation('wght', weight)], // fonts are variable
      height: height,
      color: Q.text,
    );

TextStyle _h(double size, double w) => _t('SpaceGrotesk', size, w, 1.15);
TextStyle _b(double size, double w) => _t('Inter', size, w, 1.4);

final _textTheme = TextTheme(
  displayLarge: _h(56, 700),
  displayMedium: _h(44, 700),
  displaySmall: _h(36, 700),
  headlineLarge: _h(30, 700),
  headlineMedium: _h(26, 700),
  headlineSmall: _h(22, 600),
  titleLarge: _h(20, 600),
  titleMedium: _b(16, 600),
  titleSmall: _b(14, 600),
  bodyLarge: _b(16, 400),
  bodyMedium: _b(14, 400),
  bodySmall: _b(12, 400),
  labelLarge: _b(16, 600),
  labelMedium: _b(13, 600),
  labelSmall: _b(12, 500),
);

ThemeData buildTheme() {
  const scheme = ColorScheme.dark(
    primary: Q.lavender,
    onPrimary: Q.bg,
    primaryContainer: Q.raised,
    onPrimaryContainer: Q.text,
    secondary: Q.lavender,
    onSecondary: Q.bg,
    surface: Q.bg,
    onSurface: Q.text,
    onSurfaceVariant: Q.textSecondary,
    surfaceContainerLow: Q.card,
    surfaceContainer: Q.card,
    surfaceContainerHigh: Q.raised,
    surfaceContainerHighest: Q.track,
    outline: Q.textSecondary,
    outlineVariant: Q.track,
    error: Q.error,
    onError: Q.bg,
  );
  final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(Q.radiusSmall));

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: Q.bg,
    textTheme: _textTheme,
    fontFamily: 'Inter',
    splashFactory: InkSparkle.splashFactory,
    cardTheme: CardThemeData(
      color: Q.card,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Q.radius)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Q.lavender,
        foregroundColor: Q.bg,
        disabledBackgroundColor: Q.track,
        disabledForegroundColor: Q.textSecondary,
        minimumSize: const Size(64, Q.buttonHeight),
        shape: shape,
        textStyle: _textTheme.labelLarge,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: Q.text,
        side: const BorderSide(color: Q.track, width: 1.5),
        minimumSize: const Size(64, Q.buttonHeight),
        shape: shape,
        textStyle: _textTheme.labelLarge,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: Q.lavender,
        minimumSize: const Size(48, 48),
        textStyle: _textTheme.labelLarge,
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: Q.raised,
      selectedColor: Q.lavender,
      disabledColor: Q.card,
      labelStyle: _textTheme.labelMedium,
      secondaryLabelStyle: _textTheme.labelMedium?.copyWith(color: Q.bg),
      side: BorderSide.none,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
      checkmarkColor: Q.bg,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white.withValues(alpha: 0.08),
      hintStyle: _textTheme.bodyMedium?.copyWith(color: Q.placeholder),
      labelStyle: _textTheme.bodyMedium?.copyWith(color: Q.textSecondary),
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      // Glass field (DESIGN_SPEC): white 8% fill, white 18% rim, lavender 55% on focus.
      border: _fieldBorder(Colors.white.withValues(alpha: 0.18), 1),
      enabledBorder: _fieldBorder(Colors.white.withValues(alpha: 0.18), 1),
      focusedBorder: _fieldBorder(Q.lavender.withValues(alpha: 0.55), 1.5),
      errorBorder: _fieldBorder(Q.error, 1.5),
      focusedErrorBorder: _fieldBorder(Q.error, 2),
    ),
    dividerTheme: const DividerThemeData(color: Q.track, space: 1),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: Q.raised,
      contentTextStyle: _textTheme.bodyMedium,
      behavior: SnackBarBehavior.floating,
      shape: shape,
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: Q.lavender,
      selectionColor: Q.lavender.withValues(alpha: 0.35),
      selectionHandleColor: Q.lavender,
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: Q.lavender,
      linearTrackColor: Q.track,
    ),
  );
}

OutlineInputBorder _fieldBorder(Color color, double width) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(Q.radiusField),
      borderSide: BorderSide(color: color, width: width),
    );

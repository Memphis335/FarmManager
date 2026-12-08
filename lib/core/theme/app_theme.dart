import 'package:flutter/material.dart';

import 'app_spacing.dart';

/// Type families registered in pubspec. Body text is Source Sans 3.
/// Headlines use Fraunces. The Google button uses Roboto Medium under its
/// own family name so it does not replace Material's built-in Roboto.
abstract final class AppFonts {
  static const display = 'Fraunces';
  static const body = 'Source Sans 3';
  static const googleButton = 'RobotoMedium';
}

/// Farm operations palette. Deep green is the brand; the warm accent is
/// reserved for small highlights.
abstract final class AppColors {
  static const seed = Color(0xFF1B4332);
  static const forest = Color(0xFF1B4332);
  static const forestInk = Color(0xFF10281F);
  static const cream = Color(0xFFF7F4EC);
  static const paper = Color(0xFFF6F3EC);
  static const card = Color(0xFFFFFCF8);
  static const field = Color(0xFFF3EFE6);
  static const ink = Color(0xFF1A211C);
  static const inkMuted = Color(0xFF3E4A43);
  static const harvest = Color(0xFF8A5A2B);
  static const harvestSoft = Color(0xFFF4E4CF);
  static const line = Color(0xFFC9C2B4);
  static const lineSoft = Color(0xFFE0DACD);
  static const danger = Color(0xFFB42318);
  static const dangerSoft = Color(0xFFF8E4E2);
  static const dangerInk = Color(0xFF6B120C);
}

abstract final class AppTheme {
  static ThemeData light() {
    final scheme =
        ColorScheme.fromSeed(
          seedColor: AppColors.seed,
          brightness: Brightness.light,
        ).copyWith(
          primary: AppColors.forest,
          onPrimary: AppColors.cream,
          primaryContainer: const Color(0xFFD7E6DC),
          onPrimaryContainer: AppColors.forestInk,
          secondary: AppColors.harvest,
          onSecondary: const Color(0xFFFFF8EF),
          secondaryContainer: AppColors.harvestSoft,
          onSecondaryContainer: const Color(0xFF3E2912),
          tertiary: const Color(0xFF3F5E4A),
          onTertiary: AppColors.cream,
          surface: AppColors.paper,
          onSurface: AppColors.ink,
          onSurfaceVariant: AppColors.inkMuted,
          surfaceContainerLowest: AppColors.card,
          surfaceContainerLow: AppColors.field,
          surfaceContainer: const Color(0xFFECE7DC),
          surfaceContainerHigh: const Color(0xFFE4DED2),
          surfaceContainerHighest: const Color(0xFFDDD6C8),
          outline: AppColors.line,
          outlineVariant: AppColors.lineSoft,
          error: AppColors.danger,
          onError: Colors.white,
          errorContainer: AppColors.dangerSoft,
          onErrorContainer: AppColors.dangerInk,
        );
    final text = _textTheme(scheme);
    final radius = BorderRadius.circular(12);
    final buttonText = text.labelLarge;

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: scheme.surface,
      fontFamily: AppFonts.body,
      textTheme: text,
      primaryTextTheme: text,
      appBarTheme: AppBarTheme(
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        titleTextStyle: text.titleLarge,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: scheme.surfaceContainerLowest,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant,
        thickness: 1,
        space: 1,
      ),
      iconTheme: IconThemeData(color: scheme.onSurfaceVariant),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: scheme.primary),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerLow,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.x2,
          vertical: AppSpacing.x2,
        ),
        labelStyle: text.bodyLarge?.copyWith(color: scheme.onSurfaceVariant),
        floatingLabelStyle: text.bodyMedium?.copyWith(
          color: scheme.primary,
          fontWeight: FontWeight.w600,
        ),
        hintStyle: text.bodyLarge?.copyWith(color: scheme.outline),
        errorStyle: text.bodySmall?.copyWith(color: scheme.error),
        errorMaxLines: 3,
        prefixIconColor: scheme.onSurfaceVariant,
        border: OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(color: scheme.outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(color: scheme.outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(color: scheme.primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(color: scheme.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(color: scheme.error, width: 1.5),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 48),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.x3,
            vertical: AppSpacing.x2,
          ),
          shape: RoundedRectangleBorder(borderRadius: radius),
          textStyle: buttonText,
          elevation: 0,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 48),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.x3,
            vertical: AppSpacing.x2,
          ),
          shape: RoundedRectangleBorder(borderRadius: radius),
          textStyle: buttonText,
          side: BorderSide(color: scheme.outline),
          foregroundColor: scheme.primary,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.x2),
          textStyle: buttonText,
          foregroundColor: scheme.primary,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: scheme.inverseSurface,
        contentTextStyle: text.bodyMedium?.copyWith(
          color: scheme.onInverseSurface,
        ),
      ),
    );
  }
}

TextTheme _textTheme(ColorScheme scheme) {
  final base = Typography.material2021(platform: TargetPlatform.android).black
      .apply(
        fontFamily: AppFonts.body,
        bodyColor: scheme.onSurface,
        displayColor: scheme.onSurface,
      );

  TextStyle display(
    double size, {
    double height = 1.15,
    double tracking = -0.4,
  }) {
    return TextStyle(
      fontFamily: AppFonts.display,
      fontWeight: FontWeight.w600,
      fontSize: size,
      height: height,
      letterSpacing: tracking,
      color: scheme.onSurface,
    );
  }

  return base.copyWith(
    displayLarge: display(48, tracking: -1),
    displayMedium: display(40, tracking: -0.8),
    displaySmall: display(36, tracking: -0.6),
    headlineLarge: display(32, tracking: -0.5),
    headlineMedium: display(28, tracking: -0.4),
    headlineSmall: display(24, height: 1.2, tracking: -0.3),
    titleLarge: display(22, height: 1.25, tracking: -0.2),
    titleMedium: base.titleMedium?.copyWith(
      fontWeight: FontWeight.w600,
      fontSize: 16,
      height: 1.35,
      letterSpacing: 0.1,
    ),
    titleSmall: base.titleSmall?.copyWith(
      fontWeight: FontWeight.w600,
      letterSpacing: 0.1,
    ),
    bodyLarge: base.bodyLarge?.copyWith(fontSize: 16, height: 1.5),
    bodyMedium: base.bodyMedium?.copyWith(fontSize: 14, height: 1.5),
    bodySmall: base.bodySmall?.copyWith(
      fontSize: 12,
      height: 1.45,
      color: scheme.onSurfaceVariant,
    ),
    labelLarge: base.labelLarge?.copyWith(
      fontSize: 15,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.1,
    ),
    labelMedium: base.labelMedium?.copyWith(
      fontSize: 12,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.6,
      color: scheme.onSurfaceVariant,
    ),
  );
}

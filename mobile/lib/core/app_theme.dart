import 'package:flutter/material.dart';

/// Direction artistique « Atlas moderne » : lumière chaude, encre profonde,
/// terre cuite et vert cèdre. La photographie porte la page ; l'interface
/// laisse respirer le contenu avec une typographie affirmée (Outfit pour les
/// titres, DM Sans pour le texte courant).
class AppTheme {
  // Fond et surfaces
  static const Color background = Color(0xFFFAF7F2);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceVariant = Color(0xFFF1EBE1);
  static const Color border = Color(0xFFE6DDD0);

  // Couleurs de marque
  static const Color accent = Color(0xFFE06A43);
  static const Color accentDark = Color(0xFFC6532E);
  static const Color teal = Color(0xFF2F5D50);
  static const Color ink = Color(0xFF1B211D);
  static const Color inkSoft = Color(0xFF26302A);
  static const Color onDark = Color(0xFFF8F4EE);
  static const Color onDarkMuted = Color(0xFFB7C2B9);

  // Texte et états
  static const Color textPrimary = Color(0xFF1B211D);
  static const Color textSecondary = Color(0xFF6A665D);
  static const Color danger = Color(0xFFBE3E34);
  static const Color selectedSurface = Color(0xFFE6EFE8);

  /// Largeurs maximales des contenus centrés sur les grands écrans.
  static const double authMaxWidth = 1120;
  static const double formMaxWidth = 720;
  static const double readingMaxWidth = 820;
  static const double homeMaxWidth = 1120;

  static const String displayFont = 'Outfit';
  static const String bodyFont = 'DMSans';

  static ThemeData get light {
    final scheme = ColorScheme.fromSeed(
      seedColor: accent,
      brightness: Brightness.light,
      surface: surface,
      primary: accentDark,
      onPrimary: Colors.white,
      secondary: teal,
      onSecondary: Colors.white,
      error: danger,
      onError: Colors.white,
      onSurface: textPrimary,
      onSurfaceVariant: textSecondary,
    ).copyWith(
      surface: surface,
      onSurface: textPrimary,
      primary: accentDark,
      onPrimary: Colors.white,
      secondary: teal,
      onSecondary: Colors.white,
      error: danger,
      onError: Colors.white,
    );

    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
      fontFamily: bodyFont,
    );

    final textTheme = base.textTheme.copyWith(
      displayLarge: const TextStyle(
        fontFamily: displayFont,
        fontSize: 46,
        fontWeight: FontWeight.w700,
        color: textPrimary,
        height: 1.02,
        letterSpacing: -1.4,
      ),
      displayMedium: const TextStyle(
        fontFamily: displayFont,
        fontSize: 36,
        fontWeight: FontWeight.w700,
        color: textPrimary,
        height: 1.08,
        letterSpacing: -1.0,
      ),
      displaySmall: const TextStyle(
        fontFamily: displayFont,
        fontSize: 30,
        fontWeight: FontWeight.w700,
        color: textPrimary,
        height: 1.12,
        letterSpacing: -0.7,
      ),
      headlineLarge: const TextStyle(
        fontFamily: displayFont,
        fontSize: 26,
        fontWeight: FontWeight.w700,
        color: textPrimary,
        height: 1.15,
        letterSpacing: -0.5,
      ),
      headlineMedium: const TextStyle(
        fontFamily: displayFont,
        fontSize: 22,
        fontWeight: FontWeight.w700,
        color: textPrimary,
        height: 1.2,
        letterSpacing: -0.3,
      ),
      headlineSmall: const TextStyle(
        fontFamily: displayFont,
        fontSize: 19,
        fontWeight: FontWeight.w700,
        color: textPrimary,
        height: 1.25,
      ),
      titleLarge: const TextStyle(
        fontFamily: displayFont,
        fontSize: 22,
        fontWeight: FontWeight.w700,
        color: textPrimary,
        height: 1.2,
        letterSpacing: -0.3,
      ),
      titleMedium: const TextStyle(
        fontFamily: displayFont,
        fontSize: 16,
        fontWeight: FontWeight.w700,
        color: textPrimary,
        height: 1.3,
      ),
      titleSmall: const TextStyle(
        fontFamily: bodyFont,
        fontSize: 14,
        fontWeight: FontWeight.w700,
        color: textPrimary,
        height: 1.3,
      ),
      bodyLarge: const TextStyle(
        fontFamily: bodyFont,
        fontSize: 16,
        color: textPrimary,
        height: 1.5,
      ),
      bodyMedium: const TextStyle(
        fontFamily: bodyFont,
        fontSize: 14.5,
        color: textPrimary,
        height: 1.5,
      ),
      bodySmall: const TextStyle(
        fontFamily: bodyFont,
        fontSize: 12.5,
        color: textSecondary,
        height: 1.4,
      ),
      labelLarge: const TextStyle(
        fontFamily: bodyFont,
        fontSize: 15,
        fontWeight: FontWeight.w700,
        color: textPrimary,
        letterSpacing: 0,
      ),
      labelMedium: const TextStyle(
        fontFamily: bodyFont,
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: textPrimary,
        letterSpacing: 0,
      ),
      labelSmall: const TextStyle(
        fontFamily: bodyFont,
        fontSize: 11.5,
        fontWeight: FontWeight.w600,
        color: textSecondary,
        letterSpacing: 0,
      ),
    );

    return base.copyWith(
      textTheme: textTheme,
      iconTheme: const IconThemeData(color: textPrimary, size: 22),
      appBarTheme: const AppBarTheme(
        backgroundColor: background,
        foregroundColor: textPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        toolbarHeight: 60,
        iconTheme: IconThemeData(color: textPrimary, size: 22),
        actionsIconTheme: IconThemeData(color: textPrimary, size: 22),
        titleTextStyle: TextStyle(
          fontFamily: displayFont,
          color: textPrimary,
          fontSize: 21,
          fontWeight: FontWeight.w700,
          height: 1.2,
          letterSpacing: -0.3,
        ),
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        clipBehavior: Clip.antiAlias,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 18,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: accentDark, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: danger, width: 1.2),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: danger, width: 1.6),
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: border),
        ),
        hintStyle: const TextStyle(
          color: textSecondary,
          fontSize: 14.5,
          fontWeight: FontWeight.w400,
        ),
        labelStyle: const TextStyle(
          color: textSecondary,
          fontSize: 14.5,
          fontWeight: FontWeight.w500,
        ),
        floatingLabelStyle: const TextStyle(
          color: accentDark,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
        prefixIconColor: textSecondary,
        suffixIconColor: textSecondary,
        errorStyle: const TextStyle(
          color: danger,
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
        ),
        errorMaxLines: 2,
        helperStyle: const TextStyle(color: textSecondary, fontSize: 12.5),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: accentDark,
          foregroundColor: Colors.white,
          disabledBackgroundColor: surfaceVariant,
          disabledForegroundColor: textSecondary,
          minimumSize: const Size.fromHeight(52),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          elevation: 0,
          textStyle: const TextStyle(
            fontFamily: bodyFont,
            fontSize: 15.5,
            fontWeight: FontWeight.w700,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: textPrimary,
          side: const BorderSide(color: border),
          minimumSize: const Size.fromHeight(50),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: accentDark,
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          textStyle: const TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w700,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: const Size(48, 48),
          iconSize: 22,
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: surface,
        selectedColor: ink,
        disabledColor: surfaceVariant,
        checkmarkColor: Colors.white,
        side: const BorderSide(color: border),
        labelStyle: const TextStyle(
          fontFamily: bodyFont,
          color: textPrimary,
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
        ),
        secondaryLabelStyle: const TextStyle(
          fontFamily: bodyFont,
          color: Colors.white,
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
        ),
        iconTheme: const IconThemeData(color: textSecondary, size: 16),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
        pressElevation: 0,
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith<Color?>(
          (states) => states.contains(WidgetState.selected)
              ? accentDark
              : surface,
        ),
        checkColor: const WidgetStatePropertyAll<Color>(Colors.white),
        side: const BorderSide(color: border, width: 1.6),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith<Color?>(
            (states) =>
                states.contains(WidgetState.selected) ? ink : surface,
          ),
          foregroundColor: WidgetStateProperty.resolveWith<Color?>(
            (states) =>
                states.contains(WidgetState.selected)
                    ? onDark
                    : textPrimary,
          ),
          side: const WidgetStatePropertyAll<BorderSide>(
            BorderSide(color: border),
          ),
          minimumSize: const WidgetStatePropertyAll<Size>(Size(0, 48)),
          textStyle: const WidgetStatePropertyAll<TextStyle>(
            TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          ),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: ink,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        height: 74,
        indicatorColor: const Color(0xFF2C3A31),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            size: 23,
            color: states.contains(WidgetState.selected)
                ? onDark
                : onDarkMuted,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontFamily: bodyFont,
            color: states.contains(WidgetState.selected)
                ? onDark
                : onDarkMuted,
            fontSize: 12,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
          ),
        ),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: ink,
        elevation: 0,
        useIndicator: true,
        indicatorColor: const Color(0xFF2C3A31),
        indicatorShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        selectedIconTheme: const IconThemeData(color: onDark, size: 23),
        unselectedIconTheme: const IconThemeData(
          color: onDarkMuted,
          size: 23,
        ),
        selectedLabelTextStyle: const TextStyle(
          fontFamily: bodyFont,
          color: onDark,
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
        ),
        unselectedLabelTextStyle: const TextStyle(
          fontFamily: bodyFont,
          color: onDarkMuted,
          fontSize: 12.5,
          fontWeight: FontWeight.w500,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: ink,
        contentTextStyle: const TextStyle(
          color: onDark,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
        behavior: SnackBarBehavior.floating,
        elevation: 2,
        insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        elevation: 3,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        titleTextStyle: const TextStyle(
          fontFamily: displayFont,
          color: textPrimary,
          fontSize: 21,
          fontWeight: FontWeight.w700,
        ),
        contentTextStyle: const TextStyle(
          color: textPrimary,
          fontSize: 14.5,
          height: 1.45,
        ),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: ink,
          borderRadius: BorderRadius.circular(8),
        ),
        textStyle: const TextStyle(
          color: onDark,
          fontSize: 12.5,
          fontWeight: FontWeight.w500,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        waitDuration: const Duration(milliseconds: 400),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: accentDark,
        circularTrackColor: surfaceVariant,
      ),
      scrollbarTheme: ScrollbarThemeData(
        thickness: const WidgetStatePropertyAll<double>(5),
        radius: const Radius.circular(8),
        thumbColor: WidgetStatePropertyAll<Color>(
          textSecondary.withValues(alpha: 0.45),
        ),
        interactive: true,
      ),
      dividerTheme: const DividerThemeData(
        color: border,
        thickness: 1,
        space: 1,
      ),
      listTileTheme: const ListTileThemeData(
        iconColor: textSecondary,
        textColor: textPrimary,
      ),
    );
  }
}

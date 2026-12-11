import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

enum AppColorPreset {
  indigo('Electric Indigo', Color(0xFF4F46E5), Color(0xFF06B6D4)),
  midnight('AMOLED Midnight', Color(0xFF38BDF8), Color(0xFF818CF8)),
  emerald('Emerald Scholar', Color(0xFF059669), Color(0xFF10B981)),
  sunset('Sunset Violet', Color(0xFF8B5CF6), Color(0xFFF43F5E)),
  ocean('Oceanic Azure', Color(0xFF2563EB), Color(0xFF0284C7));

  final String label;
  final Color primary;
  final Color secondary;
  const AppColorPreset(this.label, this.primary, this.secondary);
}

enum AppFontChoice {
  plusJakartaSans('Plus Jakarta Sans', 'Modern & Clean'),
  inter('Inter', 'Precision & Tech'),
  poppins('Poppins', 'Friendly & Elegant'),
  lexend('Lexend', 'High Legibility');

  final String label;
  final String description;
  const AppFontChoice(this.label, this.description);
}

class AppearanceSettings {
  final ThemeMode themeMode;
  final AppColorPreset colorPreset;
  final bool isAmoledBlack;
  final double cardRadius;
  final AppFontChoice fontChoice;
  final bool enableAnimations;
  final double animationSpeed; // 0.8 snappy, 1.0 normal, 1.3 smooth

  const AppearanceSettings({
    this.themeMode = ThemeMode.system,
    this.colorPreset = AppColorPreset.indigo,
    this.isAmoledBlack = false,
    this.cardRadius = 20.0,
    this.fontChoice = AppFontChoice.plusJakartaSans,
    this.enableAnimations = true,
    this.animationSpeed = 1.0,
  });

  AppearanceSettings copyWith({
    ThemeMode? themeMode,
    AppColorPreset? colorPreset,
    bool? isAmoledBlack,
    double? cardRadius,
    AppFontChoice? fontChoice,
    bool? enableAnimations,
    double? animationSpeed,
  }) {
    return AppearanceSettings(
      themeMode: themeMode ?? this.themeMode,
      colorPreset: colorPreset ?? this.colorPreset,
      isAmoledBlack: isAmoledBlack ?? this.isAmoledBlack,
      cardRadius: cardRadius ?? this.cardRadius,
      fontChoice: fontChoice ?? this.fontChoice,
      enableAnimations: enableAnimations ?? this.enableAnimations,
      animationSpeed: animationSpeed ?? this.animationSpeed,
    );
  }

  TextTheme _getTextTheme(Brightness brightness) {
    final base = brightness == Brightness.dark ? ThemeData.dark().textTheme : ThemeData.light().textTheme;
    TextTheme theme;
    switch (fontChoice) {
      case AppFontChoice.inter:
        theme = GoogleFonts.interTextTheme(base);
        break;
      case AppFontChoice.poppins:
        theme = GoogleFonts.poppinsTextTheme(base);
        break;
      case AppFontChoice.lexend:
        theme = GoogleFonts.lexendTextTheme(base);
        break;
      case AppFontChoice.plusJakartaSans:
        theme = GoogleFonts.plusJakartaSansTextTheme(base);
        break;
    }

    // Add font family fallbacks for Ethiopic / Ge'ez characters (Amharic & Tigrinya)
    return theme.apply(
      fontFamilyFallback: const [
        'Noto Sans Ethiopic',
        'Abyssinica SIL',
        'Nyala',
        'sans-serif',
      ],
    );
  }

  ThemeData buildThemeData(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final primary = colorPreset.primary;
    final secondary = colorPreset.secondary;

    // AMOLED pure black logic
    final bgColor = isDark
        ? (isAmoledBlack ? const Color(0xFF000000) : const Color(0xFF0F172A))
        : const Color(0xFFF8FAFC);

    final surfaceColor = isDark
        ? (isAmoledBlack ? const Color(0xFF0A0A0A) : const Color(0xFF1E293B))
        : Colors.white;

    final borderColor = isDark
        ? (isAmoledBlack ? const Color(0xFF262626) : const Color(0xFF334155))
        : const Color(0xFFE2E8F0);
    final textPrimary = isDark ? Colors.white : const Color(0xFF0F172A);
    final textMuted = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    final colorScheme = ColorScheme.fromSeed(
      seedColor: primary,
      brightness: brightness,
      primary: primary,
      secondary: secondary,
      surface: surfaceColor,
      onSurface: textPrimary,
      surfaceContainerHighest: isDark
          ? (isAmoledBlack ? const Color(0xFF171717) : const Color(0xFF334155))
          : const Color(0xFFF1F5F9),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      scaffoldBackgroundColor: bgColor,
      dividerColor: borderColor,
      colorScheme: colorScheme,
      textTheme: _getTextTheme(brightness).apply(
        bodyColor: textPrimary,
        displayColor: textPrimary,
      ),
      iconTheme: IconThemeData(color: textPrimary),
      dividerTheme: DividerThemeData(color: borderColor, thickness: 1),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surfaceColor,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surfaceColor,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: TextStyle(color: textPrimary, fontSize: 18, fontWeight: FontWeight.w700),
        contentTextStyle: TextStyle(color: textMuted, fontSize: 14),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
        selectedColor: primary.withValues(alpha: isDark ? 0.28 : 0.16),
        labelStyle: TextStyle(color: textPrimary, fontSize: 12.5, fontWeight: FontWeight.w600),
        side: BorderSide(color: borderColor),
      ),
      listTileTheme: ListTileThemeData(
        textColor: textPrimary,
        iconColor: textMuted,
      ),
      appBarTheme: AppBarTheme(
        centerTitle: true,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: isDark ? bgColor : Colors.white,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: TextStyle(
          color: textPrimary,
          fontSize: 18,
          fontWeight: FontWeight.w700,
        ),
        iconTheme: IconThemeData(color: textPrimary),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: surfaceColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(cardRadius),
          side: BorderSide(color: borderColor, width: 1),
        ),
        clipBehavior: Clip.antiAlias,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark ? surfaceColor : const Color(0xFFF8FAFC),
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(cardRadius * 0.8),
          borderSide: BorderSide(color: borderColor),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(cardRadius * 0.8),
          borderSide: BorderSide(color: borderColor),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(cardRadius * 0.8),
          borderSide: BorderSide(color: primary, width: 2),
        ),
        hintStyle: TextStyle(color: isDark ? const Color(0xFF64748B) : const Color(0xFF94A3B8)),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          elevation: 0,
          backgroundColor: primary,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(cardRadius * 0.8)),
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: primary,
          textStyle: const TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
    );
  }
}

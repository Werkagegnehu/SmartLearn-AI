import 'package:flutter/material.dart';

/// Semantic adaptive color tokens that automatically track Light & Dark themes
/// across feature screens, bottom sheets, cards, and inputs.
class AppPalette {
  final bool isDark;
  final Color bgTop;
  final Color bgBottom;
  final Color card;
  final Color cardElevated;
  final Color inputFill;
  final Color border;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color accent;
  final Color electricBlue;
  final Color purple;
  final Color dangerBg;
  final Color dangerBorder;

  const AppPalette._({
    required this.isDark,
    required this.bgTop,
    required this.bgBottom,
    required this.card,
    required this.cardElevated,
    required this.inputFill,
    required this.border,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.accent,
    required this.electricBlue,
    required this.purple,
    required this.dangerBg,
    required this.dangerBorder,
  });

  factory AppPalette.of(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    if (isDark) {
      return AppPalette._(
        isDark: true,
        bgTop: theme.scaffoldBackgroundColor == Colors.black
            ? Colors.black
            : const Color(0xFF040814),
        bgBottom: theme.scaffoldBackgroundColor == Colors.black
            ? const Color(0xFF050811)
            : const Color(0xFF0A142D),
        card: const Color(0xFF0D1834),
        cardElevated: const Color(0xFF122146),
        inputFill: const Color(0xFF091229),
        border: const Color(0xFF1F3566),
        textPrimary: Colors.white,
        textSecondary: const Color(0xFFCBD5E1),
        textMuted: const Color(0xFF94A3B8),
        accent: const Color(0xFF00E5FF),
        electricBlue: const Color(0xFF2979FF),
        purple: const Color(0xFF7C3AED),
        dangerBg: const Color(0xFF1A0E1B),
        dangerBorder: const Color(0xFF7F1D1D),
      );
    }
    return const AppPalette._(
      isDark: false,
      bgTop: Color(0xFFF6F8FC),
      bgBottom: Color(0xFFEEF2F8),
      card: Colors.white,
      cardElevated: Color(0xFFF1F5F9),
      inputFill: Color(0xFFF8FAFC),
      border: Color(0xFFE2E8F0),
      textPrimary: Color(0xFF0F172A),
      textSecondary: Color(0xFF334155),
      textMuted: Color(0xFF64748B),
      accent: Color(0xFF0284C7),
      electricBlue: Color(0xFF2563EB),
      purple: Color(0xFF7C3AED),
      dangerBg: Color(0xFFFEF2F2),
      dangerBorder: Color(0xFFFECACA),
    );
  }
}

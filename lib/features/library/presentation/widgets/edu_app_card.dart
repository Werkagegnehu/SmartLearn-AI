import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:smartlearn_ai/core/localization/app_localizations.dart';
import 'package:smartlearn_ai/core/constants/app_colors.dart';
import 'package:smartlearn_ai/features/library/data/library_repository.dart';

Color parseEduHexColor(String hex, {Color fallback = const Color(0xFF2563EB)}) {
  final clean = hex.replaceAll('#', '').trim();
  if (clean.length == 6) {
    final val = int.tryParse('FF$clean', radix: 16);
    if (val != null) return Color(val);
  }
  return fallback;
}

IconData mapEduAppIcon(String iconName) {
  switch (iconName) {
    case 'menu_book':
      return Icons.menu_book_rounded;
    case 'auto_stories':
      return Icons.auto_stories_rounded;
    case 'school':
      return Icons.school_rounded;
    case 'account_balance':
      return Icons.account_balance_rounded;
    case 'co_present':
      return Icons.co_present_rounded;
    case 'picture_as_pdf':
      return Icons.picture_as_pdf_rounded;
    case 'description':
      return Icons.description_rounded;
    case 'functions':
      return Icons.functions_rounded;
    case 'architecture':
      return Icons.architecture_rounded;
    case 'show_chart':
      return Icons.show_chart_rounded;
    case 'calculate':
      return Icons.calculate_rounded;
    case 'camera_alt':
      return Icons.camera_alt_rounded;
    case 'science':
      return Icons.science_rounded;
    case 'translate':
      return Icons.translate_rounded;
    case 'record_voice_over':
      return Icons.record_voice_over_rounded;
    case 'play_circle':
    case 'play_circle_filled':
      return Icons.play_circle_filled_rounded;
    case 'ondemand_video':
      return Icons.ondemand_video_rounded;
    case 'style':
      return Icons.style_rounded;
    case 'quiz':
      return Icons.quiz_rounded;
    default:
      return Icons.apps_rounded;
  }
}

Widget buildEduAppAvatar(
  EduAppModel app, {
  double size = 54,
  double radius = 15,
}) {
  final accent = parseEduHexColor(app.accentColor);
  final iconWidget = Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      gradient: LinearGradient(
        colors: [accent, Color.lerp(accent, const Color(0xFF0F172A), 0.25)!],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      borderRadius: BorderRadius.circular(radius),
      boxShadow: [
        BoxShadow(
          color: accent.withValues(alpha: 0.28),
          blurRadius: 8,
          offset: const Offset(0, 3),
        ),
      ],
    ),
    child: Icon(mapEduAppIcon(app.iconName), color: Colors.white, size: size * 0.52),
  );

  final url = app.iconUrl;
  if (url == null || url.isEmpty) return iconWidget;

  return ClipRRect(
    borderRadius: BorderRadius.circular(radius),
    child: Image.network(
      url,
      width: size,
      height: size,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => iconWidget,
    ),
  );
}

class EduAppCard extends StatelessWidget {
  final EduAppModel app;
  final bool isInstalled;
  final VoidCallback onTapCard;
  final VoidCallback onTapPrimaryAction;
  final VoidCallback onToggleFavorite;

  const EduAppCard({
    super.key,
    required this.app,
    required this.isInstalled,
    required this.onTapCard,
    required this.onTapPrimaryAction,
    required this.onToggleFavorite,
  });

  String _primaryActionLabel(BuildContext context) {
    if (isInstalled) return context.tr('open_app');
    if (!kIsWeb && Platform.isIOS) {
      if ((app.iosAppStoreUrl ?? '').isNotEmpty) return context.tr('get_on_app_store');
      if ((app.webAlternativeUrl ?? '').isNotEmpty) return context.tr('open_website');
      return context.tr('get_app');
    }
    return context.tr('get_from_google_play');
  }

  IconData _primaryActionIcon() {
    if (isInstalled) return Icons.open_in_new_rounded;
    if (!kIsWeb && Platform.isIOS) {
      if ((app.iosAppStoreUrl ?? '').isNotEmpty) return Icons.download_rounded;
      return Icons.public_rounded;
    }
    return Icons.shop_rounded;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? const Color(0xFF0E1832) : Colors.white;
    final border = isDark ? const Color(0xFF1E2D52) : const Color(0xFFE2E8F0);
    final muted = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final accent = parseEduHexColor(app.accentColor);
    final gradeTag = app.gradeRangeBadge;

    return Card(
      key: Key('edu_app_card_${app.id}'),
      margin: const EdgeInsets.only(bottom: 12),
      elevation: isDark ? 0 : 1,
      color: surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTapCard,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  buildEduAppAvatar(app),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          app.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            height: 1.22,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          (app.developer != null && app.developer!.isNotEmpty)
                              ? '${app.developer!} • ${context.trLabel(app.category)}'
                              : context.trLabel(app.category),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: muted, fontWeight: FontWeight.w500),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            _StatusBadge(
                              label: isInstalled ? context.tr('installed') : 'Google Play',
                              color: isInstalled ? AppColors.success : accent,
                              icon: isInstalled ? Icons.check_circle_rounded : Icons.verified_outlined,
                            ),
                            if (gradeTag != null)
                              _StatusBadge(
                                label: context.trLabel(gradeTag),
                                color: const Color(0xFF0284C7),
                                icon: Icons.school_outlined,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    key: Key('edu_app_fav_${app.id}'),
                    tooltip: app.isFavorite
                        ? context.tr('remove_from_favorites')
                        : context.tr('add_to_favorites'),
                    visualDensity: VisualDensity.compact,
                    onPressed: onToggleFavorite,
                    icon: Icon(
                      app.isFavorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                      color: app.isFavorite ? const Color(0xFFEF4444) : muted,
                      size: 22,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                app.description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.8,
                  height: 1.38,
                  color: isDark ? Colors.white70 : const Color(0xFF334155),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          app.androidPackageName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            color: muted,
                            fontFamily: 'monospace',
                          ),
                        ),
                        Text(
                          app.playStoreUrl,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10.5,
                            color: isDark ? const Color(0xFF38BDF8) : AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 38),
                    child: ElevatedButton.icon(
                      key: Key('edu_app_action_${app.id}'),
                      onPressed: onTapPrimaryAction,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isInstalled ? AppColors.success : accent,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                      ),
                      icon: Icon(_primaryActionIcon(), size: 17),
                      label: Text(
                        _primaryActionLabel(context),
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final String label;
  final Color color;
  final IconData icon;

  const _StatusBadge({
    required this.label,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(fontSize: 10.8, fontWeight: FontWeight.w700, color: color),
          ),
        ],
      ),
    );
  }
}

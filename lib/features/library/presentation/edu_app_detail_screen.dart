import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:smartlearn_ai/core/localization/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/core/constants/app_colors.dart';
import 'package:smartlearn_ai/features/library/data/library_repository.dart';
import 'package:smartlearn_ai/features/library/presentation/edu_apps_provider.dart';
import 'package:smartlearn_ai/features/library/presentation/widgets/edu_app_card.dart';

class EduAppDetailScreen extends ConsumerStatefulWidget {
  final EduAppModel initialApp;

  const EduAppDetailScreen({super.key, required this.initialApp});

  @override
  ConsumerState<EduAppDetailScreen> createState() => _EduAppDetailScreenState();
}

class _EduAppDetailScreenState extends ConsumerState<EduAppDetailScreen> with WidgetsBindingObserver {
  String? _launchNotice;
  bool _showPlayFallbackBanner = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshStatus(showNewlyInstalledSnack: true);
    }
  }

  Future<void> _refreshStatus({bool showNewlyInstalledSnack = false}) async {
    final newly = await ref.read(eduAppsStoreProvider.notifier).refreshInstalledStates();
    if (!mounted) return;
    setState(() {
      _launchNotice = null;
      _showPlayFallbackBanner = false;
    });
    if (showNewlyInstalledSnack && newly.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.tr('now_installed_ready', {'names': newly.join(', ')})),
          backgroundColor: AppColors.success,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _handlePrimaryAction(EduAppModel app) async {
    final outcome = await ref.read(eduAppsStoreProvider.notifier).openAppOrGetFromStore(app);
    if (!mounted) return;
    if (!outcome.success) {
      setState(() {
        _launchNotice = outcome.message;
        _showPlayFallbackBanner = outcome.openedPlayStoreFallback;
      });
    } else if (outcome.message != null) {
      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(outcome.message!),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = ref.watch(eduAppsStoreProvider);
    final notifier = ref.read(eduAppsStoreProvider.notifier);
    final app = store.apps.where((a) => a.id == widget.initialApp.id).firstOrNull ?? widget.initialApp;
    final isInstalled = store.isInstalled(app);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final cardBg = isDark ? const Color(0xFF0E1832) : Colors.white;
    final border = isDark ? const Color(0xFF1E2D52) : const Color(0xFFE2E8F0);
    final accent = parseEduHexColor(app.accentColor);
    final isIos = !kIsWeb && Platform.isIOS;

    final primaryLabel = isInstalled
        ? context.tr('open_app_full')
        : (isIos
            ? ((app.iosAppStoreUrl ?? '').isNotEmpty
                ? context.tr('open_on_app_store')
                : ((app.webAlternativeUrl ?? '').isNotEmpty
                    ? context.tr('open_official_website')
                    : context.tr('android_app_info')))
            : context.tr('get_from_google_play'));

    final distinctGrades = <int>{...app.supportedGrades};
    for (final l in app.curriculumLinks) {
      if (l.gradeNumber != null) distinctGrades.add(l.gradeNumber!);
    }
    final sortedGrades = distinctGrades.toList()..sort();

    final distinctSubjects = app.curriculumLinks
        .where((l) => l.subjectName != null && l.subjectName!.isNotEmpty)
        .map((l) => l.subjectName!)
        .toSet()
        .toList();

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF060B18) : const Color(0xFFF6F8FC),
      appBar: AppBar(
        title: Text(context.tr('get_app'), style: const TextStyle(fontWeight: FontWeight.w700)),
        backgroundColor: isDark ? const Color(0xFF0B142B) : Colors.white,
        foregroundColor: isDark ? Colors.white : const Color(0xFF0F172A),
        elevation: 0,
        actions: [
          IconButton(
            tooltip: context.tr('refresh_status'),
            onPressed: store.isRefreshingInstalled ? null : () => _refreshStatus(),
            icon: store.isRefreshingInstalled
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.refresh_rounded),
          ),
          IconButton(
            key: const Key('edu_detail_fav_button'),
            tooltip: app.isFavorite
                ? context.tr('remove_from_favorites')
                : context.tr('add_to_favorites'),
            onPressed: () => notifier.toggleFavorite(app),
            icon: Icon(
              app.isFavorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
              color: app.isFavorite ? const Color(0xFFEF4444) : null,
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
        children: [
          // Header Card
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    buildEduAppAvatar(app, size: 70, radius: 18),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            app.name,
                            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, height: 1.2),
                          ),
                          const SizedBox(height: 4),
                          if (app.developer != null && app.developer!.isNotEmpty)
                            Text(
                              app.developer!,
                              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: accent),
                            ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              _DetailPill(label: context.trLabel(app.category), color: accent),
                              _DetailPill(
                                label: isInstalled
                                    ? context.tr('installed_on_device')
                                    : (isIos
                                        ? context.tr('ios_web_option')
                                        : context.tr('available_on_google_play')),
                                color: isInstalled ? AppColors.success : const Color(0xFF0284C7),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton.icon(
                    key: const Key('edu_detail_primary_action'),
                    onPressed: () => _handlePrimaryAction(app),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isInstalled ? AppColors.success : accent,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    icon: Icon(
                      isInstalled
                          ? Icons.open_in_new_rounded
                          : (isIos ? Icons.public_rounded : Icons.shop_rounded),
                    ),
                    label: Text(primaryLabel, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      key: const Key('edu_detail_play_store_button'),
                      onPressed: () => notifier.openGooglePlayListing(app),
                      icon: const Icon(Icons.storefront_outlined, size: 18),
                      label: Text(context.tr('google_play_listing')),
                    ),
                    if ((app.webAlternativeUrl ?? '').isNotEmpty)
                      OutlinedButton.icon(
                        key: const Key('edu_detail_web_button'),
                        onPressed: () => notifier.openWebAlternative(app),
                        icon: const Icon(Icons.language_rounded, size: 18),
                        label: Text(context.tr('official_website')),
                      ),
                  ],
                ),
              ],
            ),
          ),

          if (_launchNotice != null) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.amber.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.amber.shade700.withValues(alpha: 0.4)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.info_outline_rounded, color: Colors.amber.shade700, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          context.tr('app_launch_notice'),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(_launchNotice!, style: const TextStyle(fontSize: 13, height: 1.4)),
                  if (_showPlayFallbackBanner) ...[
                    const SizedBox(height: 10),
                    ElevatedButton.icon(
                      onPressed: () => notifier.openGooglePlayListing(app),
                      icon: const Icon(Icons.shop_rounded, size: 18),
                      label: Text(context.tr('open_google_play_listing')),
                    ),
                  ],
                ],
              ),
            ),
          ],

          const SizedBox(height: 16),

          // Description
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.tr('about_this_app_title'),
                  style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                Text(
                  app.description,
                  style: TextStyle(fontSize: 13.8, height: 1.5, color: isDark ? Colors.white.withValues(alpha: 0.88) : const Color(0xFF1E293B)),
                ),
              ],
            ),
          ),

          if (sortedGrades.isNotEmpty || distinctSubjects.isNotEmpty) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.tr('eth_curriculum_coverage'),
                    style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 10),
                  if (sortedGrades.isNotEmpty)
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        for (final g in sortedGrades)
                          _DetailPill(
                            label: context.tr('grade_n', {'n': '$g'}),
                            color: const Color(0xFF2563EB),
                          ),
                        if (app.supportsNaturalScience)
                          _DetailPill(
                            label: context.tr('natural_science_11_12'),
                            color: const Color(0xFF7C3AED),
                          ),
                        if (app.supportsSocialScience)
                          _DetailPill(
                            label: context.tr('social_science_11_12'),
                            color: const Color(0xFF0891B2),
                          ),
                      ],
                    ),
                  if (distinctSubjects.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      context.tr('associated_subjects'),
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: muted),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: distinctSubjects
                          .map((s) => Chip(label: Text(context.trLabel(s), style: const TextStyle(fontSize: 11.5))))
                          .toList(),
                    ),
                  ],
                ],
              ),
            ),
          ],

          const SizedBox(height: 14),

          // Verified Play Store Metadata & External Boundary Notice
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.tr('store_listing_privacy'),
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                _MetaRow(label: context.tr('android_package'), value: app.androidPackageName, muted: muted, monospace: true),
                const SizedBox(height: 6),
                _MetaRow(label: context.tr('google_play_url'), value: app.playStoreUrl, muted: muted),
                if ((app.iosAppStoreUrl ?? '').isNotEmpty) ...[
                  const SizedBox(height: 6),
                  _MetaRow(label: context.tr('apple_app_store_url'), value: app.iosAppStoreUrl!, muted: muted),
                ],
                if ((app.webAlternativeUrl ?? '').isNotEmpty) ...[
                  const SizedBox(height: 6),
                  _MetaRow(label: context.tr('website_alternative'), value: app.webAlternativeUrl!, muted: muted),
                ],
                const Divider(height: 20),
                Text(
                  app.disclaimerNote ?? context.tr('app_disclaimer_default'),
                  style: TextStyle(fontSize: 12.2, height: 1.45, color: muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailPill extends StatelessWidget {
  final String label;
  final Color color;

  const _DetailPill({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(label, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: color)),
    );
  }
}

class _MetaRow extends StatelessWidget {
  final String label;
  final String value;
  final Color muted;
  final bool monospace;

  const _MetaRow({
    required this.label,
    required this.value,
    required this.muted,
    this.monospace = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(fontSize: 11.5, color: muted, fontWeight: FontWeight.w600)),
        const SizedBox(height: 2),
        SelectionArea(
          child: Text(
            value,
            style: TextStyle(
              fontSize: 12.5,
              fontFamily: monospace ? 'monospace' : null,
            ),
          ),
        ),
      ],
    );
  }
}

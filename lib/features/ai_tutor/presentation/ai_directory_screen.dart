import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import 'package:smartlearn_ai/core/localization/app_localizations.dart';
import 'package:smartlearn_ai/core/theme/app_palette.dart';
import 'package:smartlearn_ai/features/ai_tutor/data/ai_apps_directory.dart';
import 'package:smartlearn_ai/features/ai_tutor/services/app_launcher_service.dart';

class AiDirectoryScreen extends StatefulWidget {
  final Function(String provider, String model)? onSelectModelForChat;
  final Function(String prompt, String? provider, String? model)? onQuickToolSelected;
  final VoidCallback? onOpenPhotomath;
  final AppLauncherService? appLauncherService;

  const AiDirectoryScreen({
    super.key,
    this.onSelectModelForChat,
    this.onQuickToolSelected,
    this.onOpenPhotomath,
    this.appLauncherService,
  });

  @override
  State<AiDirectoryScreen> createState() => _AiDirectoryScreenState();
}

class _AiDirectoryScreenState extends State<AiDirectoryScreen> with WidgetsBindingObserver {
  late final AppLauncherService _appLauncher;
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _availableSectionKey = GlobalKey();

  String _searchQuery = '';
  String _selectedFilter = 'All'; // 'All', 'Installed', 'Not Installed'
  bool _isCheckingApps = true;
  bool _supportsGooglePlay = true;

  // Real Android installation status map (app.id -> isInstalled)
  final Map<String, bool> _installedStatus = {};
  // Persisted ordered app IDs inside the AI Apps Folder
  List<String> _folderShortcutIds = [];

  @override
  void initState() {
    super.initState();
    _appLauncher = widget.appLauncherService ?? AppLauncherService();
    WidgetsBinding.instance.addObserver(this);

    _searchController.addListener(() {
      if (mounted) {
        setState(() {
          _searchQuery = _searchController.text.trim().toLowerCase();
        });
      }
    });

    _refreshAppStatuses();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Automatically refresh installation status when returning from Google Play Store
    if (state == AppLifecycleState.resumed) {
      _refreshAppStatuses();
    }
  }

  Future<void> _refreshAppStatuses({bool showFeedback = false}) async {
    if (!mounted) return;

    final previousInstalled = Map<String, bool>.from(_installedStatus);
    final playSupported = await _appLauncher.isGooglePlaySupported();
    final entries = await Future.wait(
      AiAppsDirectory.apps.map((app) async {
        final installed = await _appLauncher.isAppInstalled(app.packageName);
        return MapEntry(app.id, installed);
      }),
    );

    final nextStatus = Map<String, bool>.fromEntries(entries);
    final orderedInstalledIds = [
      for (final app in AiAppsDirectory.apps)
        if (nextStatus[app.id] == true) app.id,
    ];

    final syncedFolder = await _appLauncher.syncInstalledAppsWithFolder(orderedInstalledIds);

    if (!mounted) return;

    // Detect newly installed apps after returning from Play Store
    final newlyInstalledNames = <String>[];
    if (previousInstalled.isNotEmpty) {
      for (final app in AiAppsDirectory.apps) {
        if (previousInstalled[app.id] == false && nextStatus[app.id] == true) {
          newlyInstalledNames.add(app.name);
        }
      }
    }

    setState(() {
      _installedStatus
        ..clear()
        ..addAll(nextStatus);
      _supportsGooglePlay = playSupported;
      _folderShortcutIds = syncedFolder;
      _isCheckingApps = false;
    });

    if (newlyInstalledNames.isNotEmpty) {
      final joined = newlyInstalledNames.join(', ');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFF0F2942),
          behavior: SnackBarBehavior.floating,
          content: Row(
            children: [
              const Icon(Icons.check_circle_rounded, color: Color(0xFF10B981), size: 18),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  context.tr('ai_dir_installed_added', {'names': joined}),
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                ),
              ),
            ],
          ),
        ),
      );
    } else if (showFeedback) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFF0F1A3A),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
          content: Text(
            orderedInstalledIds.length == 1
                ? context.tr('ai_dir_refreshed_one')
                : context.tr('ai_dir_refreshed_many', {'count': '${orderedInstalledIds.length}'}),
            style: const TextStyle(color: Colors.white, fontSize: 13),
          ),
        ),
      );
    }
  }

  bool _isInstalled(AiAppItem app) => _installedStatus[app.id] ?? false;

  List<AiAppItem> get _installedApps =>
      AiAppsDirectory.apps.where((app) => _isInstalled(app)).toList();

  List<AiAppItem> get _availableToInstallApps =>
      AiAppsDirectory.apps.where((app) => !_isInstalled(app)).toList();

  bool _matchesQuery(AiAppItem app) {
    if (_searchQuery.isEmpty) return true;
    return app.name.toLowerCase().contains(_searchQuery) ||
        app.provider.toLowerCase().contains(_searchQuery) ||
        app.category.toLowerCase().contains(_searchQuery) ||
        app.description.toLowerCase().contains(_searchQuery) ||
        app.tag.toLowerCase().contains(_searchQuery);
  }

  Future<void> _launchInstalledApp(AiAppItem app) async {
    final launched = await _appLauncher.launchApp(app.packageName);
    if (!launched && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFF1E293B),
          content: Text(
            context.tr('ai_dir_launch_failed', {'name': app.name}),
            style: const TextStyle(color: Colors.white),
          ),
          action: SnackBarAction(
            label: _supportsGooglePlay && app.hasAndroidApp
                ? context.tr('play_store_short')
                : context.tr('open_website_action'),
            textColor: const Color(0xFF00E5FF),
            onPressed: () {
              if (_supportsGooglePlay && app.hasAndroidApp) {
                _installFromPlayStore(app);
              } else {
                _openOfficialWebsite(app);
              }
            },
          ),
        ),
      );
    }
  }

  Future<void> _installFromPlayStore(AiAppItem app) async {
    final opened = await _appLauncher.openPlayStore(
      app.packageName,
      webFallbackUrl: app.playStoreUrl ?? app.officialWebUrl,
    );
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFF1E293B),
          content: Text(
            context.tr('ai_dir_play_failed', {'name': app.name}),
            style: const TextStyle(color: Colors.white),
          ),
        ),
      );
    }
  }

  Future<void> _openOfficialWebsite(AiAppItem app) async {
    final opened = await _appLauncher.launchExternalUrl(app.officialWebUrl);
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFF1E293B),
          content: Text(
            context.tr('ai_dir_web_failed', {'name': app.name}),
            style: const TextStyle(color: Colors.white),
          ),
        ),
      );
    }
  }

  Future<void> _scrollToAvailableApps() async {
    if (_selectedFilter == 'Installed') {
      setState(() => _selectedFilter = 'All');
      await Future<void>.delayed(const Duration(milliseconds: 80));
    }
    if (!mounted) return;
    final targetContext = _availableSectionKey.currentContext;
    if (targetContext != null && targetContext.mounted) {
      await Scrollable.ensureVisible(
        targetContext,
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _openAiAppsFolderSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return _AiAppsFolderSheet(
          appLauncher: _appLauncher,
          initialFolderIds: List<String>.from(_folderShortcutIds),
          installedApps: _installedApps,
          onFolderChanged: (updatedIds) {
            if (mounted) {
              setState(() {
                _folderShortcutIds = updatedIds;
              });
            }
          },
          onLaunchApp: _launchInstalledApp,
          onInstallFirstApp: () {
            Navigator.pop(ctx);
            _scrollToAvailableApps();
          },
        );
      },
    );
  }

  void _openAppDetailSheet(BuildContext context, AiAppItem app) {
    final p = AppPalette.of(context);
    final installed = _isInstalled(app);

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: p.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final sp = AppPalette.of(ctx);
            final currentInFolder = _folderShortcutIds.contains(app.id);

            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Drag handle
                      Center(
                        child: Container(
                          width: 44,
                          height: 4,
                          decoration: BoxDecoration(
                            color: sp.isDark ? Colors.white24 : const Color(0xFFCBD5E1),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),

                      // Header
                      Row(
                        children: [
                          Container(
                            width: 58,
                            height: 58,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [app.brandColor, app.secondaryColor],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              borderRadius: BorderRadius.circular(16),
                              boxShadow: [
                                BoxShadow(
                                  color: app.brandColor.withValues(alpha: 0.45),
                                  blurRadius: 14,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Center(child: _buildAppIcon(app, size: 30)),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  app.name,
                                  style: TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                    color: sp.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  app.provider,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: sp.textMuted,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                _buildStatusBadge(installed),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),

                      // Category & Tag
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: sp.inputFill,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: sp.border),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.category_rounded, size: 16, color: app.brandColor),
                            const SizedBox(width: 8),
                            Text(
                              ctx.trLabel(app.category),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: sp.textPrimary,
                              ),
                            ),
                            const Spacer(),
                            Flexible(
                              child: Text(
                                app.tag,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: sp.accent,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // About
                      Text(
                        ctx.tr('about_ai_app'),
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: sp.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        app.description,
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.45,
                          color: sp.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 18),

                      // Capabilities
                      Text(
                        ctx.tr('key_capabilities'),
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: sp.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: app.capabilities.map((cap) {
                          return Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: app.brandColor.withValues(alpha: sp.isDark ? 0.14 : 0.08),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: app.brandColor.withValues(alpha: 0.35)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.check_circle_rounded, size: 12, color: app.brandColor),
                                const SizedBox(width: 5),
                                Text(
                                  cap,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: sp.textPrimary,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 22),

                      // Action Buttons
                      if (installed) ...[
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF10B981),
                              foregroundColor: Colors.white,
                              minimumSize: const Size(double.infinity, 48),
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                              tapTargetSize: MaterialTapTargetSize.padded,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                              elevation: 4,
                            ),
                            icon: const Icon(Icons.open_in_new_rounded, size: 18),
                            label: Text(
                              ctx.tr('open_named_app', {'name': app.name}),
                              textAlign: TextAlign.center,
                              softWrap: true,
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, height: 1.25),
                            ),
                            onPressed: () {
                              Navigator.pop(ctx);
                              _launchInstalledApp(app);
                            },
                          ),
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(double.infinity, 48),
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                              tapTargetSize: MaterialTapTargetSize.padded,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                              side: BorderSide(
                                color: currentInFolder
                                    ? const Color(0xFFF43F5E).withValues(alpha: 0.6)
                                    : sp.accent.withValues(alpha: 0.6),
                              ),
                            ),
                            icon: Icon(
                              currentInFolder
                                  ? Icons.folder_off_rounded
                                  : Icons.create_new_folder_rounded,
                              size: 17,
                              color: currentInFolder ? const Color(0xFFF43F5E) : sp.accent,
                            ),
                            label: Text(
                              currentInFolder
                                  ? ctx.tr('remove_from_ai_folder')
                                  : ctx.tr('add_to_ai_folder'),
                              textAlign: TextAlign.center,
                              softWrap: true,
                              style: TextStyle(fontSize: 13, color: sp.textPrimary, height: 1.25),
                            ),
                            onPressed: () async {
                              final updated = currentInFolder
                                  ? await _appLauncher.removeFolderShortcut(app.id)
                                  : await _appLauncher.addFolderShortcut(app.id);
                              if (mounted) {
                                setState(() {
                                  _folderShortcutIds = updated;
                                });
                                setSheetState(() {});
                              }
                            },
                          ),
                        ),
                      ] else ...[
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF0077B6),
                              foregroundColor: Colors.white,
                              minimumSize: const Size(double.infinity, 48),
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                              tapTargetSize: MaterialTapTargetSize.padded,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                              elevation: 4,
                            ),
                            icon: Icon(
                              _supportsGooglePlay && app.hasAndroidApp
                                  ? Icons.shop_rounded
                                  : Icons.public_rounded,
                              size: 18,
                            ),
                            label: Text(
                              _supportsGooglePlay && app.hasAndroidApp
                                  ? ctx.tr('install_from_play_store')
                                  : ctx.tr('open_website_action'),
                              textAlign: TextAlign.center,
                              softWrap: true,
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, height: 1.25),
                            ),
                            onPressed: () {
                              Navigator.pop(ctx);
                              if (_supportsGooglePlay && app.hasAndroidApp) {
                                _installFromPlayStore(app);
                              } else {
                                _openOfficialWebsite(app);
                              }
                            },
                          ),
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(double.infinity, 48),
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                              tapTargetSize: MaterialTapTargetSize.padded,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                              side: BorderSide(color: sp.border),
                            ),
                            icon: Icon(Icons.public_rounded, size: 16, color: sp.textSecondary),
                            label: Text(
                              ctx.tr('official_website_host', {'host': Uri.parse(app.officialWebUrl).host}),
                              textAlign: TextAlign.center,
                              softWrap: true,
                              style: TextStyle(fontSize: 12.5, color: sp.textSecondary, height: 1.25),
                            ),
                            onPressed: () => _openOfficialWebsite(app),
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildStatusBadge(bool isInstalled) {
    final color = isInstalled ? const Color(0xFF10B981) : const Color(0xFF38BDF8);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.4), width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isInstalled ? Icons.check_circle_rounded : Icons.download_for_offline_rounded,
            size: 12,
            color: color,
          ),
          const SizedBox(width: 4),
          Text(
            isInstalled ? context.tr('installed_on_device') : context.tr('available_on_play_store'),
            style: TextStyle(color: color, fontSize: 10.5, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  Widget _buildAppIcon(AiAppItem app, {double size = 26}) {
    if (app.assetIcon != null) {
      return Image.asset(
        app.assetIcon!,
        width: size,
        height: size,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) =>
            Icon(app.iconData ?? Icons.smart_toy_rounded, color: Colors.white, size: size),
      );
    }
    return Icon(app.iconData ?? Icons.smart_toy_rounded, color: Colors.white, size: size);
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final installedFiltered = _installedApps.where(_matchesQuery).toList();
    final availableFiltered = _availableToInstallApps.where(_matchesQuery).toList();

    final showInstalledSection = _selectedFilter == 'All' || _selectedFilter == 'Installed';
    final showAvailableSection = _selectedFilter == 'All' || _selectedFilter == 'Not Installed';

    final media = MediaQuery.of(context);
    return Container(
      color: p.bgTop,
      child: SafeArea(
        top: false,
        bottom: false,
        child: RefreshIndicator(
          color: p.accent,
          backgroundColor: p.card,
          onRefresh: () => _refreshAppStatuses(showFeedback: true),
          child: SingleChildScrollView(
            key: const Key('ai_directory_scroll_view'),
            controller: _scrollController,
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(16, 12, 16, 28 + media.padding.bottom),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ==========================================
              // 1. HERO CARD: "AI Apps Folder"
              // ==========================================
              _buildHeroCard(context),
              const SizedBox(height: 16),

              // ==========================================
              // 2. SINGLE SEARCH BAR
              // ==========================================
              _buildSearchBar(),
              const SizedBox(height: 14),

              // ==========================================
              // 3. FILTER CHIPS + SYNC STATUS
              // ==========================================
              _buildFilterRow(),
              const SizedBox(height: 18),

              // Empty search feedback when query matches nothing in visible sections
              if (_searchQuery.isNotEmpty &&
                  (!showInstalledSection || installedFiltered.isEmpty) &&
                  (!showAvailableSection || availableFiltered.isEmpty))
                _buildEmptySearchState()
              else ...[
                // ==========================================
                // 4. INSTALLED AI APPS SECTION
                // ==========================================
                if (showInstalledSection) ...[
                  _buildSectionHeader(
                    icon: Icons.check_circle_rounded,
                    iconColor: const Color(0xFF10B981),
                    title: context.tr('installed_ai_apps'),
                    count: installedFiltered.length,
                    accentColor: const Color(0xFF10B981),
                  ),
                  const SizedBox(height: 12),
                  if (_isCheckingApps)
                    _buildCheckingPlaceholder()
                  else if (installedFiltered.isEmpty)
                    _buildNoInstalledYetCard()
                  else
                    ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: installedFiltered.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (ctx, index) {
                        return _buildAppStoreCard(
                          installedFiltered[index],
                          isInstalled: true,
                        );
                      },
                    ),
                  const SizedBox(height: 24),
                ],

                // ==========================================
                // 5. AVAILABLE TO INSTALL SECTION
                // ==========================================
                if (showAvailableSection) ...[
                  Container(
                    key: _availableSectionKey,
                    child: _buildSectionHeader(
                      icon: Icons.shop_rounded,
                      iconColor: p.accent,
                      title: context.tr('available_to_install'),
                      count: availableFiltered.length,
                      accentColor: p.accent,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (_isCheckingApps)
                    _buildCheckingPlaceholder()
                  else if (availableFiltered.isEmpty)
                    _buildAllInstalledBanner()
                  else
                    ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: availableFiltered.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (ctx, index) {
                        return _buildAppStoreCard(
                          availableFiltered[index],
                          isInstalled: false,
                        );
                      },
                    ),
                ],
              ],
            ],
          ),
        ),
      ),
    ),
    );
  }

  // ==========================================
  // WIDGET BUILDERS
  // ==========================================

  Widget _buildHeroCard(BuildContext context) {
    final p = AppPalette.of(context);
    final installedCount = _installedApps.length;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: RadialGradient(
          center: const Alignment(-0.6, -0.4),
          radius: 1.45,
          colors: p.isDark
              ? const [
                  Color(0xFF162860),
                  Color(0xFF0F183B),
                  Color(0xFF090E24),
                ]
              : const [
                  Color(0xFF2563EB),
                  Color(0xFF1E40AF),
                  Color(0xFF1E3A8A),
                ],
        ),
        border: Border.all(
          color: p.isDark
              ? const Color(0xFF00E5FF).withValues(alpha: 0.45)
              : const Color(0xFF60A5FA).withValues(alpha: 0.45),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: (p.isDark ? const Color(0xFF00E5FF) : const Color(0xFF2563EB))
                .withValues(alpha: 0.18),
            blurRadius: 18,
            spreadRadius: 1,
            offset: const Offset(0, 4),
          ),
          BoxShadow(
            color: const Color(0xFF8B5CF6).withValues(alpha: p.isDark ? 0.14 : 0.08),
            blurRadius: 24,
            spreadRadius: 2,
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: 22,
            top: 12,
            child: Icon(Icons.star, size: 10, color: Colors.white.withValues(alpha: 0.4)),
          ),
          Positioned(
            right: 85,
            bottom: 14,
            child: Icon(Icons.star, size: 8, color: const Color(0xFF00E5FF).withValues(alpha: 0.5)),
          ),
          Positioned(
            left: 138,
            top: 18,
            child: Icon(Icons.star, size: 7, color: const Color(0xFFFFB800).withValues(alpha: 0.45)),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
            child: Row(
              children: [
                // 3D Cyan Folder Graphic reflecting installed apps or default grid
                _build3dFolderIcon(),
                const SizedBox(width: 16),

                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              context.tr('ai_apps_folder'),
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w900,
                                color: Colors.white,
                                letterSpacing: 0.2,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: installedCount > 0
                                  ? const Color(0xFF10B981).withValues(alpha: 0.2)
                                  : const Color(0xFF00E5FF).withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: installedCount > 0
                                    ? const Color(0xFF10B981).withValues(alpha: 0.6)
                                    : const Color(0xFF00E5FF).withValues(alpha: 0.4),
                              ),
                            ),
                            child: Text(
                              '$installedCount/${AiAppsDirectory.apps.length}',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.bold,
                                color: installedCount > 0
                                    ? const Color(0xFF34D399)
                                    : const Color(0xFF38BDF8),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Text(
                        context.tr('ai_apps_folder_sub'),
                        style: TextStyle(
                          fontSize: 12,
                          color: const Color(0xFFBAE6FD).withValues(alpha: 0.92),
                          height: 1.35,
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Primary Button: "Open AI Apps Folder"
                      ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 48),
                        child: Material(
                          color: Colors.transparent,
                          borderRadius: BorderRadius.circular(20),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(20),
                            onTap: () => _openAiAppsFolderSheet(context),
                            child: Ink(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [Color(0xFF00B4D8), Color(0xFF0077B6)],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                                borderRadius: BorderRadius.circular(20),
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(0xFF00B4D8).withValues(alpha: 0.45),
                                    blurRadius: 10,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.folder_open_rounded, color: Colors.white, size: 17),
                                  const SizedBox(width: 8),
                                  Flexible(
                                    child: Text(
                                      context.tr('open_ai_apps_folder'),
                                      softWrap: true,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                        height: 1.25,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _build3dFolderIcon() {
    // Show installed shortcuts inside mini-grid if available, otherwise preview top 4
    final folderPreviewApps = _folderShortcutIds
        .map(AiAppsDirectory.findById)
        .whereType<AiAppItem>()
        .where(_isInstalled)
        .take(4)
        .toList();

    final displayApps = folderPreviewApps.isNotEmpty
        ? folderPreviewApps
        : AiAppsDirectory.apps.take(4).toList();

    return Container(
      width: 82,
      height: 82,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          colors: [Color(0xFF0077B6), Color(0xFF023E8A)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(
          color: const Color(0xFF00E5FF).withValues(alpha: 0.85),
          width: 1.8,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF00E5FF).withValues(alpha: 0.4),
            blurRadius: 14,
            spreadRadius: 1,
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(8.0),
        child: GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 6,
          crossAxisSpacing: 6,
          children: [
            for (final app in displayApps)
              Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [app.brandColor, app.secondaryColor],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(7),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.35),
                      blurRadius: 3,
                      offset: const Offset(0, 1),
                    ),
                  ],
                ),
                alignment: Alignment.center,
                child: _buildAppIcon(app, size: 15),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchBar() {
    final p = AppPalette.of(context);
    return Container(
      constraints: const BoxConstraints(minHeight: 48),
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: p.accent.withValues(alpha: 0.4),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: p.isDark
                ? const Color(0xFF00E5FF).withValues(alpha: 0.08)
                : Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
          ),
        ],
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Icon(Icons.search_rounded, color: p.accent, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _searchController,
              style: TextStyle(color: p.textPrimary, fontSize: 13.5),
              decoration: InputDecoration(
                hintText: context.tr('search_ai_apps_hint'),
                hintStyle: TextStyle(color: p.textMuted, fontSize: 13),
                border: InputBorder.none,
                isDense: true,
              ),
            ),
          ),
          if (_searchQuery.isNotEmpty)
            GestureDetector(
              onTap: () => _searchController.clear(),
              child: Icon(Icons.close_rounded, size: 18, color: p.textMuted),
            ),
        ],
      ),
    );
  }

  Widget _buildFilterRow() {
    final p = AppPalette.of(context);
    return Row(
      children: [
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: AiAppsDirectory.filterTabs.map((tab) {
                final selected = _selectedFilter == tab;
                final tabLabel = tab == 'All'
                    ? context.tr('all')
                    : tab == 'Installed'
                        ? context.tr('installed')
                        : tab == 'Not Installed'
                            ? context.tr('not_installed_filter')
                            : tab;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: GestureDetector(
                    onTap: () => setState(() => _selectedFilter = tab),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                      decoration: BoxDecoration(
                        gradient: selected
                            ? const LinearGradient(
                                colors: [Color(0xFF6366F1), Color(0xFF0284C7)],
                              )
                            : null,
                        color: selected ? null : p.card,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: selected ? p.accent : p.border,
                        ),
                      ),
                      child: Text(
                        tabLabel,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                          color: selected ? Colors.white : p.textSecondary,
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ),
        const SizedBox(width: 8),
        InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => _refreshAppStatuses(showFeedback: true),
          child: Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: p.card,
              shape: BoxShape.circle,
              border: Border.all(color: p.border),
            ),
            child: Icon(Icons.refresh_rounded, size: 17, color: p.accent),
          ),
        ),
      ],
    );
  }

  Widget _buildSectionHeader({
    required IconData icon,
    required Color iconColor,
    required String title,
    required int count,
    required Color accentColor,
  }) {
    final p = AppPalette.of(context);
    return Row(
      children: [
        Icon(icon, color: iconColor, size: 20),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            title,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: p.textPrimary,
              letterSpacing: 0.2,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            color: accentColor.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: accentColor.withValues(alpha: 0.4)),
          ),
          child: Text(
            '$count',
            style: TextStyle(
              color: accentColor,
              fontSize: 11,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAppStoreCard(AiAppItem app, {required bool isInstalled}) {
    final p = AppPalette.of(context);
    final borderColor = isInstalled
        ? const Color(0xFF10B981).withValues(alpha: 0.45)
        : (p.isDark ? app.brandColor.withValues(alpha: 0.35) : p.border);

    return GestureDetector(
      onTap: () => _openAppDetailSheet(context, app),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: p.card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: borderColor, width: 1.2),
          boxShadow: [
            BoxShadow(
              color: p.isDark
                  ? (isInstalled ? const Color(0xFF10B981) : app.brandColor).withValues(alpha: 0.12)
                  : Colors.black.withValues(alpha: 0.04),
              blurRadius: 12,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // App Icon
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [app.brandColor, app.secondaryColor],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(
                        color: app.brandColor.withValues(alpha: 0.35),
                        blurRadius: 10,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Center(child: _buildAppIcon(app, size: 25)),
                ),
                const SizedBox(width: 12),

                // App Name + Provider + Responsive Category Badge
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: double.infinity,
                        child: Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            Text(
                              app.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: p.textPrimary,
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                                height: 1.25,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: p.inputFill,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: p.border),
                              ),
                              child: Text(
                                context.trLabel(app.category),
                                maxLines: 2,
                                softWrap: true,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: p.textSecondary,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        app.provider,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: p.textMuted,
                          fontSize: 12,
                          height: 1.25,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Responsive Full-Width Action Button (minimum >= 48dp, explicit padding, wraps cleanly)
            _buildCardActionButton(app, isInstalled: isInstalled),
          ],
        ),
      ),
    );
  }

  Widget _buildCardActionButton(AiAppItem app, {required bool isInstalled}) {
    final bool usePlayStore = _supportsGooglePlay && app.hasAndroidApp;
    final Color bgColor;
    final IconData iconData;
    final String labelText;
    final VoidCallback onPressed;

    if (isInstalled) {
      bgColor = const Color(0xFF10B981);
      iconData = Icons.open_in_new_rounded;
      labelText = context.tr('open_app');
      onPressed = () => _launchInstalledApp(app);
    } else if (usePlayStore) {
      bgColor = const Color(0xFF0077B6);
      iconData = Icons.shop_rounded;
      labelText = context.tr('install_from_play_store');
      onPressed = () => _installFromPlayStore(app);
    } else {
      bgColor = const Color(0xFF0077B6);
      iconData = Icons.public_rounded;
      labelText = context.tr('open_website_action');
      onPressed = () => _openOfficialWebsite(app);
    }

    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        style: ElevatedButton.styleFrom(
          backgroundColor: bgColor,
          foregroundColor: Colors.white,
          elevation: 0,
          alignment: Alignment.center,
          minimumSize: const Size(double.infinity, 48),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          tapTargetSize: MaterialTapTargetSize.padded,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        icon: Icon(iconData, size: 18),
        label: Text(
          labelText,
          textAlign: TextAlign.center,
          softWrap: true,
          style: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.bold,
            height: 1.25,
          ),
        ),
        onPressed: onPressed,
      ),
    );
  }

  Widget _buildCheckingPlaceholder() {
    final p = AppPalette.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 20),
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.border),
      ),
      child: Center(
        child: SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(
            strokeWidth: 2.5,
            color: p.accent,
          ),
        ),
      ),
    );
  }

  Widget _buildNoInstalledYetCard() {
    final p = AppPalette.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.border),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: p.accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(Icons.apps_outage_rounded, color: p.accent, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              _searchQuery.isEmpty
                  ? context.tr('no_ai_apps_installed')
                  : context.tr('no_installed_match', {'query': _searchQuery}),
              style: TextStyle(
                color: p.textSecondary,
                fontSize: 12.5,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAllInstalledBanner() {
    final p = AppPalette.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: p.isDark
              ? const [Color(0xFF064E3B), Color(0xFF0F172A)]
              : const [Color(0xFFECFDF5), Color(0xFFD1FAE5)],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          Icon(
            Icons.verified_rounded,
            color: p.isDark ? const Color(0xFF34D399) : const Color(0xFF059669),
            size: 24,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              _searchQuery.isEmpty
                  ? context.tr('all_ai_apps_installed')
                  : context.tr('no_uninstalled_match', {'query': _searchQuery}),
              style: TextStyle(
                color: p.isDark ? Colors.white : const Color(0xFF065F46),
                fontSize: 12.5,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptySearchState() {
    final p = AppPalette.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 42, horizontal: 20),
      alignment: Alignment.center,
      child: Column(
        children: [
          Icon(Icons.search_off_rounded, size: 48, color: p.textMuted),
          const SizedBox(height: 10),
          Text(
            context.tr('no_ai_apps_match', {'query': _searchQuery}),
            textAlign: TextAlign.center,
            style: TextStyle(color: p.textPrimary, fontSize: 14, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => _searchController.clear(),
            child: Text(context.tr('clear_search'), style: TextStyle(color: p.accent)),
          ),
        ],
      ),
    );
  }
}

// ==================================================
// ANDROID HOME-SCREEN STYLE: AI APPS FOLDER SHEET
// ==================================================
class _AiAppsFolderSheet extends StatefulWidget {
  final AppLauncherService appLauncher;
  final List<String> initialFolderIds;
  final List<AiAppItem> installedApps;
  final ValueChanged<List<String>> onFolderChanged;
  final ValueChanged<AiAppItem> onLaunchApp;
  final VoidCallback onInstallFirstApp;

  const _AiAppsFolderSheet({
    required this.appLauncher,
    required this.initialFolderIds,
    required this.installedApps,
    required this.onFolderChanged,
    required this.onLaunchApp,
    required this.onInstallFirstApp,
  });

  @override
  State<_AiAppsFolderSheet> createState() => _AiAppsFolderSheetState();
}

class _AiAppsFolderSheetState extends State<_AiAppsFolderSheet> {
  late List<String> _folderIds;
  final TextEditingController _folderSearchController = TextEditingController();
  String _folderQuery = '';
  bool _isEditMode = false;

  @override
  void initState() {
    super.initState();
    _folderIds = List<String>.from(widget.initialFolderIds);
    _folderSearchController.addListener(() {
      if (mounted) {
        setState(() {
          _folderQuery = _folderSearchController.text.trim().toLowerCase();
        });
      }
    });
  }

  @override
  void dispose() {
    _folderSearchController.dispose();
    super.dispose();
  }

  List<AiAppItem> get _folderInstalledApps {
    final installedById = {for (final app in widget.installedApps) app.id: app};
    final result = <AiAppItem>[];
    for (final id in _folderIds) {
      final app = installedById[id];
      if (app != null) {
        result.add(app);
      }
    }
    return result;
  }

  List<AiAppItem> get _availableToAddApps {
    final inFolderSet = _folderIds.toSet();
    return widget.installedApps.where((app) => !inFolderSet.contains(app.id)).toList();
  }

  Future<void> _removeShortcut(AiAppItem app) async {
    final updated = await widget.appLauncher.removeFolderShortcut(app.id);
    if (!mounted) return;
    setState(() {
      _folderIds = updated;
    });
    widget.onFolderChanged(updated);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: const Color(0xFF1E293B),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
        content: Text(
          context.tr('removed_from_folder_snack', {'name': app.name}),
          style: const TextStyle(color: Colors.white, fontSize: 12.5),
        ),
      ),
    );
  }

  Future<void> _addShortcut(AiAppItem app) async {
    final updated = await widget.appLauncher.addFolderShortcut(app.id);
    if (!mounted) return;
    setState(() {
      _folderIds = updated;
    });
    widget.onFolderChanged(updated);
  }

  Future<void> _moveShortcut(String appId, int targetFolderIndex) async {
    final updated = await widget.appLauncher.moveFolderShortcut(appId, targetFolderIndex);
    if (!mounted) return;
    setState(() {
      _folderIds = updated;
    });
    widget.onFolderChanged(updated);
  }

  void _openAddAppsPicker() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppPalette.of(context).card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setPickerState) {
            final sp = AppPalette.of(ctx);
            final candidates = _availableToAddApps;
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.create_new_folder_rounded, color: sp.accent),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            ctx.tr('add_installed_to_folder'),
                            style: TextStyle(
                              color: sp.textPrimary,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        IconButton(
                          icon: Icon(Icons.close_rounded, color: sp.textMuted),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (candidates.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 20),
                        child: Center(
                          child: Text(
                            widget.installedApps.isEmpty
                                ? ctx.tr('no_ai_apps_device_yet')
                                : ctx.tr('all_installed_in_folder'),
                            textAlign: TextAlign.center,
                            style: TextStyle(color: sp.textSecondary, fontSize: 13),
                          ),
                        ),
                      )
                    else
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 300),
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: candidates.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 8),
                          itemBuilder: (_, idx) {
                            final app = candidates[idx];
                            return Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              decoration: BoxDecoration(
                                color: sp.inputFill,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: sp.border),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 38,
                                    height: 38,
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        colors: [app.brandColor, app.secondaryColor],
                                      ),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Center(
                                      child: Icon(
                                        app.iconData ?? Icons.smart_toy_rounded,
                                        color: Colors.white,
                                        size: 20,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          app.name,
                                          style: TextStyle(
                                            color: sp.textPrimary,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 13.5,
                                          ),
                                        ),
                                        Text(
                                          app.provider,
                                          style: TextStyle(color: sp.textMuted, fontSize: 11),
                                        ),
                                      ],
                                    ),
                                  ),
                                  ElevatedButton.icon(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFF0077B6),
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 10,
                                      ),
                                      minimumSize: const Size(64, 42),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                    ),
                                    icon: const Icon(Icons.add_rounded, size: 15),
                                    label: Text(ctx.tr('add_short'), style: const TextStyle(fontSize: 12.5)),
                                    onPressed: () async {
                                      await _addShortcut(app);
                                      setPickerState(() {});
                                    },
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final allFolderApps = _folderInstalledApps;
    final visibleFolderApps = _folderQuery.isEmpty
        ? allFolderApps
        : allFolderApps.where((app) {
            return app.name.toLowerCase().contains(_folderQuery) ||
                app.provider.toLowerCase().contains(_folderQuery) ||
                app.category.toLowerCase().contains(_folderQuery);
          }).toList();

    return DraggableScrollableSheet(
      initialChildSize: 0.86,
      minChildSize: 0.55,
      maxChildSize: 0.95,
      builder: (ctx, scrollController) {
        return ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
            child: Container(
              decoration: BoxDecoration(
                color: p.isDark
                    ? const Color(0xFF070E24).withValues(alpha: 0.96)
                    : Colors.white.withValues(alpha: 0.96),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
                border: Border.all(
                  color: p.isDark
                      ? const Color(0xFF00E5FF).withValues(alpha: 0.45)
                      : p.border,
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: (p.isDark ? const Color(0xFF00E5FF) : Colors.black)
                        .withValues(alpha: p.isDark ? 0.2 : 0.12),
                    blurRadius: 28,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: Column(
                children: [
                  const SizedBox(height: 10),
                  // Drag handle
                  Container(
                    width: 44,
                    height: 4,
                    decoration: BoxDecoration(
                      color: p.isDark ? Colors.white24 : const Color(0xFFCBD5E1),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),

                  // Folder Header
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 12, 12, 8),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(9),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF00B4D8), Color(0xFF0077B6)],
                            ),
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: [
                              BoxShadow(
                                color: p.accent.withValues(alpha: p.isDark ? 0.35 : 0.2),
                                blurRadius: 8,
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.folder_special_rounded,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                context.tr('ai_apps_folder'),
                                style: TextStyle(
                                  color: p.textPrimary,
                                  fontSize: 17.5,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                widget.installedApps.isEmpty
                                    ? context.tr('install_play_to_populate')
                                    : (allFolderApps.length == 1
                                        ? context.tr('n_apps_in_folder_one')
                                        : context.tr('n_apps_in_folder_many', {'count': '${allFolderApps.length}'})),
                                style: TextStyle(color: p.textMuted, fontSize: 11.5),
                              ),
                            ],
                          ),
                        ),
                        if (widget.installedApps.isNotEmpty) ...[
                          // Add installed app to folder
                          TextButton.icon(
                            onPressed: _openAddAppsPicker,
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            icon: Icon(Icons.add_rounded, size: 17, color: p.accent),
                            label: Text(
                              context.tr('add_short'),
                              style: TextStyle(
                                color: p.accent,
                                fontSize: 12.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          if (allFolderApps.isNotEmpty)
                            TextButton(
                              onPressed: () => setState(() => _isEditMode = !_isEditMode),
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              child: Text(
                                _isEditMode ? context.tr('done') : context.tr('customize_btn'),
                                style: TextStyle(
                                  color: _isEditMode
                                      ? (p.isDark ? const Color(0xFF34D399) : const Color(0xFF059669))
                                      : p.purple,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                        ],
                        IconButton(
                          icon: Icon(Icons.close_rounded, color: p.textMuted),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ],
                    ),
                  ),

                  // Search bar inside folder when installed apps are in the folder
                  if (allFolderApps.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 44),
                        decoration: BoxDecoration(
                          color: p.inputFill,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: p.border),
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: Row(
                          children: [
                            Icon(Icons.search_rounded, size: 19, color: p.accent),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextField(
                                controller: _folderSearchController,
                                style: TextStyle(color: p.textPrimary, fontSize: 13),
                                decoration: InputDecoration(
                                  hintText: context.tr('search_folder_hint'),
                                  hintStyle: TextStyle(color: p.textMuted, fontSize: 12),
                                  border: InputBorder.none,
                                  isDense: true,
                                ),
                              ),
                            ),
                            if (_folderQuery.isNotEmpty)
                              GestureDetector(
                                onTap: () => _folderSearchController.clear(),
                                child: Icon(Icons.close_rounded, size: 16, color: p.textMuted),
                              ),
                          ],
                        ),
                      ),
                    ),

                  if (_isEditMode && allFolderApps.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                        decoration: BoxDecoration(
                          color: p.isDark
                              ? const Color(0xFF1E1B4B).withValues(alpha: 0.65)
                              : const Color(0xFFF3E8FF),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: p.purple.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Text(
                          context.tr('drag_drop_folder_hint'),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: p.isDark ? const Color(0xFFE9D5FF) : const Color(0xFF6B21A8),
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ),

                  Divider(color: p.border, height: 16),

                  // Folder Body
                  Expanded(
                    child: _buildFolderBody(
                      scrollController: scrollController,
                      allFolderApps: allFolderApps,
                      visibleFolderApps: visibleFolderApps,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildFolderBody({
    required ScrollController scrollController,
    required List<AiAppItem> allFolderApps,
    required List<AiAppItem> visibleFolderApps,
  }) {
    final p = AppPalette.of(context);

    // 1. Encouraging Empty State when NO AI apps are installed on device yet
    if (widget.installedApps.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 88,
                height: 88,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      p.accent.withValues(alpha: p.isDark ? 0.28 : 0.16),
                      p.cardElevated,
                    ],
                  ),
                  border: Border.all(
                    color: p.accent.withValues(alpha: 0.55),
                    width: 1.5,
                  ),
                ),
                child: Icon(
                  Icons.folder_copy_rounded,
                  size: 42,
                  color: p.accent,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                context.tr('folder_empty_title'),
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: p.textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                context.tr('folder_empty_desc'),
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: p.textSecondary,
                  fontSize: 13,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 22),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0077B6),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                  elevation: 4,
                ),
                icon: const Icon(Icons.shop_rounded, size: 18),
                label: Text(
                  context.tr('install_first_ai_app'),
                  style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold),
                ),
                onPressed: widget.onInstallFirstApp,
              ),
            ],
          ),
        ),
      );
    }

    // 2. Installed apps exist, but all shortcuts were removed from folder
    if (allFolderApps.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.create_new_folder_outlined, size: 54, color: p.accent),
              const SizedBox(height: 14),
              Text(
                context.tr('no_shortcuts_folder'),
                style: TextStyle(color: p.textPrimary, fontSize: 17, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Text(
                widget.installedApps.length == 1
                    ? context.tr('installed_back_hint_one')
                    : context.tr('installed_back_hint_many', {'count': '${widget.installedApps.length}'}),
                textAlign: TextAlign.center,
                style: TextStyle(color: p.textMuted, fontSize: 12.5, height: 1.4),
              ),
              const SizedBox(height: 18),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0077B6),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: Text(
                  context.tr('add_installed_apps'),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                onPressed: _openAddAppsPicker,
              ),
            ],
          ),
        ),
      );
    }

    // 3. No search results inside folder
    if (visibleFolderApps.isEmpty) {
      return Center(
        child: Text(
          context.tr('no_folder_apps_match', {'query': _folderQuery}),
          style: TextStyle(color: p.textMuted, fontSize: 13),
        ),
      );
    }

    // 4. Clean Android Home-Screen Folder Grid
    return GridView.builder(
      key: const Key('ai_apps_folder_grid'),
      controller: scrollController,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: MediaQuery.of(context).size.width > 540 ? 4 : 3,
        crossAxisSpacing: 16,
        mainAxisSpacing: 18,
        childAspectRatio: _isEditMode ? 0.72 : 0.84,
      ),
      itemCount: visibleFolderApps.length,
      itemBuilder: (ctx, index) {
        final app = visibleFolderApps[index];
        final fullFolderIndex = _folderIds.indexOf(app.id);
        return _buildAndroidFolderTile(app, fullFolderIndex);
      },
    );
  }

  Widget _buildAndroidFolderTile(AiAppItem app, int folderIndex) {
    final tileCore = _buildTileCore(app, folderIndex);

    // Disable drag reordering while actively filtered by a search query
    if (_folderQuery.isNotEmpty) {
      return tileCore;
    }

    return DragTarget<String>(
      onWillAcceptWithDetails: (details) => details.data != app.id,
      onAcceptWithDetails: (details) {
        if (folderIndex >= 0) {
          _moveShortcut(details.data, folderIndex);
        }
      },
      builder: (context, candidateData, rejectedData) {
        final isDropTarget = candidateData.isNotEmpty;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: isDropTarget
                ? Border.all(color: const Color(0xFF00E5FF), width: 2)
                : null,
            color: isDropTarget ? const Color(0xFF00E5FF).withValues(alpha: 0.1) : null,
          ),
          child: LongPressDraggable<String>(
            data: app.id,
            onDragStarted: () {
              if (!_isEditMode) {
                setState(() => _isEditMode = true);
              }
            },
            feedback: Material(
              color: Colors.transparent,
              child: Transform.scale(
                scale: 1.08,
                child: SizedBox(
                  width: 84,
                  child: _buildIconSquare(app, size: 64),
                ),
              ),
            ),
            childWhenDragging: Opacity(opacity: 0.3, child: tileCore),
            child: tileCore,
          ),
        );
      },
    );
  }

  Widget _buildTileCore(AiAppItem app, int folderIndex) {
    final p = AppPalette.of(context);
    return GestureDetector(
      onTap: () {
        if (_isEditMode) return;
        widget.onLaunchApp(app);
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              _buildIconSquare(app, size: 64),
              if (_isEditMode)
                Positioned(
                  right: -6,
                  top: -6,
                  child: GestureDetector(
                    onTap: () => _removeShortcut(app),
                    child: Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF43F5E),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 1.5),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.4),
                            blurRadius: 4,
                          ),
                        ],
                      ),
                      child: const Icon(Icons.close_rounded, color: Colors.white, size: 14),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            app.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: p.textPrimary,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (_isEditMode) ...[
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                GestureDetector(
                  onTap: folderIndex > 0 ? () => _moveShortcut(app.id, folderIndex - 1) : null,
                  child: Icon(
                    Icons.arrow_circle_left_outlined,
                    size: 18,
                    color: folderIndex > 0
                        ? p.accent
                        : (p.isDark ? Colors.white24 : p.textMuted.withValues(alpha: 0.35)),
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: folderIndex >= 0 && folderIndex < _folderIds.length - 1
                      ? () => _moveShortcut(app.id, folderIndex + 1)
                      : null,
                  child: Icon(
                    Icons.arrow_circle_right_outlined,
                    size: 18,
                    color: folderIndex >= 0 && folderIndex < _folderIds.length - 1
                        ? p.accent
                        : (p.isDark ? Colors.white24 : p.textMuted.withValues(alpha: 0.35)),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildIconSquare(AiAppItem app, {double size = 64}) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [app.brandColor, app.secondaryColor],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.25),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: app.brandColor.withValues(alpha: 0.45),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Center(
        child: app.assetIcon != null
            ? Image.asset(
                app.assetIcon!,
                width: size * 0.5,
                height: size * 0.5,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => Icon(
                  app.iconData ?? Icons.smart_toy_rounded,
                  color: Colors.white,
                  size: size * 0.48,
                ),
              )
            : Icon(
                app.iconData ?? Icons.smart_toy_rounded,
                color: Colors.white,
                size: size * 0.48,
              ),
      ),
    );
  }
}

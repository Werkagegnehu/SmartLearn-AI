import 'package:flutter/material.dart';
import 'package:smartlearn_ai/core/localization/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shimmer/shimmer.dart';
import 'package:smartlearn_ai/core/constants/app_colors.dart';
import 'package:smartlearn_ai/core/utils/youtube_utils.dart';
import 'package:smartlearn_ai/core/widgets/animated_pressable.dart';
import 'package:smartlearn_ai/features/ai_tutor/ai_tutor_screen.dart';
import 'package:smartlearn_ai/features/auth/presentation/auth_provider.dart';
import 'package:smartlearn_ai/features/library/data/library_repository.dart';
import 'package:smartlearn_ai/features/library/presentation/admin_library_manager_screen.dart';
import 'package:smartlearn_ai/features/library/presentation/book_detail_screen.dart';
import 'package:smartlearn_ai/features/library/presentation/edu_app_category_screen.dart';
import 'package:smartlearn_ai/features/library/presentation/edu_app_detail_screen.dart';
import 'package:smartlearn_ai/features/library/presentation/edu_apps_provider.dart';
import 'package:smartlearn_ai/features/library/presentation/library_provider.dart';
import 'package:smartlearn_ai/features/library/presentation/pdf_reader_screen.dart';
import 'package:smartlearn_ai/features/library/presentation/widgets/edu_app_card.dart';
import 'package:smartlearn_ai/features/library/presentation/widgets/library_cover_widget.dart';
import 'package:smartlearn_ai/features/library/presentation/widgets/library_resource_list.dart';
import 'package:smartlearn_ai/features/quizzes/data/quiz_repository.dart';
import 'package:smartlearn_ai/features/quizzes/presentation/quiz_taking_screen.dart';
import 'package:smartlearn_ai/features/videos/data/video_repository.dart';
import 'package:smartlearn_ai/features/videos/presentation/video_player_screen.dart';
import 'package:smartlearn_ai/features/videos/presentation/videos_screen.dart';
import 'package:url_launcher/url_launcher.dart';

class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> with WidgetsBindingObserver {
  final TextEditingController _searchController = TextEditingController();
  final GlobalKey _authorizedPdfSectionKey = GlobalKey();
  EduAppModel? _failedApp;
  String? _failedMessage;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _searchController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshOnResume();
    }
  }

  Future<void> _refreshOnResume() async {
    final newly = await ref.read(eduAppsStoreProvider.notifier).refreshInstalledStates();
    if (!mounted) return;
    if (newly.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.tr('now_installed_ready', {'names': newly.join(', ')})),
          backgroundColor: AppColors.success,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _handleAppPrimaryAction(EduAppModel app) async {
    setState(() {
      _failedApp = null;
      _failedMessage = null;
    });
    final outcome = await ref.read(eduAppsStoreProvider.notifier).openAppOrGetFromStore(app);
    if (!mounted) return;
    if (!outcome.success) {
      setState(() {
        _failedApp = app;
        _failedMessage = outcome.message;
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

  void _openResource(LibraryResourceModel resource) {
    ref.read(libraryExplorerProvider.notifier).recordOpenedResource(resource);
    if (resource.isVideo && (resource.externalUrl ?? '').isNotEmpty) {
      final src = YouTubeUtils.resolveSource(url: resource.externalUrl!);
      final video = VideoModel(
        id: resource.id,
        title: resource.title,
        description: resource.description ?? '${resource.author} • ${resource.verificationStatus}',
        youtubeUrl: resource.externalUrl!,
        youtubeVideoId: src.youtubeVideoId ?? '',
        sourceType: src.type.name,
        thumbnailUrl: src.youtubeVideoId != null ? YouTubeUtils.getThumbnailUrl(src.youtubeVideoId) : '',
        durationSeconds: null,
        channelTitle: resource.author,
        category: resource.subjectName ?? resource.courseTitle ?? context.tr('library'),
        gradeLevel: resource.gradeName ?? 'Grade 9',
        subject: resource.subjectName ?? context.tr('general_word'),
      );
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => VideoPlayerScreen(
            video: video,
            isServerVideoRecord: false,
          ),
        ),
      );
      return;
    }

    if (resource.hasFile || resource.isPdf || resource.isWordDoc || resource.isSlides) {
      if (resource.isTextbookCategory) {
        Navigator.push(context, MaterialPageRoute(builder: (_) => BookDetailScreen(resource: resource)));
      } else {
        Navigator.push(context, MaterialPageRoute(builder: (_) => PdfReaderScreen(resource: resource)));
      }
      return;
    }

    if ((resource.externalUrl ?? '').isNotEmpty) {
      final uri = Uri.tryParse(resource.externalUrl!);
      if (uri != null) {
        launchUrl(uri, mode: LaunchMode.externalApplication);
        return;
      }
    }

    Navigator.push(context, MaterialPageRoute(builder: (_) => PdfReaderScreen(resource: resource)));
  }

  Future<void> _openSubjectQuiz(String topicName) async {
    try {
      final quizzes = await ref.read(quizRepositoryProvider).getQuizzes();
      if (!mounted) return;
      final lowerTopic = topicName.toLowerCase();
      final matched = quizzes.where((q) => q.title.toLowerCase().contains(lowerTopic)).firstOrNull ??
          quizzes.firstOrNull;
      if (matched != null) {
        Navigator.push(context, MaterialPageRoute(builder: (_) => QuizTakingScreen(quiz: matched)));
        return;
      }
    } catch (_) {}
    if (!mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AiTutorScreen(
          initialPrompt: context.tr('quiz_prompt_template', {'topic': topicName}),
        ),
      ),
    );
  }

  void _openAiForContext(String topicName) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AiTutorScreen(
          initialPrompt: context.tr('study_prompt_template', {'topic': topicName}),
        ),
      ),
    );
  }

  void _openAdminManager({int? subjectId, int? courseId}) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AdminLibraryManagerScreen(
          preselectedSubjectId: subjectId,
          preselectedCourseId: courseId,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final explorer = ref.watch(libraryExplorerProvider);
    final notifier = ref.read(libraryExplorerProvider.notifier);
    final user = ref.watch(authStateProvider).user;
    final canManage = user != null && (user.role == 'admin' || user.role == 'teacher');
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgTop = isDark ? const Color(0xFF060B18) : const Color(0xFFF6F8FC);

    return PopScope(
      canPop: !explorer.canGoBack,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && explorer.canGoBack) {
          notifier.goBack();
        }
      },
      child: Scaffold(
        backgroundColor: bgTop,
        appBar: AppBar(
          leading: explorer.canGoBack
              ? IconButton(
                  key: const Key('library_back_button'),
                  icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 19),
                  onPressed: notifier.goBack,
                )
              : null,
          title: Text(
            context.tr('library'),
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 19),
          ),
          backgroundColor: isDark ? const Color(0xFF0B142B) : Colors.white,
          foregroundColor: isDark ? Colors.white : const Color(0xFF0F172A),
          elevation: 0,
          scrolledUnderElevation: 1,
          actions: [
            IconButton(
              key: const Key('library_refresh_apps_button'),
              icon: const Icon(Icons.sync_rounded),
              tooltip: context.tr('refresh_status'),
              onPressed: () {
                ref.read(eduAppsStoreProvider.notifier).refreshInstalledStates();
              },
            ),
            IconButton(
              key: const Key('library_bookmarks_button'),
              icon: const Icon(Icons.bookmarks_outlined),
              tooltip: context.tr('favorites'),
              onPressed: notifier.openBookmarksView,
            ),
            if (canManage)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: TextButton.icon(
                  key: const Key('library_admin_manage_button'),
                  onPressed: () => _openAdminManager(
                    subjectId: explorer.selectedSubject?.id,
                    courseId: explorer.selectedCourse?.id,
                  ),
                  icon: Icon(
                    Icons.upload_file_rounded,
                    size: 18,
                    color: isDark ? const Color(0xFF38BDF8) : AppColors.primary,
                  ),
                  label: Text(
                    context.tr('import_short'),
                    style: TextStyle(
                      color: isDark ? const Color(0xFF38BDF8) : AppColors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
          ],
        ),
        body: Column(
          children: [
            // Clean Search & Breadcrumb Header
            Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF0B142B) : Colors.white,
                border: Border(
                  bottom: BorderSide(
                    color: isDark ? const Color(0xFF1A284C) : const Color(0xFFE2E8F0),
                    width: 1,
                  ),
                ),
              ),
              child: Column(
                children: [
                  TextField(
                    key: const Key('library_search_field'),
                    controller: _searchController,
                    onSubmitted: notifier.searchResources,
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText: context.tr('search_apps_books_hint'),
                      hintStyle: TextStyle(
                        fontSize: 13.5,
                        color: isDark ? const Color(0xFF8B9DC3) : const Color(0xFF64748B),
                      ),
                      prefixIcon: Icon(
                        Icons.search_rounded,
                        size: 20,
                        color: isDark ? const Color(0xFF38BDF8) : AppColors.primary,
                      ),
                      suffixIcon: _searchController.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.close_rounded, size: 18),
                              onPressed: () {
                                _searchController.clear();
                                ref.read(eduAppsStoreProvider.notifier).setSearchQuery('');
                                notifier.goHome();
                                setState(() {});
                              },
                            )
                          : null,
                      isDense: true,
                      filled: true,
                      fillColor: isDark ? const Color(0xFF111E3D) : const Color(0xFFF1F5F9),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    onChanged: (val) {
                      ref.read(eduAppsStoreProvider.notifier).setSearchQuery(val);
                      setState(() {});
                    },
                  ),
                  if (explorer.breadcrumbs.length > 1) ...[
                    const SizedBox(height: 10),
                    _buildBreadcrumbs(explorer, notifier, isDark),
                  ],
                ],
              ),
            ),

            Expanded(
              child: RefreshIndicator(
                onRefresh: () async {
                  await Future.wait([
                    notifier.refreshCurrentResources(),
                    ref.read(eduAppsStoreProvider.notifier).loadStore(),
                  ]);
                },
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (child, anim) => FadeTransition(
                    opacity: anim,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0.03, 0),
                        end: Offset.zero,
                      ).animate(anim),
                      child: child,
                    ),
                  ),
                  child: KeyedSubtree(
                    key: ValueKey('${explorer.step.name}_${explorer.isLoading}_${explorer.errorMessage ?? ""}'),
                    child: _buildBodyForStep(explorer, notifier, canManage, isDark),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBreadcrumbs(
    LibraryExplorerState state,
    LibraryExplorerNotifier notifier,
    bool isDark,
  ) {
    final crumbs = state.breadcrumbs;
    return SizedBox(
      height: 30,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: crumbs.length,
        separatorBuilder: (_, __) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Icon(Icons.chevron_right_rounded, size: 16, color: isDark ? Colors.white38 : Colors.black38),
        ),
        itemBuilder: (_, idx) {
          final crumb = crumbs[idx];
          final isLast = idx == crumbs.length - 1;
          return InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: isLast ? null : () => notifier.jumpToStep(crumb.step),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: isLast
                    ? AppColors.primary.withValues(alpha: isDark ? 0.24 : 0.12)
                    : (isDark ? const Color(0xFF111E3D) : const Color(0xFFF1F5F9)),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                crumb.label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: isLast ? FontWeight.w700 : FontWeight.w500,
                  color: isLast
                      ? (isDark ? const Color(0xFF38BDF8) : AppColors.primary)
                      : (isDark ? Colors.white70 : const Color(0xFF475569)),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildBodyForStep(
    LibraryExplorerState state,
    LibraryExplorerNotifier notifier,
    bool canManage,
    bool isDark,
  ) {
    if (state.isLoading) {
      return _buildSkeletonLoader(isDark);
    }
    if (state.errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                state.isOffline ? Icons.cloud_off_rounded : Icons.error_outline_rounded,
                size: 52,
                color: Colors.amber,
              ),
              const SizedBox(height: 12),
              Text(
                state.errorMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 14),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: notifier.refreshCurrentResources,
                icon: const Icon(Icons.refresh),
                label: Text(context.tr('retry')),
              ),
            ],
          ),
        ),
      );
    }

    switch (state.step) {
      case LibraryExplorerStep.home:
        return _buildHomePortal(state, notifier, isDark);
      case LibraryExplorerStep.gradeSelect:
        return _buildGradeSelector(state, notifier, isDark);
      case LibraryExplorerStep.streamSelect:
        return _buildStreamSelector(state, notifier, isDark);
      case LibraryExplorerStep.subjectSelect:
        return _buildSubjectSelector(state, notifier, isDark);
      case LibraryExplorerStep.subjectResources:
      case LibraryExplorerStep.courseResources:
        return _buildResourcesBrowser(state, notifier, canManage, isDark);
      case LibraryExplorerStep.onlineResources:
        return _buildOnlineResourcesView(state, notifier, isDark);
      case LibraryExplorerStep.downloadedBooks:
        return _buildDownloadedBooksView(state, notifier, isDark);
      case LibraryExplorerStep.institutionSelect:
        return _buildInstitutionSelector(state, notifier, isDark);
      case LibraryExplorerStep.facultySelect:
        return _buildFacultySelector(state, notifier, isDark);
      case LibraryExplorerStep.departmentSelect:
        return _buildDepartmentSelector(state, notifier, isDark);
      case LibraryExplorerStep.yearSelect:
        return _buildYearSelector(state, notifier, isDark);
      case LibraryExplorerStep.semesterSelect:
        return _buildSemesterSelector(state, notifier, isDark);
      case LibraryExplorerStep.courseSelect:
        return _buildCourseSelector(state, notifier, isDark);
      case LibraryExplorerStep.searchResults:
      case LibraryExplorerStep.savedBookmarks:
        return _buildFlatResourceResults(state, notifier, isDark);
    }
  }

  Widget _buildSkeletonLoader(bool isDark) {
    final base = isDark ? const Color(0xFF0E1A36) : const Color(0xFFE2E8F0);
    final highlight = isDark ? const Color(0xFF1A2D58) : const Color(0xFFF8FAFC);
    return Shimmer.fromColors(
      baseColor: base,
      highlightColor: highlight,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: 4,
        itemBuilder: (_, __) => Container(
          height: 86,
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: base,
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
    );
  }

  Widget _buildHomePortal(
    LibraryExplorerState state,
    LibraryExplorerNotifier notifier,
    bool isDark,
  ) {
    final width = MediaQuery.of(context).size.width;
    final isWide = width >= 720;
    final remembered = state.levels.where((l) => l.slug == state.rememberedLevelSlug).firstOrNull;
    final muted = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final store = ref.watch(eduAppsStoreProvider);
    final appNotifier = ref.read(eduAppsStoreProvider.notifier);
    final hasAppFilter = store.activeFilter != EduAppFilterTab.all || store.searchQuery.trim().isNotEmpty;
    final filteredApps = store.filteredApps();
    final recentApps = store.recentApps;
    final catCols = width >= 980 ? 3 : 2;

    return ListView(
      key: const Key('library_home_list_view'),
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 100),
      children: [
        // 1. EDUCATION APP STORE HEADER & FILTER BAR
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.tr('edu_app_store_title'),
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 2),
                ],
              ),
            ),
            if (store.isRefreshingInstalled)
              const Padding(
                padding: EdgeInsets.only(right: 6),
                child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
              ),
          ],
        ),
        Text(
          context.tr('edu_app_store_desc'),
          style: TextStyle(fontSize: 12.8, color: muted),
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final f in [
                (EduAppFilterTab.all, context.tr('edu_filter_all'), 'edu_filter_all'),
                (EduAppFilterTab.installed, context.tr('installed'), 'edu_filter_installed'),
                (EduAppFilterTab.favorites, context.tr('favorites'), 'edu_filter_favorites'),
                (EduAppFilterTab.recent, context.tr('edu_filter_recent'), 'edu_filter_recent'),
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    key: Key(f.$3),
                    selected: store.activeFilter == f.$1,
                    label: Text(f.$2),
                    onSelected: (_) => appNotifier.setFilter(f.$1),
                  ),
                ),
              ActionChip(
                avatar: const Icon(Icons.menu_book_rounded, size: 16),
                label: Text(context.tr('authorized_pdfs')),
                onPressed: () {
                  final ctx = _authorizedPdfSectionKey.currentContext;
                  if (ctx != null) {
                    Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 300));
                  }
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        if (_failedMessage != null && _failedApp != null)
          Container(
            padding: const EdgeInsets.all(12),
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: Colors.amber.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.amber.shade700.withValues(alpha: 0.35)),
            ),
            child: Row(
              children: [
                Icon(Icons.warning_amber_rounded, color: Colors.amber.shade700),
                const SizedBox(width: 10),
                Expanded(child: Text(_failedMessage!, style: const TextStyle(fontSize: 12.5))),
                TextButton(
                  onPressed: () => appNotifier.openGooglePlayListing(_failedApp!),
                  child: Text(context.tr('google_play')),
                ),
              ],
            ),
          ),

        if (store.errorMessage != null && store.categories.isEmpty && store.apps.isEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            margin: const EdgeInsets.only(bottom: 16),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF0E1832) : Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.error.withValues(alpha: 0.35)),
            ),
            child: Column(
              children: [
                const Icon(Icons.cloud_off_rounded, color: AppColors.error, size: 36),
                const SizedBox(height: 8),
                Text(store.errorMessage!, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13)),
                const SizedBox(height: 10),
                ElevatedButton.icon(
                  onPressed: appNotifier.loadStore,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: Text(context.tr('retry_app_store')),
                ),
              ],
            ),
          )
        else if (store.isLoading && store.categories.isEmpty)
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: catCols,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              mainAxisExtent: 112,
            ),
            itemCount: 4,
            itemBuilder: (_, __) => Container(
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF0E1A36) : const Color(0xFFE2E8F0),
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          )
        else if (hasAppFilter) ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                context.tr('matching_apps_count', {'count': '${filteredApps.length}'}),
                style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
              ),
              TextButton(
                onPressed: () {
                  _searchController.clear();
                  appNotifier.setSearchQuery('');
                  appNotifier.setFilter(EduAppFilterTab.all);
                },
                child: Text(context.tr('reset')),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (filteredApps.isEmpty)
            Container(
              padding: const EdgeInsets.all(20),
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF0E1832) : Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: isDark ? const Color(0xFF1E2D52) : const Color(0xFFE2E8F0)),
              ),
              child: Column(
                children: [
                  Icon(Icons.apps_outage_rounded, size: 38, color: muted),
                  const SizedBox(height: 8),
                  Text(
                    store.activeFilter == EduAppFilterTab.installed
                        ? context.tr('empty_installed_apps_msg')
                        : (store.activeFilter == EduAppFilterTab.favorites
                            ? context.tr('empty_favorite_apps_msg')
                            : context.tr('empty_matching_apps_msg')),
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 13),
                  ),
                ],
              ),
            )
          else
            ...filteredApps.map(
              (app) => EduAppCard(
                app: app,
                isInstalled: store.isInstalled(app),
                onTapCard: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => EduAppDetailScreen(initialApp: app)),
                ),
                onTapPrimaryAction: () => _handleAppPrimaryAction(app),
                onToggleFavorite: () => appNotifier.toggleFavorite(app),
              ),
            ),
          const SizedBox(height: 16),
        ] else ...[
          // 2. RECENTLY OPENED APPS
          if (recentApps.isNotEmpty) ...[
            Text(
              context.tr('recently_opened_apps'),
              style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 108,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: recentApps.length,
                separatorBuilder: (_, __) => const SizedBox(width: 10),
                itemBuilder: (_, idx) {
                  final app = recentApps[idx];
                  final inst = store.isInstalled(app);
                  return SizedBox(
                    width: 176,
                    child: Card(
                      margin: EdgeInsets.zero,
                      elevation: isDark ? 0 : 1,
                      color: isDark ? const Color(0xFF0E1832) : Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(color: isDark ? const Color(0xFF1E2D52) : const Color(0xFFE2E8F0)),
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => EduAppDetailScreen(initialApp: app)),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(10),
                          child: Row(
                            children: [
                              buildEduAppAvatar(app, size: 42, radius: 12),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      app.name,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 12.2, fontWeight: FontWeight.w700, height: 1.2),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      inst ? context.tr('tap_to_open') : context.tr('google_play'),
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: inst ? AppColors.success : muted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 18),
          ],

          // 3. SEVEN CATEGORIZED APP STORE FOLDERS
          if (store.categories.isNotEmpty) ...[
            Text(
              context.tr('browse_app_categories'),
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: catCols,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                mainAxisExtent: 124,
              ),
              itemCount: store.categories.length,
              itemBuilder: (_, idx) {
                final cat = store.categories[idx];
                return _EduCategoryFolderCard(
                  category: cat,
                  isDark: isDark,
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => EduAppCategoryScreen(
                        category: cat,
                        onOpenAuthorizedPdfHub: () {
                          final ctx = _authorizedPdfSectionKey.currentContext;
                          if (ctx != null) {
                            Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 300));
                          }
                        },
                      ),
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 22),
          ],
        ],

        // 4. AUTHORIZED PDFs & CURRICULUM HUB (SEPARATE FROM EXTERNAL PLAY APPS)
        Divider(key: _authorizedPdfSectionKey, height: 28),
        if (state.lastOpenedResource != null) ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                context.tr('continue_reading'),
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              if (state.readingHistory.length > 1)
                TextButton(
                  onPressed: notifier.openBookmarksView,
                  child: Text(context.tr('history')),
                ),
            ],
          ),
          const SizedBox(height: 8),
          _ContinueReadingCard(
            resource: state.lastOpenedResource!,
            onTap: () => _openResource(state.lastOpenedResource!),
          ),
          const SizedBox(height: 18),
        ],

        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                context.tr('explore_curriculum'),
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
            ),
            if (remembered != null)
              TextButton.icon(
                onPressed: () => notifier.selectEducationLevel(remembered),
                icon: const Icon(Icons.history_rounded, size: 16),
                label: Text(context.tr('resume_level', {'name': remembered.shortName})),
              ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          context.tr('explore_curriculum_desc'),
          style: TextStyle(fontSize: 12.8, color: muted),
        ),
        const SizedBox(height: 12),

        if (isWide)
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: width >= 1020 ? 3 : 2,
              crossAxisSpacing: 14,
              mainAxisSpacing: 14,
              mainAxisExtent: 122,
            ),
            itemCount: state.levels.length,
            itemBuilder: (_, idx) => _EducationLevelCard(
              level: state.levels[idx],
              onTap: () => notifier.selectEducationLevel(state.levels[idx]),
            ),
          )
        else
          ...state.levels.map(
            (lvl) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _EducationLevelCard(
                level: lvl,
                onTap: () => notifier.selectEducationLevel(lvl),
              ),
            ),
          ),

        // 5. ONLINE RESOURCES, FAVORITES & DOWNLOADED BOOKS HUB
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: _QuickHubTile(
                key: const Key('library_online_resources_card'),
                icon: Icons.public_rounded,
                accent: const Color(0xFF0891B2),
                title: context.tr('online_resources'),
                subtitle: context.tr('ethiopian_sources'),
                badge: '${state.sources.length}',
                isDark: isDark,
                onTap: () => notifier.openOnlineResources(),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _QuickHubTile(
                key: const Key('library_downloaded_books_card'),
                icon: Icons.offline_pin_rounded,
                accent: const Color(0xFF10B981),
                title: context.tr('downloaded_books'),
                subtitle: context.tr('offline_ready'),
                badge: '${state.downloadedResources.length}',
                isDark: isDark,
                onTap: notifier.openDownloadedBooks,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _QuickHubTile(
                key: const Key('library_video_lessons_card'),
                icon: Icons.ondemand_video_rounded,
                accent: const Color(0xFF7C3AED),
                title: context.tr('video_lessons_hub'),
                subtitle: 'Grade 9–12 & University',
                badge: 'YouTube',
                isDark: isDark,
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const VideosScreen()),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _QuickHubTile(
                key: const Key('library_favorites_home_card'),
                icon: Icons.bookmarks_rounded,
                accent: const Color(0xFFF59E0B),
                title: context.tr('favorites_section'),
                subtitle: context.tr('favorites_reading_history'),
                badge: '${state.favoriteResources.length}',
                isDark: isDark,
                onTap: notifier.openBookmarksView,
              ),
            ),
          ],
        ),

        // 6. RECENTLY ADDED AUTHORIZED COVERS
        if (state.recentResources.isNotEmpty) ...[
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                context.tr('recently_added'),
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              TextButton(
                onPressed: notifier.openRecentResourcesView,
                child: Text(
                  context.tr('explore_all'),
                  style: TextStyle(color: isDark ? const Color(0xFF38BDF8) : AppColors.primary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 204,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: state.recentResources.length,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (_, idx) {
                final item = state.recentResources[idx];
                return SizedBox(
                  width: 124,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => _openResource(item),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        LibraryCoverWidget(
                          resource: item,
                          width: 124,
                          height: 142,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        const SizedBox(height: 7),
                        Text(
                          item.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, height: 1.25),
                        ),
                        Text(
                          item.gradeName ?? item.courseCode ?? item.categoryName ?? '',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 10.5, color: muted),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildGradeSelector(
    LibraryExplorerState state,
    LibraryExplorerNotifier notifier,
    bool isDark,
  ) {
    final isPrep = state.isPreparatory;
    final muted = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          context.tr('select_grade_title', {'level': state.selectedLevel?.shortName ?? ''}),
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 4),
        Text(
          isPrep
              ? context.tr('choose_grade_11_12_hint')
              : context.tr('choose_grade_9_10_hint'),
          style: TextStyle(fontSize: 13, color: muted),
        ),
        const SizedBox(height: 16),
        ...state.grades.map((g) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _HierarchyTileCard(
              icon: Icons.class_rounded,
              accent: isPrep ? const Color(0xFF7C3AED) : AppColors.primary,
              title: g.name,
              subtitle: g.description ?? context.tr('browse_curriculum_resources'),
              badge: g.subjectsCount > 0
                  ? context.tr('n_subjects_count', {'count': '${g.subjectsCount}'})
                  : null,
              onTap: () => notifier.selectGrade(g),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildStreamSelector(
    LibraryExplorerState state,
    LibraryExplorerNotifier notifier,
    bool isDark,
  ) {
    final muted = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          context.tr('select_stream_title', {'grade': state.selectedGrade?.name ?? ''}),
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 4),
        Text(
          context.tr('choose_stream_for_grade', {
            'grade': state.selectedGrade?.name ?? context.tr('preparatory'),
          }),
          style: TextStyle(fontSize: 13, color: muted),
        ),
        const SizedBox(height: 16),
        ...state.streams.map((st) {
          final isNat = st.slug == 'natural_science';
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _HierarchyTileCard(
              icon: isNat ? Icons.science_rounded : Icons.public_rounded,
              accent: isNat ? const Color(0xFF0284C7) : const Color(0xFFD97706),
              title: st.name,
              subtitle: st.description ?? '',
              onTap: () => notifier.selectStream(st),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildSubjectSelector(
    LibraryExplorerState state,
    LibraryExplorerNotifier notifier,
    bool isDark,
  ) {
    final width = MediaQuery.of(context).size.width;
    final cols = width >= 1020 ? 4 : (width >= 720 ? 3 : 2);
    final muted = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final heading = [
      state.selectedGrade?.name ?? '',
      if (state.selectedStream != null) state.selectedStream!.name,
    ].where((s) => s.isNotEmpty).join(' • ');

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      children: [
        Text(
          heading,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 4),
        Text(
          state.selectedStream != null
              ? context.tr('eth_prep_subjects', {'stream': state.selectedStream!.name})
              : context.tr('eth_gen_sec_subjects'),
          style: TextStyle(fontSize: 13, color: muted),
        ),
        if (state.availableEditions.length > 1) ...[
          const SizedBox(height: 10),
          SizedBox(
            height: 34,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                _CategoryTabPill(
                  label: context.tr('all_editions'),
                  selected: state.selectedEdition == null,
                  onTap: () => notifier.selectEditionFilter(null),
                ),
                ...state.availableEditions.map(
                  (ed) => Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: _CategoryTabPill(
                      label: ed,
                      selected: state.selectedEdition == ed,
                      onTap: () => notifier.selectEditionFilter(ed),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 14),
        if (state.subjects.isEmpty)
          Padding(
            padding: const EdgeInsets.all(32),
            child: Center(child: Text(context.tr('no_subjects_selection'))),
          )
        else
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: cols,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              mainAxisExtent: 126,
            ),
            itemCount: state.subjects.length,
            itemBuilder: (_, idx) {
              final subj = state.subjects[idx];
              final color = _parseHexColor(subj.colorHex);
              return AnimatedPressable(
                onTap: () => notifier.selectSubject(subj),
                child: Container(
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF0E1730) : Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isDark ? const Color(0xFF1E2D55) : const Color(0xFFE2E8F0),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(7),
                            decoration: BoxDecoration(
                              color: color.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(_iconForName(subj.icon), color: color, size: 19),
                          ),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: color.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              subj.isOptional ? context.tr('opt_badge') : subj.code.split('-').first,
                              style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: color),
                            ),
                          ),
                        ],
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            subj.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, height: 1.2),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            subj.resourcesCount > 0
                                ? context.tr('n_resources_count', {'count': '${subj.resourcesCount}'})
                                : context.tr('no_resources_yet'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11, color: muted),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
      ],
    );
  }

  Widget _buildInstitutionSelector(
    LibraryExplorerState state,
    LibraryExplorerNotifier notifier,
    bool isDark,
  ) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          context.tr('select_university_college'),
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 14),
        ...state.institutions.map((inst) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _HierarchyTileCard(
                icon: Icons.account_balance_rounded,
                accent: const Color(0xFF0891B2),
                title: inst.name,
                subtitle: '${inst.institutionType} • ${inst.city}, ${inst.country}',
                badge: inst.code,
                onTap: () => notifier.selectInstitution(inst),
              ),
            )),
      ],
    );
  }

  Widget _buildFacultySelector(
    LibraryExplorerState state,
    LibraryExplorerNotifier notifier,
    bool isDark,
  ) {
    const programFilters = <String?>[null, 'Undergraduate', 'Postgraduate', 'Diploma / TVET'];
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          context.tr('select_faculty_code', {'code': state.selectedInstitution?.code ?? ''}),
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 36,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: programFilters.map((p) {
              final selected = state.selectedProgramType == p;
              final label = switch (p) {
                'Undergraduate' => context.tr('prog_undergraduate'),
                'Postgraduate' => context.tr('prog_postgraduate'),
                'Diploma / TVET' => context.tr('prog_diploma_tvet'),
                _ => context.tr('all_programs'),
              };
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: _CategoryTabPill(
                  label: label,
                  selected: selected,
                  onTap: () => notifier.setUniversityProgramFilter(p),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 14),
        if (state.faculties.isEmpty)
          Padding(
            padding: const EdgeInsets.all(32),
            child: Center(child: Text(context.tr('no_faculties_program'))),
          )
        else
          ...state.faculties.map((f) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _HierarchyTileCard(
                  icon: Icons.apartment_rounded,
                  accent: const Color(0xFF4F46E5),
                  title: f.name,
                  subtitle: f.description ?? context.tr('browse_depts_years'),
                  badge: f.code ??
                      (f.departmentsCount > 0
                          ? context.tr('n_depts_short', {'count': '${f.departmentsCount}'})
                          : null),
                  onTap: () => notifier.selectFaculty(f),
                ),
              )),
      ],
    );
  }

  Widget _buildDepartmentSelector(
    LibraryExplorerState state,
    LibraryExplorerNotifier notifier,
    bool isDark,
  ) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          context.tr('select_department'),
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 14),
        ...state.departments.map((d) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _HierarchyTileCard(
                icon: Icons.domain_rounded,
                accent: const Color(0xFF0284C7),
                title: d.name,
                subtitle: context.tr('dept_meta_line', {
                  'program': d.programType,
                  'degree': d.degreeAwarded,
                  'years': '${d.durationYears}',
                }),
                badge: d.degreeAwarded,
                onTap: () => notifier.selectDepartment(d),
              ),
            )),
      ],
    );
  }

  Widget _buildYearSelector(
    LibraryExplorerState state,
    LibraryExplorerNotifier notifier,
    bool isDark,
  ) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          context.tr('academic_year_dept', {'dept': state.selectedDepartment?.name ?? ''}),
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 14),
        ...state.years.map((y) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _HierarchyTileCard(
                icon: Icons.calendar_today_rounded,
                accent: const Color(0xFF7C3AED),
                title: y.name,
                subtitle: context.tr('browse_semesters_courses'),
                onTap: () => notifier.selectYear(y),
              ),
            )),
      ],
    );
  }

  Widget _buildSemesterSelector(
    LibraryExplorerState state,
    LibraryExplorerNotifier notifier,
    bool isDark,
  ) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          context.tr('select_semester_year', {'year': state.selectedYear?.name ?? ''}),
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 14),
        ...state.semesters.map((s) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _HierarchyTileCard(
                icon: Icons.schedule_rounded,
                accent: const Color(0xFF0891B2),
                title: s.name,
                subtitle: context.tr('view_modular_courses'),
                onTap: () => notifier.selectSemester(s),
              ),
            )),
      ],
    );
  }

  Widget _buildCourseSelector(
    LibraryExplorerState state,
    LibraryExplorerNotifier notifier,
    bool isDark,
  ) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          context.tr('courses_year_sem', {
            'year': state.selectedYear?.name ?? '',
            'semester': state.selectedSemester?.name ?? '',
          }),
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 14),
        if (state.courses.isEmpty)
          Padding(
            padding: const EdgeInsets.all(32),
            child: Center(child: Text(context.tr('no_courses_semester'))),
          )
        else
          ...state.courses.map((c) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _HierarchyTileCard(
                  icon: Icons.book_rounded,
                  accent: const Color(0xFF2563EB),
                  title: '${c.code}: ${c.title}',
                  subtitle: c.description ??
                      context.tr('n_credit_hours', {'credits': '${c.creditHours}'}),
                  badge: context.tr('cr_badge', {'credits': c.creditHours.toStringAsFixed(0)}),
                  onTap: () => notifier.selectCourse(c),
                ),
              )),
      ],
    );
  }

  Widget _buildResourcesBrowser(
    LibraryExplorerState state,
    LibraryExplorerNotifier notifier,
    bool canManage,
    bool isDark,
  ) {
    final topicTitle =
        state.selectedSubject?.name ?? state.selectedCourse?.title ?? context.tr('learning_word');
    final isTextbookTab = const {
      'all',
      'official_textbook',
      'student_textbook',
      'teacher_guide',
      'course_textbook',
    }.contains(state.activeCategorySlug);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _openAiForContext(topicTitle),
                  icon: const Icon(Icons.auto_awesome, size: 17),
                  label: Text(
                    context.tr('ask_ai_tutor'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _openSubjectQuiz(topicTitle),
                  icon: const Icon(Icons.quiz_outlined, size: 17),
                  label: Text(
                    context.tr('subject_quiz'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              const SizedBox(width: 8),
                PopupMenuButton<String>(
                  key: const Key('library_sort_button'),
                  icon: const Icon(Icons.sort_rounded),
                  tooltip: context.tr('sort_resources'),
                  onSelected: notifier.setSortBy,
                  itemBuilder: (_) => [
                    PopupMenuItem(value: 'recent', child: Text(context.tr('newest_first'))),
                    PopupMenuItem(value: 'title', child: Text(context.tr('title_az'))),
                    PopupMenuItem(value: 'popular', child: Text(context.tr('most_downloaded'))),
                  ],
                ),
                IconButton(
                  key: const Key('library_grid_list_toggle'),
                  icon: Icon(state.isGridView ? Icons.view_list_rounded : Icons.grid_view_rounded),
                  tooltip: state.isGridView ? context.tr('list_view') : context.tr('grid_view'),
                  onPressed: notifier.toggleGridView,
                ),
              ],
            ),
          ),
          // Resource Type & Language Filter Bar
          SizedBox(
            height: 36,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                _CategoryTabPill(
                  label: context.tr('all_types'),
                  selected: state.filterResourceType == null,
                  onTap: () => notifier.setOnlineFilters(clearResourceType: true),
                ),
                for (final pair in [
                  ('TEXTBOOK', context.tr('type_textbook')),
                  ('REFERENCE_BOOK', context.tr('type_reference')),
                  ('PDF', context.tr('type_pdf')),
                  ('DOCUMENT', context.tr('type_document')),
                  ('WEBSITE', context.tr('type_website')),
                  ('VIDEO', context.tr('type_video')),
                ])
                  Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: _CategoryTabPill(
                      label: pair.$2,
                      selected: state.filterResourceType == pair.$1,
                      onTap: () => notifier.setOnlineFilters(resourceType: pair.$1),
                    ),
                  ),
                const SizedBox(width: 10),
                for (final lang in [('all', context.tr('all_languages')), ('en', 'EN'), ('am', 'አማ'), ('om', 'OM'), ('ti', 'ትግ')])
                  Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: _CategoryTabPill(
                      label: lang.$2,
                      selected: (state.filterLanguage ?? 'all') == lang.$1,
                      onTap: () => lang.$1 == 'all'
                          ? notifier.setOnlineFilters(clearLanguage: true)
                          : notifier.setOnlineFilters(language: lang.$1),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              _CategoryTabPill(
                label: context.tr('all_count', {'count': '${state.totalResources}'}),
                selected: state.activeCategorySlug == 'all',
                onTap: () => notifier.selectCategoryFilter('all'),
              ),
              ...state.categories.map(
                (c) => Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: _CategoryTabPill(
                    label: c.name,
                    selected: state.activeCategorySlug == c.slug,
                    onTap: () => notifier.selectCategoryFilter(c.slug),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: state.resources.isEmpty
              ? Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.menu_book_outlined,
                          size: 56,
                          color: isDark ? Colors.white30 : Colors.grey.shade400,
                        ),
                        const SizedBox(height: 14),
                        Text(
                          isTextbookTab
                              ? context.tr('no_textbook_yet')
                              : context.tr('no_resources_category_yet'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          isTextbookTab
                              ? context.tr('lawfully_imported_hint')
                              : context.tr('ask_tutor_or_category'),
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 13, color: isDark ? Colors.white60 : Colors.black54),
                        ),
                        if (canManage) ...[
                          const SizedBox(height: 16),
                          ElevatedButton.icon(
                            onPressed: () => _openAdminManager(
                              subjectId: state.selectedSubject?.id,
                              courseId: state.selectedCourse?.id,
                            ),
                            icon: const Icon(Icons.upload_file),
                            label: Text(context.tr('import_authorized_material')),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              foregroundColor: Colors.white,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                )
              : _buildResourceCollectionView(state, notifier),
        ),
      ],
    );
  }

  Widget _buildResourceCollectionView(
    LibraryExplorerState state,
    LibraryExplorerNotifier notifier,
  ) {
    if (state.isGridView) {
      final width = MediaQuery.of(context).size.width;
      final cols = width >= 920 ? 4 : (width >= 600 ? 3 : 2);
      return GridView.builder(
        key: const Key('library_resources_grid'),
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 96),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: cols,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: 0.66,
        ),
        itemCount: state.resources.length + (state.hasMoreResources ? 1 : 0),
        itemBuilder: (_, idx) {
          if (idx >= state.resources.length) {
            return Center(
              child: TextButton(
                onPressed: state.isLoadingMore ? null : notifier.loadMoreResources,
                child: Text(state.isLoadingMore ? context.tr('loading') : context.tr('load_more')),
              ),
            );
          }
          final item = state.resources[idx];
          return LibraryResourceGridTile(
            resource: item,
            onTap: () => _openResource(item),
            onToggleBookmark: () => notifier.toggleBookmark(item),
            onAskAi: () => _openAiForContext(item.title),
          );
        },
      );
    }

    return ListView.separated(
      key: const Key('library_resources_list'),
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 96),
      itemCount: state.resources.length + (state.hasMoreResources ? 1 : 0),
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (_, idx) {
        if (idx >= state.resources.length) {
          return Center(
            child: TextButton.icon(
              onPressed: state.isLoadingMore ? null : notifier.loadMoreResources,
              icon: const Icon(Icons.expand_more),
              label: Text(state.isLoadingMore ? context.tr('loading') : context.tr('load_more')),
            ),
          );
        }
        final item = state.resources[idx];
        return LibraryResourceCard(
          resource: item,
          onTap: () => _openResource(item),
          onToggleBookmark: () => notifier.toggleBookmark(item),
          onAskAi: () => _openAiForContext(item.title),
        );
      },
    );
  }

  Widget _buildOnlineResourcesView(
    LibraryExplorerState state,
    LibraryExplorerNotifier notifier,
    bool isDark,
  ) {
    final muted = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final ethSources = state.sources.where((s) => s.sourceType == 'ethiopian_curriculum').toList();
    final intlSources = state.sources.where((s) => s.sourceType != 'ethiopian_curriculum').toList();

    return ListView(
      key: const Key('library_online_resources_view'),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.tr('online_resources'),
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                  Text(
                    context.tr('online_resources_desc'),
                    style: TextStyle(fontSize: 12.2, color: muted),
                  ),
                ],
              ),
            ),
            IconButton(
              icon: Icon(state.isGridView ? Icons.view_list_rounded : Icons.grid_view_rounded),
              tooltip: state.isGridView ? context.tr('list_view') : context.tr('grid_view'),
              onPressed: notifier.toggleGridView,
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Resource Type Filter Chips (Websites, Online Books, PDFs, Documents, Videos, etc.)
        SizedBox(
          height: 36,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              _CategoryTabPill(
                label: context.tr('all_types'),
                selected: state.filterResourceType == null,
                onTap: () => notifier.setOnlineFilters(clearResourceType: true),
              ),
              for (final pair in [
                ('WEBSITE', context.tr('type_website')),
                ('TEXTBOOK', context.tr('type_textbook')),
                ('REFERENCE_BOOK', context.tr('type_reference')),
                ('PDF', context.tr('type_pdf')),
                ('DOCUMENT', context.tr('type_document')),
                ('RESEARCH_PAPER', context.tr('type_research')),
                ('VIDEO', context.tr('type_video')),
              ])
                Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: _CategoryTabPill(
                    label: pair.$2,
                    selected: state.filterResourceType == pair.$1,
                    onTap: () => notifier.setOnlineFilters(resourceType: pair.$1),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 11 Academic Disciplines Filter
        if (state.disciplines.isNotEmpty) ...[
          Text(
            context.tr('browse_by_discipline'),
            style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 36,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                _CategoryTabPill(
                  label: context.tr('all'),
                  selected: state.filterDiscipline == null,
                  onTap: () => notifier.setOnlineFilters(clearDiscipline: true),
                ),
                ...state.disciplines.map(
                  (d) => Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: _CategoryTabPill(
                      label: d.resourcesCount > 0 ? '${d.name} (${d.resourcesCount})' : d.name,
                      selected: state.filterDiscipline == d.name,
                      onTap: () => notifier.setOnlineFilters(discipline: d.name),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],

        // Ethiopian Curriculum Collection Links
        if (ethSources.isNotEmpty && state.filterSourceId == null) ...[
          Text(
            context.tr('ethiopian_sources'),
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          ...ethSources.map((src) => _SourceCollectionCard(
                source: src,
                isDark: isDark,
                onFilterSource: () => notifier.setOnlineFilters(sourceId: src.id),
                onOpenUrl: () {
                  final uri = Uri.tryParse(src.collectionUrl);
                  if (uri != null) launchUrl(uri, mode: LaunchMode.externalApplication);
                },
              )),
          const SizedBox(height: 12),
        ],

        // International Open Access Book Collections
        if (intlSources.isNotEmpty && state.filterSourceId == null) ...[
          Text(
            context.tr('international_sources'),
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          ...intlSources.map((src) => _SourceCollectionCard(
                source: src,
                isDark: isDark,
                onFilterSource: () => notifier.setOnlineFilters(sourceId: src.id),
                onOpenUrl: () {
                  final uri = Uri.tryParse(src.collectionUrl);
                  if (uri != null) launchUrl(uri, mode: LaunchMode.externalApplication);
                },
              )),
          const SizedBox(height: 14),
        ],

        if (state.filterSourceId != null)
          Align(
            alignment: Alignment.centerLeft,
            child: ActionChip(
              avatar: const Icon(Icons.close, size: 16),
              label: Text(context.tr('reset')),
              onPressed: () => notifier.setOnlineFilters(clearSourceId: true),
            ),
          ),

        const Divider(height: 22),
        Text(
          context.tr('all_count', {'count': '${state.totalResources}'}),
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 10),
        if (state.resources.isEmpty)
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 28),
              child: Text(context.tr('no_matching_resources'), style: TextStyle(color: muted)),
            ),
          )
        else if (state.isGridView)
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 0.66,
            ),
            itemCount: state.resources.length,
            itemBuilder: (_, idx) {
              final item = state.resources[idx];
              return LibraryResourceGridTile(
                resource: item,
                onTap: () => _openResource(item),
                onToggleBookmark: () => notifier.toggleBookmark(item),
                onAskAi: () => _openAiForContext(item.title),
              );
            },
          )
        else
          ...state.resources.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: LibraryResourceCard(
                resource: item,
                onTap: () => _openResource(item),
                onToggleBookmark: () => notifier.toggleBookmark(item),
                onAskAi: () => _openAiForContext(item.title),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildDownloadedBooksView(
    LibraryExplorerState state,
    LibraryExplorerNotifier notifier,
    bool isDark,
  ) {
    final muted = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    return ListView(
      key: const Key('library_downloaded_books_view'),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      children: [
        Text(
          context.tr('downloaded_books'),
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 12),
        if (state.downloadedResources.isEmpty)
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 48),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.offline_pin_outlined, size: 52, color: muted),
                  const SizedBox(height: 12),
                  Text(
                    context.tr('no_downloaded_books'),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: muted, fontSize: 13.5),
                  ),
                ],
              ),
            ),
          )
        else
          ...state.downloadedResources.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: LibraryResourceCard(
                resource: item,
                onTap: () => _openResource(item),
                onToggleBookmark: () => notifier.toggleBookmark(item),
                onAskAi: () => _openAiForContext(item.title),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildFlatResourceResults(
    LibraryExplorerState state,
    LibraryExplorerNotifier notifier,
    bool isDark,
  ) {
    final isBookmarks = state.step == LibraryExplorerStep.savedBookmarks;
    final hasExtraMatches = !isBookmarks &&
        (state.searchMatchedSubjects.isNotEmpty ||
            state.searchMatchedCourses.isNotEmpty ||
            state.searchMatchedApps.isNotEmpty ||
            state.searchMatchedSources.isNotEmpty);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                isBookmarks
                    ? context.tr('favorites_reading_history')
                    : context.tr('search_results_for', {
                        'count': '${state.totalResources}',
                        'query': state.searchQuery,
                      }),
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
            ),
            IconButton(
              icon: Icon(state.isGridView ? Icons.view_list_rounded : Icons.grid_view_rounded),
              onPressed: notifier.toggleGridView,
            ),
          ],
        ),
        if (hasExtraMatches) ...[
          if (state.searchMatchedSubjects.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(context.tr('search_subjects_tab'), style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: state.searchMatchedSubjects
                  .map((s) => ActionChip(
                        avatar: const Icon(Icons.menu_book_rounded, size: 15),
                        label: Text('${s.gradeName ?? ''} ${s.name}'.trim()),
                        onPressed: () => notifier.selectSubject(s),
                      ))
                  .toList(),
            ),
          ],
          if (state.searchMatchedCourses.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(context.tr('search_courses_tab'), style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: state.searchMatchedCourses
                  .map((c) => ActionChip(
                        avatar: const Icon(Icons.school_rounded, size: 15),
                        label: Text('${c.code}: ${c.title}'),
                        onPressed: () => notifier.selectCourse(c),
                      ))
                  .toList(),
            ),
          ],
          if (state.searchMatchedApps.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(context.tr('search_apps_tab'), style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: state.searchMatchedApps
                  .map((a) => ActionChip(
                        avatar: const Icon(Icons.apps_rounded, size: 15),
                        label: Text(a.name),
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => EduAppDetailScreen(initialApp: a)),
                        ),
                      ))
                  .toList(),
            ),
          ],
          if (state.searchMatchedSources.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(context.tr('search_sources_tab'), style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: state.searchMatchedSources
                  .map((src) => ActionChip(
                        avatar: const Icon(Icons.public_rounded, size: 15),
                        label: Text(src.name),
                        onPressed: () => notifier.openOnlineResources(sourceId: src.id),
                      ))
                  .toList(),
            ),
          ],
        ],
        const SizedBox(height: 12),
        if (state.resources.isEmpty)
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 40),
              child: Text(
                isBookmarks
                    ? context.tr('no_favorites_bookmarks')
                    : context.tr('no_matching_resources'),
                textAlign: TextAlign.center,
                style: TextStyle(color: isDark ? Colors.white60 : Colors.black54),
              ),
            ),
          )
        else if (state.isGridView)
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 0.66,
            ),
            itemCount: state.resources.length,
            itemBuilder: (_, idx) {
              final item = state.resources[idx];
              return LibraryResourceGridTile(
                resource: item,
                onTap: () => _openResource(item),
                onToggleBookmark: () => notifier.toggleBookmark(item),
                onAskAi: () => _openAiForContext(item.title),
              );
            },
          )
        else ...[
          ...state.resources.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: LibraryResourceCard(
                resource: item,
                onTap: () => _openResource(item),
                onToggleBookmark: () => notifier.toggleBookmark(item),
                onAskAi: () => _openAiForContext(item.title),
              ),
            ),
          ),
          if (state.hasMoreResources)
            Center(
              child: TextButton(
                onPressed: state.isLoadingMore ? null : notifier.loadMoreResources,
                child: Text(
                  state.isLoadingMore ? context.tr('loading') : context.tr('load_more'),
                ),
              ),
            ),
        ],
      ],
    );
  }

  static Color _parseHexColor(String hex) {
    final clean = hex.replaceFirst('#', '');
    if (clean.length == 6) {
      return Color(int.parse('FF$clean', radix: 16));
    }
    return AppColors.primary;
  }

  static IconData _iconForName(String icon) {
    switch (icon) {
      case 'calculate':
      case 'functions':
        return Icons.calculate_rounded;
      case 'bolt':
      case 'electric_bolt':
      case 'speed':
        return Icons.bolt_rounded;
      case 'science':
        return Icons.science_rounded;
      case 'biotech':
      case 'fingerprint':
        return Icons.biotech_rounded;
      case 'computer':
        return Icons.computer_rounded;
      case 'translate':
        return Icons.translate_rounded;
      case 'public':
        return Icons.public_rounded;
      case 'account_balance':
        return Icons.account_balance_rounded;
      case 'trending_up':
        return Icons.trending_up_rounded;
      case 'gavel':
        return Icons.gavel_rounded;
      case 'fitness_center':
        return Icons.fitness_center_rounded;
      case 'architecture':
        return Icons.architecture_rounded;
      case 'business_center':
        return Icons.business_center_rounded;
      default:
        return Icons.menu_book_rounded;
    }
  }
}

class _EducationLevelCard extends StatelessWidget {
  final LibraryEducationLevelModel level;
  final VoidCallback onTap;

  const _EducationLevelCard({required this.level, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final color = _LibraryScreenState._parseHexColor(level.accentColor);
    final iconData = level.slug == 'preparatory'
        ? Icons.auto_awesome_rounded
        : (level.slug == 'university' ? Icons.account_balance_rounded : Icons.school_rounded);
    final countText = level.slug == 'university'
        ? (level.institutionsCount > 0
            ? context.tr('n_institutions', {'count': '${level.institutionsCount}'})
            : context.tr('higher_ed'))
        : (level.subjectsCount > 0
            ? context.tr('n_subjects_count', {'count': '${level.subjectsCount}'})
            : context.tr('curriculum_word'));

    return AnimatedPressable(
      onTap: onTap,
      child: Container(
        key: Key('library_level_card_${level.slug}'),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF0E1730) : Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isDark ? color.withValues(alpha: 0.4) : const Color(0xFFE2E8F0),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.04),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: color.withValues(alpha: isDark ? 0.2 : 0.12),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(iconData, color: color, size: 28),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    level.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: isDark ? Colors.white : const Color(0xFF0F172A),
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    level.subtitle ?? level.description ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          countText,
                          style: TextStyle(color: color, fontSize: 10.5, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              Icons.chevron_right_rounded,
              color: isDark ? Colors.white54 : const Color(0xFF94A3B8),
              size: 22,
            ),
          ],
        ),
      ),
    );
  }
}

class _HierarchyTileCard extends StatelessWidget {
  final IconData icon;
  final Color accent;
  final String title;
  final String subtitle;
  final String? badge;
  final VoidCallback onTap;

  const _HierarchyTileCard({
    required this.icon,
    required this.accent,
    required this.title,
    required this.subtitle,
    this.badge,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: isDark ? const Color(0xFF0E1730) : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: isDark ? const Color(0xFF1E2D55) : const Color(0xFFE2E8F0)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: accent, size: 22),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
                    ),
                    if (subtitle.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: isDark ? Colors.white60 : Colors.black54),
                      ),
                    ],
                  ],
                ),
              ),
              if (badge != null) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    badge!,
                    style: TextStyle(color: accent, fontSize: 10.5, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
              const SizedBox(width: 6),
              const Icon(Icons.chevron_right_rounded, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}

class _ContinueReadingCard extends StatelessWidget {
  final LibraryResourceModel resource;
  final VoidCallback onTap;
  const _ContinueReadingCard({required this.resource, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pct = (resource.progressPercentage / 100.0).clamp(0.0, 1.0);
    return Material(
      color: isDark ? const Color(0xFF0E1B3A) : const Color(0xFFEFF6FF),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: AppColors.primary.withValues(alpha: 0.35)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              LibraryCoverWidget(resource: resource, width: 48, height: 64),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      resource.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      context.tr('page_of_total', {
                        'current': '${resource.currentPage}',
                        'total': '${resource.pagesCount}',
                      }),
                      style: TextStyle(fontSize: 11.5, color: isDark ? Colors.white60 : Colors.black54),
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: pct > 0 ? pct : 0.08,
                        minHeight: 4,
                        backgroundColor: isDark ? Colors.white12 : Colors.black12,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Icon(Icons.play_circle_filled_rounded, color: isDark ? const Color(0xFF38BDF8) : AppColors.primary, size: 32),
            ],
          ),
        ),
      ),
    );
  }
}

class _CategoryTabPill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _CategoryTabPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Center(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
          decoration: BoxDecoration(
            color: selected
                ? AppColors.primary
                : (isDark ? const Color(0xFF0E1730) : Colors.grey.shade200),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected
                  ? AppColors.primary
                  : (isDark ? const Color(0xFF1E2D55) : Colors.grey.shade300),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? Colors.white : (isDark ? Colors.white70 : Colors.black87),
              fontSize: 12,
              fontWeight: selected ? FontWeight.bold : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}

class _QuickHubTile extends StatelessWidget {
  final IconData icon;
  final Color accent;
  final String title;
  final String subtitle;
  final String badge;
  final bool isDark;
  final VoidCallback onTap;

  const _QuickHubTile({
    super.key,
    required this.icon,
    required this.accent,
    required this.title,
    required this.subtitle,
    required this.badge,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bg = isDark ? const Color(0xFF0E1730) : Colors.white;
    final border = isDark ? const Color(0xFF1E2D55) : const Color(0xFFE2E8F0);
    final muted = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    return Material(
      color: bg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: accent, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13.2, fontWeight: FontWeight.w700),
                    ),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11, color: muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(badge, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: accent)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SourceCollectionCard extends StatelessWidget {
  final LibraryResourceSourceModel source;
  final bool isDark;
  final VoidCallback onFilterSource;
  final VoidCallback onOpenUrl;

  const _SourceCollectionCard({
    required this.source,
    required this.isDark,
    required this.onFilterSource,
    required this.onOpenUrl,
  });

  @override
  Widget build(BuildContext context) {
    final bg = isDark ? const Color(0xFF0E1730) : Colors.white;
    final border = isDark ? const Color(0xFF1E2D55) : const Color(0xFFE2E8F0);
    final muted = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 0,
      color: bg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
        side: BorderSide(color: border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  source.isOfficial ? Icons.verified_rounded : Icons.public_rounded,
                  size: 18,
                  color: source.isOfficial ? AppColors.primary : const Color(0xFF0891B2),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    source.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.8),
                  ),
                ),
                Text(
                  source.verificationStatus,
                  style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: muted),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              source.licenseSummary,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11.5, color: isDark ? const Color(0xFF38BDF8) : AppColors.primary),
            ),
            if ((source.description ?? '').isNotEmpty) ...[
              const SizedBox(height: 3),
              Text(
                source.description!,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11.5, color: muted),
              ),
            ],
            const SizedBox(height: 8),
            Row(
              children: [
                OutlinedButton.icon(
                  onPressed: onOpenUrl,
                  icon: const Icon(Icons.open_in_new_rounded, size: 15),
                  label: Text(context.tr('official_website'), style: const TextStyle(fontSize: 12)),
                ),
                const SizedBox(width: 8),
                TextButton(
                  onPressed: onFilterSource,
                  child: Text('${context.tr('resources_word')} (${source.resourcesCount})'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _EduCategoryFolderCard extends StatelessWidget {
  final EduAppCategoryModel category;
  final bool isDark;
  final VoidCallback onTap;

  const _EduCategoryFolderCard({
    required this.category,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final accent = parseEduHexColor(category.accentColor);
    final bg = isDark ? const Color(0xFF0E1832) : Colors.white;
    final border = isDark ? const Color(0xFF1E2D52) : const Color(0xFFE2E8F0);
    final muted = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    return Card(
      key: Key('edu_cat_folder_${category.slug}'),
      margin: EdgeInsets.zero,
      elevation: isDark ? 0 : 1,
      color: bg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(mapEduAppIcon(category.icon), color: accent, size: 22),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF16254A) : const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '${category.appCount}',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: muted),
                    ),
                  ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    category.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, height: 1.18),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    category.appCount == 1
                        ? context.tr('one_verified_app')
                        : context.tr('n_verified_apps', {'count': '${category.appCount}'}),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 10.5, color: muted),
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

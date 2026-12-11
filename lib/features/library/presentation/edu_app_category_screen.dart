import 'package:flutter/material.dart';
import 'package:smartlearn_ai/core/localization/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/core/constants/app_colors.dart';
import 'package:smartlearn_ai/features/library/data/library_repository.dart';
import 'package:smartlearn_ai/features/library/presentation/edu_app_detail_screen.dart';
import 'package:smartlearn_ai/features/library/presentation/edu_apps_provider.dart';
import 'package:smartlearn_ai/features/library/presentation/widgets/edu_app_card.dart';

class EduAppCategoryScreen extends ConsumerStatefulWidget {
  final EduAppCategoryModel category;
  final VoidCallback? onOpenAuthorizedPdfHub;

  const EduAppCategoryScreen({
    super.key,
    required this.category,
    this.onOpenAuthorizedPdfHub,
  });

  @override
  ConsumerState<EduAppCategoryScreen> createState() => _EduAppCategoryScreenState();
}

class _EduAppCategoryScreenState extends ConsumerState<EduAppCategoryScreen> with WidgetsBindingObserver {
  final TextEditingController _searchCtrl = TextEditingController();
  EduAppFilterTab _localFilter = EduAppFilterTab.all;
  int? _selectedGradeNumber;
  int? _selectedStreamId;
  int? _selectedSubjectId;
  EduAppModel? _failedLaunchApp;
  String? _failedLaunchMsg;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _searchCtrl.dispose();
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

  Future<void> _handleAppAction(EduAppModel app) async {
    setState(() {
      _failedLaunchApp = null;
      _failedLaunchMsg = null;
    });
    final outcome = await ref.read(eduAppsStoreProvider.notifier).openAppOrGetFromStore(app);
    if (!mounted) return;
    if (!outcome.success) {
      setState(() {
        _failedLaunchApp = app;
        _failedLaunchMsg = outcome.message;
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final accent = parseEduHexColor(widget.category.accentColor);
    final isEthiopianBooks = widget.category.slug == 'ethiopian_textbooks';
    final isPrepGradeSelected = _selectedGradeNumber == 11 || _selectedGradeNumber == 12;

    final filteredSubjects = _selectedGradeNumber == null
        ? const <LibrarySubjectModel>[]
        : store.schoolSubjects.where((s) {
            final g = store.schoolGrades.where((gr) => gr.id == s.gradeId).firstOrNull;
            if (g?.gradeNumber != _selectedGradeNumber) return false;
            if (isPrepGradeSelected && _selectedStreamId != null) {
              return s.streamId == _selectedStreamId;
            }
            return true;
          }).toList();

    final apps = store.filteredApps(
      categorySlug: widget.category.slug,
      overrideFilter: _localFilter,
      overrideSearch: _searchCtrl.text,
      gradeNumber: _selectedGradeNumber,
      streamId: isPrepGradeSelected ? _selectedStreamId : null,
      subjectId: _selectedSubjectId,
    );

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF060B18) : const Color(0xFFF6F8FC),
      appBar: AppBar(
        title: Text(
          context.trLabel(widget.category.name),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17.5),
        ),
        backgroundColor: isDark ? const Color(0xFF0B142B) : Colors.white,
        foregroundColor: isDark ? Colors.white : const Color(0xFF0F172A),
        elevation: 0,
        actions: [
          IconButton(
            tooltip: context.tr('refresh_status'),
            onPressed: store.isRefreshingInstalled ? null : () => notifier.refreshInstalledStates(),
            icon: store.isRefreshingInstalled
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
            color: isDark ? const Color(0xFF0B142B) : Colors.white,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  key: const Key('category_app_search_field'),
                  controller: _searchCtrl,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: context.tr('search_apps_in_cat', {
                      'cat': context.trLabel(widget.category.name),
                    }),
                    prefixIcon: Icon(Icons.search_rounded, color: accent),
                    suffixIcon: _searchCtrl.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.close_rounded, size: 18),
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() {});
                            },
                          )
                        : null,
                    isDense: true,
                    filled: true,
                    fillColor: isDark ? const Color(0xFF111E3D) : const Color(0xFFF1F5F9),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final tab in [
                        (EduAppFilterTab.all, context.tr('all')),
                        (EduAppFilterTab.installed, context.tr('installed')),
                        (EduAppFilterTab.favorites, context.tr('favorites')),
                      ])
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            selected: _localFilter == tab.$1,
                            label: Text(tab.$2),
                            onSelected: (_) => setState(() => _localFilter = tab.$1),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          Expanded(
            child: RefreshIndicator(
              onRefresh: () async {
                await notifier.loadStore();
              },
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 40),
                children: [
                  if (isEthiopianBooks) ...[
                    // Grade 9-12 Filter Card: NO stream selection for Grade 9-10; Streams ONLY for Grade 11-12
                    Container(
                      padding: const EdgeInsets.all(14),
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF0E1832) : Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: isDark ? const Color(0xFF1E2D52) : const Color(0xFFE2E8F0)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.tr('filter_eth_grade_stream'),
                            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              ChoiceChip(
                                label: Text(context.tr('all_grades')),
                                selected: _selectedGradeNumber == null,
                                onSelected: (_) => setState(() {
                                  _selectedGradeNumber = null;
                                  _selectedStreamId = null;
                                  _selectedSubjectId = null;
                                }),
                              ),
                              for (final g in [9, 10, 11, 12])
                                ChoiceChip(
                                  key: Key('edu_cat_grade_$g'),
                                  label: Text(context.tr('grade_n', {'n': '$g'})),
                                  selected: _selectedGradeNumber == g,
                                  onSelected: (_) => setState(() {
                                    _selectedGradeNumber = g;
                                    // Strictly clear stream for Grade 9-10
                                    if (g == 9 || g == 10) {
                                      _selectedStreamId = null;
                                    }
                                    _selectedSubjectId = null;
                                  }),
                                ),
                            ],
                          ),
                          if (isPrepGradeSelected && store.prepStreams.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Text(
                              context.tr('stream_grade_n', {'n': '$_selectedGradeNumber'}),
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: muted),
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                ChoiceChip(
                                  label: Text(context.tr('all_streams')),
                                  selected: _selectedStreamId == null,
                                  onSelected: (_) => setState(() {
                                    _selectedStreamId = null;
                                    _selectedSubjectId = null;
                                  }),
                                ),
                                for (final st in store.prepStreams)
                                  ChoiceChip(
                                    key: Key('edu_cat_stream_${st.slug}'),
                                    label: Text(context.trLabel(st.name)),
                                    selected: _selectedStreamId == st.id,
                                    onSelected: (_) => setState(() {
                                      _selectedStreamId = st.id;
                                      _selectedSubjectId = null;
                                    }),
                                  ),
                              ],
                            ),
                          ],
                          if (filteredSubjects.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Text(
                              context.tr('subject_label'),
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: muted),
                            ),
                            const SizedBox(height: 6),
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.only(right: 6),
                                    child: ChoiceChip(
                                      label: Text(context.tr('all_subjects')),
                                      selected: _selectedSubjectId == null,
                                      onSelected: (_) => setState(() => _selectedSubjectId = null),
                                    ),
                                  ),
                                  for (final subj in filteredSubjects)
                                    Padding(
                                      padding: const EdgeInsets.only(right: 6),
                                      child: ChoiceChip(
                                        label: Text(context.trLabel(subj.name)),
                                        selected: _selectedSubjectId == subj.id,
                                        onSelected: (_) => setState(() => _selectedSubjectId = subj.id),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),

                    Container(
                      padding: const EdgeInsets.all(12),
                      margin: const EdgeInsets.only(bottom: 14),
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: accent.withValues(alpha: 0.25)),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.verified_user_outlined, size: 19, color: accent),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  context.tr('external_textbook_notice'),
                                  style: const TextStyle(fontSize: 12, height: 1.4),
                                ),
                                if (widget.onOpenAuthorizedPdfHub != null) ...[
                                  const SizedBox(height: 6),
                                  InkWell(
                                    onTap: () {
                                      Navigator.pop(context);
                                      widget.onOpenAuthorizedPdfHub!();
                                    },
                                    child: Text(
                                      context.tr('looking_authorized_pdfs'),
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: isDark ? const Color(0xFF38BDF8) : AppColors.primary,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  if (_failedLaunchMsg != null && _failedLaunchApp != null)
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
                          Expanded(child: Text(_failedLaunchMsg!, style: const TextStyle(fontSize: 12.5))),
                          TextButton(
                            onPressed: () => notifier.openGooglePlayListing(_failedLaunchApp!),
                            child: Text(context.tr('play_store_short')),
                          ),
                        ],
                      ),
                    ),

                  if (store.isLoading && store.apps.isEmpty)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.all(32),
                        child: CircularProgressIndicator(),
                      ),
                    )
                  else if (apps.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF0E1832) : Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: isDark ? const Color(0xFF1E2D52) : const Color(0xFFE2E8F0)),
                      ),
                      child: Column(
                        children: [
                          Icon(Icons.apps_outage_rounded, size: 42, color: muted),
                          const SizedBox(height: 10),
                          Text(
                            _localFilter == EduAppFilterTab.installed
                                ? context.tr('no_installed_cat_apps')
                                : context.tr('no_apps_in_category'),
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 8),
                          TextButton(
                            onPressed: () => setState(() {
                              _searchCtrl.clear();
                              _localFilter = EduAppFilterTab.all;
                              _selectedGradeNumber = null;
                              _selectedStreamId = null;
                              _selectedSubjectId = null;
                            }),
                            child: Text(context.tr('show_all_category_apps')),
                          ),
                        ],
                      ),
                    )
                  else
                    ...apps.map(
                      (app) => EduAppCard(
                        app: app,
                        isInstalled: store.isInstalled(app),
                        onTapCard: () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => EduAppDetailScreen(initialApp: app)),
                        ),
                        onTapPrimaryAction: () => _handleAppAction(app),
                        onToggleFavorite: () => notifier.toggleFavorite(app),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

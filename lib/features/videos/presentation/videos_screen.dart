import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:smartlearn_ai/core/constants/app_colors.dart';
import 'package:smartlearn_ai/core/localization/app_localizations.dart';
import 'package:smartlearn_ai/core/network/api_client.dart';
import 'package:smartlearn_ai/core/widgets/animated_pressable.dart';
import 'package:smartlearn_ai/core/widgets/gradient_card.dart';
import 'package:smartlearn_ai/features/auth/presentation/auth_provider.dart';
import 'package:smartlearn_ai/features/library/data/library_repository.dart';
import 'package:smartlearn_ai/features/videos/data/video_download_service.dart';
import 'package:smartlearn_ai/features/videos/data/video_repository.dart';
import 'package:smartlearn_ai/features/videos/presentation/admin_video_manager_screen.dart';
import 'package:smartlearn_ai/features/videos/presentation/video_player_screen.dart';
import 'package:smartlearn_ai/features/videos/presentation/video_provider.dart';

class VideosScreen extends ConsumerStatefulWidget {
  const VideosScreen({super.key});

  @override
  ConsumerState<VideosScreen> createState() => _VideosScreenState();
}

class _VideosScreenState extends ConsumerState<VideosScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _searchController = TextEditingController();

  // Top-level global search & quick filters
  String _searchQuery = '';
  bool _favoritesOnly = false;
  String? _quickGradeFilter;
  String? _quickDepartmentFilter;

  // High School (Grade 9–10, NO streams)
  String _selectedHsGrade = 'Grade 9';

  // Preparatory (Grade 11–12 WITH Streams)
  String _selectedPrepGrade = 'Grade 11';
  String _selectedPrepStream = 'Natural Science';
  int? _selectedPrepStreamId;
  String? _selectedPrepSubject;
  String? _selectedPrepUnit;

  // University Hierarchy State (Institution -> Faculty -> Department -> Year -> Semester -> Course)
  List<LibraryInstitutionModel> _institutions = [];
  List<LibraryFacultyModel> _faculties = [];
  List<LibraryDepartmentModel> _departments = [];
  List<LibraryAcademicYearModel> _years = [];
  List<LibrarySemesterModel> _semesters = [];
  List<LibraryCourseModel> _courses = [];
  int? _selectedInstId;
  int? _selectedFacultyId;
  int? _selectedDeptId;
  int? _selectedYearId;
  int? _selectedSemesterId;
  int? _selectedCourseId;
  String? _selectedUniTrackDept;
  bool _loadingHierarchy = false;

  // Grade 10 Subject / Unit selections
  String _selectedHsSubject = 'All';
  String _selectedHsUnit = 'All';

  // Sources filter
  String _selectedSourceType = 'all';
  int? _selectedSourceId;

  // Predefined prep streams & subjects fallback for clean instant chips
  static const List<String> _hsGrades = ['Grade 9', 'Grade 10'];
  static const List<String> _prepGrades = ['Grade 11', 'Grade 12'];
  static const List<String> _prepStreams = ['Natural Science', 'Social Science'];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _loadHierarchyLookups();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadHierarchyLookups() async {
    setState(() => _loadingHierarchy = true);
    try {
      final libRepo = ref.read(libraryRepositoryProvider);
      final insts = await libRepo.getUniversityInstitutions();
      final levels = await libRepo.getEducationLevels();
      final prepLvl = levels.where((l) => l.slug == 'preparatory').firstOrNull;
      if (prepLvl != null) {
        final streams = await libRepo.getStreams(educationLevelId: prepLvl.id);
        final nat = streams.where((s) => s.slug == 'natural_science').firstOrNull;
        if (nat != null && mounted) _selectedPrepStreamId = nat.id;
      }
      if (!mounted) return;
      setState(() {
        _institutions = insts;
      });
    } catch (_) {}
    if (mounted) setState(() => _loadingHierarchy = false);
  }

  Future<void> _selectInstitution(LibraryInstitutionModel inst) async {
    setState(() {
      _selectedInstId = inst.id;
      _faculties = [];
      _departments = [];
      _years = [];
      _semesters = [];
      _courses = [];
      _selectedFacultyId = null;
      _selectedDeptId = null;
      _selectedYearId = null;
      _selectedSemesterId = null;
      _selectedCourseId = null;
      _selectedUniTrackDept = null;
    });
    final facs = await ref.read(libraryRepositoryProvider).getFaculties(institutionId: inst.id);
    if (mounted) setState(() => _faculties = facs);
  }

  Future<void> _selectFaculty(LibraryFacultyModel fac) async {
    setState(() {
      _selectedFacultyId = fac.id;
      _departments = [];
      _years = [];
      _semesters = [];
      _courses = [];
      _selectedDeptId = null;
      _selectedYearId = null;
      _selectedSemesterId = null;
      _selectedCourseId = null;
    });
    final depts = await ref.read(libraryRepositoryProvider).getDepartments(
          institutionId: _selectedInstId ?? fac.institutionId,
          facultyId: fac.id,
        );
    if (mounted) setState(() => _departments = depts);
  }

  Future<void> _selectDepartment(LibraryDepartmentModel dept) async {
    setState(() {
      _selectedDeptId = dept.id;
      _years = [];
      _semesters = [];
      _courses = [];
      _selectedYearId = null;
      _selectedSemesterId = null;
      _selectedCourseId = null;
    });
    final yrs = await ref.read(libraryRepositoryProvider).getAcademicYears(departmentId: dept.id);
    if (mounted) setState(() => _years = yrs);
  }

  Future<void> _selectYear(LibraryAcademicYearModel yr) async {
    setState(() {
      _selectedYearId = yr.id;
      _semesters = [];
      _courses = [];
      _selectedSemesterId = null;
      _selectedCourseId = null;
    });
    final sems = await ref.read(libraryRepositoryProvider).getSemesters(academicYearId: yr.id);
    if (mounted) setState(() => _semesters = sems);
  }

  Future<void> _selectSemester(LibrarySemesterModel sem) async {
    setState(() {
      _selectedSemesterId = sem.id;
      _courses = [];
      _selectedCourseId = null;
    });
    final crs = await ref.read(libraryRepositoryProvider).getUniversityCourses(
          semesterId: sem.id,
          departmentId: _selectedDeptId,
        );
    if (mounted) setState(() => _courses = crs);
  }

  Future<void> _launchExternalUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri != null && await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open link: $url')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final user = ref.watch(authStateProvider).user;
    final isAdmin = user != null && user.role.toLowerCase() == 'admin';

    final bool showingGlobalFilter =
        _searchQuery.isNotEmpty || _favoritesOnly || _quickGradeFilter != null || _quickDepartmentFilter != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('video_lectures_tutorials')),
        actions: [
          if (!kIsWeb && user != null)
            IconButton(
              key: const Key('videos_offline_downloads_btn'),
              icon: const Icon(Icons.download_done_rounded),
              tooltip: 'Offline Downloads',
              onPressed: () => _showOfflineDownloadsSheet(user.id),
            ),
          IconButton(
            key: const Key('videos_favorites_toggle_btn'),
            icon: Icon(
              _favoritesOnly ? Icons.favorite : Icons.favorite_border,
              color: _favoritesOnly ? Colors.redAccent : null,
            ),
            tooltip: context.tr('favorite_videos'),
            onPressed: () => setState(() => _favoritesOnly = !_favoritesOnly),
          ),
          if (isAdmin)
            IconButton(
              key: const Key('videos_admin_manager_btn'),
              icon: const Icon(Icons.video_settings_rounded),
              tooltip: context.tr('admin_video_manager'),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const AdminVideoManagerScreen()),
              ),
            ),
        ],
        bottom: showingGlobalFilter
            ? null
            : TabBar(
                controller: _tabController,
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                indicatorColor: AppColors.primary,
                labelColor: AppColors.primary,
                unselectedLabelColor: isDark ? Colors.white60 : Colors.black54,
                tabs: [
                  Tab(text: context.tr('high_school_g9_10')),
                  Tab(text: context.tr('preparatory_g11_12')),
                  Tab(text: context.tr('university_college_tab')),
                  Tab(text: context.tr('video_sources_tab')),
                ],
              ),
      ),
      body: Column(
        children: [
          // Search Bar & Grade/Department Quick Filter Strip
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
            child: Column(
              children: [
                TextField(
                  key: const Key('videos_search_field'),
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: context.tr('search_grade9_videos_hint'),
                    prefixIcon: const Icon(Icons.search, size: 20),
                    isDense: true,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                    suffixIcon: (_searchQuery.isNotEmpty ||
                            _quickGradeFilter != null ||
                            _quickDepartmentFilter != null ||
                            _favoritesOnly)
                        ? IconButton(
                            icon: const Icon(Icons.clear, size: 18),
                            onPressed: () {
                              _searchController.clear();
                              setState(() {
                                _searchQuery = '';
                                _quickGradeFilter = null;
                                _quickDepartmentFilter = null;
                                _favoritesOnly = false;
                              });
                            },
                          )
                        : null,
                  ),
                  onChanged: (v) => setState(() => _searchQuery = v.trim()),
                ),
                const SizedBox(height: 6),
                SizedBox(
                  height: 32,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      for (final g in const ['Grade 9', 'Grade 10', 'Grade 11', 'Grade 12', 'University'])
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text(g, style: const TextStyle(fontSize: 11)),
                            selected: _quickGradeFilter == g,
                            onSelected: (sel) => setState(() => _quickGradeFilter = sel ? g : null),
                          ),
                        ),
                      for (final dept in const ['Computer Science', 'Engineering', 'Natural Sciences', 'Business', 'Health Sciences'])
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text(dept, style: const TextStyle(fontSize: 11)),
                            selected: _quickDepartmentFilter == dept,
                            onSelected: (sel) => setState(() => _quickDepartmentFilter = sel ? dept : null),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          Expanded(
            child: showingGlobalFilter
                ? _buildGlobalSearchResults(context, isDark)
                : TabBarView(
                    controller: _tabController,
                    children: [
                      _buildHighSchoolTab(context, isDark),
                      _buildPreparatoryTab(context, isDark),
                      _buildUniversityTab(context, isDark),
                      _buildSourcesTab(context, isDark),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  // ==============================================================
  // GLOBAL SEARCH / QUICK FILTER / FAVORITES VIEW
  // ==============================================================
  Widget _buildGlobalSearchResults(BuildContext context, bool isDark) {
    final asyncVideos = ref.watch(
      filteredVideoLessonsProvider(
        VideoFilterQuery(
          gradeLevel: _quickGradeFilter,
          departmentName: _quickDepartmentFilter,
          favoritesOnly: _favoritesOnly,
          search: _searchQuery,
        ),
      ),
    );
    return asyncVideos.when(
      data: (list) {
        if (list.isEmpty) {
          return _buildEmptyState(context, isDark, onReset: () {
            _searchController.clear();
            setState(() {
              _searchQuery = '';
              _quickGradeFilter = null;
              _quickDepartmentFilter = null;
              _favoritesOnly = false;
            });
          });
        }
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          itemCount: list.length,
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (_, idx) => _buildVideoCard(context, list[idx], isDark),
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, _) => _buildErrorState(context, '$err', () {
        ref.invalidate(filteredVideoLessonsProvider);
      }),
    );
  }

  // ==============================================================
  // TAB 1: HIGH SCHOOL (Grade 9–10 -> Subject -> Unit -> Video, NO STREAMS!)
  // ==============================================================
  Widget _buildHighSchoolTab(BuildContext context, bool isDark) {
    final continueAsync = ref.watch(continueWatchingVideosProvider);
    final recentAsync = ref.watch(recentlyWatchedVideosProvider);

    final isG9 = _selectedHsGrade == 'Grade 9';
    final selectedSubj = isG9 ? ref.watch(selectedGrade9SubjectProvider) : _selectedHsSubject;
    final selectedUnit = isG9 ? ref.watch(selectedGrade9UnitProvider) : _selectedHsUnit;
    final selectedLang = isG9 ? ref.watch(selectedGrade9LanguageProvider) : 'All';

    final treeAsync = isG9
        ? ref.watch(grade9BrowseTreeProvider)
        : ref.watch(videoBrowseTreeByGradeProvider(_selectedHsGrade));
    final videosAsync = isG9
        ? ref.watch(grade9VideoListProvider)
        : ref.watch(
            filteredVideoLessonsProvider(
              VideoFilterQuery(
                gradeLevel: _selectedHsGrade,
                subject: selectedSubj == 'All' ? null : selectedSubj,
                unit: selectedUnit == 'All' ? null : selectedUnit,
              ),
            ),
          );

    return ListView(
      key: const Key('videos_high_school_tab'),
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        // Continue Watching & Recently Watched Shelves
        continueAsync.maybeWhen(
          data: (items) => items.isEmpty
              ? const SizedBox.shrink()
              : _buildHorizontalShelf(context.tr('continue_watching'), items, isDark),
          orElse: () => const SizedBox.shrink(),
        ),
        recentAsync.maybeWhen(
          data: (items) => items.isEmpty
              ? const SizedBox.shrink()
              : _buildHorizontalShelf(context.tr('recently_watched'), items, isDark),
          orElse: () => const SizedBox.shrink(),
        ),

        // High School Banner & Grade 9 / Grade 10 Segmented Switch (NO STREAMS!)
        Container(
          margin: const EdgeInsets.fromLTRB(16, 4, 16, 10),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E293B) : const Color(0xFFEEF2FF),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      isG9 ? context.tr('ethiopian_grade_9_new_curr') : 'Ethiopian Grade 10 Curriculum',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(color: Colors.green.shade700, borderRadius: BorderRadius.circular(10)),
                    child: Text(
                      context.tr('verified_badge'),
                      style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                context.tr('no_streams_grade_10'),
                style: TextStyle(fontSize: 11.5, color: isDark ? Colors.grey.shade400 : Colors.indigo.shade700),
              ),
              const SizedBox(height: 10),
              SegmentedButton<String>(
                key: const Key('hs_grade_selector'),
                segments: _hsGrades.map((g) => ButtonSegment(value: g, label: Text(g))).toList(),
                selected: {_selectedHsGrade},
                onSelectionChanged: (sel) => setState(() {
                  _selectedHsGrade = sel.first;
                  _selectedHsSubject = 'All';
                  _selectedHsUnit = 'All';
                }),
              ),
            ],
          ),
        ),

        // Subject Chips
        treeAsync.when(
          data: (tree) {
            final subjects = ['All', ...tree.subjects.map((s) => s.subject)];
            final activeSubj = tree.subjects.where((s) => s.subject == selectedSubj).firstOrNull;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  height: 38,
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    scrollDirection: Axis.horizontal,
                    itemCount: subjects.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (_, idx) {
                      final sub = subjects[idx];
                      final sel = selectedSubj == sub;
                      return ChoiceChip(
                        label: Text(context.trLabel(sub), style: const TextStyle(fontSize: 12)),
                        selected: sel,
                        onSelected: (v) {
                          if (!v) return;
                          if (isG9) {
                            ref.read(selectedGrade9SubjectProvider.notifier).state = sub;
                            ref.read(selectedGrade9UnitProvider.notifier).state = 'All';
                          } else {
                            setState(() {
                              _selectedHsSubject = sub;
                              _selectedHsUnit = 'All';
                            });
                          }
                        },
                      );
                    },
                  ),
                ),
                if (activeSubj != null && activeSubj.units.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 36,
                    child: ListView(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      scrollDirection: Axis.horizontal,
                      children: [
                        ChoiceChip(
                          label: Text(context.tr('all_units'), style: const TextStyle(fontSize: 11)),
                          selected: selectedUnit == 'All',
                          onSelected: (v) {
                            if (!v) return;
                            if (isG9) {
                              ref.read(selectedGrade9UnitProvider.notifier).state = 'All';
                            } else {
                              setState(() => _selectedHsUnit = 'All');
                            }
                          },
                        ),
                        ...activeSubj.units.map(
                          (u) => Padding(
                            padding: const EdgeInsets.only(left: 6),
                            child: ChoiceChip(
                              label: Text('${u.unitTitle} (${u.videoCount})', style: const TextStyle(fontSize: 11)),
                              selected: selectedUnit == u.unitTitle,
                              onSelected: (v) {
                                if (!v) return;
                                if (isG9) {
                                  ref.read(selectedGrade9UnitProvider.notifier).state = u.unitTitle;
                                } else {
                                  setState(() => _selectedHsUnit = u.unitTitle);
                                }
                              },
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            );
          },
          loading: () => const LinearProgressIndicator(),
          error: (_, __) => const SizedBox.shrink(),
        ),
        if (isG9) ...[
          const SizedBox(height: 6),
          SizedBox(
            height: 32,
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              children: ['All', 'Amharic/English', 'Afaan Oromoo', 'English'].map(
                (lang) => Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(context.trLabel(lang), style: const TextStyle(fontSize: 10.5)),
                    selected: selectedLang == lang,
                    onSelected: (v) {
                      if (v) ref.read(selectedGrade9LanguageProvider.notifier).state = lang;
                    },
                  ),
                ),
              ).toList(),
            ),
          ),
        ],
        const SizedBox(height: 10),
        videosAsync.when(
          data: (videos) {
            if (videos.isEmpty) {
              return _buildEmptyState(context, isDark);
            }
            return ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: videos.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (_, idx) => _buildVideoCard(context, videos[idx], isDark),
            );
          },
          loading: () => const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (err, _) => _buildErrorState(context, '$err', () => setState(() {})),
        ),
      ],
    );
  }

  // ==============================================================
  // TAB 2: PREPARATORY (Grade 11 / 12 -> Natural/Social Science -> Subject -> Unit -> Video)
  // ==============================================================
  Widget _buildPreparatoryTab(BuildContext context, bool isDark) {
    final videosAsync = ref.watch(
      filteredVideoLessonsProvider(
        VideoFilterQuery(
          gradeLevel: _selectedPrepGrade,
          streamId: _selectedPrepStreamId,
          subject: _selectedPrepSubject,
          unit: _selectedPrepUnit,
        ),
      ),
    );
    final treeAsync = ref.watch(videoBrowseTreeByGradeProvider(_selectedPrepGrade));

    return ListView(
      key: const Key('videos_preparatory_tab'),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
      children: [
        SegmentedButton<String>(
          key: const Key('prep_grade_selector'),
          segments: _prepGrades.map((g) => ButtonSegment(value: g, label: Text(g))).toList(),
          selected: {_selectedPrepGrade},
          onSelectionChanged: (sel) => setState(() {
            _selectedPrepGrade = sel.first;
            _selectedPrepSubject = null;
            _selectedPrepUnit = null;
          }),
        ),
        const SizedBox(height: 10),
        Text(
          context.tr('select_stream_11_12'),
          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        Row(
          children: _prepStreams.map((streamName) {
            final sel = _selectedPrepStream == streamName;
            return Expanded(
              child: Padding(
                padding: EdgeInsets.only(right: streamName == 'Natural Science' ? 8 : 0),
                child: ChoiceChip(
                  key: Key('prep_stream_${streamName.toLowerCase().replaceAll(' ', '_')}'),
                  label: Center(child: Text(streamName)),
                  selected: sel,
                  onSelected: (_) async {
                    setState(() {
                      _selectedPrepStream = streamName;
                      _selectedPrepSubject = null;
                      _selectedPrepUnit = null;
                    });
                    try {
                      final lvls = await ref.read(libraryRepositoryProvider).getEducationLevels();
                      final prep = lvls.where((l) => l.slug == 'preparatory').firstOrNull;
                      if (prep != null) {
                        final streams = await ref.read(libraryRepositoryProvider).getStreams(educationLevelId: prep.id);
                        final match = streams.where((s) => s.name == streamName).firstOrNull;
                        if (mounted) setState(() => _selectedPrepStreamId = match?.id);
                      }
                    } catch (_) {}
                  },
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 10),
        treeAsync.when(
          data: (tree) {
            final subjs = ['All', ...tree.subjects.map((s) => s.subject)];
            final activeSubj = tree.subjects.where((s) => s.subject == _selectedPrepSubject).firstOrNull;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  height: 36,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: subjs.map(
                      (s) => Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(context.trLabel(s), style: const TextStyle(fontSize: 12)),
                          selected: (_selectedPrepSubject ?? 'All') == s,
                          onSelected: (_) => setState(() {
                            _selectedPrepSubject = s == 'All' ? null : s;
                            _selectedPrepUnit = null;
                          }),
                        ),
                      ),
                    ).toList(),
                  ),
                ),
                if (activeSubj != null && activeSubj.units.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 34,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        ChoiceChip(
                          label: Text(context.tr('all_units'), style: const TextStyle(fontSize: 11)),
                          selected: _selectedPrepUnit == null,
                          onSelected: (_) => setState(() => _selectedPrepUnit = null),
                        ),
                        ...activeSubj.units.map(
                          (u) => Padding(
                            padding: const EdgeInsets.only(left: 6),
                            child: ChoiceChip(
                              label: Text('${u.unitTitle} (${u.videoCount})', style: const TextStyle(fontSize: 11)),
                              selected: _selectedPrepUnit == u.unitTitle,
                              onSelected: (_) => setState(() => _selectedPrepUnit = u.unitTitle),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            );
          },
          loading: () => const SizedBox.shrink(),
          error: (_, __) => const SizedBox.shrink(),
        ),
        const SizedBox(height: 12),
        videosAsync.when(
          data: (videos) => videos.isEmpty
              ? _buildEmptyState(context, isDark)
              : ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: videos.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (_, idx) => _buildVideoCard(context, videos[idx], isDark),
                ),
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (err, _) => _buildErrorState(context, '$err', () => setState(() {})),
        ),
      ],
    );
  }

  // ==============================================================
  // TAB 3: UNIVERSITY / COLLEGE (Department Tracks + Institution -> Course Hierarchy)
  // ==============================================================
  Widget _buildUniversityTab(BuildContext context, bool isDark) {
    final tracksAsync = ref.watch(videoDepartmentTracksProvider);
    final uniVideosAsync = ref.watch(
      filteredVideoLessonsProvider(
        VideoFilterQuery(
          gradeLevel: _selectedCourseId == null && _selectedDeptId == null && _selectedUniTrackDept == null
              ? 'University'
              : null,
          institutionId: _selectedInstId,
          facultyId: _selectedFacultyId,
          departmentId: _selectedDeptId,
          departmentName: _selectedUniTrackDept,
          academicYearId: _selectedYearId,
          semesterId: _selectedSemesterId,
          libraryCourseId: _selectedCourseId,
        ),
      ),
    );

    return ListView(
      key: const Key('videos_university_tab'),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
      children: [
        // 6 Curated Department Quick Filter Pills
        Text(
          context.tr('all_departments'),
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
        ),
        const SizedBox(height: 8),
        tracksAsync.when(
          data: (tracks) => Wrap(
            spacing: 8,
            runSpacing: 8,
            children: tracks.map((t) {
              final sel = _selectedUniTrackDept == t.name;
              return ChoiceChip(
                key: Key('uni_track_${t.name.toLowerCase().replaceAll(' ', '_')}'),
                label: Text('${t.name} (${t.videosCount})', style: const TextStyle(fontSize: 11.5)),
                selected: sel,
                onSelected: (v) => setState(() {
                  _selectedUniTrackDept = v ? t.name : null;
                  _selectedInstId = null;
                  _selectedFacultyId = null;
                  _selectedDeptId = null;
                  _selectedCourseId = null;
                }),
              );
            }).toList(),
          ),
          loading: () => const LinearProgressIndicator(),
          error: (_, __) => const SizedBox.shrink(),
        ),
        const SizedBox(height: 14),

        // Full Institution -> Faculty -> Department -> Year -> Semester -> Course Drilldown
        ExpansionTile(
          key: const Key('uni_hierarchy_drilldown'),
          initiallyExpanded: _selectedInstId != null,
          title: Text(context.tr('university_label'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
          subtitle: const Text(
            'Institution → Faculty → Department → Academic Year → Semester → Course',
            style: TextStyle(fontSize: 11.5),
          ),
          childrenPadding: const EdgeInsets.only(bottom: 10),
          children: [
            if (_loadingHierarchy)
              const Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator())
            else ...[
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: _institutions
                    .map(
                      (inst) => ChoiceChip(
                        label: Text(inst.code, style: const TextStyle(fontSize: 12)),
                        selected: _selectedInstId == inst.id,
                        onSelected: (_) => _selectInstitution(inst),
                      ),
                    )
                    .toList(),
              ),
              if (_faculties.isNotEmpty) ...[
                const SizedBox(height: 8),
                DropdownButtonFormField<int?>(
                  initialValue: _selectedFacultyId,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: context.tr('faculty_label'), isDense: true, border: const OutlineInputBorder()),
                  items: _faculties.map((f) => DropdownMenuItem<int?>(value: f.id, child: Text(f.name, overflow: TextOverflow.ellipsis))).toList(),
                  onChanged: (v) {
                    final f = _faculties.where((x) => x.id == v).firstOrNull;
                    if (f != null) _selectFaculty(f);
                  },
                ),
              ],
              if (_departments.isNotEmpty) ...[
                const SizedBox(height: 8),
                DropdownButtonFormField<int?>(
                  initialValue: _selectedDeptId,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: context.tr('department_label'), isDense: true, border: const OutlineInputBorder()),
                  items: _departments.map((d) => DropdownMenuItem<int?>(value: d.id, child: Text('${d.name} (${d.programType})', overflow: TextOverflow.ellipsis))).toList(),
                  onChanged: (v) {
                    final d = _departments.where((x) => x.id == v).firstOrNull;
                    if (d != null) _selectDepartment(d);
                  },
                ),
              ],
              if (_years.isNotEmpty) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<int?>(
                        initialValue: _selectedYearId,
                        isExpanded: true,
                        decoration: InputDecoration(labelText: context.tr('year_label'), isDense: true, border: const OutlineInputBorder()),
                        items: _years.map((y) => DropdownMenuItem<int?>(value: y.id, child: Text(y.name))).toList(),
                        onChanged: (v) {
                          final y = _years.where((x) => x.id == v).firstOrNull;
                          if (y != null) _selectYear(y);
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<int?>(
                        initialValue: _selectedSemesterId,
                        isExpanded: true,
                        decoration: InputDecoration(labelText: context.tr('semester_label'), isDense: true, border: const OutlineInputBorder()),
                        items: _semesters.map((s) => DropdownMenuItem<int?>(value: s.id, child: Text(s.name))).toList(),
                        onChanged: (v) {
                          final s = _semesters.where((x) => x.id == v).firstOrNull;
                          if (s != null) _selectSemester(s);
                        },
                      ),
                    ),
                  ],
                ),
              ],
              if (_courses.isNotEmpty) ...[
                const SizedBox(height: 8),
                DropdownButtonFormField<int?>(
                  initialValue: _selectedCourseId,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: context.tr('course_word'), isDense: true, border: const OutlineInputBorder()),
                  items: [
                    const DropdownMenuItem<int?>(value: null, child: Text('All Courses')),
                    ..._courses.map((c) => DropdownMenuItem<int?>(value: c.id, child: Text('${c.code} — ${c.title}', overflow: TextOverflow.ellipsis))),
                  ],
                  onChanged: (v) => setState(() => _selectedCourseId = v),
                ),
              ],
            ],
          ],
        ),
        const SizedBox(height: 12),

        uniVideosAsync.when(
          data: (videos) => videos.isEmpty
              ? _buildEmptyState(context, isDark)
              : ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: videos.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (_, idx) => _buildVideoCard(context, videos[idx], isDark),
                ),
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (err, _) => _buildErrorState(context, '$err', () => setState(() {})),
        ),
      ],
    );
  }

  // ==============================================================
  // TAB 4: VERIFIED VIDEO SOURCES & PLATFORMS
  // ==============================================================
  Widget _buildSourcesTab(BuildContext context, bool isDark) {
    final sourcesAsync = ref.watch(videoSourcesProvider);
    final selectedPlaylistVideos = _selectedSourceId == null
        ? null
        : ref.watch(filteredVideoLessonsProvider(VideoFilterQuery(sourceId: _selectedSourceId)));

    return ListView(
      key: const Key('videos_sources_tab'),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
      children: [
        if (_selectedSourceId != null && selectedPlaylistVideos != null) ...[
          Row(
            children: [
              TextButton.icon(
                icon: const Icon(Icons.arrow_back, size: 18),
                label: Text(context.tr('video_sources_tab')),
                onPressed: () => setState(() => _selectedSourceId = null),
              ),
            ],
          ),
          selectedPlaylistVideos.when(
            data: (videos) => videos.isEmpty
                ? _buildEmptyState(context, isDark)
                : ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: videos.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (_, idx) => _buildVideoCard(context, videos[idx], isDark),
                  ),
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (err, _) => _buildErrorState(context, '$err', () => setState(() {})),
          ),
        ] else ...[
          SizedBox(
            height: 36,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: const [
                ('all', 'All'),
                ('playlist', 'Playlists'),
                ('channel', 'Channels'),
                ('platform', 'Platforms'),
                ('collection', 'MIT & OER'),
              ].map((pair) {
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(pair.$2, style: const TextStyle(fontSize: 12)),
                    selected: _selectedSourceType == pair.$1,
                    onSelected: (_) => setState(() => _selectedSourceType = pair.$1),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 12),
          sourcesAsync.when(
            data: (all) {
              final items = _selectedSourceType == 'all'
                  ? all
                  : all.where((s) => s.sourceType == _selectedSourceType).toList();
              return ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: items.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (_, idx) {
                  final src = items[idx];
                  final badgeColor = !src.isActive
                      ? AppColors.error
                      : (src.isInternationalReference ? Colors.amber.shade700 : AppColors.success);
                  return GradientCard(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              src.sourceType == 'playlist'
                                  ? Icons.playlist_play_rounded
                                  : (src.sourceType == 'channel'
                                      ? Icons.ondemand_video_rounded
                                      : Icons.public_rounded),
                              color: badgeColor,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(src.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14.5)),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: badgeColor.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                src.verificationStatus,
                                style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: badgeColor),
                              ),
                            ),
                          ],
                        ),
                        if ((src.description ?? '').isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(src.description!, style: const TextStyle(fontSize: 12.2, height: 1.4)),
                        ],
                        const SizedBox(height: 6),
                        Text(
                          '${src.gradeScope ?? src.departmentScope ?? src.provider} • ${src.language}'
                          '${src.lessonsCount > 0 ? ' • ${src.lessonsCount} verified lessons' : ''}',
                          style: TextStyle(fontSize: 11.5, color: Colors.grey.shade500),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            if (src.lessonsCount > 0)
                              Expanded(
                                child: ElevatedButton.icon(
                                  icon: const Icon(Icons.playlist_play, size: 17),
                                  label: const Text('Browse Lessons'),
                                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, foregroundColor: Colors.white),
                                  onPressed: () => setState(() => _selectedSourceId = src.id),
                                ),
                              ),
                            if (src.lessonsCount > 0) const SizedBox(width: 8),
                            OutlinedButton.icon(
                              icon: const Icon(Icons.open_in_new, size: 15),
                              label: Text(context.tr('open_externally')),
                              onPressed: () => _launchExternalUrl(src.sourceUrl),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                },
              );
            },
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (err, _) => _buildErrorState(context, '$err', () => ref.invalidate(videoSourcesProvider)),
          ),
        ],
      ],
    );
  }

  Widget _buildHorizontalShelf(String title, List<VideoModel> items, bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
        ),
        SizedBox(
          height: 172,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            scrollDirection: Axis.horizontal,
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (_, idx) {
              final v = items[idx];
              return SizedBox(
                width: 210,
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => VideoPlayerScreen(video: v))),
                  child: GradientCard(
                    padding: EdgeInsets.zero,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ClipRRect(
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
                          child: v.thumbnailUrl.isNotEmpty
                              ? CachedNetworkImage(
                                  imageUrl: v.thumbnailUrl,
                                  height: 92,
                                  width: double.infinity,
                                  fit: BoxFit.cover,
                                  errorWidget: (_, __, ___) => _thumbFallback(height: 92),
                                )
                              : _thumbFallback(height: 92),
                        ),
                        if (v.progressPercentage > 0)
                          LinearProgressIndicator(value: (v.progressPercentage / 100).clamp(0.0, 1.0), minHeight: 3),
                        Padding(
                          padding: const EdgeInsets.all(8),
                          child: Text(
                            v.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _thumbFallback({double height = 165}) {
    return Container(
      height: height,
      width: double.infinity,
      color: const Color(0xFF1E1B4B),
      child: const Center(child: Icon(Icons.play_circle_filled, size: 44, color: Colors.white70)),
    );
  }

  Widget _buildVideoCard(BuildContext context, VideoModel video, bool isDark) {
    final durLabel = video.formattedDuration;
    return AnimatedPressable(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => VideoPlayerScreen(video: video)),
      ),
      child: GradientCard(
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              alignment: Alignment.center,
              children: [
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                  child: video.thumbnailUrl.isNotEmpty
                      ? CachedNetworkImage(
                          imageUrl: video.thumbnailUrl,
                          height: 165,
                          width: double.infinity,
                          fit: BoxFit.cover,
                          placeholder: (_, __) => Container(
                            height: 165,
                            color: Colors.grey.shade900,
                            child: const Center(child: CircularProgressIndicator()),
                          ),
                          errorWidget: (_, __, ___) => _thumbFallback(),
                        )
                      : _thumbFallback(),
                ),
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.65),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                  child: const Icon(Icons.play_arrow, color: Colors.white, size: 28),
                ),
                if (durLabel != null)
                  Positioned(
                    bottom: 10,
                    right: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.85),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        durLabel,
                        style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                Positioned(
                  top: 10,
                  left: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: video.isInternationalReference ? Colors.amber.shade700 : const Color(0xFF059669),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      video.isInternationalReference
                          ? context.tr('intl_reference_badge')
                          : context.tr('moe_verified'),
                      style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
                if (video.isCompleted)
                  Positioned(
                    top: 10,
                    right: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(color: AppColors.success, borderRadius: BorderRadius.circular(10)),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.check, color: Colors.white, size: 12),
                          SizedBox(width: 3),
                          Text('Done', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
            if (video.progressPercentage > 0 && !video.isCompleted)
              LinearProgressIndicator(value: (video.progressPercentage / 100).clamp(0.0, 1.0), minHeight: 3),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '${video.gradeLevel.isNotEmpty ? '${video.gradeLevel} • ' : ''}${context.trLabel(video.subject)}',
                          style: const TextStyle(color: AppColors.primary, fontSize: 10.5, fontWeight: FontWeight.bold),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          video.unitTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: isDark ? Colors.amberAccent : const Color(0xFFB45309),
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    video.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(Icons.person, size: 14, color: Colors.grey),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          video.channelTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: Colors.grey.shade500, fontSize: 12),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.grey.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(video.language, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w500)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          icon: const Icon(Icons.play_circle, size: 16),
                          label: Text(context.tr('watch_in_app'), style: const TextStyle(fontSize: 12)),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 8),
                          ),
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => VideoPlayerScreen(video: video)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (video.sourceType != 'backend_hosted')
                        OutlinedButton.icon(
                          icon: const Icon(Icons.open_in_new, size: 14),
                          label: Text(
                            video.sourceType == 'direct_media' ? 'External' : 'YouTube',
                            style: const TextStyle(fontSize: 12),
                          ),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          ),
                          onPressed: () => _launchExternalUrl(video.sourceUrl),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showOfflineDownloadsSheet(int studentId) async {
    final dlService = ref.read(videoDownloadServiceProvider);
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return FutureBuilder<List<OfflineDownloadedVideo>>(
              future: dlService.listDownloadsForStudent(studentId),
              builder: (_, snap) {
                final items = snap.data ?? const <OfflineDownloadedVideo>[];
                final totalBytes = items.fold<int>(0, (acc, e) => acc + e.fileSizeBytes);
                return SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.offline_pin, color: AppColors.primary),
                            const SizedBox(width: 8),
                            const Expanded(
                              child: Text(
                                'Offline Downloaded Lessons',
                                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                              ),
                            ),
                            Text(
                              VideoDownloadService.formatStorageSize(totalBytes),
                              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        if (snap.connectionState == ConnectionState.waiting)
                          const Padding(
                            padding: EdgeInsets.all(20),
                            child: Center(child: CircularProgressIndicator()),
                          )
                        else if (items.isEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 24),
                            child: Center(
                              child: Text(
                                'No offline lessons downloaded yet.\nPermitted direct or backend-hosted lessons can be saved from the player screen.',
                                textAlign: TextAlign.center,
                                style: TextStyle(fontSize: 12.5, color: Colors.grey),
                              ),
                            ),
                          )
                        else
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxHeight: 360),
                            child: ListView.separated(
                              shrinkWrap: true,
                              itemCount: items.length,
                              separatorBuilder: (_, __) => const Divider(height: 1),
                              itemBuilder: (_, idx) {
                                final item = items[idx];
                                return ListTile(
                                  leading: const Icon(Icons.video_file_outlined, color: AppColors.primary),
                                  title: Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                                  subtitle: Text(
                                    '${item.subject} • ${VideoDownloadService.formatStorageSize(item.fileSizeBytes)}',
                                    style: const TextStyle(fontSize: 11.5),
                                  ),
                                  trailing: IconButton(
                                    icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                                    onPressed: () async {
                                      await dlService.deleteDownloadedVideo(studentId, item.videoId);
                                      setSheetState(() {});
                                    },
                                  ),
                                  onTap: () {
                                    Navigator.pop(sheetCtx);
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => VideoPlayerScreen(
                                          isServerVideoRecord: false,
                                          initialOfflineFilePath: item.filePath,
                                          video: VideoModel(
                                            id: item.videoId,
                                            title: item.title,
                                            description: 'Offline lesson',
                                            youtubeUrl: item.filePath,
                                            sourceUrl: item.filePath,
                                            sourceType: 'direct_media',
                                            youtubeVideoId: '',
                                            thumbnailUrl: '',
                                            durationSeconds: item.durationSeconds,
                                            channelTitle: 'Offline Storage',
                                            category: item.subject,
                                            gradeLevel: item.gradeLevel,
                                            subject: item.subject,
                                            downloadAllowed: true,
                                          ),
                                        ),
                                      ),
                                    );
                                  },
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
      },
    );
  }

  Widget _buildEmptyState(BuildContext context, bool isDark, {VoidCallback? onReset}) {
    return Padding(
      padding: const EdgeInsets.all(28),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.video_library_outlined, size: 58, color: Colors.grey),
            const SizedBox(height: 12),
            Text(context.tr('no_verified_lessons_found'), style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            Text(
              context.tr('try_all_subjects_hint'),
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.shade500, fontSize: 12),
            ),
            if (onReset != null) ...[
              const SizedBox(height: 14),
              ElevatedButton(onPressed: onReset, child: Text(context.tr('reset_all_filters'))),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState(BuildContext context, String msg, VoidCallback onRetry) {
    final user = ref.read(authStateProvider).user;
    final lower = msg.toLowerCase();
    final isConn = lower.contains('socketexception') ||
        lower.contains('connection') ||
        lower.contains('timed out');
    final displayMsg = isConn
        ? 'Cannot reach SmartLearn backend (${ApiClient.origin}). Verify server is running on 0.0.0.0:8000 and firewall allows TCP port 8000.'
        : msg;

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_rounded, size: 46, color: Colors.redAccent),
            const SizedBox(height: 10),
            Text('${context.tr('error_generic')}\n$displayMsg', textAlign: TextAlign.center, style: const TextStyle(fontSize: 12.5)),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              alignment: WrapAlignment.center,
              children: [
                ElevatedButton.icon(
                  icon: const Icon(Icons.refresh),
                  label: Text(context.tr('retry_connection')),
                  onPressed: onRetry,
                ),
                if (!kIsWeb && user != null)
                  OutlinedButton.icon(
                    icon: const Icon(Icons.offline_pin_outlined),
                    label: const Text('Offline Downloads'),
                    onPressed: () => _showOfflineDownloadsSheet(user.id),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

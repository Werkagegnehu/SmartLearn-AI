import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/core/localization/app_localizations.dart';
import 'package:smartlearn_ai/core/theme/app_palette.dart';
import 'package:smartlearn_ai/core/widgets/animated_pressable.dart';
import 'package:smartlearn_ai/core/widgets/user_avatar.dart';
import 'package:smartlearn_ai/features/auth/presentation/auth_provider.dart';
import 'package:smartlearn_ai/features/curriculum/presentation/curriculum_provider.dart';
import 'package:smartlearn_ai/features/curriculum/presentation/curriculum_screen.dart';
import 'package:smartlearn_ai/features/curriculum/presentation/subject_detail_screen.dart';
import 'package:smartlearn_ai/features/curriculum/data/curriculum_repository.dart';
import 'package:smartlearn_ai/features/profile/profile_screen.dart';
import 'package:smartlearn_ai/features/ai_tutor/ai_tutor_screen.dart';
import 'package:smartlearn_ai/features/videos/presentation/videos_screen.dart';

class CoursesScreen extends ConsumerStatefulWidget {
  const CoursesScreen({super.key});

  @override
  ConsumerState<CoursesScreen> createState() => _CoursesScreenState();
}

class _CoursesScreenState extends ConsumerState<CoursesScreen> {
  final TextEditingController _searchController = TextEditingController();
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  String _selectedCategory = 'Grade 9';
  bool _isSearching = false;
  bool _isEnrolledFeatured = false;

  final List<Map<String, dynamic>> _categories = [
    {'label': 'Grade 9', 'icon': Icons.school_rounded},
    {'label': 'Grade 10', 'icon': Icons.school_rounded},
    {'label': 'Grade 11', 'icon': Icons.school_rounded},
    {'label': 'Grade 12', 'icon': Icons.school_rounded},
    {'label': 'University', 'icon': Icons.account_balance_rounded},
  ];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String val) {
    ref.read(curriculumSearchQueryProvider.notifier).state = val.trim();
    setState(() {
      _isSearching = val.trim().isNotEmpty;
    });
  }

  void _clearSearch() {
    _searchController.clear();
    ref.read(curriculumSearchQueryProvider.notifier).state = '';
    setState(() {
      _isSearching = false;
    });
  }

  void _openDrawer() {
    _scaffoldKey.currentState?.openDrawer();
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final searchResultsAsync = ref.watch(unifiedSearchResultsProvider);

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: p.bgTop,
      drawer: _buildNavigationDrawer(),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // Top App Bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: _buildTopAppBar(),
            ),

            // Search Bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: _buildSearchBar(),
            ),

            // Body Area (Search Results or Course Catalog)
            Expanded(
              child: _isSearching
                  ? _buildSearchResultsView(searchResultsAsync)
                  : _buildCoursesCatalogView(),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // TOP APP BAR
  // ==========================================
  Widget _buildTopAppBar() {
    final p = AppPalette.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // Left: Hamburger + Logo + Title
        Expanded(
          child: Row(
            children: [
              IconButton(
                icon: Icon(Icons.menu_rounded, color: p.textPrimary, size: 26),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                onPressed: _openDrawer,
              ),
              const SizedBox(width: 8),
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: [
                    BoxShadow(
                      color: p.accent.withValues(alpha: p.isDark ? 0.4 : 0.2),
                      blurRadius: 10,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.asset(
                    'assets/icons/smartlearn_logo.png',
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => Container(
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF0052D4), Color(0xFF00D2FF)],
                        ),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.school, color: Colors.white, size: 20),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    RichText(
                      overflow: TextOverflow.ellipsis,
                      text: TextSpan(
                        style: const TextStyle(
                          fontFamily: 'Roboto',
                          fontSize: 15.5,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.2,
                        ),
                        children: [
                          TextSpan(text: 'SmartLearn ', style: TextStyle(color: p.textPrimary)),
                          TextSpan(
                            text: 'AI',
                            style: TextStyle(
                              color: p.isDark ? const Color(0xFFFFB800) : const Color(0xFFD97706),
                              shadows: p.isDark
                                  ? const [Shadow(color: Color(0xFFFFB800), blurRadius: 8)]
                                  : null,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      context.tr('app_tagline'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: p.textMuted, fontSize: 10, fontWeight: FontWeight.w400),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        // Right: Notification Bell + Student Avatar
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: Stack(
                clipBehavior: Clip.none,
                children: [
                  Icon(Icons.notifications_outlined, color: p.textPrimary, size: 24),
                  Positioned(
                    top: -2,
                    right: -2,
                    child: Container(
                      padding: const EdgeInsets.all(3.5),
                      decoration: const BoxDecoration(
                        color: Color(0xFFFF3366),
                        shape: BoxShape.circle,
                      ),
                      child: const Text(
                        '3',
                        style: TextStyle(color: Colors.white, fontSize: 8.5, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              ),
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    backgroundColor: p.isDark ? const Color(0xFF0F1E36) : const Color(0xFF1E293B),
                    behavior: SnackBarBehavior.floating,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: BorderSide(color: p.accent, width: 1.2),
                    ),
                    content: Row(
                      children: [
                        const Icon(Icons.notifications_active_rounded, color: Color(0xFFFFB800), size: 20),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            context.tr('courses_notif'),
                            style: const TextStyle(color: Colors.white, fontSize: 13),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
            const SizedBox(width: 4),
            AnimatedPressable(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const ProfileScreen()),
                );
              },
              child: Consumer(
                builder: (context, ref, _) {
                  final user = ref.watch(authStateProvider).user;
                  return SmartUserAvatar(
                    avatarUrl: user?.avatarUrl,
                    fullName: user?.fullName ?? 'Student',
                    size: 36,
                    backgroundColor: p.cardElevated,
                    fallbackAsset: 'assets/images/student_avatar.png',
                    border: Border.all(color: p.accent, width: 1.6),
                    boxShadow: [
                      BoxShadow(
                        color: p.accent.withValues(alpha: p.isDark ? 0.45 : 0.2),
                        blurRadius: 10,
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ==========================================
  // UNIFIED SEARCH BAR
  // ==========================================
  Widget _buildSearchBar() {
    final p = AppPalette.of(context);
    return Container(
      height: 48,
      decoration: BoxDecoration(
        color: p.isDark ? const Color(0xFF0A1734).withValues(alpha: 0.9) : p.card,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: p.accent.withValues(alpha: p.isDark ? 0.65 : 0.4),
          width: 1.3,
        ),
        boxShadow: [
          BoxShadow(
            color: p.isDark
                ? p.accent.withValues(alpha: 0.2)
                : Colors.black.withValues(alpha: 0.04),
            blurRadius: 14,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          const SizedBox(width: 14),
          Icon(Icons.search_rounded, color: p.accent, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _searchController,
              onChanged: _onSearchChanged,
              style: TextStyle(color: p.textPrimary, fontSize: 13.5),
              decoration: InputDecoration(
                hintText: context.tr('courses_search_hint'),
                hintStyle: TextStyle(color: p.textMuted, fontSize: 12.5),
                border: InputBorder.none,
                isDense: true,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
          if (_searchController.text.isNotEmpty)
            IconButton(
              icon: Icon(Icons.close_rounded, color: p.textMuted, size: 18),
              onPressed: _clearSearch,
            ),
          Container(
            margin: const EdgeInsets.only(right: 6),
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF0052D4), Color(0xFF00E5FF)],
              ),
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF00E5FF).withValues(alpha: 0.4),
                  blurRadius: 8,
                ),
              ],
            ),
            child: const Icon(Icons.tune_rounded, color: Colors.white, size: 18),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // MAIN COURSES CATALOG VIEW
  // ==========================================
  Widget _buildCoursesCatalogView() {
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      children: [
        // Education Category Selector Pills
        _buildCategorySelector(),
        const SizedBox(height: 16),

        // SECTION 1: Grade 9 – 10 Subjects
        _buildGrade9_10SubjectsSection(),
        const SizedBox(height: 18),

        // SECTION 2: Featured Subject Card (Math Unit 1: Sets and Functions)
        _buildFeaturedMathCard(),
        const SizedBox(height: 18),

        // SECTION 3: Grade 11 – 12 Streams
        _buildGrade11_12StreamsSection(),
        const SizedBox(height: 18),

        // SECTION 4: University & College
        _buildUniversitySection(),
        const SizedBox(height: 14),

        // SECTION 5: Featured University Course Card (Computer Science)
        _buildFeaturedUniversityCard(),
        const SizedBox(height: 24),
      ],
    );
  }

  // ==========================================
  // CATEGORY SELECTOR PILLS
  // ==========================================
  Widget _buildCategorySelector() {
    final p = AppPalette.of(context);
    return Row(
      children: _categories.asMap().entries.map((entry) {
        final idx = entry.key;
        final cat = entry.value;
        final isSelected = _selectedCategory == cat['label'];

        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(right: idx < _categories.length - 1 ? 5.0 : 0.0),
            child: AnimatedPressable(
              onTap: () {
                setState(() => _selectedCategory = cat['label'] as String);
              },
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 2),
                decoration: BoxDecoration(
                  gradient: isSelected
                      ? const LinearGradient(colors: [Color(0xFF0052D4), Color(0xFF00E5FF)])
                      : null,
                  color: isSelected
                      ? null
                      : (p.isDark ? const Color(0xFF0A1734).withValues(alpha: 0.8) : p.card),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isSelected
                        ? (p.isDark ? const Color(0xFF00E5FF) : p.electricBlue)
                        : p.border,
                    width: isSelected ? 1.5 : 1.0,
                  ),
                  boxShadow: isSelected
                      ? [
                          BoxShadow(
                            color: p.accent.withValues(alpha: p.isDark ? 0.4 : 0.25),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : null,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      cat['icon'] as IconData,
                      color: isSelected ? Colors.white : p.textMuted,
                      size: 13,
                    ),
                    const SizedBox(width: 3),
                    Flexible(
                      child: Text(
                        context.trLabel(cat['label'] as String),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: isSelected ? Colors.white : p.textSecondary,
                          fontSize: 10.5,
                          fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  // ==========================================
  // SECTION 1: GRADE 9 – 10 SUBJECTS
  // ==========================================
  Widget _buildGrade9_10SubjectsSection() {
    final subjects = [
      {'id': 1, 'name': 'Mathematics', 'icon': Icons.calculate_rounded, 'colors': [const Color(0xFF003882), const Color(0xFF0066FF)]},
      {'id': 5, 'name': 'English', 'icon': Icons.menu_book_rounded, 'colors': [const Color(0xFF004D40), const Color(0xFF00897B)]},
      {'id': 22, 'name': 'Amharic', 'icon': Icons.auto_stories_rounded, 'colors': [const Color(0xFF4A148C), const Color(0xFF7B1FA2)]},
      {'id': 2, 'name': 'Physics', 'icon': Icons.scatter_plot_rounded, 'colors': [const Color(0xFFBF360C), const Color(0xFFE64A19)]},
      {'id': 3, 'name': 'Chemistry', 'icon': Icons.science_rounded, 'colors': [const Color(0xFF006064), const Color(0xFF00ACC1)]},
      {'id': 4, 'name': 'Biology', 'icon': Icons.eco_rounded, 'colors': [const Color(0xFF1B5E20), const Color(0xFF2E7D32)]},
      {'id': 18, 'name': 'Geography', 'icon': Icons.public_rounded, 'colors': [const Color(0xFF311B92), const Color(0xFF512DA8)]},
    ];

    final p = AppPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Row(
                children: [
                  const Text('📖', style: TextStyle(fontSize: 16)),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      context.tr('grade_9_10_subjects'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: p.textPrimary, fontSize: 15.5, fontWeight: FontWeight.w900),
                    ),
                  ),
                ],
              ),
            ),
            GestureDetector(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const CurriculumScreen()),
                );
              },
              child: Text(
                context.tr('view_all_arrow'),
                style: TextStyle(color: p.accent, fontSize: 12, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 86,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: subjects.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (context, idx) {
              final sub = subjects[idx];
              final colors = sub['colors'] as List<Color>;

              return AnimatedPressable(
                onTap: () {
                  final model = CurriculumSubjectModel(
                    id: sub['id'] as int,
                    name: '${sub['name']} (Grade 9)',
                    code: '${(sub['name'] as String).substring(0, 3).toUpperCase()}-G09',
                    gradeLevel: 'Grade 9',
                    stream: 'General',
                    colorHex: '#0066FF',
                  );
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => SubjectDetailScreen(subject: model),
                    ),
                  );
                },
                child: Container(
                  width: 76,
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: colors,
                    ),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: colors.last.withValues(alpha: 0.8),
                      width: 1.2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: colors.last.withValues(alpha: 0.35),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(sub['icon'] as IconData, color: Colors.white, size: 24),
                      const SizedBox(height: 6),
                      Text(
                        context.trLabel(sub['name'] as String),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  // ==========================================
  // SECTION 2: FEATURED MATH CARD (Unit 1: Sets and Functions)
  // ==========================================
  Widget _buildFeaturedMathCard() {
    final p = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: p.isDark
              ? [
                  const Color(0xFF0C1D3E).withValues(alpha: 0.95),
                  const Color(0xFF08142C).withValues(alpha: 0.98),
                ]
              : const [
                  Colors.white,
                  Color(0xFFF8FAFC),
                ],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: p.isDark ? const Color(0xFF00D2FF).withValues(alpha: 0.65) : p.border,
          width: 1.3,
        ),
        boxShadow: [
          BoxShadow(
            color: p.isDark
                ? const Color(0xFF00D2FF).withValues(alpha: 0.22)
                : Colors.black.withValues(alpha: 0.05),
            blurRadius: p.isDark ? 18 : 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Left: Extracted Math Thumbnail
          Container(
            width: 110,
            height: 98,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              boxShadow: [
                BoxShadow(
                  color: p.accent.withValues(alpha: p.isDark ? 0.3 : 0.14),
                  blurRadius: 10,
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Image.asset(
                'assets/images/math_sets_thumbnail.png',
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  color: const Color(0xFF0D2550),
                  child: const Center(
                    child: Icon(Icons.functions_rounded, color: Colors.white, size: 36),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),

          // Right: Details + Progress + Enroll Button
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                // Purple Subject Badge
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                  decoration: BoxDecoration(
                    color: p.isDark
                        ? const Color(0xFF7B1FA2).withValues(alpha: 0.35)
                        : const Color(0xFFF3E8FF),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: p.isDark
                          ? const Color(0xFFBA68C8).withValues(alpha: 0.6)
                          : const Color(0xFFD8B4FE),
                      width: 1.0,
                    ),
                  ),
                  child: Text(
                    context.tr('math_grade_9_badge'),
                    style: TextStyle(
                      color: p.isDark ? const Color(0xFFE1BEE7) : const Color(0xFF7E22CE),
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(height: 4),

                // Title
                Text(
                  context.tr('unit_1_sets_functions'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: p.textPrimary, fontSize: 14, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 4),

                // Progress Bar (60%)
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        height: 4.5,
                        decoration: BoxDecoration(
                          color: p.isDark
                              ? Colors.white.withValues(alpha: 0.15)
                              : const Color(0xFFE2E8F0),
                          borderRadius: BorderRadius.circular(3),
                        ),
                        child: FractionallySizedBox(
                          alignment: Alignment.centerLeft,
                          widthFactor: 0.60,
                          child: Container(
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFF0072FF), Color(0xFF00E5FF)],
                              ),
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      context.tr('percent_60_complete'),
                      style: TextStyle(
                        color: p.isDark ? const Color(0xFF80D8FF) : p.electricBlue,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),

                // Meta Row: Lessons, Hours, Rating
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      Icon(Icons.play_circle_fill_rounded, color: p.accent, size: 12),
                      const SizedBox(width: 3),
                      Text(context.tr('twelve_lessons'), style: TextStyle(color: p.textMuted, fontSize: 10)),
                      const SizedBox(width: 8),
                      Icon(Icons.access_time_rounded, color: p.accent, size: 12),
                      const SizedBox(width: 3),
                      Text('8h 30m', style: TextStyle(color: p.textMuted, fontSize: 10)),
                      const SizedBox(width: 8),
                      const Icon(Icons.star_rounded, color: Color(0xFFFFC107), size: 12),
                      const SizedBox(width: 3),
                      Text(
                        '4.8 (1.2k)',
                        style: TextStyle(
                          color: p.isDark ? const Color(0xFFFFD54F) : const Color(0xFFB45309),
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),

                // Gold Action Button: Enroll Now ->
                Align(
                  alignment: Alignment.centerRight,
                  child: AnimatedPressable(
                    onTap: () {
                      setState(() => _isEnrolledFeatured = !_isEnrolledFeatured);
                      final subject = CurriculumSubjectModel(
                        id: 1,
                        name: 'Mathematics (Grade 9)',
                        code: 'MATH-G09',
                        gradeLevel: 'Grade 9',
                        stream: 'General',
                      );
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => SubjectDetailScreen(subject: subject),
                        ),
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFFFFC107), Color(0xFFFFB300), Color(0xFFFFA000)],
                        ),
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFFFFB800).withValues(alpha: 0.5),
                            blurRadius: 10,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Text(
                        _isEnrolledFeatured
                            ? context.tr('continue_learning_arrow')
                            : context.tr('enroll_now_arrow'),
                        style: const TextStyle(color: Color(0xFF040814), fontSize: 11.5, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // SECTION 3: GRADE 11 – 12 STREAMS
  // ==========================================
  Widget _buildGrade11_12StreamsSection() {
    final p = AppPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Row(
                children: [
                  const Text('📈', style: TextStyle(fontSize: 16)),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      context.tr('grade_11_12_streams'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: p.textPrimary, fontSize: 15.5, fontWeight: FontWeight.w900),
                    ),
                  ),
                ],
              ),
            ),
            GestureDetector(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const CurriculumScreen()),
                );
              },
              child: Text(
                context.tr('view_all_arrow'),
                style: TextStyle(color: p.accent, fontSize: 12, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Two Stream Cards: Natural Sciences & Social Sciences
        Row(
          children: [
            // Card 1: Natural Sciences (Teal Gradient)
            Expanded(
              child: _buildStreamCard(
                title: context.tr('natural_sciences_plural'),
                icon: Icons.eco_rounded,
                gradient: const [Color(0xFF004D40), Color(0xFF00796B)],
                borderColor: const Color(0xFF00E676),
                subChips: [
                  {'label': 'Biology', 'icon': Icons.eco_rounded},
                  {'label': 'Chemistry', 'icon': Icons.science_rounded},
                  {'label': 'Physics', 'icon': Icons.scatter_plot_rounded},
                  {'label': 'Technical Drawing', 'icon': Icons.architecture_rounded},
                ],
                onTap: () {
                  ref.read(selectedGradeFilterProvider.notifier).state = 'Grade 11';
                  ref.read(selectedStreamFilterProvider.notifier).state = 'Natural Science';
                  Navigator.push(context, MaterialPageRoute(builder: (_) => const CurriculumScreen()));
                },
              ),
            ),
            const SizedBox(width: 10),

            // Card 2: Social Sciences (Amber Gradient)
            Expanded(
              child: _buildStreamCard(
                title: context.tr('social_sciences_plural'),
                icon: Icons.groups_rounded,
                gradient: const [Color(0xFF4A2500), Color(0xFF8D4F00)],
                borderColor: const Color(0xFFFFB300),
                subChips: [
                  {'label': 'Geography', 'icon': Icons.public_rounded},
                  {'label': 'History', 'icon': Icons.account_balance_rounded},
                  {'label': 'Economics', 'icon': Icons.trending_up_rounded},
                  {'label': 'General Business', 'icon': Icons.business_center_rounded},
                ],
                onTap: () {
                  ref.read(selectedGradeFilterProvider.notifier).state = 'Grade 11';
                  ref.read(selectedStreamFilterProvider.notifier).state = 'Social Science';
                  Navigator.push(context, MaterialPageRoute(builder: (_) => const CurriculumScreen()));
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Common Courses Subheader & Chips
        Row(
          children: [
            const Icon(Icons.star_rounded, color: Color(0xFFFFC107), size: 16),
            const SizedBox(width: 6),
            Text(
              context.tr('common_courses'),
              style: TextStyle(color: AppPalette.of(context).textPrimary, fontSize: 13, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        const SizedBox(height: 8),

        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _buildCommonCourseChip('English', Icons.menu_book_rounded),
              _buildCommonCourseChip('Mathematics', Icons.calculate_rounded),
              _buildCommonCourseChip('Civics', Icons.gavel_rounded),
              _buildCommonCourseChip('ICT', Icons.computer_rounded),
              _buildCommonCourseChip('Physical Education', Icons.directions_run_rounded),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStreamCard({
    required String title,
    required IconData icon,
    required List<Color> gradient,
    required Color borderColor,
    required List<Map<String, dynamic>> subChips,
    required VoidCallback onTap,
  }) {
    return AnimatedPressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: gradient,
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: borderColor.withValues(alpha: 0.6), width: 1.2),
          boxShadow: [
            BoxShadow(
              color: borderColor.withValues(alpha: 0.2),
              blurRadius: 12,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: Colors.white, size: 16),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: subChips.map((chip) {
                return Container(
                  constraints: const BoxConstraints(maxWidth: 135),
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(chip['icon'] as IconData, color: Colors.white70, size: 11),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          context.trLabel(chip['label'] as String),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white, fontSize: 9.5),
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCommonCourseChip(String label, IconData icon) {
    final p = AppPalette.of(context);
    return Container(
      margin: const EdgeInsets.only(right: 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: p.accent.withValues(alpha: p.isDark ? 0.3 : 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: p.accent, size: 13),
          const SizedBox(width: 6),
          Text(
            context.trLabel(label),
            style: TextStyle(color: p.textSecondary, fontSize: 11, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // SECTION 4: UNIVERSITY & COLLEGE
  // ==========================================
  Widget _buildUniversitySection() {
    final p = AppPalette.of(context);
    final depts = [
      {'name': 'Computer Science', 'icon': Icons.computer_rounded},
      {'name': 'Engineering', 'icon': Icons.engineering_rounded},
      {'name': 'Medicine', 'icon': Icons.medical_services_rounded},
      {'name': 'Agriculture', 'icon': Icons.eco_rounded},
      {'name': 'Business', 'icon': Icons.business_center_rounded},
      {'name': 'Health Sciences', 'icon': Icons.favorite_rounded},
      {'name': 'Social Sciences', 'icon': Icons.groups_rounded},
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.account_balance_rounded, color: p.accent, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.tr('university_and_college'),
                    style: TextStyle(color: p.textPrimary, fontSize: 15, fontWeight: FontWeight.w900),
                  ),
                  Text(
                    context.tr('explore_departments_hint'),
                    style: TextStyle(color: p.textMuted, fontSize: 11),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: depts.map((d) {
              return Container(
                margin: const EdgeInsets.only(right: 8),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: p.card,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: p.accent.withValues(alpha: p.isDark ? 0.35 : 0.25)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(d['icon'] as IconData, color: p.accent, size: 14),
                    const SizedBox(width: 6),
                    Text(
                      context.trLabel(d['name'] as String),
                      style: TextStyle(color: p.textPrimary, fontSize: 11, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  // ==========================================
  // SECTION 5: FEATURED UNIVERSITY CARD
  // ==========================================
  Widget _buildFeaturedUniversityCard() {
    final p = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: p.isDark
              ? [
                  const Color(0xFF0B1938).withValues(alpha: 0.95),
                  const Color(0xFF081226).withValues(alpha: 0.98),
                ]
              : const [
                  Colors.white,
                  Color(0xFFF8FAFC),
                ],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: p.isDark ? const Color(0xFF00D2FF).withValues(alpha: 0.55) : p.border,
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: p.isDark
                ? const Color(0xFF00D2FF).withValues(alpha: 0.2)
                : Colors.black.withValues(alpha: 0.05),
            blurRadius: p.isDark ? 16 : 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Left: Extracted CS Thumbnail
          Container(
            width: 105,
            height: 76,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              boxShadow: [
                BoxShadow(
                  color: p.accent.withValues(alpha: p.isDark ? 0.25 : 0.14),
                  blurRadius: 10,
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Image.asset(
                'assets/images/cs_intro_thumbnail.png',
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  color: const Color(0xFF0A2045),
                  child: const Center(
                    child: Icon(Icons.laptop_chromebook_rounded, color: Colors.white, size: 30),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),

          // Details + Progress
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                  decoration: BoxDecoration(
                    color: p.isDark
                        ? const Color(0xFF7B1FA2).withValues(alpha: 0.35)
                        : const Color(0xFFF3E8FF),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: p.isDark
                          ? const Color(0xFFBA68C8).withValues(alpha: 0.6)
                          : const Color(0xFFD8B4FE),
                      width: 1.0,
                    ),
                  ),
                  child: Text(
                    context.trLabel('Computer Science'),
                    style: TextStyle(
                      color: p.isDark ? const Color(0xFFE1BEE7) : const Color(0xFF7E22CE),
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  context.tr('chapter_1_intro_prog'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: p.textPrimary, fontSize: 13.5, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                Text(
                  context.tr('progress_40'),
                  style: TextStyle(
                    color: p.isDark ? const Color(0xFF80D8FF) : p.electricBlue,
                    fontSize: 10.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Container(
                  height: 4,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: p.isDark
                        ? Colors.white.withValues(alpha: 0.15)
                        : const Color(0xFFE2E8F0),
                    borderRadius: BorderRadius.circular(2),
                  ),
                  child: FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: 0.40,
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF0072FF), Color(0xFF00E5FF)],
                        ),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),

          // Circular Play Button with "Continue"
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedPressable(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const CurriculumScreen()),
                  );
                },
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(
                      colors: [Color(0xFF0052D4), Color(0xFF00E5FF)],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: p.accent.withValues(alpha: p.isDark ? 0.5 : 0.25),
                        blurRadius: 14,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 26),
                ),
              ),
              const SizedBox(height: 3),
              Text(
                context.tr('continue_word'),
                style: TextStyle(color: p.textSecondary, fontSize: 9.5, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ==========================================
  // UNIFIED LIVE SEARCH RESULTS VIEW
  // ==========================================
  Widget _buildSearchResultsView(AsyncValue<List<UnifiedSearchResultModel>> resultsAsync) {
    final p = AppPalette.of(context);
    return resultsAsync.when(
      loading: () => Center(
        child: CircularProgressIndicator(color: p.accent),
      ),
      error: (err, _) => Center(
        child: Text(
          '${context.tr('error_generic')}\n$err',
          style: const TextStyle(color: Colors.redAccent),
        ),
      ),
      data: (results) {
        if (results.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.search_off_rounded, size: 54, color: p.textMuted),
                const SizedBox(height: 12),
                Text(
                  context.tr('search_no_results_title', {'query': _searchController.text.trim()}),
                  style: TextStyle(color: p.textPrimary, fontSize: 14, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                Text(
                  context.tr('search_no_results_desc'),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: p.textMuted, fontSize: 12),
                ),
              ],
            ),
          );
        }

        return ListView.separated(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          itemCount: results.length,
          separatorBuilder: (_, __) => const SizedBox(height: 8),
          itemBuilder: (context, idx) {
            final item = results[idx];
            return Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: p.card,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: p.border),
              ),
              child: ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(
                  backgroundColor: p.accent.withValues(alpha: 0.15),
                  child: Icon(
                    item.category.contains('Subject')
                        ? Icons.school_rounded
                        : item.category.contains('Unit')
                            ? Icons.list_alt_rounded
                            : item.category.contains('University')
                                ? Icons.account_balance_rounded
                                : Icons.play_lesson_rounded,
                    color: p.accent,
                    size: 20,
                  ),
                ),
                title: Text(
                  item.title,
                  style: TextStyle(color: p.textPrimary, fontSize: 13.5, fontWeight: FontWeight.bold),
                ),
                subtitle: Text(
                  item.subtitle,
                  style: TextStyle(color: p.textMuted, fontSize: 11),
                ),
                trailing: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: p.isDark
                        ? const Color(0xFF0052D4).withValues(alpha: 0.3)
                        : p.electricBlue.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: p.accent.withValues(alpha: 0.4)),
                  ),
                  child: Text(
                    item.category,
                    style: TextStyle(color: p.accent, fontSize: 10, fontWeight: FontWeight.bold),
                  ),
                ),
                onTap: () {
                  if (item.targetType == 'subject') {
                    final subject = CurriculumSubjectModel(
                      id: item.targetId,
                      name: item.title,
                      code: 'CURR-${item.targetId}',
                      gradeLevel: item.gradeOrLevel ?? 'Grade 9',
                      stream: 'General',
                    );
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => SubjectDetailScreen(subject: subject)),
                    );
                  } else {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const CurriculumScreen()),
                    );
                  }
                },
              ),
            );
          },
        );
      },
    );
  }

  // ==========================================
  // NAVIGATION DRAWER
  // ==========================================
  Widget _buildNavigationDrawer() {
    final p = AppPalette.of(context);
    return Drawer(
      backgroundColor: p.isDark ? const Color(0xFF060E22) : Colors.white,
      child: SafeArea(
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: p.border, width: 0.8)),
              ),
              child: Row(
                children: [
                  Consumer(
                    builder: (context, ref, _) {
                      final user = ref.watch(authStateProvider).user;
                      return SmartUserAvatar(
                        avatarUrl: user?.avatarUrl,
                        fullName: user?.fullName ?? 'Student',
                        size: 44,
                        backgroundColor: p.cardElevated,
                        fallbackAsset: 'assets/images/student_avatar.png',
                        border: Border.all(color: p.accent, width: 1.5),
                      );
                    },
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.tr('drawer_student_title'),
                          style: TextStyle(color: p.textPrimary, fontSize: 15, fontWeight: FontWeight.bold),
                        ),
                        Text(
                          context.tr('drawer_grade_subtitle'),
                          style: TextStyle(color: p.accent, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            ListTile(
              leading: Icon(Icons.school_rounded, color: p.accent),
              title: Text(context.tr('drawer_curr_catalog'), style: TextStyle(color: p.textPrimary)),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(context, MaterialPageRoute(builder: (_) => const CurriculumScreen()));
              },
            ),
            ListTile(
              leading: Icon(Icons.play_circle_filled_rounded, color: p.isDark ? const Color(0xFF00E676) : const Color(0xFF059669)),
              title: Text(context.tr('drawer_grade9_videos'), style: TextStyle(color: p.textPrimary)),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(context, MaterialPageRoute(builder: (_) => const VideosScreen()));
              },
            ),
            ListTile(
              leading: Icon(Icons.smart_toy_rounded, color: p.isDark ? const Color(0xFFB388FF) : p.purple),
              title: Text(context.tr('drawer_ai_assistant'), style: TextStyle(color: p.textPrimary)),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(context, MaterialPageRoute(builder: (_) => const AiTutorScreen()));
              },
            ),
          ],
        ),
      ),
    );
  }
}

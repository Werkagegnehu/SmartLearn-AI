import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:smartlearn_ai/features/analytics/data/student_dashboard_repository.dart';
import 'package:smartlearn_ai/features/groups/presentation/study_groups_screen.dart';
import 'package:smartlearn_ai/features/messages/presentation/messages_screen.dart';
import 'package:smartlearn_ai/features/quizzes/presentation/quizzes_hub_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/core/localization/app_localizations.dart';
import 'package:smartlearn_ai/core/localization/language_provider.dart';
import 'package:smartlearn_ai/core/theme/app_palette.dart';
import 'package:smartlearn_ai/features/auth/presentation/auth_provider.dart';
import 'package:smartlearn_ai/core/widgets/animated_pressable.dart';
import 'package:smartlearn_ai/core/widgets/user_avatar.dart';
import 'package:smartlearn_ai/features/videos/presentation/videos_screen.dart';
import 'package:smartlearn_ai/features/analytics/presentation/analytics_screen.dart';
import 'package:smartlearn_ai/features/courses/courses_screen.dart';
import 'package:smartlearn_ai/features/ai_tutor/ai_tutor_screen.dart';
import 'package:smartlearn_ai/features/academic/presentation/gpa_calculator_screen.dart';
import 'package:smartlearn_ai/features/curriculum/presentation/curriculum_screen.dart';
import 'package:smartlearn_ai/features/library/library_screen.dart';
import 'package:smartlearn_ai/features/profile/presentation/profile_provider.dart';
import 'package:smartlearn_ai/features/profile/profile_screen.dart';

/// SMARTLEARN AI — HOME DASHBOARD SCREEN
/// Recreates the exact futuristic home dashboard from the reference image:
/// - Deep navy cosmic background with animated neon electric-blue curves
/// - Top header bar with hamburger menu, SmartLearn AI logo, notification bell with red badge, and glowing avatar
/// - Large glowing Student Greeting Card ("Hello, Werkagegnehu! 👋", "🔥 7 Day Streak", trophy with laurels)
/// - Start Learning CTA Banner ("Start Learning" gold CTA)
/// - Quick Learning Hub (Curriculum & Courses, AI Tutor Chat, Videos & Lessons, GPA Calculator)
/// - Student Performance Statistics (Current GPA 3.85, Study Time 28.4h, XP Level 3 1250)
/// - Continue Learning Card (Mathematics Quadratic Equations, Lesson 3 of 10, 65% complete, circular play button)
class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen>
    with TickerProviderStateMixin {
  late AnimationController _bgAnimController;
  late AnimationController _pulseController;
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  void initState() {
    super.initState();

    // 1. Continuous background particle & neon wave animation
    _bgAnimController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 14),
    )..repeat();

    // 2. Subtle pulsing for glowing neon borders
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _bgAnimController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  void _openDrawer() {
    _scaffoldKey.currentState?.openDrawer();
  }

  void _showNotificationPanel() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: const Color(0xFF0F1E36),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: Color(0xFF00E5FF), width: 1.2),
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
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final user = ref.watch(authStateProvider).user;
    final studentName = user?.fullName.isNotEmpty == true
        ? user!.fullName.split(' ').first
        : 'Werkagegnehu';

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: p.bgTop,
      drawer: _buildSideDrawer(),
      body: Stack(
        children: [
          // 1. Futuristic Animated Neon Waves & Cosmic Background
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _bgAnimController,
              builder: (context, _) {
                return CustomPaint(
                  painter: _DashboardNeonBackgroundPainter(
                    animationProgress: _bgAnimController.value,
                    isDark: p.isDark,
                  ),
                );
              },
            ),
          ),

          // 2. Ambient Gradient Light Orbs
          Positioned(
            top: -100,
            left: -80,
            child: Container(
              width: 360,
              height: 360,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    p.electricBlue.withValues(alpha: p.isDark ? 0.35 : 0.08),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            top: 320,
            right: -100,
            child: Container(
              width: 320,
              height: 320,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    p.accent.withValues(alpha: p.isDark ? 0.22 : 0.06),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),

          // 3. Scrollable Dashboard Body
          SafeArea(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // SECTION 1: TOP APP BAR (Hamburger, Logo, Notification Bell, Avatar)
                  _buildTopHeaderBar(),
                  const SizedBox(height: 14),

                  // SECTION 2: STUDENT GREETING CARD (Avatar, Name, Streak, Trophy)
                  _buildStudentGreetingCard(studentName),
                  const SizedBox(height: 16),

                  // SECTION 3: START LEARNING CTA BANNER
                  _buildHeroBanner(),
                  const SizedBox(height: 18),

                  // SECTION 5: ⚡ QUICK LEARNING HUB (4 Gradient Cards)
                  _buildQuickLearningHub(),
                  const SizedBox(height: 20),

                  // SECTION 6: 📊 STUDENT PERFORMANCE STATISTICS (GPA, Study Time, XP)
                  _buildStudentPerformanceStats(),
                  const SizedBox(height: 20),

                  // SECTION 7: 📚 CONTINUE LEARNING CARD (Math Quadratic Equations)
                  _buildContinueLearningSection(),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // SECTION 1: TOP HEADER BAR
  // ==========================================
  Widget _buildTopHeaderBar() {
    final p = AppPalette.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // Left: Hamburger Menu + Logo + Title
        Expanded(
          child: Row(
            children: [
              // Hamburger Menu
              IconButton(
                icon: Icon(Icons.menu_rounded, color: p.textPrimary, size: 26),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                onPressed: _openDrawer,
              ),
              const SizedBox(width: 8),

              // SmartLearn AI Emblem
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: [
                    BoxShadow(
                      color: p.accent.withValues(alpha: p.isDark ? 0.45 : 0.22),
                      blurRadius: 12,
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
                      child: const Icon(Icons.menu_book_rounded, color: Colors.white, size: 20),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),

              // Title: SmartLearn AI \n Learn • Practice • Excel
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
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.3,
                        ),
                        children: [
                          TextSpan(
                            text: 'SmartLearn ',
                            style: TextStyle(color: p.textPrimary),
                          ),
                          TextSpan(
                            text: 'AI',
                            style: TextStyle(
                              color: p.isDark
                                  ? const Color(0xFFFFB800)
                                  : const Color(0xFFD97706),
                              shadows: p.isDark
                                  ? const [
                                      Shadow(
                                        color: Color(0xFFFFB800),
                                        blurRadius: 10,
                                      ),
                                    ]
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
                      style: TextStyle(
                        color: p.textMuted,
                        fontSize: 9.5,
                        fontStyle: FontStyle.italic,
                        fontWeight: FontWeight.w500,
                        letterSpacing: 0.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),

        // Right: Notification Bell with Red Badge + Student Avatar
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Notification Bell with Badge
            Stack(
              clipBehavior: Clip.none,
              children: [
                IconButton(
                  icon: Icon(Icons.notifications_outlined, color: p.textPrimary, size: 24),
                  padding: const EdgeInsets.all(6),
                  constraints: const BoxConstraints(),
                  onPressed: _showNotificationPanel,
                ),
                Positioned(
                  top: 6,
                  right: 6,
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: Color(0xFFFF3B30),
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(width: 8),

            // Student Profile Avatar with Neon Border
            AnimatedPressable(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const ProfileScreen()),
                );
              },
              child: SmartUserAvatar(
                avatarUrl: ref.watch(authStateProvider).user?.avatarUrl,
                fullName: ref.watch(authStateProvider).user?.fullName ?? 'Student',
                size: 36,
                backgroundColor: p.cardElevated,
                fallbackAsset: 'assets/images/student_avatar.png',
                border: Border.all(
                  color: p.accent,
                  width: 1.6,
                ),
                boxShadow: [
                  BoxShadow(
                    color: p.accent.withValues(alpha: p.isDark ? 0.45 : 0.2),
                    blurRadius: 10,
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ==========================================
  // SECTION 2: STUDENT GREETING CARD
  // ==========================================
  Widget _buildStudentGreetingCard(String studentName) {
    final p = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: p.isDark
              ? [
                  const Color(0xFF0E2246).withValues(alpha: 0.85),
                  const Color(0xFF0A1832).withValues(alpha: 0.95),
                ]
              : const [
                  Colors.white,
                  Color(0xFFF1F5FD),
                ],
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: p.isDark
              ? const Color(0xFF00D2FF).withValues(alpha: 0.65)
              : p.electricBlue.withValues(alpha: 0.22),
          width: 1.3,
        ),
        boxShadow: [
          BoxShadow(
            color: p.isDark
                ? const Color(0xFF00D2FF).withValues(alpha: 0.24)
                : Colors.black.withValues(alpha: 0.05),
            blurRadius: p.isDark ? 18 : 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          // Circular Portrait Avatar with Halo
          SmartUserAvatar(
            avatarUrl: ref.watch(authStateProvider).user?.avatarUrl,
            fullName: ref.watch(authStateProvider).user?.fullName ?? studentName,
            size: 58,
            backgroundColor: p.cardElevated,
            fallbackAsset: 'assets/images/student_avatar.png',
            border: Border.all(
              color: p.accent,
              width: 2.0,
            ),
            boxShadow: [
              BoxShadow(
                color: p.accent.withValues(alpha: p.isDark ? 0.5 : 0.22),
                blurRadius: 14,
              ),
            ],
          ),
          const SizedBox(width: 12),

          // Center Text: Hello + Subtitle + Streak Badge
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  context.tr('dash_hello', {'name': studentName}),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: p.textPrimary,
                    fontSize: 15.5,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  context.tr('dash_ready_today'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: p.textSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w400,
                  ),
                ),
                const SizedBox(height: 6),

                // Streak Badge (Gold Pill with Flame)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3.5),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFFFFC107), Color(0xFFFFB300)],
                    ),
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFFFFB800).withValues(alpha: 0.5),
                        blurRadius: 10,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('🔥', style: TextStyle(fontSize: 11)),
                      const SizedBox(width: 4),
                      Text(
                        '${ref.watch(studentDashboardProvider).valueOrNull?.overview.studyStreakDays ?? ref.watch(authStateProvider).user?.xpPoints ?? 0}d Streak',
                        style: const TextStyle(
                          color: Color(0xFF040814),
                          fontSize: 10.5,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.2,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),

          // Right: Glowing Purple / Golden Trophy Badge
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFAB47BC).withValues(alpha: 0.35),
                  blurRadius: 14,
                ),
              ],
            ),
            child: Image.asset(
              'assets/images/trophy_badge.png',
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => const Icon(
                Icons.emoji_events_rounded,
                color: Color(0xFFFFD54F),
                size: 38,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // SECTION 3: START LEARNING CTA BANNER
  // ==========================================
  Widget _buildHeroBanner() {
    final p = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: p.isDark
              ? [
                  const Color(0xFF081838).withValues(alpha: 0.95),
                  const Color(0xFF061026).withValues(alpha: 0.95),
                ]
              : const [
                  Color(0xFF1D4ED8),
                  Color(0xFF1E3A8A),
                ],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: p.isDark
              ? const Color(0xFF00E5FF).withValues(alpha: 0.5)
              : const Color(0xFF60A5FA).withValues(alpha: 0.45),
          width: 1.3,
        ),
        boxShadow: [
          BoxShadow(
            color: p.isDark
                ? const Color(0xFF00E5FF).withValues(alpha: 0.25)
                : const Color(0xFF1D4ED8).withValues(alpha: 0.22),
            blurRadius: 22,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Center(
        child: AnimatedPressable(
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const CurriculumScreen()),
            );
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [
                  Color(0xFFFFC107),
                  Color(0xFFFFB300),
                  Color(0xFFFFA000),
                ],
              ),
              borderRadius: BorderRadius.circular(22),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFFFB800).withValues(alpha: 0.6),
                  blurRadius: 12,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.play_arrow_rounded,
                  color: Color(0xFF040814),
                  size: 18,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    context.tr('start_learning'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF040814),
                      fontSize: 13.5,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.2,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ==========================================
  // SECTION 5: ⚡ QUICK ACTIONS (Continue, Class, Messages, Quiz, Library, Progress)
  // ==========================================
  Widget _buildQuickLearningHub() {
    final p = AppPalette.of(context);
    final dashAsync = ref.watch(studentDashboardProvider);
    final dash = dashAsync.valueOrNull;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Row(
                children: [
                  const Text('⚡', style: TextStyle(fontSize: 16)),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      context.tr('quick_learning_hub'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: p.textPrimary,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                GestureDetector(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const AiTutorScreen()),
                  ),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(colors: [Color(0xFF6D28D9), Color(0xFF2563EB)]),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.smart_toy_rounded, color: Colors.white, size: 13),
                        SizedBox(width: 4),
                        Text('AI Tutor', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                GestureDetector(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const CoursesScreen()),
                    );
                  },
                  child: Text(
                    context.tr('view_all_arrow'),
                    style: TextStyle(
                      color: p.accent,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 12),
        GridView.count(
          crossAxisCount: 3,
          crossAxisSpacing: 8,
          mainAxisSpacing: 8,
          childAspectRatio: 1.08,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            _buildQuickHubCard(
              icon: Icons.play_lesson_rounded,
              title: 'Continue Learning',
              gradient: const [Color(0xFF003882), Color(0xFF0066FF)],
              borderColor: const Color(0xFF00B0FF),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const CurriculumScreen()),
              ),
            ),
            _buildQuickHubCard(
              icon: Icons.groups_rounded,
              title: 'Join Class',
              gradient: const [Color(0xFF065F46), Color(0xFF059669)],
              borderColor: const Color(0xFF34D399),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const StudyGroupsScreen()),
              ),
            ),
            _buildQuickHubCard(
              icon: Icons.forum_rounded,
              title: 'Open Messages${(dash?.unreadMessagesCount ?? 0) > 0 ? ' (${dash!.unreadMessagesCount})' : ''}',
              gradient: const [Color(0xFF1D4ED8), Color(0xFF4F46E5)],
              borderColor: const Color(0xFF60A5FA),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const MessagesScreen()),
              ),
            ),
            _buildQuickHubCard(
              icon: Icons.quiz_rounded,
              title: 'Take Quiz${(dash?.pendingQuizzes.length ?? 0) > 0 ? ' (${dash!.pendingQuizzes.length})' : ''}',
              gradient: const [Color(0xFF4A148C), Color(0xFF8E24AA)],
              borderColor: const Color(0xFFE040FB),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const QuizzesHubScreen()),
              ),
            ),
            _buildQuickHubCard(
              icon: Icons.local_library_rounded,
              title: 'Open Library',
              gradient: const [Color(0xFF0F766E), Color(0xFF0D9488)],
              borderColor: const Color(0xFF2DD4BF),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const LibraryScreen()),
              ),
            ),
            _buildQuickHubCard(
              icon: Icons.insights_rounded,
              title: 'View Progress',
              gradient: const [Color(0xFFBF360C), Color(0xFFF4511E)],
              borderColor: const Color(0xFFFF9100),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const AnalyticsScreen()),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildQuickHubCard({
    required IconData icon,
    required String title,
    required List<Color> gradient,
    required Color borderColor,
    required VoidCallback onTap,
  }) {
    return AnimatedPressable(
      onTap: onTap,
      child: Container(
        height: 100,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: gradient,
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: borderColor.withValues(alpha: 0.65),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: borderColor.withValues(alpha: 0.25),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: Colors.white, size: 22),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      height: 1.2,
                    ),
                  ),
                ),
                Icon(
                  Icons.arrow_forward_rounded,
                  color: Colors.white.withValues(alpha: 0.8),
                  size: 13,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // SECTION 6: 📊 REAL STUDENT PERFORMANCE STATISTICS
  // ==========================================
  Widget _buildStudentPerformanceStats() {
    final p = AppPalette.of(context);
    final cyanOrBlue = p.isDark ? const Color(0xFF00E5FF) : p.electricBlue;
    final amberAccent = p.isDark ? const Color(0xFFFFC107) : const Color(0xFFD97706);
    final dashAsync = ref.watch(studentDashboardProvider);

    return dashAsync.when(
      loading: () => const Center(child: Padding(padding: EdgeInsets.all(12), child: LinearProgressIndicator())),
      error: (err, _) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: p.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: p.border),
        ),
        child: Row(
          children: [
            Icon(Icons.cloud_off_rounded, color: p.textMuted),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Could not load live stats',
                style: TextStyle(color: p.textSecondary, fontSize: 12.5),
              ),
            ),
            TextButton(
              onPressed: () => ref.invalidate(studentDashboardProvider),
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
      data: (dash) {
        final ov = dash.overview;
        return Row(
          children: [
            Expanded(
              child: _buildStatCard(
                icon: Icons.bar_chart_rounded,
                value: ov.gpa.toStringAsFixed(2),
                label: context.tr('current_gpa'),
                trend: '${ov.enrolledCoursesCount} courses',
                accentColor: cyanOrBlue,
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const GpaCalculatorScreen()),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildStatCard(
                icon: Icons.access_time_rounded,
                value: '${ov.totalStudyHours.toStringAsFixed(1)}h',
                label: context.tr('study_time'),
                trend: '${ov.weeklyProgressHours.toStringAsFixed(1)}h this wk',
                accentColor: cyanOrBlue,
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const AnalyticsScreen()),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildStatCard(
                icon: Icons.emoji_events_rounded,
                value: '${ov.xpPoints}',
                label: 'XP Level ${ov.level}',
                trend: '${ov.studyStreakDays}d streak',
                accentColor: amberAccent,
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const AnalyticsScreen()),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildStatCard({
    required IconData icon,
    required String value,
    required String label,
    required String trend,
    required Color accentColor,
    required VoidCallback onTap,
  }) {
    final p = AppPalette.of(context);
    return AnimatedPressable(
      onTap: onTap,
      child: Container(
        height: 106,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: p.isDark
                ? [
                    const Color(0xFF0B1B38).withValues(alpha: 0.88),
                    const Color(0xFF081226).withValues(alpha: 0.96),
                  ]
                : const [
                    Colors.white,
                    Color(0xFFF8FAFC),
                  ],
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: accentColor.withValues(alpha: p.isDark ? 0.55 : 0.25),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: p.isDark
                  ? accentColor.withValues(alpha: 0.22)
                  : Colors.black.withValues(alpha: 0.04),
              blurRadius: p.isDark ? 14 : 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Icon(icon, color: accentColor, size: 20),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  value,
                  style: TextStyle(
                    color: p.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.4,
                  ),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: p.textMuted,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
            Text(
              trend,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: p.isDark ? const Color(0xFF00E676) : const Color(0xFF059669),
                fontSize: 10.5,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // SECTION 7: 📚 ENROLLED COURSES, CLASSES, QUIZZES, MESSAGES & AI RECOMMENDATIONS
  // ==========================================
  Widget _buildContinueLearningSection() {
    final p = AppPalette.of(context);
    final dash = ref.watch(studentDashboardProvider).valueOrNull;
    final courses = dash?.enrolledCourses ?? const [];
    final pendingQuizzes = dash?.pendingQuizzes ?? const [];
    final upcomingClasses = dash?.upcomingClasses ?? const [];
    final studyGroups = dash?.studyGroups ?? const [];
    final recentMessages = dash?.recentMessages ?? const [];
    final recommendations = dash?.recommendations ?? const [];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // AI Recommendations
        if (recommendations.isNotEmpty) ...[
          Text(
            '✨ AI Learning Recommendations',
            style: TextStyle(color: p.textPrimary, fontSize: 15.5, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 8),
          ...recommendations.take(2).map(
                (rec) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Material(
                    color: p.card,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: BorderSide(color: p.accent.withValues(alpha: 0.35)),
                    ),
                    child: ListTile(
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      leading: Icon(Icons.auto_awesome_rounded, color: p.accent),
                      title: Text(rec['title']?.toString() ?? '', style: TextStyle(color: p.textPrimary, fontWeight: FontWeight.bold, fontSize: 13.5)),
                      subtitle: Text(rec['reason']?.toString() ?? '', style: TextStyle(color: p.textMuted, fontSize: 12)),
                      onTap: () {
                        final type = rec['type']?.toString();
                        if (type == 'quiz') {
                          Navigator.push(context, MaterialPageRoute(builder: (_) => const QuizzesHubScreen()));
                        } else if (type == 'ai_tutor') {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => AiTutorScreen(initialPrompt: rec['title']?.toString()),
                            ),
                          );
                        } else {
                          Navigator.push(context, MaterialPageRoute(builder: (_) => const CoursesScreen()));
                        }
                      },
                    ),
                  ),
                ),
              ),
          const SizedBox(height: 12),
        ],

        // Enrolled Courses Header
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                '📚 Enrolled Published Courses (${courses.length})',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: p.textPrimary, fontSize: 15.5, fontWeight: FontWeight.w900),
              ),
            ),
            GestureDetector(
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CoursesScreen())),
              child: Text(
                context.tr('view_all_arrow'),
                style: TextStyle(color: p.accent, fontSize: 12, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (courses.isEmpty)
          Material(
            color: p.card,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: p.border),
            ),
            child: ListTile(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              leading: Icon(Icons.school_outlined, color: p.accent),
              title: Text('Browse Published Courses & Ethiopian Curriculum', style: TextStyle(color: p.textPrimary, fontWeight: FontWeight.bold, fontSize: 13.5)),
              subtitle: Text('Grades 9-12, Natural/Social Sciences & University programs', style: TextStyle(color: p.textMuted, fontSize: 12)),
              trailing: const Icon(Icons.arrow_forward_ios, size: 15),
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CurriculumScreen())),
            ),
          )
        else
          ...courses.take(3).map(
                (c) {
                  final pct = ((c['progress_percentage'] as num?)?.toDouble() ?? 0.0).clamp(0.0, 100.0);
                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: p.card,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: p.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(c['title']?.toString() ?? 'Course', style: TextStyle(color: p.textPrimary, fontWeight: FontWeight.bold, fontSize: 14)),
                        const SizedBox(height: 3),
                        Text(
                          '${c['grade_level'] ?? c['level']} • ${c['teacher_name'] ?? 'Instructor'} • ${pct.toStringAsFixed(0)}%',
                          style: TextStyle(color: p.textMuted, fontSize: 11.5),
                        ),
                        const SizedBox(height: 8),
                        LinearProgressIndicator(value: pct / 100.0, minHeight: 5),
                      ],
                    ),
                  );
                },
              ),

        // Pending Quizzes
        if (pendingQuizzes.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text('📝 Pending Quizzes (${pendingQuizzes.length})', style: TextStyle(color: p.textPrimary, fontSize: 15.5, fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          ...pendingQuizzes.take(3).map(
                (pq) => Card(
                  child: ListTile(
                    leading: Icon(Icons.quiz_rounded, color: p.accent),
                    title: Text(pq['title']?.toString() ?? 'Quiz'),
                    subtitle: Text('${pq['time_limit_minutes']} min • Attempts: ${pq['attempts_used']}/${pq['max_attempts']}'),
                    trailing: ElevatedButton(
                      onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const QuizzesHubScreen())),
                      child: const Text('Take'),
                    ),
                  ),
                ),
              ),
        ],

        // Upcoming Classes & Study Groups
        if (upcomingClasses.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text('🎥 Upcoming Live Classes', style: TextStyle(color: p.textPrimary, fontSize: 15.5, fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          ...upcomingClasses.take(3).map(
                (uc) => Card(
                  child: ListTile(
                    leading: Icon(Icons.video_call_rounded, color: p.accent),
                    title: Text(uc['title']?.toString() ?? 'Live Class'),
                    subtitle: Text(uc['scheduled_start']?.toString() ?? ''),
                    trailing: TextButton(
                      onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const StudyGroupsScreen())),
                      child: const Text('Open'),
                    ),
                  ),
                ),
              ),
        ],

        if (studyGroups.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text('👥 My Study Groups (${studyGroups.length})', style: TextStyle(color: p.textPrimary, fontSize: 15.5, fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          ...studyGroups.take(3).map(
                (sg) => Card(
                  child: ListTile(
                    leading: Icon(Icons.groups_rounded, color: p.accent),
                    title: Text(sg['name']?.toString() ?? 'Study Group'),
                    subtitle: Text(sg['description']?.toString() ?? 'Private teacher-led group'),
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const StudyGroupsScreen())),
                  ),
                ),
              ),
        ],

        if (recentMessages.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text('💬 Recent Messages', style: TextStyle(color: p.textPrimary, fontSize: 15.5, fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          ...recentMessages.take(2).map(
                (rm) => Card(
                  child: ListTile(
                    leading: Icon(Icons.chat_bubble_outline_rounded, color: p.accent),
                    title: Text(rm['title']?.toString() ?? 'Conversation'),
                    subtitle: Text(rm['preview']?.toString() ?? '', maxLines: 1, overflow: TextOverflow.ellipsis),
                    trailing: ((rm['unread_count'] as num?)?.toInt() ?? 0) > 0
                        ? CircleAvatar(
                            radius: 11,
                            backgroundColor: p.accent,
                            child: Text('${rm['unread_count']}', style: const TextStyle(color: Colors.white, fontSize: 10)),
                          )
                        : null,
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const MessagesScreen())),
                  ),
                ),
              ),
        ],
      ],
    );
  }

  // ==========================================
  // SIDE NAVIGATION DRAWER (Hamburger)
  // ==========================================
  Widget _buildSideDrawer() {
    final p = AppPalette.of(context);
    final user = ref.watch(authStateProvider).user;
    final currentLocale = ref.watch(languageProvider);

    return Drawer(
      backgroundColor: p.isDark ? const Color(0xFF08142C) : Colors.white,
      child: SafeArea(
        child: Column(
          children: [
            // Drawer Header
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: p.border, width: 1),
                ),
              ),
              child: Row(
                children: [
                  SmartUserAvatar(
                    avatarUrl: user?.avatarUrl,
                    fullName: user?.fullName ?? 'Student',
                    size: 48,
                    backgroundColor: p.cardElevated,
                    fallbackAsset: 'assets/images/student_avatar.png',
                    border: Border.all(color: p.accent, width: 1.5),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user?.fullName ?? 'Werkagegnehu',
                          style: TextStyle(
                            color: p.textPrimary,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          user?.email ?? 'student@smartlearn.ai',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: p.textMuted, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Navigation List
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(vertical: 8),
                children: [
                  _buildDrawerItem(
                    icon: Icons.school_rounded,
                    title: context.tr('drawer_curriculum'),
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(context, MaterialPageRoute(builder: (_) => const CurriculumScreen()));
                    },
                  ),
                  _buildDrawerItem(
                    icon: Icons.psychology_rounded,
                    title: context.tr('drawer_ai_tutor'),
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(context, MaterialPageRoute(builder: (_) => const AiTutorScreen()));
                    },
                  ),
                  _buildDrawerItem(
                    icon: Icons.play_circle_fill_rounded,
                    title: context.tr('drawer_video_lessons'),
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(context, MaterialPageRoute(builder: (_) => const VideosScreen()));
                    },
                  ),
                  _buildDrawerItem(
                    icon: Icons.calculate_rounded,
                    title: context.tr('drawer_gpa_calc'),
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(context, MaterialPageRoute(builder: (_) => const GpaCalculatorScreen()));
                    },
                  ),
                  _buildDrawerItem(
                    icon: Icons.insights_rounded,
                    title: context.tr('drawer_analytics'),
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(context, MaterialPageRoute(builder: (_) => const AnalyticsScreen()));
                    },
                  ),
                  _buildDrawerItem(
                    icon: Icons.groups_rounded,
                    title: 'Private Study Groups',
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(context, MaterialPageRoute(builder: (_) => const StudyGroupsScreen()));
                    },
                  ),
                  _buildDrawerItem(
                    icon: Icons.quiz_rounded,
                    title: 'Quizzes & Assessments',
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(context, MaterialPageRoute(builder: (_) => const QuizzesHubScreen()));
                    },
                  ),
                  _buildDrawerItem(
                    icon: Icons.auto_stories_rounded,
                    title: context.tr('drawer_library'),
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(context, MaterialPageRoute(builder: (_) => const LibraryScreen()));
                    },
                  ),
                ],
              ),
            ),

            // Language & Logout Footer
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(color: p.border, width: 1),
                ),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          context.tr('language_label_colon'),
                          style: TextStyle(color: p.textMuted, fontSize: 13),
                        ),
                      ),
                      const SizedBox(width: 8),
                      DropdownButton<String>(
                        value: AppLocalizations.normalizeCode(currentLocale.languageCode),
                        underline: const SizedBox.shrink(),
                        dropdownColor: p.card,
                        style: TextStyle(color: p.accent, fontWeight: FontWeight.bold, fontSize: 13),
                        items: const [
                          DropdownMenuItem(value: 'en', child: Text('English')),
                          DropdownMenuItem(value: 'am', child: Text('አማርኛ')),
                          DropdownMenuItem(value: 'om', child: Text('Afaan Oromo')),
                          DropdownMenuItem(value: 'ti', child: Text('ትግርኛ')),
                        ],
                        onChanged: (lang) {
                          if (lang != null) {
                            ref.read(profileControllerProvider.notifier).setLanguagePreference(lang);
                          }
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ListTile(
                    leading: Icon(
                      Icons.logout_rounded,
                      color: p.isDark ? const Color(0xFFFF5252) : const Color(0xFFDC2626),
                    ),
                    title: Text(
                      context.tr('sign_out'),
                      style: TextStyle(
                        color: p.isDark ? const Color(0xFFFF5252) : const Color(0xFFDC2626),
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    onTap: () {
                      Navigator.pop(context);
                      ref.read(authStateProvider.notifier).logout();
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDrawerItem({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
  }) {
    final p = AppPalette.of(context);
    return ListTile(
      leading: Icon(icon, color: p.accent, size: 22),
      title: Text(
        title,
        style: TextStyle(color: p.textPrimary, fontSize: 13.5, fontWeight: FontWeight.w600),
      ),
      trailing: Icon(
        Icons.chevron_right_rounded,
        color: p.isDark ? Colors.white38 : p.textMuted,
        size: 20,
      ),
      onTap: onTap,
    );
  }
}

// ==========================================
// CUSTOM PAINTER: DASHBOARD NEON WAVES & STARS
// ==========================================
class _DashboardNeonBackgroundPainter extends CustomPainter {
  final double animationProgress;
  final bool isDark;

  _DashboardNeonBackgroundPainter({
    required this.animationProgress,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;

    // 1. Background Gradient (Cosmic Deep Navy in Dark / Crisp Sky Surface in Light)
    final bgGradient = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: isDark
          ? const [
              Color(0xFF040814),
              Color(0xFF061026),
              Color(0xFF040814),
            ]
          : const [
              Color(0xFFF6F8FC),
              Color(0xFFEDF3FC),
              Color(0xFFF6F8FC),
            ],
      stops: const [0.0, 0.45, 1.0],
    );
    canvas.drawRect(rect, Paint()..shader = bgGradient.createShader(rect));

    // 2. Electric Blue Neon Waves sweeping behind the header & hero
    final wavePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    // Top Right Wave
    final pathRight = Path();
    pathRight.moveTo(size.width * 0.35, 0);
    pathRight.cubicTo(
      size.width * 0.75,
      size.height * 0.08,
      size.width * 1.05,
      size.height * 0.18,
      size.width,
      size.height * 0.35,
    );
    wavePaint.shader = LinearGradient(
      colors: isDark
          ? [
              const Color(0xFF00E5FF).withValues(alpha: 0.65),
              const Color(0xFF0072FF).withValues(alpha: 0.25),
              Colors.transparent,
            ]
          : [
              const Color(0xFF2563EB).withValues(alpha: 0.16),
              const Color(0xFF0EA5E9).withValues(alpha: 0.07),
              Colors.transparent,
            ],
    ).createShader(rect);
    canvas.drawPath(pathRight, wavePaint);

    // Subtle Gold Wave
    final goldPath = Path();
    goldPath.moveTo(size.width * 0.4, 0);
    goldPath.cubicTo(
      size.width * 0.8,
      size.height * 0.1,
      size.width * 0.98,
      size.height * 0.22,
      size.width,
      size.height * 0.3,
    );
    final goldPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..shader = LinearGradient(
        colors: [
          const Color(0xFFFFC107).withValues(alpha: isDark ? 0.45 : 0.18),
          Colors.transparent,
        ],
      ).createShader(rect);
    canvas.drawPath(goldPath, goldPaint);

    // 3. Twinkling Cosmic Stars / Soft Light Bokeh
    final starPaint = Paint()..style = PaintingStyle.fill;
    final starLocations = [
      const Offset(0.08, 0.06),
      const Offset(0.25, 0.03),
      const Offset(0.88, 0.05),
      const Offset(0.94, 0.15),
      const Offset(0.12, 0.20),
      const Offset(0.85, 0.28),
      const Offset(0.05, 0.55),
      const Offset(0.92, 0.62),
      const Offset(0.18, 0.72),
      const Offset(0.82, 0.82),
      const Offset(0.10, 0.92),
      const Offset(0.90, 0.95),
    ];

    for (int i = 0; i < starLocations.length; i++) {
      final loc = starLocations[i];
      final pos = Offset(loc.dx * size.width, loc.dy * size.height);
      final twinkle = (math.sin(animationProgress * 2 * math.pi + i * 1.4) + 1.0) / 2.0;
      final radius = 1.2 + (twinkle * 1.4);
      final alpha = isDark ? (0.2 + (twinkle * 0.65)) : (0.08 + (twinkle * 0.14));

      final starColor = isDark
          ? (i % 3 == 0 ? const Color(0xFFFFD54F) : const Color(0xFF00E5FF))
          : (i % 3 == 0 ? const Color(0xFFF59E0B) : const Color(0xFF2563EB));
      starPaint.color = starColor.withValues(alpha: alpha);
      canvas.drawCircle(pos, radius, starPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _DashboardNeonBackgroundPainter oldDelegate) {
    return oldDelegate.animationProgress != animationProgress || oldDelegate.isDark != isDark;
  }
}

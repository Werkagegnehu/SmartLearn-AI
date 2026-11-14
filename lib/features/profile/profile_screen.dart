import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/core/localization/language_provider.dart';
import 'package:smartlearn_ai/core/theme/theme_provider.dart';
import 'package:smartlearn_ai/core/constants/app_colors.dart';
import 'package:smartlearn_ai/core/widgets/gradient_card.dart';
import 'package:smartlearn_ai/core/widgets/animated_pressable.dart';
import 'package:smartlearn_ai/features/auth/presentation/auth_provider.dart';
import 'package:smartlearn_ai/features/analytics/presentation/analytics_screen.dart';
import 'package:smartlearn_ai/features/analytics/presentation/analytics_provider.dart';
import 'package:smartlearn_ai/features/videos/presentation/videos_screen.dart';
import 'package:smartlearn_ai/features/academic/presentation/gpa_calculator_screen.dart';
import 'package:smartlearn_ai/features/planner/presentation/planner_screen.dart';
import 'package:smartlearn_ai/features/teacher/presentation/teacher_dashboard_screen.dart';
import 'package:smartlearn_ai/features/admin/presentation/admin_dashboard_screen.dart';
import 'package:smartlearn_ai/features/profile/presentation/appearance_settings_screen.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    final currentLocale = ref.watch(languageProvider);
    final authState = ref.watch(authStateProvider);
    final user = authState.user;
    final analyticsAsync = ref.watch(analyticsOverviewProvider);

    final isAdmin = user?.role == 'admin';
    final isTeacher = user?.role == 'teacher' || isAdmin;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    String roleLabel = (user?.role ?? "student").toUpperCase();
    if (user?.role == 'student') {
      List<String> academicParts = [];
      if (user?.educationLevel != null) academicParts.add(user!.educationLevel!);
      if (user?.gradeOrYear != null) academicParts.add(user!.gradeOrYear!);
      if (user?.department != null) academicParts.add(user!.department!);
      if (academicParts.isNotEmpty) {
        roleLabel = academicParts.join(' • ');
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(ref.watch(translationProvider('profile'))),
        centerTitle: false,
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        children: [
          // Profile Header Card
          GradientCard(
            gradient: AppColors.primaryGradient,
            padding: const EdgeInsets.all(22),
            child: Column(
              children: [
                Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2.5),
                  ),
                  child: const Center(
                    child: Icon(Icons.person, size: 48, color: Colors.white),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  user?.fullName ?? 'Abebe Bikila',
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white),
                ),
                const SizedBox(height: 4),
                Text(
                  user?.email ?? 'student@smartlearn.ai',
                  style: const TextStyle(color: Colors.white70, fontSize: 13),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    roleLabel,
                    style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Stats Quick Grid
          analyticsAsync.when(
            data: (data) => Row(
              children: [
                Expanded(
                  child: _buildStatItem(
                    context,
                    title: 'XP Points',
                    value: '${data.xpPoints}',
                    icon: Icons.military_tech,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildStatItem(
                    context,
                    title: 'Streak',
                    value: '${data.studyStreakDays}d',
                    icon: Icons.local_fire_department,
                    color: Colors.amber.shade700,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildStatItem(
                    context,
                    title: 'Hours',
                    value: '${data.totalStudyHours}h',
                    icon: Icons.timer,
                    color: AppColors.secondary,
                  ),
                ),
              ],
            ),
            loading: () => const SizedBox.shrink(),
            error: (_, __) => const SizedBox.shrink(),
          ),
          const SizedBox(height: 24),

          // Academic Tools & Navigation
          const Text(
            'Academic & Learning Tools',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),

          _buildActionTile(
            context,
            icon: Icons.insights,
            color: AppColors.secondary,
            title: 'Learning Analytics & Progress',
            subtitle: 'Weekly study distribution, topic mastery, badges',
            onTap: () {
              Navigator.push(context, MaterialPageRoute(builder: (_) => const AnalyticsScreen()));
            },
          ),
          const SizedBox(height: 10),

          _buildActionTile(
            context,
            icon: Icons.video_library_outlined,
            color: Colors.redAccent,
            title: 'Video Lectures & Tutorials',
            subtitle: 'Interactive YouTube educational videos & notes',
            onTap: () {
              Navigator.push(context, MaterialPageRoute(builder: (_) => const VideosScreen()));
            },
          ),
          const SizedBox(height: 10),

          _buildActionTile(
            context,
            icon: Icons.calculate_outlined,
            color: Colors.amber.shade700,
            title: 'GPA & Target CGPA Calculator',
            subtitle: 'Semester grade tracker and what-if planner',
            onTap: () {
              Navigator.push(context, MaterialPageRoute(builder: (_) => const GpaCalculatorScreen()));
            },
          ),
          const SizedBox(height: 10),

          _buildActionTile(
            context,
            icon: Icons.calendar_today_outlined,
            color: AppColors.primary,
            title: 'Study Planner & Flashcards',
            subtitle: 'Pomodoro schedule and spaced repetition cards',
            onTap: () {
              Navigator.push(context, MaterialPageRoute(builder: (_) => const PlannerScreen()));
            },
          ),
          const SizedBox(height: 24),

          // Role Dashboards (Teacher / Admin)
          if (isTeacher) ...[
            const Text(
              'Privileged Management',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            _buildActionTile(
              context,
              icon: Icons.school,
              color: Colors.indigo,
              title: 'Instructor Dashboard',
              subtitle: 'Manage courses, syllabus, and assessments',
              onTap: () {
                Navigator.push(context, MaterialPageRoute(builder: (_) => const TeacherDashboardScreen()));
              },
            ),
            if (isAdmin) ...[
              const SizedBox(height: 10),
              _buildActionTile(
                context,
                icon: Icons.admin_panel_settings,
                color: Colors.red,
                title: 'Admin Dashboard',
                subtitle: 'AI providers, system audit logs, and security',
                onTap: () {
                  Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminDashboardScreen()));
                },
              ),
            ],
            const SizedBox(height: 24),
          ],

          // App Settings & Preferences
          Text(ref.watch(translationProvider('settings')), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),

          // Language Selector
          GradientCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.language, color: AppColors.primary),
              title: Text(ref.watch(translationProvider('language')), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
              subtitle: Text(_getLanguageName(currentLocale.languageCode), style: TextStyle(color: Colors.grey.shade500, fontSize: 12)),
              trailing: DropdownButton<String>(
                value: currentLocale.languageCode,
                underline: const SizedBox.shrink(),
                items: const [
                  DropdownMenuItem(value: 'en', child: Text('English')),
                  DropdownMenuItem(value: 'am', child: Text('አማርኛ (Amharic)')),
                  DropdownMenuItem(value: 'om', child: Text('Afaan Oromo')),
                  DropdownMenuItem(value: 'ti', child: Text('ትግርኛ (Tigrinya)')),
                ],
                onChanged: (val) {
                  if (val != null) {
                    ref.read(languageProvider.notifier).setLanguage(val);
                  }
                },
              ),
            ),
          ),
          const SizedBox(height: 10),

          // Theme & Appearance Studio
          AnimatedPressable(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const AppearanceSettingsScreen()),
              );
            },
            child: GradientCard(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withOpacity(0.12),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.palette_outlined, color: AppColors.primary, size: 22),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          ref.watch(translationProvider('theme')),
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Colors, AMOLED Black, Fonts, & Micro-animations',
                          style: TextStyle(color: Colors.grey.shade500, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right, color: Colors.grey),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),

          // Logout
          SizedBox(
            width: double.infinity,
            height: 52,
            child: OutlinedButton.icon(
              onPressed: () async {
                await ref.read(authStateProvider.notifier).logout();
              },
              icon: const Icon(Icons.logout, color: AppColors.error),
              label: Text(
                ref.watch(translationProvider('logout')),
                style: const TextStyle(color: AppColors.error, fontWeight: FontWeight.bold),
              ),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: AppColors.error),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
            ),
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  Widget _buildStatItem(
    BuildContext context, {
    required String title,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
      decoration: BoxDecoration(
        color: Theme.of(context).cardTheme.color,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.1)),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(height: 6),
          Text(value, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 2),
          Text(title, style: TextStyle(color: Colors.grey.shade500, fontSize: 11)),
        ],
      ),
    );
  }

  Widget _buildActionTile(
    BuildContext context, {
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return AnimatedPressable(
      onTap: onTap,
      child: GradientCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: color.withOpacity(0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  const SizedBox(height: 2),
                  Text(subtitle, style: TextStyle(color: Colors.grey.shade500, fontSize: 11)),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: Colors.grey),
          ],
        ),
      ),
    );
  }

  String _getLanguageName(String code) {
    switch (code) {
      case 'am': return 'አማርኛ';
      case 'om': return 'Afaan Oromo';
      case 'ti': return 'ትግርኛ';
      default: return 'English';
    }
  }
}

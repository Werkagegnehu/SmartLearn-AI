import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:smartlearn_ai/core/constants/app_colors.dart';
import 'package:smartlearn_ai/core/localization/app_localizations.dart';
import 'package:smartlearn_ai/core/localization/language_provider.dart';
import 'package:smartlearn_ai/core/theme/app_palette.dart';
import 'package:smartlearn_ai/core/theme/appearance_settings.dart';
import 'package:smartlearn_ai/core/theme/theme_provider.dart';
import 'package:smartlearn_ai/core/widgets/user_avatar.dart';
import 'package:smartlearn_ai/features/academic/presentation/gpa_calculator_screen.dart';
import 'package:smartlearn_ai/features/admin/presentation/admin_dashboard_screen.dart';
import 'package:smartlearn_ai/features/analytics/presentation/analytics_screen.dart';
import 'package:smartlearn_ai/features/auth/data/auth_repository.dart';
import 'package:smartlearn_ai/features/auth/presentation/auth_provider.dart';
import 'package:smartlearn_ai/features/auth/presentation/welcome_screen.dart';
import 'package:smartlearn_ai/features/curriculum/presentation/curriculum_screen.dart';
import 'package:smartlearn_ai/features/planner/presentation/planner_screen.dart';
import 'package:smartlearn_ai/features/profile/data/profile_repository.dart';
import 'package:smartlearn_ai/features/profile/presentation/profile_provider.dart';
import 'package:smartlearn_ai/features/profile/presentation/profile_widgets.dart';
import 'package:smartlearn_ai/features/teacher/presentation/teacher_dashboard_screen.dart';
import 'package:smartlearn_ai/features/videos/presentation/videos_screen.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final ImagePicker _imagePicker = ImagePicker();
  bool _isPhotoBusy = false;
  bool _isSheetOpen = false;

  Future<T?> _openSafeModalSheet<T>(WidgetBuilder builder) async {
    if (_isSheetOpen || !mounted) return null;
    _isSheetOpen = true;
    try {
      return await showModalBottomSheet<T>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: Colors.transparent,
        builder: builder,
      );
    } finally {
      _isSheetOpen = false;
    }
  }

  Future<void> _refreshProfile() async {
    await ref.read(profileControllerProvider.notifier).loadProfile();
  }

  Future<void> _handleSignOut() async {
    await ref.read(authStateProvider.notifier).logout();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const WelcomeScreen()),
      (route) => false,
    );
  }

  Future<void> _openPhotoOptionsSheet(UserAuthModel user) async {
    final hasAvatar = user.avatarUrl != null && user.avatarUrl!.trim().isNotEmpty;

    await _openSafeModalSheet<void>(
      (sheetCtx) {
        final p = AppPalette.of(sheetCtx);
        return ResponsiveModalSheetContainer(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SheetHandle(),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  primary: false,
                  children: [
                    Text(
                      sheetCtx.tr('profile_photo'),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: p.textPrimary, fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 14),
                    _photoActionTile(
                      icon: Icons.photo_library_rounded,
                      color: p.accent,
                      title: hasAvatar
                          ? sheetCtx.tr('replace_from_gallery')
                          : sheetCtx.tr('choose_from_gallery'),
                      subtitle: sheetCtx.tr('select_photo_5mb'),
                      onTap: () {
                        Navigator.pop(sheetCtx);
                        _pickAndPreviewPhoto(ImageSource.gallery, user);
                      },
                    ),
                    const SizedBox(height: 8),
                    _photoActionTile(
                      icon: Icons.photo_camera_rounded,
                      color: p.electricBlue,
                      title: sheetCtx.tr('take_photo_camera'),
                      subtitle: sheetCtx.tr('capture_new_portrait'),
                      onTap: () {
                        Navigator.pop(sheetCtx);
                        _pickAndPreviewPhoto(ImageSource.camera, user);
                      },
                    ),
                    if (hasAvatar) ...[
                      const SizedBox(height: 8),
                      _photoActionTile(
                        icon: Icons.visibility_rounded,
                        color: p.purple,
                        title: sheetCtx.tr('preview_current_photo'),
                        subtitle: sheetCtx.tr('view_photo_full'),
                        onTap: () {
                          Navigator.pop(sheetCtx);
                          _showCurrentAvatarPreview(user);
                        },
                      ),
                      const SizedBox(height: 8),
                      _photoActionTile(
                        icon: Icons.delete_outline_rounded,
                        color: AppColors.error,
                        title: sheetCtx.tr('remove_profile_photo'),
                        subtitle: sheetCtx.tr('revert_initials_badge'),
                        onTap: () {
                          Navigator.pop(sheetCtx);
                          _confirmRemoveAvatar();
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _photoActionTile({
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    final p = AppPalette.of(context);
    return Material(
      color: p.inputFill,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: p.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        onTap: onTap,
        leading: Container(
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.16),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: color, size: 20),
        ),
        title: Text(title, style: TextStyle(color: p.textPrimary, fontWeight: FontWeight.w600, fontSize: 14)),
        subtitle: Text(subtitle, style: TextStyle(color: p.textMuted, fontSize: 11.5)),
        trailing: Icon(Icons.chevron_right, color: p.textMuted),
      ),
    );
  }

  Future<void> _pickAndPreviewPhoto(ImageSource source, UserAuthModel user) async {
    try {
      final XFile? picked = await _imagePicker.pickImage(
        source: source,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );
      if (picked == null || !mounted) return;

      final file = File(picked.path);
      final bytes = await file.length();
      final err = ProfileRepository.validateAvatarFile(file.path, bytes);
      if (err != null) {
        _showSnack(err, isError: true);
        return;
      }

      if (!mounted) return;
      final confirmed = await _openSafeModalSheet<bool>(
        (_) => AvatarPreviewSheet(
          imageFile: file,
          onPickAnother: () => _pickAndPreviewPhoto(source, user),
        ),
      );

      if (confirmed == true && mounted) {
        setState(() => _isPhotoBusy = true);
        try {
          await ref.read(profileControllerProvider.notifier).uploadAvatar(file);
          if (mounted) _showSnack(context.tr('profile_photo_updated'));
        } catch (e) {
          if (mounted) {
            _showSnack(e.toString().replaceFirst('Exception: ', ''), isError: true);
          }
        } finally {
          if (mounted) setState(() => _isPhotoBusy = false);
        }
      }
    } catch (e) {
      if (mounted) {
        final srcName = source == ImageSource.camera
            ? context.tr('camera_word')
            : context.tr('gallery_word');
        _showSnack(context.tr('could_not_access_source', {'source': srcName}), isError: true);
      }
    }
  }

  void _showCurrentAvatarPreview(UserAuthModel user) {
    final resolved = ProfileRepository.resolveMediaUrl(user.avatarUrl);
    if (resolved == null) return;
    showDialog<void>(
      context: context,
      builder: (dialogCtx) {
        final p = AppPalette.of(dialogCtx);
        return Dialog(
          backgroundColor: Colors.transparent,
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: p.card,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: p.accent.withValues(alpha: 0.45)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: _buildAvatarImage(
                      user.avatarUrl,
                      user.fullName,
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(dialogCtx),
                      child: Text(dialogCtx.tr('close'), style: TextStyle(color: p.accent)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _confirmRemoveAvatar() async {
    final shouldRemove = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) {
        final p = AppPalette.of(dialogCtx);
        return AlertDialog(
          backgroundColor: p.card,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: p.border),
          ),
          title: Text(
            dialogCtx.tr('remove_photo_q'),
            style: TextStyle(color: p.textPrimary, fontWeight: FontWeight.bold),
          ),
          content: Text(
            dialogCtx.tr('remove_photo_desc'),
            style: TextStyle(color: p.textMuted, fontSize: 13),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx, false),
              child: Text(dialogCtx.tr('cancel'), style: TextStyle(color: p.textMuted)),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(dialogCtx, true),
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.error, foregroundColor: Colors.white),
              child: Text(dialogCtx.tr('remove')),
            ),
          ],
        );
      },
    );

    if (shouldRemove == true && mounted) {
      setState(() => _isPhotoBusy = true);
      try {
        await ref.read(profileControllerProvider.notifier).removeAvatar();
        if (mounted) _showSnack(context.tr('profile_photo_removed'));
      } catch (e) {
        if (mounted) {
          _showSnack(e.toString().replaceFirst('Exception: ', ''), isError: true);
        }
      } finally {
        if (mounted) setState(() => _isPhotoBusy = false);
      }
    }
  }

  void _showSnack(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: const TextStyle(color: Colors.white)),
        backgroundColor: isError ? AppColors.error : const Color(0xFF0E7490),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  Future<void> _openEditProfileSheet(UserAuthModel user) async {
    final saved = await _openSafeModalSheet<bool>(
      (_) => EditProfileSheet(user: user),
    );
    if (saved == true && mounted) {
      _showSnack(context.tr('profile_changes_saved'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final authUser = ref.watch(authStateProvider).user;
    final profileAsync = ref.watch(profileControllerProvider);
    final langCode = ref.watch(languageProvider).languageCode;
    final appearance = ref.watch(appearanceSettingsProvider);
    final prefsState = ref.watch(userPreferencesProvider);

    final fullProfile = profileAsync.valueOrNull;
    final user = fullProfile?.user ?? authUser;
    final stats = fullProfile?.stats ??
        ProfileStats(
          gpa: null,
          totalStudyHours: user?.totalStudyHours ?? 0.0,
          studyStreak: user?.studyStreak ?? 0,
          xpPoints: user?.xpPoints ?? 0,
          level: ((user?.xpPoints ?? 0) ~/ 500) + 1,
        );
    final completion = fullProfile?.completion ??
        (user != null ? ProfileRepository.computeLocalCompletion(user) : const ProfileCompletion());
    final enrolledCourses = fullProfile?.enrolledCourses ?? const <EnrolledCourseItem>[];
    final achievements = fullProfile?.achievements ?? const <ProfileAchievement>[];

    final canPop = Navigator.canPop(context);
    final p = AppPalette.of(context);
    final isAmoled = Theme.of(context).scaffoldBackgroundColor == Colors.black;

    return Scaffold(
      backgroundColor: p.bgTop,
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: p.isDark
                ? (isAmoled
                    ? const [Colors.black, Color(0xFF040814), Colors.black]
                    : const [Color(0xFF040814), Color(0xFF08142E), Color(0xFF0D1433)])
                : const [Color(0xFFF8FAFC), Color(0xFFEEF2F8), Color(0xFFE8EEF8)],
          ),
        ),
        child: SafeArea(
          bottom: false,
          child: user == null
              ? Center(
                  child: CircularProgressIndicator(color: p.accent),
                )
              : RefreshIndicator(
                  color: p.accent,
                  backgroundColor: p.card,
                  onRefresh: _refreshProfile,
                  child: CustomScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    slivers: [
                      SliverPadding(
                        padding: EdgeInsets.fromLTRB(
                          18,
                          12,
                          18,
                          canPop ? 32 : 96,
                        ),
                        sliver: SliverList(
                          delegate: SliverChildListDelegate([
                            _buildTopBar(canPop, user, fullProfile?.fromCache ?? false),
                            const SizedBox(height: 16),
                            _buildProfileHeroCard(user, completion),
                            const SizedBox(height: 16),
                            _buildRealStatsRow(stats),
                            const SizedBox(height: 16),
                            _buildAcademicInfoCard(user, enrolledCourses),
                            const SizedBox(height: 16),
                            _buildAchievementsCard(stats, achievements),
                            const SizedBox(height: 16),
                            _buildSettingsSection(
                              user: user,
                              langCode: langCode,
                              appearance: appearance,
                              prefsState: prefsState,
                            ),
                            const SizedBox(height: 18),
                            _buildSignOutButton(),
                          ]),
                        ),
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }

  Widget _buildTopBar(bool canPop, UserAuthModel user, bool fromCache) {
    final p = AppPalette.of(context);
    final roleLabel = switch (user.role) {
      'teacher' => context.tr('teacher'),
      'admin' => context.tr('admin'),
      _ => context.tr('student'),
    };

    return Row(
      children: [
        if (canPop) ...[
          IconButton(
            onPressed: () => Navigator.pop(context),
            icon: Icon(Icons.arrow_back_ios_new_rounded, color: p.textPrimary, size: 20),
            style: IconButton.styleFrom(
              backgroundColor: p.card,
              side: BorderSide(color: p.border),
            ),
          ),
          const SizedBox(width: 10),
        ],
        Expanded(
          child: Text(
            context.tr('profile'),
            style: TextStyle(
              color: p.textPrimary,
              fontSize: 22,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
            ),
          ),
        ),
        if (fromCache)
          Container(
            margin: const EdgeInsets.only(right: 8),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.amber.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.amber.withValues(alpha: 0.45)),
            ),
            child: Text(
              context.tr('offline_cache'),
              style: TextStyle(
                color: p.isDark ? Colors.amberAccent : const Color(0xFFB45309),
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: user.role == 'teacher'
                  ? [p.purple, const Color(0xFF4F46E5)]
                  : [const Color(0xFF0284C7), p.electricBlue],
            ),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                user.role == 'teacher' ? Icons.cast_for_education_rounded : Icons.school_rounded,
                color: Colors.white,
                size: 14,
              ),
              const SizedBox(width: 5),
              Text(
                roleLabel,
                style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildProfileHeroCard(UserAuthModel user, ProfileCompletion completion) {
    final p = AppPalette.of(context);
    final summaryParts = [
      if ((user.department ?? '').trim().isNotEmpty) user.department!.trim(),
      if (user.role == 'teacher' && (user.qualification ?? '').trim().isNotEmpty)
        user.qualification!.trim()
      else if ((user.gradeOrYear ?? '').trim().isNotEmpty)
        user.gradeOrYear!.trim(),
      if ((user.institution ?? '').trim().isNotEmpty) user.institution!.trim(),
    ];

    return AnimatedContainer(
      duration: const Duration(milliseconds: 260),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: p.isDark
              ? const [Color(0xFF0E1D45), Color(0xFF151946), Color(0xFF0A142D)]
              : const [Colors.white, Color(0xFFF3F6FD)],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: p.isDark
              ? p.accent.withValues(alpha: 0.35)
              : p.electricBlue.withValues(alpha: 0.22),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: p.electricBlue.withValues(alpha: p.isDark ? 0.16 : 0.08),
            blurRadius: 22,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Circular Avatar + Camera Button
              Stack(
                children: [
                  GestureDetector(
                    onTap: _isPhotoBusy ? null : () => _openPhotoOptionsSheet(user),
                    child: Container(
                      width: 86,
                      height: 86,
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          colors: [p.accent, p.purple],
                        ),
                      ),
                      child: ClipOval(
                        child: _isPhotoBusy
                            ? ColoredBox(
                                color: p.card,
                                child: Center(
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.2,
                                    color: p.accent,
                                  ),
                                ),
                              )
                            : _buildAvatarImage(user.avatarUrl, user.fullName, size: 80),
                      ),
                    ),
                  ),
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: Material(
                      color: p.electricBlue,
                      shape: CircleBorder(
                        side: BorderSide(color: p.card, width: 2),
                      ),
                      child: InkWell(
                        key: const Key('profile_photo_edit_button'),
                        onTap: _isPhotoBusy ? null : () => _openPhotoOptionsSheet(user),
                        customBorder: const CircleBorder(),
                        child: const Padding(
                          padding: EdgeInsets.all(7),
                          child: Icon(Icons.camera_alt_rounded, color: Colors.white, size: 15),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 16),

              // Student/Teacher Name, @username, Academic Summary
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user.fullName,
                      style: TextStyle(
                        color: p.textPrimary,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      (user.username != null && user.username!.isNotEmpty)
                          ? '@${user.username}'
                          : user.email,
                      style: TextStyle(
                        color: p.accent,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (summaryParts.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        summaryParts.join(' • '),
                        style: TextStyle(
                          color: p.textSecondary,
                          fontSize: 12,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if ((user.bio ?? '').trim().isNotEmpty) ...[
            const SizedBox(height: 14),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                user.bio!.trim(),
                style: TextStyle(
                  color: p.textSecondary,
                  fontSize: 13,
                  height: 1.45,
                ),
              ),
            ),
          ],
          if ((user.learningGoals ?? '').trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: p.accent.withValues(alpha: 0.09),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: p.accent.withValues(alpha: 0.25)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.flag_rounded, color: p.accent, size: 15),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      user.learningGoals!.trim(),
                      style: TextStyle(
                        color: p.isDark ? const Color(0xFFE0F2FE) : p.textPrimary,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),

          // Profile Completion Progress
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      context.tr('profile_completion'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: p.textMuted, fontSize: 11.5),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${completion.percentage}%',
                    style: TextStyle(
                      color: p.accent,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: Container(
                  height: 6,
                  width: double.infinity,
                  color: p.isDark
                      ? Colors.white.withValues(alpha: 0.1)
                      : const Color(0xFFE2E8F0),
                  child: FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: (completion.percentage / 100.0).clamp(0.0, 1.0),
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [p.accent, p.purple],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (completion.missingFields.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  context.tr('add_missing_fields', {
                    'fields': completion.missingFields
                        .map((f) => context.trLabel(f))
                        .take(2)
                        .join(', '),
                  }),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: p.textMuted, fontSize: 10.5),
                ),
              ],
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              key: const Key('edit_profile_button'),
              onPressed: () => _openEditProfileSheet(user),
              icon: const Icon(Icons.edit_rounded, size: 16),
              label: Text(context.tr('edit_profile')),
              style: ElevatedButton.styleFrom(
                backgroundColor: p.electricBlue,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAvatarImage(
    String? avatarUrl,
    String fullName, {
    double? size,
    BorderRadius? borderRadius,
  }) {
    return SmartUserAvatar(
      avatarUrl: avatarUrl,
      fullName: fullName,
      size: size,
      fontSize: 28,
      borderRadius: borderRadius,
    );
  }

  Widget _buildRealStatsRow(ProfileStats stats) {
    final gpaValue = stats.gpa != null ? stats.gpa!.toStringAsFixed(2) : '—';
    final gpaSub = stats.semestersCount > 0
        ? context.tr('sem_cr_meta', {
            'sem': '${stats.semestersCount}',
            'cr': stats.completedCredits.toStringAsFixed(0),
          })
        : context.tr('no_grades_yet');

    final studyHoursValue = '${stats.totalStudyHours.toStringAsFixed(1)}h';
    final studySub = context.tr('n_lessons_count', {'count': '${stats.completedLessons}'});

    final streakValue = '${stats.studyStreak}d';
    final streakSub = context.tr('xp_level_meta', {
      'xp': '${stats.xpPoints}',
      'level': '${stats.level}',
    });

    return Row(
      children: [
        Expanded(
          child: _buildStatCard(
            label: context.tr('gpa_word'),
            value: gpaValue,
            subtitle: gpaSub,
            icon: Icons.school_rounded,
            accent: ProfileThemeColors.cyan,
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const GpaCalculatorScreen()),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _buildStatCard(
            label: context.tr('study_time'),
            value: studyHoursValue,
            subtitle: studySub,
            icon: Icons.timer_rounded,
            accent: ProfileThemeColors.electricBlue,
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const AnalyticsScreen()),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _buildStatCard(
            label: context.tr('streak_word'),
            value: streakValue,
            subtitle: streakSub,
            icon: Icons.local_fire_department_rounded,
            accent: ProfileThemeColors.purple,
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const AnalyticsScreen()),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStatCard({
    required String label,
    required String value,
    required String subtitle,
    required IconData icon,
    required Color accent,
    required VoidCallback onTap,
  }) {
    final p = AppPalette.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
        decoration: BoxDecoration(
          color: p.card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: accent.withValues(alpha: p.isDark ? 0.32 : 0.28)),
          boxShadow: p.isDark
              ? null
              : [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
        ),
        child: Column(
          children: [
            Icon(icon, color: accent, size: 22),
            const SizedBox(height: 6),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: p.textPrimary, fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(color: p.textSecondary, fontSize: 11.5, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(color: p.textMuted, fontSize: 10),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAcademicInfoCard(UserAuthModel user, List<EnrolledCourseItem> enrolledCourses) {
    final p = AppPalette.of(context);
    final isTeacher = user.role == 'teacher';
    final isAdmin = user.role == 'admin';
    final unset = context.tr('not_set');

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: p.border),
        boxShadow: p.isDark
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.account_balance_rounded, color: p.accent, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  context.tr('academic_info'),
                  style: TextStyle(color: p.textPrimary, fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
              TextButton(
                onPressed: () => _openEditProfileSheet(user),
                style: TextButton.styleFrom(
                  foregroundColor: p.accent,
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  minimumSize: Size.zero,
                ),
                child: Text(context.tr('update'), style: const TextStyle(fontSize: 12.5)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _academicRow(Icons.apartment_rounded, context.tr('institution'), user.institution ?? unset),
          const SizedBox(height: 8),
          _academicRow(Icons.category_rounded, context.tr('department'), user.department ?? unset),
          const SizedBox(height: 8),
          _academicRow(
            Icons.school_outlined,
            isTeacher ? context.tr('qualification_word') : context.tr('year_grade_word'),
            isTeacher
                ? (user.qualification ?? unset)
                : ([user.educationLevel, user.gradeOrYear]
                        .where((e) => e != null && e.trim().isNotEmpty)
                        .join(' • ')
                        .isEmpty
                    ? unset
                    : [user.educationLevel, user.gradeOrYear]
                        .where((e) => e != null && e.trim().isNotEmpty)
                        .join(' • ')),
          ),
          Divider(height: 24, color: p.border),
          Row(
            children: [
              Expanded(
                child: Text(
                  '${context.tr('enrolled_courses_word')} (${enrolledCourses.length})',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: p.textPrimary, fontSize: 13.5, fontWeight: FontWeight.w700),
                ),
              ),
              TextButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const CurriculumScreen()),
                ),
                style: TextButton.styleFrom(
                  foregroundColor: p.accent,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: Size.zero,
                ),
                child: Text(context.tr('browse_word'), style: const TextStyle(fontSize: 12)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (enrolledCourses.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: p.inputFill,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: p.border),
              ),
              child: Text(
                context.tr('no_enrolled_courses_profile'),
                style: TextStyle(color: p.textMuted, fontSize: 12, height: 1.35),
              ),
            )
          else
            Column(
              children: enrolledCourses.take(4).map((course) {
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: p.inputFill,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: p.border),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.menu_book_rounded, color: p.electricBlue, size: 18),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              course.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: p.textPrimary, fontSize: 13, fontWeight: FontWeight.w600),
                            ),
                            if (course.codeOrLevel != null && course.codeOrLevel!.isNotEmpty)
                              Text(
                                course.codeOrLevel!,
                                style: TextStyle(color: p.textMuted, fontSize: 11),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${course.progressPercentage.toStringAsFixed(0)}%',
                        style: TextStyle(
                          color: p.accent,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _quickChip(
                icon: Icons.calculate_outlined,
                label: context.tr('gpa_calculator'),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const GpaCalculatorScreen()),
                ),
              ),
              _quickChip(
                icon: Icons.insights_rounded,
                label: context.tr('analytics_word'),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const AnalyticsScreen()),
                ),
              ),
              _quickChip(
                icon: Icons.calendar_month_rounded,
                label: context.tr('study_planner'),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const PlannerScreen()),
                ),
              ),
              _quickChip(
                icon: Icons.ondemand_video_rounded,
                label: context.tr('video_lessons'),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const VideosScreen()),
                ),
              ),
              if (isTeacher)
                _quickChip(
                  icon: Icons.cast_for_education_rounded,
                  label: context.tr('instructor_studio'),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const TeacherDashboardScreen()),
                  ),
                ),
              if (isAdmin)
                _quickChip(
                  icon: Icons.admin_panel_settings_outlined,
                  label: context.tr('admin_panel'),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const AdminDashboardScreen()),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _academicRow(IconData icon, String label, String value) {
    final p = AppPalette.of(context);
    final isUnset = value == context.tr('not_set') || value == 'Not set';
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: p.textMuted, size: 17),
        const SizedBox(width: 10),
        SizedBox(
          width: 96,
          child: Text(
            label,
            style: TextStyle(color: p.textMuted, fontSize: 12.5),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: TextStyle(
              color: isUnset
                  ? (p.isDark ? Colors.white38 : p.textMuted)
                  : p.textPrimary,
              fontSize: 13,
              fontWeight: isUnset ? FontWeight.normal : FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  Widget _quickChip({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    final p = AppPalette.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
        decoration: BoxDecoration(
          color: p.inputFill,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: p.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: p.accent, size: 15),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(color: p.textPrimary, fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAchievementsCard(
    ProfileStats stats,
    List<ProfileAchievement> achievements,
  ) {
    final p = AppPalette.of(context);
    final unlocked = achievements.where((a) => a.isUnlocked).toList();

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: p.border),
        boxShadow: p.isDark
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    const Icon(Icons.emoji_events_rounded, color: Color(0xFFF59E0B), size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        context.tr('achievements_word'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: p.textPrimary, fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${stats.xpPoints} XP • ${unlocked.length}/${achievements.length}',
                style: TextStyle(color: p.accent, fontSize: 11.5, fontWeight: FontWeight.w600),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (achievements.isEmpty)
            Text(
              context.tr('start_unlock_badges'),
              style: TextStyle(color: p.textMuted, fontSize: 12),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: achievements.map((badge) {
                return Tooltip(
                  message:
                      '${badge.description} (${badge.isUnlocked ? context.tr('earned_word') : context.tr('locked_word')})',
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                    decoration: BoxDecoration(
                      color: badge.isUnlocked
                          ? (p.isDark ? const Color(0xFF142A5E) : const Color(0xFFE0F2FE))
                          : p.inputFill,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: badge.isUnlocked
                            ? p.accent.withValues(alpha: 0.7)
                            : p.border,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _badgeIcon(badge.iconName),
                          size: 16,
                          color: badge.isUnlocked
                              ? p.accent
                              : p.textMuted.withValues(alpha: 0.55),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          badge.title,
                          style: TextStyle(
                            color: badge.isUnlocked ? p.textPrimary : p.textMuted,
                            fontSize: 11.5,
                            fontWeight: badge.isUnlocked ? FontWeight.bold : FontWeight.normal,
                          ),
                        ),
                        if (!badge.isUnlocked) ...[
                          const SizedBox(width: 4),
                          Icon(
                            Icons.lock_outline_rounded,
                            size: 12,
                            color: p.textMuted.withValues(alpha: 0.65),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
        ],
      ),
    );
  }

  IconData _badgeIcon(String iconName) {
    switch (iconName) {
      case 'school':
        return Icons.school_rounded;
      case 'auto_stories':
        return Icons.auto_stories_rounded;
      case 'local_fire_department':
        return Icons.local_fire_department_rounded;
      case 'emoji_events':
        return Icons.emoji_events_rounded;
      case 'timer':
        return Icons.timer_rounded;
      case 'calculate':
        return Icons.calculate_rounded;
      case 'psychology':
        return Icons.psychology_rounded;
      case 'verified':
        return Icons.verified_rounded;
      default:
        return Icons.military_tech_rounded;
    }
  }

  Widget _buildSettingsSection({
    required UserAuthModel user,
    required String langCode,
    required AppearanceSettings appearance,
    required UserPreferencesState prefsState,
  }) {
    final p = AppPalette.of(context);
    final activeNotifications = [
      prefsState.studyReminders,
      prefsState.quizReminders,
      prefsState.learningUpdates,
    ].where((enabled) => enabled).length;

    final visibilityLabel = switch (prefsState.profileVisibility) {
      'public' => context.tr('public_word'),
      'private' => context.tr('private_word'),
      _ => context.tr('visibility_students_only'),
    };

    final themeLabel = switch (appearance.themeMode) {
      ThemeMode.light => context.tr('theme_light'),
      ThemeMode.dark => context.tr('theme_dark'),
      ThemeMode.system => context.tr('theme_system'),
    };

    return Material(
      color: p.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: p.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 10),
            child: Text(
              context.tr('settings_preferences'),
              style: TextStyle(color: p.textPrimary, fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ),
          _settingsTile(
            key: const Key('settings_account_security'),
            icon: Icons.verified_user_rounded,
            color: p.accent,
            title: context.tr('account_security'),
            subtitle: context.tr('account_security_sub'),
            onTap: () => _openSafeModalSheet<void>(
              (_) => AccountSecuritySheet(
                user: user,
                onSignedOut: _handleSignOut,
              ),
            ),
          ),
          _settingsDivider(),
          _settingsTile(
            key: const Key('settings_language'),
            icon: Icons.translate_rounded,
            color: p.electricBlue,
            title: context.tr('language'),
            subtitle: _languageNameOnly(langCode),
            onTap: () => _openSafeModalSheet<void>(
              (_) => const LanguageSelectorSheet(),
            ),
          ),
          _settingsDivider(),
          _settingsTile(
            key: const Key('settings_appearance'),
            icon: Icons.palette_rounded,
            color: p.purple,
            title: context.tr('appearance_word'),
            subtitle: '$themeLabel • ${appearance.colorPreset.label}',
            onTap: () => _openSafeModalSheet<void>(
              (_) => const AppearanceQuickSheet(),
            ),
          ),
          _settingsDivider(),
          _settingsTile(
            key: const Key('settings_notifications'),
            icon: Icons.notifications_active_rounded,
            color: const Color(0xFF0EA5E9),
            title: context.tr('notifications'),
            subtitle: context.tr('n_reminders_active', {'count': '$activeNotifications'}),
            onTap: () => _openSafeModalSheet<void>(
              (_) => const NotificationsSettingsSheet(),
            ),
          ),
          _settingsDivider(),
          _settingsTile(
            key: const Key('settings_privacy_data'),
            icon: Icons.shield_outlined,
            color: const Color(0xFFF59E0B),
            title: context.tr('privacy_data'),
            subtitle: context.tr('privacy_data_sub', {'visibility': visibilityLabel}),
            onTap: () => _openSafeModalSheet<void>(
              (_) => PrivacyDataSheet(
                onDeleteAccountRequested: () => showDeleteAccountDialog(context, ref),
              ),
            ),
          ),
        ],
        ),
      ),
    );
  }

  Widget _settingsTile({
    Key? key,
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    final p = AppPalette.of(context);
    return ListTile(
      key: key,
      contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      onTap: onTap,
      leading: Container(
        padding: const EdgeInsets.all(9),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: color, size: 20),
      ),
      title: Text(
        title,
        style: TextStyle(color: p.textPrimary, fontWeight: FontWeight.w600, fontSize: 14),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(color: p.textMuted, fontSize: 11.5),
      ),
      trailing: Icon(Icons.chevron_right_rounded, color: p.textMuted),
    );
  }

  Widget _settingsDivider() {
    final p = AppPalette.of(context);
    return Divider(height: 1, indent: 52, color: p.border);
  }

  Widget _buildSignOutButton() {
    final p = AppPalette.of(context);
    final dangerText = p.isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626);
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: OutlinedButton.icon(
        key: const Key('profile_sign_out_button'),
        onPressed: _handleSignOut,
        icon: Icon(Icons.logout_rounded, color: dangerText),
        label: Text(
          context.tr('sign_out'),
          style: TextStyle(color: dangerText, fontWeight: FontWeight.bold, fontSize: 15),
        ),
        style: OutlinedButton.styleFrom(
          backgroundColor: p.dangerBg,
          side: BorderSide(color: p.dangerBorder),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
      ),
    );
  }

  String _languageNameOnly(String code) {
    switch (code) {
      case 'am':
        return 'አማርኛ';
      case 'om':
        return 'Afaan Oromo';
      case 'ti':
        return 'ትግርኛ';
      default:
        return 'English';
    }
  }
}

import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/core/constants/app_colors.dart';
import 'package:smartlearn_ai/core/localization/app_localizations.dart';
import 'package:smartlearn_ai/core/localization/language_provider.dart';
import 'package:smartlearn_ai/core/theme/app_palette.dart';
import 'package:smartlearn_ai/core/theme/theme_provider.dart';
import 'package:smartlearn_ai/features/auth/data/auth_repository.dart';
import 'package:smartlearn_ai/features/auth/presentation/welcome_screen.dart';
import 'package:smartlearn_ai/features/profile/data/profile_repository.dart';
import 'package:smartlearn_ai/features/profile/presentation/appearance_settings_screen.dart';
import 'package:smartlearn_ai/features/profile/presentation/profile_provider.dart';

class ProfileThemeColors {
  static const Color bgTop = Color(0xFF040814);
  static const Color bgBottom = Color(0xFF0A142D);
  static const Color cardBg = Color(0xFF0D1834);
  static const Color cardElevated = Color(0xFF122146);
  static const Color electricBlue = Color(0xFF2979FF);
  static const Color cyan = Color(0xFF00E5FF);
  static const Color purple = Color(0xFF7C3AED);
  static const Color border = Color(0xFF1F3566);
  static const Color mutedText = Color(0xFF94A3B8);
}

BoxDecoration profileSheetDecoration([BuildContext? context]) {
  final isDark = context == null || Theme.of(context).brightness == Brightness.dark;
  return BoxDecoration(
    gradient: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: isDark
          ? const [Color(0xFF0D1938), Color(0xFF060C1D)]
          : const [Colors.white, Color(0xFFF4F7FC)],
    ),
    borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
    border: Border(
      top: BorderSide(
        color: isDark ? ProfileThemeColors.border : const Color(0xFFE2E8F0),
        width: 1.2,
      ),
    ),
  );
}

InputDecoration profileInputDecoration({
  BuildContext? context,
  required String label,
  required IconData icon,
  String? hint,
  String? prefixText,
  Widget? suffixIcon,
}) {
  final isDark = context == null || Theme.of(context).brightness == Brightness.dark;
  final accentColor = isDark ? ProfileThemeColors.cyan : const Color(0xFF0284C7);
  final borderColor = isDark ? ProfileThemeColors.border : const Color(0xFFCBD5E1);
  final fillColor = isDark ? const Color(0xFF091229) : const Color(0xFFF8FAFC);
  final mutedColor = isDark ? ProfileThemeColors.mutedText : const Color(0xFF64748B);

  return InputDecoration(
    labelText: label,
    hintText: hint,
    prefixText: prefixText,
    prefixIcon: Icon(icon, color: accentColor, size: 20),
    suffixIcon: suffixIcon,
    labelStyle: TextStyle(color: mutedColor, fontSize: 13),
    hintStyle: TextStyle(
      color: isDark ? Colors.white.withValues(alpha: 0.35) : const Color(0xFF94A3B8),
      fontSize: 13,
    ),
    prefixStyle: TextStyle(color: accentColor, fontWeight: FontWeight.w600),
    filled: true,
    fillColor: fillColor,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: borderColor),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: borderColor),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: accentColor, width: 1.5),
    ),
    errorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: AppColors.error),
    ),
  );
}

class SheetHandle extends StatelessWidget {
  const SheetHandle({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Center(
      child: Container(
        width: 44,
        height: 4,
        margin: const EdgeInsets.only(bottom: 14),
        decoration: BoxDecoration(
          color: isDark
              ? Colors.white.withValues(alpha: 0.24)
              : const Color(0xFFCBD5E1),
          borderRadius: BorderRadius.circular(4),
        ),
      ),
    );
  }
}

/// Overflow-safe responsive wrapper for modal bottom sheets.
/// Adapts safely to small Android phones, system nav bars, cutouts, landscape mode,
/// high text scaling, and active soft keyboards without overflowing or clipping.
class ResponsiveModalSheetContainer extends StatelessWidget {
  final Widget child;
  final double maxHeightFactor;

  const ResponsiveModalSheetContainer({
    super.key,
    required this.child,
    this.maxHeightFactor = 0.90,
  });

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final usableHeight = math.max(
      140.0,
      media.size.height - media.viewPadding.top - media.viewInsets.bottom,
    );

    return AnimatedPadding(
      duration: const Duration(milliseconds: 120),
      curve: Curves.easeOut,
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: SafeArea(
        top: true,
        bottom: false,
        left: false,
        right: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: usableHeight * maxHeightFactor,
          ),
          child: Container(
            width: double.infinity,
            decoration: profileSheetDecoration(context),
            child: SafeArea(
              top: false,
              left: true,
              right: true,
              bottom: true,
              minimum: const EdgeInsets.fromLTRB(20, 14, 20, 16),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

/// Interactive preview confirmation sheet before uploading a newly picked photo.
class AvatarPreviewSheet extends StatelessWidget {
  final File imageFile;
  final VoidCallback onPickAnother;

  const AvatarPreviewSheet({
    super.key,
    required this.imageFile,
    required this.onPickAnother,
  });

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final sizeBytes = imageFile.existsSync() ? imageFile.lengthSync() : 0;
    final sizeLabel = sizeBytes >= 1024 * 1024
        ? '${(sizeBytes / (1024 * 1024)).toStringAsFixed(2)} MB'
        : '${(sizeBytes / 1024).toStringAsFixed(0)} KB';

    return ResponsiveModalSheetContainer(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SheetHandle(),
          Flexible(
            child: SingleChildScrollView(
              primary: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    context.tr('preview_profile_photo'),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: p.textPrimary, fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    context.tr('looks_great_size', {'size': sizeLabel}),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: p.textMuted, fontSize: 12.5),
                  ),
                  const SizedBox(height: 20),
                  Container(
                    width: 148,
                    height: 148,
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: [p.accent, p.purple],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: p.accent.withValues(alpha: 0.3),
                          blurRadius: 20,
                        ),
                      ],
                    ),
                    child: ClipOval(
                      child: Image.file(imageFile, fit: BoxFit.cover),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () {
                            Navigator.pop(context, false);
                            onPickAnother();
                          },
                          style: OutlinedButton.styleFrom(
                            foregroundColor: p.textPrimary,
                            side: BorderSide(color: p.border),
                            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                          child: Text(
                            context.tr('choose_another'),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () => Navigator.pop(context, true),
                          icon: const Icon(Icons.cloud_upload_rounded, size: 18),
                          label: Text(
                            context.tr('use_photo'),
                            textAlign: TextAlign.center,
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: p.electricBlue,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                        ),
                      ),
                    ],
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

/// Full-featured Edit Profile sheet for display name, @username, bio, academic info & goals.
class EditProfileSheet extends ConsumerStatefulWidget {
  final UserAuthModel user;

  const EditProfileSheet({super.key, required this.user});

  @override
  ConsumerState<EditProfileSheet> createState() => _EditProfileSheetState();
}

class _EditProfileSheetState extends ConsumerState<EditProfileSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _fullNameCtrl;
  late final TextEditingController _usernameCtrl;
  late final TextEditingController _bioCtrl;
  late final TextEditingController _goalsCtrl;
  late final TextEditingController _institutionCtrl;
  late final TextEditingController _educationLevelCtrl;
  late final TextEditingController _gradeYearCtrl;
  late final TextEditingController _departmentCtrl;
  late final TextEditingController _qualificationCtrl;
  late final TextEditingController _phoneCtrl;

  bool _isSaving = false;
  String? _errorText;

  static const List<(String, String)> _educationSuggestions = [
    ('High School (Grade 9-10)', 'edu_level_hs'),
    ('Preparatory (Grade 11-12)', 'edu_level_prep'),
    ('University / College', 'edu_level_univ'),
    ('Higher Education', 'edu_level_higher'),
    ('TVET / Vocational', 'edu_level_tvet'),
  ];

  @override
  void initState() {
    super.initState();
    _fullNameCtrl = TextEditingController(text: widget.user.fullName);
    _usernameCtrl = TextEditingController(text: widget.user.username ?? '');
    _bioCtrl = TextEditingController(text: widget.user.bio ?? '');
    _goalsCtrl = TextEditingController(text: widget.user.learningGoals ?? '');
    _institutionCtrl = TextEditingController(text: widget.user.institution ?? '');
    _educationLevelCtrl = TextEditingController(text: widget.user.educationLevel ?? '');
    _gradeYearCtrl = TextEditingController(text: widget.user.gradeOrYear ?? '');
    _departmentCtrl = TextEditingController(text: widget.user.department ?? '');
    _qualificationCtrl = TextEditingController(text: widget.user.qualification ?? '');
    _phoneCtrl = TextEditingController(text: widget.user.phone ?? '');
  }

  @override
  void dispose() {
    _fullNameCtrl.dispose();
    _usernameCtrl.dispose();
    _bioCtrl.dispose();
    _goalsCtrl.dispose();
    _institutionCtrl.dispose();
    _educationLevelCtrl.dispose();
    _gradeYearCtrl.dispose();
    _departmentCtrl.dispose();
    _qualificationCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _isSaving = true;
      _errorText = null;
    });
    try {
      await ref.read(profileControllerProvider.notifier).updateProfile(
            fullName: _fullNameCtrl.text,
            username: _usernameCtrl.text,
            bio: _bioCtrl.text,
            phone: _phoneCtrl.text,
            institution: _institutionCtrl.text,
            educationLevel: _educationLevelCtrl.text,
            gradeOrYear: _gradeYearCtrl.text,
            department: _departmentCtrl.text,
            qualification: widget.user.role == 'teacher' ? _qualificationCtrl.text : widget.user.qualification,
            learningGoals: _goalsCtrl.text,
          );
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _errorText = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final isTeacher = widget.user.role == 'teacher';
    return ResponsiveModalSheetContainer(
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SheetHandle(),
            Row(
              children: [
                Icon(Icons.edit_note_rounded, color: p.accent, size: 24),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    context.tr('edit_profile_academic'),
                    style: TextStyle(color: p.textPrimary, fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: Icon(Icons.close, color: p.textMuted),
                ),
              ],
            ),
            if (_errorText != null) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.error.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.error.withValues(alpha: 0.5)),
                ),
                child: Text(
                  _errorText!,
                  style: TextStyle(
                    color: p.isDark ? const Color(0xFFFCA5A5) : const Color(0xFFB91C1C),
                    fontSize: 12.5,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 12),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextFormField(
                      controller: _fullNameCtrl,
                      style: TextStyle(color: p.textPrimary),
                      decoration: profileInputDecoration(
                        context: context,
                        label: context.tr('display_name'),
                        icon: Icons.person_outline_rounded,
                      ),
                      validator: ProfileRepository.validateFullName,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _usernameCtrl,
                      style: TextStyle(color: p.textPrimary),
                      decoration: profileInputDecoration(
                        context: context,
                        label: context.tr('username_word'),
                        hint: context.tr('example_username_hint'),
                        prefixText: '@',
                        icon: Icons.alternate_email_rounded,
                      ),
                      validator: ProfileRepository.validateUsername,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _bioCtrl,
                      maxLines: 3,
                      maxLength: 500,
                      style: TextStyle(color: p.textPrimary),
                      decoration: profileInputDecoration(
                        context: context,
                        label: context.tr('bio_word'),
                        hint: context.tr('bio_hint'),
                        icon: Icons.subject_rounded,
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: _goalsCtrl,
                      maxLines: 2,
                      maxLength: 500,
                      style: TextStyle(color: p.textPrimary),
                      decoration: profileInputDecoration(
                        context: context,
                        label: context.tr('learning_goals'),
                        hint: context.tr('learning_goals_hint'),
                        icon: Icons.flag_outlined,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      context.tr('academic_details_upper'),
                      style: TextStyle(
                        color: p.accent,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.0,
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: _institutionCtrl,
                      style: TextStyle(color: p.textPrimary),
                      decoration: profileInputDecoration(
                        context: context,
                        label: context.tr('institution_school'),
                        hint: context.tr('example_institution_hint'),
                        icon: Icons.account_balance_outlined,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: _educationSuggestions.map((item) {
                        final level = item.$1;
                        final labelKey = item.$2;
                        final selected = _educationLevelCtrl.text == level;
                        return ChoiceChip(
                          label: Text(context.tr(labelKey), style: const TextStyle(fontSize: 11)),
                          selected: selected,
                          selectedColor: p.electricBlue,
                          backgroundColor: p.cardElevated,
                          side: BorderSide(color: selected ? p.electricBlue : p.border),
                          labelStyle: TextStyle(
                            color: selected ? Colors.white : p.textSecondary,
                          ),
                          onSelected: (_) => setState(() => _educationLevelCtrl.text = level),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _educationLevelCtrl,
                      style: TextStyle(color: p.textPrimary),
                      decoration: profileInputDecoration(
                        context: context,
                        label: context.tr('education_level'),
                        icon: Icons.school_outlined,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _departmentCtrl,
                            style: TextStyle(color: p.textPrimary),
                            decoration: profileInputDecoration(
                              context: context,
                              label: isTeacher
                                  ? context.tr('department')
                                  : context.tr('dept_stream_label'),
                              icon: Icons.category_outlined,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextFormField(
                            controller: isTeacher ? _qualificationCtrl : _gradeYearCtrl,
                            style: TextStyle(color: p.textPrimary),
                            decoration: profileInputDecoration(
                              context: context,
                              label: isTeacher
                                  ? context.tr('qualification_word')
                                  : context.tr('year_grade_word'),
                              icon: isTeacher ? Icons.workspace_premium_outlined : Icons.layers_outlined,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _phoneCtrl,
                      keyboardType: TextInputType.phone,
                      style: TextStyle(color: p.textPrimary),
                      decoration: profileInputDecoration(
                        context: context,
                        label: context.tr('phone_optional'),
                        icon: Icons.phone_outlined,
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: _isSaving ? null : _save,
                style: ElevatedButton.styleFrom(
                  backgroundColor: p.electricBlue,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                child: _isSaving
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : Text(
                        context.tr('save_changes'),
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Account & Security sheet: password update, active session info/revocation & sign out.
class AccountSecuritySheet extends ConsumerStatefulWidget {
  final UserAuthModel user;
  final VoidCallback onSignedOut;

  const AccountSecuritySheet({
    super.key,
    required this.user,
    required this.onSignedOut,
  });

  @override
  ConsumerState<AccountSecuritySheet> createState() => _AccountSecuritySheetState();
}

class _AccountSecuritySheetState extends ConsumerState<AccountSecuritySheet> {
  final _formKey = GlobalKey<FormState>();
  final _currentPwdCtrl = TextEditingController();
  final _newPwdCtrl = TextEditingController();
  final _confirmPwdCtrl = TextEditingController();

  bool _showPasswordForm = false;
  bool _obscureCurrent = true;
  bool _obscureNew = true;
  bool _isBusy = false;
  SessionStatusModel? _sessionStatus;
  String? _statusMessage;
  bool _isError = false;

  @override
  void initState() {
    super.initState();
    _loadSession();
  }

  Future<void> _loadSession() async {
    final s = await ref.read(profileControllerProvider.notifier).fetchSessionStatus();
    if (mounted) {
      setState(() => _sessionStatus = s);
    }
  }

  @override
  void dispose() {
    _currentPwdCtrl.dispose();
    _newPwdCtrl.dispose();
    _confirmPwdCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitPasswordChange() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _isBusy = true;
      _statusMessage = null;
      _isError = false;
    });
    try {
      await ref.read(profileControllerProvider.notifier).changePassword(
            currentPassword: _currentPwdCtrl.text,
            newPassword: _newPwdCtrl.text,
          );
      if (!mounted) return;
      _currentPwdCtrl.clear();
      _newPwdCtrl.clear();
      _confirmPwdCtrl.clear();
      await _loadSession();
      if (!mounted) return;
      setState(() {
        _isBusy = false;
        _showPasswordForm = false;
        _isError = false;
        _statusMessage = context.tr('password_changed_sessions');
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isBusy = false;
        _isError = true;
        _statusMessage = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _revokeOtherSessions() async {
    setState(() {
      _isBusy = true;
      _statusMessage = null;
      _isError = false;
    });
    try {
      await ref.read(profileControllerProvider.notifier).revokeOtherSessions();
      await _loadSession();
      if (!mounted) return;
      setState(() {
        _isBusy = false;
        _isError = false;
        _statusMessage = context.tr('other_devices_logged_out');
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isBusy = false;
        _isError = true;
        _statusMessage = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final roleLabel = switch (widget.user.role) {
      'teacher' => context.tr('teacher_instructor_full'),
      'admin' => context.tr('administrator_full'),
      _ => context.tr('student'),
    };
    return ResponsiveModalSheetContainer(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SheetHandle(),
          Flexible(
            child: SingleChildScrollView(
              primary: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.verified_user_rounded, color: p.accent),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          context.tr('account_security'),
                          style: TextStyle(color: p.textPrimary, fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
            const SizedBox(height: 14),
            if (_statusMessage != null) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: (_isError ? AppColors.error : AppColors.success).withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: (_isError ? AppColors.error : AppColors.success).withValues(alpha: 0.5),
                  ),
                ),
                child: Text(
                  _statusMessage!,
                  style: TextStyle(
                    color: _isError
                        ? (p.isDark ? const Color(0xFFFCA5A5) : const Color(0xFFB91C1C))
                        : (p.isDark ? const Color(0xFF6EE7B7) : const Color(0xFF047857)),
                    fontSize: 12.5,
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: p.inputFill,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: p.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.devices_rounded, color: p.electricBlue, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          widget.user.email,
                          style: TextStyle(color: p.textPrimary, fontWeight: FontWeight.w600, fontSize: 13.5),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: AppColors.success.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          _sessionStatus != null
                              ? context.tr('status_active_ver', {'ver': '${_sessionStatus!.tokenVersion}'})
                              : context.tr('status_active'),
                          style: TextStyle(
                            color: p.isDark ? const Color(0xFF6EE7B7) : const Color(0xFF047857),
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    context.tr('role_line', {'role': roleLabel}),
                    style: TextStyle(color: p.textMuted, fontSize: 12),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _isBusy ? null : _revokeOtherSessions,
                      icon: const Icon(Icons.logout_rounded, size: 17),
                      label: Text(context.tr('sign_out_other_sessions')),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: p.accent,
                        side: BorderSide(color: p.border),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Material(
              color: p.inputFill,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: p.border),
              ),
              clipBehavior: Clip.antiAlias,
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                leading: Icon(Icons.lock_reset_rounded, color: p.purple),
                title: Text(
                  context.tr('change_password'),
                  style: TextStyle(color: p.textPrimary, fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  context.tr('change_password_sub'),
                  style: TextStyle(color: p.textMuted, fontSize: 11.5),
                ),
                trailing: Icon(
                  _showPasswordForm ? Icons.expand_less : Icons.expand_more,
                  color: p.textMuted,
                ),
                onTap: () => setState(() => _showPasswordForm = !_showPasswordForm),
              ),
            ),
            if (_showPasswordForm) ...[
              const SizedBox(height: 12),
              Form(
                key: _formKey,
                child: Column(
                  children: [
                    TextFormField(
                      controller: _currentPwdCtrl,
                      obscureText: _obscureCurrent,
                      style: TextStyle(color: p.textPrimary),
                      decoration: profileInputDecoration(
                        context: context,
                        label: context.tr('current_password'),
                        icon: Icons.lock_outline_rounded,
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscureCurrent ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                            color: p.textMuted,
                          ),
                          onPressed: () => setState(() => _obscureCurrent = !_obscureCurrent),
                        ),
                      ),
                      validator: (v) =>
                          (v == null || v.isEmpty) ? context.tr('enter_current_password') : null,
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: _newPwdCtrl,
                      obscureText: _obscureNew,
                      style: TextStyle(color: p.textPrimary),
                      decoration: profileInputDecoration(
                        context: context,
                        label: context.tr('new_password_min8'),
                        icon: Icons.vpn_key_outlined,
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscureNew ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                            color: p.textMuted,
                          ),
                          onPressed: () => setState(() => _obscureNew = !_obscureNew),
                        ),
                      ),
                      validator: (v) => (v == null || v.length < 8)
                          ? context.tr('new_password_min8_err')
                          : null,
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: _confirmPwdCtrl,
                      obscureText: _obscureNew,
                      style: TextStyle(color: p.textPrimary),
                      decoration: profileInputDecoration(
                        context: context,
                        label: context.tr('confirm_new_password'),
                        icon: Icons.check_circle_outline_rounded,
                      ),
                      validator: (v) => v != _newPwdCtrl.text ? context.tr('passwords_no_match') : null,
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      height: 46,
                      child: ElevatedButton(
                        onPressed: _isBusy ? null : _submitPasswordChange,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: p.purple,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        child: _isBusy
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                              )
                            : Text(
                                context.tr('update_password'),
                                style: const TextStyle(fontWeight: FontWeight.bold),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _isBusy
                    ? null
                    : () {
                        Navigator.pop(context);
                        widget.onSignedOut();
                      },
                icon: Icon(
                  Icons.logout_rounded,
                  color: p.isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626),
                ),
                label: Text(
                  context.tr('sign_out_this_device'),
                  style: TextStyle(
                    color: p.isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626),
                    fontWeight: FontWeight.bold,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 48),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  backgroundColor: p.isDark ? null : p.dangerBg,
                  side: BorderSide(color: p.dangerBorder),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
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

/// Language picker sheet strictly displaying native language names (no country flags)
/// inside a constrained, SafeArea-aware scrollable ListView that adapts to small phones,
/// system bars, display cutouts, landscape orientation, and large text scale settings.
class LanguageSelectorSheet extends ConsumerStatefulWidget {
  const LanguageSelectorSheet({super.key});

  static const List<Map<String, String>> supportedLanguages = [
    {'code': 'en', 'name': 'English', 'subKey': 'lang_sub_en'},
    {'code': 'am', 'name': 'አማርኛ', 'subKey': 'lang_sub_am'},
    {'code': 'om', 'name': 'Afaan Oromo', 'subKey': 'lang_sub_om'},
    {'code': 'ti', 'name': 'ትግርኛ', 'subKey': 'lang_sub_ti'},
  ];

  @override
  ConsumerState<LanguageSelectorSheet> createState() => _LanguageSelectorSheetState();
}

class _LanguageSelectorSheetState extends ConsumerState<LanguageSelectorSheet> {
  bool _isSelecting = false;

  Future<void> _selectLanguage(String code) async {
    if (_isSelecting) return;
    setState(() => _isSelecting = true);
    final navigator = Navigator.of(context);
    try {
      await ref.read(profileControllerProvider.notifier).setLanguagePreference(code);
      if (!mounted) return;
      if (navigator.canPop()) {
        navigator.pop();
      }
    } finally {
      if (mounted) {
        setState(() => _isSelecting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final activeCode = AppLocalizations.normalizeCode(ref.watch(languageProvider).languageCode);
    const languages = LanguageSelectorSheet.supportedLanguages;

    return ResponsiveModalSheetContainer(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SheetHandle(),
          Flexible(
            child: ListView.builder(
              key: const Key('language_selector_list'),
              shrinkWrap: true,
              primary: false,
              itemCount: languages.length + 1,
              itemBuilder: (ctx, index) {
                if (index == 0) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Icon(Icons.translate_rounded, color: p.accent),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                context.tr('app_language'),
                                style: TextStyle(
                                  color: p.textPrimary,
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          context.tr('choose_language_hint'),
                          style: TextStyle(color: p.textMuted, fontSize: 12.5, height: 1.35),
                        ),
                      ],
                    ),
                  );
                }

                final lang = languages[index - 1];
                final code = lang['code']!;
                final selected = activeCode == code;
                final isLast = index == languages.length;

                return Padding(
                  padding: EdgeInsets.only(bottom: isLast ? 0 : 10),
                  child: Semantics(
                    selected: selected,
                    button: true,
                    child: Material(
                      color: selected
                          ? (p.isDark ? const Color(0xFF132650) : const Color(0xFFE0F2FE))
                          : p.inputFill,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(
                          color: selected ? p.accent : p.border,
                          width: selected ? 1.4 : 1,
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: ListTile(
                        key: Key('language_option_$code'),
                        minVerticalPadding: 10,
                        enabled: !_isSelecting,
                        onTap: _isSelecting ? null : () => _selectLanguage(code),
                        leading: CircleAvatar(
                          radius: 18,
                          backgroundColor: selected
                              ? p.accent.withValues(alpha: 0.18)
                              : (p.isDark ? Colors.white.withValues(alpha: 0.06) : p.cardElevated),
                          child: Text(
                            code.toUpperCase(),
                            style: TextStyle(
                              color: selected ? p.accent : p.textSecondary,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        title: Text(
                          lang['name']!,
                          style: TextStyle(
                            color: p.textPrimary,
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                        subtitle: Text(
                          context.tr(lang['subKey']!),
                          style: TextStyle(
                            color: p.textMuted,
                            fontSize: 12,
                            height: 1.3,
                          ),
                        ),
                        trailing: Icon(
                          selected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                          color: selected ? p.accent : p.textMuted,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Appearance quick-switcher sheet with Light, Dark, System + link to Theme Studio.
class AppearanceQuickSheet extends ConsumerWidget {
  const AppearanceQuickSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = AppPalette.of(context);
    final settings = ref.watch(appearanceSettingsProvider);

    return ResponsiveModalSheetContainer(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SheetHandle(),
          Flexible(
            child: SingleChildScrollView(
              primary: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.palette_rounded, color: p.purple),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          context.tr('appearance_theme'),
                          style: TextStyle(color: p.textPrimary, fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      _modeChip(
                        context: context,
                        ref: ref,
                        label: context.tr('theme_light'),
                        icon: Icons.wb_sunny_rounded,
                        mode: ThemeMode.light,
                        selected: settings.themeMode == ThemeMode.light,
                      ),
                      const SizedBox(width: 10),
                      _modeChip(
                        context: context,
                        ref: ref,
                        label: context.tr('theme_dark'),
                        icon: Icons.nightlight_round,
                        mode: ThemeMode.dark,
                        selected: settings.themeMode == ThemeMode.dark,
                      ),
                      const SizedBox(width: 10),
                      _modeChip(
                        context: context,
                        ref: ref,
                        label: context.tr('theme_system'),
                        icon: Icons.brightness_auto_rounded,
                        mode: ThemeMode.system,
                        selected: settings.themeMode == ThemeMode.system,
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const AppearanceSettingsScreen()),
                        );
                      },
                      icon: Icon(Icons.tune_rounded, color: p.accent),
                      label: Text(
                        context.tr('open_advanced_theme_studio'),
                        textAlign: TextAlign.center,
                        style: TextStyle(color: p.textPrimary, fontWeight: FontWeight.w600),
                      ),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(double.infinity, 48),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        side: BorderSide(color: p.border),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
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

  Widget _modeChip({
    required BuildContext context,
    required WidgetRef ref,
    required String label,
    required IconData icon,
    required ThemeMode mode,
    required bool selected,
  }) {
    final p = AppPalette.of(context);
    return Expanded(
      child: InkWell(
        onTap: () => ref.read(profileControllerProvider.notifier).setThemePreference(mode),
        borderRadius: BorderRadius.circular(14),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
          decoration: BoxDecoration(
            color: selected
                ? (p.isDark ? const Color(0xFF172C5C) : const Color(0xFFE0F2FE))
                : p.inputFill,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? p.accent : p.border,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Column(
            children: [
              Icon(
                icon,
                color: selected ? p.accent : p.textMuted,
                size: 22,
              ),
              const SizedBox(height: 6),
              Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: selected ? p.textPrimary : p.textMuted,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Notifications preferences sheet with persistent study, quiz, and update toggles.
class NotificationsSettingsSheet extends ConsumerWidget {
  const NotificationsSettingsSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = AppPalette.of(context);
    final prefsState = ref.watch(userPreferencesProvider);
    final notifier = ref.read(userPreferencesProvider.notifier);

    return ResponsiveModalSheetContainer(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SheetHandle(),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              primary: false,
              children: [
                Row(
                  children: [
                    Icon(Icons.notifications_active_rounded, color: p.accent),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        context.tr('notification_preferences'),
                        style: TextStyle(color: p.textPrimary, fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _buildSwitchTile(
                  context: context,
                  title: context.tr('study_reminders'),
                  subtitle: context.tr('study_reminders_sub'),
                  icon: Icons.schedule_rounded,
                  value: prefsState.studyReminders,
                  onChanged: notifier.setStudyReminders,
                ),
                const SizedBox(height: 8),
                _buildSwitchTile(
                  context: context,
                  title: context.tr('quiz_reminders'),
                  subtitle: context.tr('quiz_reminders_sub'),
                  icon: Icons.quiz_outlined,
                  value: prefsState.quizReminders,
                  onChanged: notifier.setQuizReminders,
                ),
                const SizedBox(height: 8),
                _buildSwitchTile(
                  context: context,
                  title: context.tr('learning_updates'),
                  subtitle: context.tr('learning_updates_sub'),
                  icon: Icons.auto_awesome_outlined,
                  value: prefsState.learningUpdates,
                  onChanged: notifier.setLearningUpdates,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSwitchTile({
    required BuildContext context,
    required String title,
    required String subtitle,
    required IconData icon,
    required bool value,
    required Future<void> Function(bool) onChanged,
  }) {
    final p = AppPalette.of(context);
    return Material(
      color: p.inputFill,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: p.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: SwitchListTile(
        value: value,
        onChanged: onChanged,
        activeThumbColor: p.accent,
        secondary: Icon(icon, color: p.accent),
        title: Text(title, style: TextStyle(color: p.textPrimary, fontWeight: FontWeight.w600, fontSize: 14)),
        subtitle: Text(subtitle, style: TextStyle(color: p.textMuted, fontSize: 11.5)),
      ),
    );
  }
}

/// Privacy & Data sheet: profile visibility and confirmed account deletion workflow.
class PrivacyDataSheet extends ConsumerWidget {
  final VoidCallback onDeleteAccountRequested;

  const PrivacyDataSheet({super.key, required this.onDeleteAccountRequested});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = AppPalette.of(context);
    final prefsState = ref.watch(userPreferencesProvider);
    final notifier = ref.read(userPreferencesProvider.notifier);

    final options = [
      {
        'id': 'public',
        'title': context.tr('public_word'),
        'desc': context.tr('visibility_public_desc'),
      },
      {
        'id': 'students_only',
        'title': context.tr('visibility_students_teachers'),
        'desc': context.tr('visibility_students_desc'),
      },
      {
        'id': 'private',
        'title': context.tr('private_word'),
        'desc': context.tr('visibility_private_desc'),
      },
    ];

    return ResponsiveModalSheetContainer(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SheetHandle(),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              primary: false,
              children: [
                Row(
                  children: [
                    Icon(Icons.shield_outlined, color: p.accent),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        context.tr('privacy_data'),
                        style: TextStyle(color: p.textPrimary, fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  context.tr('profile_visibility_upper'),
                  style: TextStyle(
                    color: p.accent,
                    fontSize: 11.5,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.9,
                  ),
                ),
                const SizedBox(height: 8),
                ...options.map((opt) {
                  final selected = prefsState.profileVisibility == opt['id'];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Material(
                      color: selected
                          ? (p.isDark ? const Color(0xFF132650) : const Color(0xFFE0F2FE))
                          : p.inputFill,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(
                          color: selected ? p.accent : p.border,
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: ListTile(
                        onTap: () => notifier.setProfileVisibility(opt['id']!),
                        title: Text(
                          opt['title']!,
                          style: TextStyle(color: p.textPrimary, fontWeight: FontWeight.w600, fontSize: 14),
                        ),
                        subtitle: Text(
                          opt['desc']!,
                          style: TextStyle(color: p.textMuted, fontSize: 11.5),
                        ),
                        trailing: Icon(
                          selected ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                          color: selected ? p.accent : p.textMuted,
                        ),
                      ),
                    ),
                  );
                }),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: p.dangerBg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: p.dangerBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.tr('danger_zone'),
                        style: TextStyle(
                          color: p.isDark ? const Color(0xFFFCA5A5) : const Color(0xFFB91C1C),
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        context.tr('delete_account_warn'),
                        style: TextStyle(
                          color: p.isDark ? const Color(0xFFFECACA) : const Color(0xFF991B1B),
                          fontSize: 11.5,
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: () {
                            Navigator.pop(context);
                            onDeleteAccountRequested();
                          },
                          icon: const Icon(Icons.delete_forever_rounded, size: 18),
                          label: Text(context.tr('delete_account')),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.error,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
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
}

Future<void> showDeleteAccountDialog(
  BuildContext context,
  WidgetRef ref, {
  VoidCallback? onAccountDeleted,
}) async {
  final p = AppPalette.of(context);
  final passwordCtrl = TextEditingController();
  final confirmCtrl = TextEditingController();
  final formKey = GlobalKey<FormState>();
  bool isDeleting = false;
  String? errorMsg;

  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (dialogCtx) => StatefulBuilder(
      builder: (dialogCtx, setDialogState) => AlertDialog(
        backgroundColor: p.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: p.dangerBorder),
        ),
        title: Row(
          children: [
            const Icon(Icons.warning_amber_rounded, color: AppColors.error),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                dialogCtx.tr('confirm_account_deletion'),
                style: TextStyle(color: p.textPrimary, fontSize: 17, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  dialogCtx.tr('confirm_delete_body'),
                  style: TextStyle(color: p.textMuted, fontSize: 12.5, height: 1.4),
                ),
                if (errorMsg != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    errorMsg!,
                    style: TextStyle(
                      color: p.isDark ? const Color(0xFFFCA5A5) : const Color(0xFFB91C1C),
                      fontSize: 12,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                TextFormField(
                  controller: confirmCtrl,
                  style: TextStyle(color: p.textPrimary),
                  decoration: profileInputDecoration(
                    context: context,
                    label: dialogCtx.tr('type_delete_confirm'),
                    icon: Icons.edit_outlined,
                  ),
                  validator: (v) =>
                      (v?.trim().toUpperCase() != 'DELETE') ? dialogCtx.tr('type_delete_err') : null,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: passwordCtrl,
                  obscureText: true,
                  style: TextStyle(color: p.textPrimary),
                  decoration: profileInputDecoration(
                    context: context,
                    label: dialogCtx.tr('current_password'),
                    icon: Icons.lock_outline_rounded,
                  ),
                  validator: (v) =>
                      (v == null || v.isEmpty) ? dialogCtx.tr('enter_password_err') : null,
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: isDeleting ? null : () => Navigator.pop(dialogCtx),
            child: Text(dialogCtx.tr('cancel'), style: TextStyle(color: p.textMuted)),
          ),
          ElevatedButton(
            onPressed: isDeleting
                ? null
                : () async {
                    if (!formKey.currentState!.validate()) return;
                    setDialogState(() {
                      isDeleting = true;
                      errorMsg = null;
                    });
                    try {
                      await ref.read(profileControllerProvider.notifier).deleteAccount(
                            password: passwordCtrl.text,
                            confirmation: confirmCtrl.text,
                          );
                      if (dialogCtx.mounted) Navigator.pop(dialogCtx);
                      if (onAccountDeleted != null) {
                        onAccountDeleted();
                      } else if (context.mounted) {
                        Navigator.of(context).pushAndRemoveUntil(
                          MaterialPageRoute(builder: (_) => const WelcomeScreen()),
                          (route) => false,
                        );
                      }
                    } catch (e) {
                      setDialogState(() {
                        isDeleting = false;
                        errorMsg = e.toString().replaceFirst('Exception: ', '');
                      });
                    }
                  },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
            ),
            child: isDeleting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : Text(dialogCtx.tr('delete_forever')),
          ),
        ],
      ),
    ),
  );
}

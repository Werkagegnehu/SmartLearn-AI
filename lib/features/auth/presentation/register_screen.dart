import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:smartlearn_ai/features/teacher/data/teacher_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/core/constants/app_colors.dart';
import 'package:smartlearn_ai/core/localization/app_localizations.dart';
import 'package:smartlearn_ai/core/widgets/app_logo.dart';
import 'package:smartlearn_ai/core/widgets/animated_pressable.dart';
import 'package:smartlearn_ai/core/storage/credential_manager.dart';
import 'package:smartlearn_ai/features/auth/data/auth_repository.dart';
import 'package:smartlearn_ai/features/auth/presentation/auth_modals.dart';
import 'package:smartlearn_ai/features/auth/presentation/auth_provider.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();

  // Controllers
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _institutionController = TextEditingController();
  final _teacherUsernameController = TextEditingController();
  final _teacherPhoneController = TextEditingController();
  final _teacherTitleController = TextEditingController();
  final _teacherBioController = TextEditingController();
  final _teacherExperienceController = TextEditingController(text: '2');
  final _otherSubjectController = TextEditingController();
  PlatformFile? _selectedCvFile;
  final List<PlatformFile> _selectedQualFiles = [];

  static const List<({String value, String label})> _teacherDepartmentOptions = [
    // Core Secondary & Preparatory Sciences
    (value: 'Mathematics', label: 'Mathematics'),
    (value: 'Physics', label: 'Physics'),
    (value: 'Chemistry', label: 'Chemistry'),
    (value: 'Biology', label: 'Biology'),
    (value: 'General Science', label: 'General Science'),
    // Languages
    (value: 'English', label: 'English Language & Literature'),
    (value: 'Amharic', label: 'Amharic Language & Literature'),
    (value: 'Afaan Oromoo', label: 'Afaan Oromoo Language & Literature'),
    (value: 'Tigrigna', label: 'Tigrigna Language & Literature'),
    // Technology & Computing
    (value: 'Information Technology / ICT', label: 'Information Technology / ICT'),
    (value: 'Computer Science & AI', label: 'Computer Science & AI'),
    (value: 'Software Engineering', label: 'Software Engineering'),
    (value: 'Data Science & Analytics', label: 'Data Science & Analytics'),
    // Social Sciences & Humanities
    (value: 'Geography & Environmental Studies', label: 'Geography & Environmental Studies'),
    (value: 'History & Civics', label: 'History & Heritage'),
    (value: 'Citizenship / Civics & Ethical Studies', label: 'Citizenship / Civics & Ethical Studies'),
    (value: 'Economics & Social Studies', label: 'Economics & Development Studies'),
    (value: 'Sociology & Social Work', label: 'Sociology & Social Work'),
    (value: 'Psychology & Special Needs', label: 'Psychology & Special Needs Education'),
    // Business, Law & Education
    (value: 'Accounting & Finance', label: 'Accounting & Finance'),
    (value: 'Business Administration & Management', label: 'Business Administration & Management'),
    (value: 'Law & Legal Studies', label: 'Law & Legal Studies'),
    (value: 'Educational Planning & Management', label: 'Educational Planning & Management (EdPM)'),
    // Engineering & Applied Sciences
    (value: 'Civil Engineering', label: 'Civil & Environmental Engineering'),
    (value: 'Electrical & Computer Engineering', label: 'Electrical & Computer Engineering'),
    (value: 'Mechanical Engineering', label: 'Mechanical & Industrial Engineering'),
    (value: 'Architecture & Urban Planning', label: 'Architecture & Urban Planning'),
    (value: 'Technical Drawing', label: 'Technical Drawing'),
    // Health & Agriculture
    (value: 'Medicine & Health Sciences', label: 'Medicine & Health Sciences'),
    (value: 'Nursing & Public Health', label: 'Nursing & Public Health'),
    (value: 'Pharmacy', label: 'Pharmacy'),
    (value: 'Agriculture & Food Science', label: 'Agriculture & Food Science'),
    // Custom Fallback
    (value: 'Other', label: 'Other (Specify below)'),
  ];

  // Role: ONLY "student" or "teacher"
  String _selectedRole = 'student';

  // Student specific selections
  String _studentLevel = 'Grade 11';
  String _studentStream = 'Natural Science';
  String _academicYear = '2025/2026';

  // Teacher specific selections
  String _teacherSubject = 'Mathematics';
  String _teacherQualification = 'MSc / MEd / MA';

  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _agreedToTerms = true;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _institutionController.dispose();
    _teacherUsernameController.dispose();
    _teacherPhoneController.dispose();
    _teacherTitleController.dispose();
    _teacherBioController.dispose();
    _teacherExperienceController.dispose();
    _otherSubjectController.dispose();
    super.dispose();
  }

  // Password Strength Calculation: 0.0 to 1.0
  double _calculatePasswordStrength(String password) {
    if (password.isEmpty) return 0.0;
    double score = 0.0;
    if (password.length >= 8) score += 0.35;
    if (RegExp(r'[A-Z]').hasMatch(password)) score += 0.25;
    if (RegExp(r'[0-9]').hasMatch(password)) score += 0.25;
    if (RegExp(r'[!@#\$%^&*(),.?":{}|<>]').hasMatch(password)) score += 0.15;
    return score.clamp(0.0, 1.0);
  }

  Color _getStrengthColor(double strength) {
    if (strength < 0.35) return Colors.red;
    if (strength < 0.7) return Colors.amber;
    return Colors.green;
  }

  String _getStrengthLabel(BuildContext context, double strength) {
    if (strength <= 0.0) return '';
    if (strength < 0.35) return context.tr('weak_password');
    if (strength < 0.7) return context.tr('good_password');
    return context.tr('strong_password');
  }

  Future<void> _submitRegistration() async {
    if (_isSubmitting) return;
    if (!_agreedToTerms) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.tr('accept_terms_snack')),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    if (_formKey.currentState!.validate()) {
      FocusScope.of(context).unfocus();
      final email = _emailController.text.trim().toLowerCase();
      final password = _passwordController.text;
      final confirmPwd = _confirmPasswordController.text;
      final fullName = _nameController.text.trim();
      final institution = _institutionController.text.trim();

      setState(() => _isSubmitting = true);
      try {
        await ref.read(authRepositoryProvider).storage.saveRememberMe(true);
        await CredentialManager.saveCredentials(
          email: email,
          rememberMe: true,
        );

        final isStudent = _selectedRole == 'student';
        final effectiveTeacherSubject =
            _teacherSubject == 'Other' && _otherSubjectController.text.trim().isNotEmpty
                ? _otherSubjectController.text.trim()
                : _teacherSubject;
        final outcome = await ref.read(authFlowRepositoryProvider).registerWithVerification(
              email: email,
              password: password,
              passwordConfirm: confirmPwd,
              fullName: fullName,
              role: _selectedRole,
              username: isStudent ? null : _teacherUsernameController.text.trim(),
              phone: isStudent ? null : _teacherPhoneController.text.trim(),
              bio: isStudent ? null : _teacherBioController.text.trim(),
              institution: institution.isNotEmpty
                  ? institution
                  : (isStudent ? 'Ethiopian Academic Institution' : 'Ministry of Education'),
              educationLevel: isStudent ? _studentLevel : 'Higher Education',
              gradeOrYear: isStudent ? _academicYear : 'Faculty',
              department: isStudent ? _studentStream : effectiveTeacherSubject,
              qualification: isStudent ? null : _teacherQualification,
              professionalTitle: isStudent ? null : _teacherTitleController.text.trim(),
              teachingSubjects: isStudent ? null : [effectiveTeacherSubject],
              experienceYears: isStudent
                  ? null
                  : (int.tryParse(_teacherExperienceController.text.trim()) ?? 0),
            );

        if (!mounted) return;
        setState(() => _isSubmitting = false);

        Future<void> uploadQueuedTeacherDocs() async {
          if (isStudent) return;
          final repo = ref.read(teacherRepositoryProvider);
          try {
            if (_selectedCvFile != null && _selectedCvFile!.path != null) {
              await repo.uploadDocument(
                filePath: _selectedCvFile!.path!,
                filename: _selectedCvFile!.name,
                docType: 'cv',
              );
            }
            for (final qDoc in _selectedQualFiles) {
              if (qDoc.path != null) {
                await repo.uploadDocument(
                  filePath: qDoc.path!,
                  filename: qDoc.name,
                  docType: 'qualification',
                );
              }
            }
          } catch (_) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Account registered! You can upload or retry verification documents inside your Teacher Dashboard.'),
                  backgroundColor: Colors.orange,
                ),
              );
            }
          }
        }

        if (outcome.verificationRequired) {
          final verifiedUser = await showVerifyEmailSheet(
            context,
            ref,
            email: outcome.email,
            initialMessage: outcome.message,
          );
          if (verifiedUser != null && mounted) {
            await ref.read(authStateProvider.notifier).updateUser(verifiedUser);
            await uploadQueuedTeacherDocs();
            if (!mounted) return;
            _navigateToRoleDashboard(verifiedUser.role);
          }
          return;
        }

        if (outcome.user != null) {
          await ref.read(authStateProvider.notifier).updateUser(outcome.user!);
          await uploadQueuedTeacherDocs();
          if (!mounted) return;
          _navigateToRoleDashboard(outcome.user!.role);
        }
      } catch (e) {
        if (!mounted) return;
        setState(() => _isSubmitting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceFirst('Exception: ', '')),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  bool _hasNavigated = false;

  void _navigateToRoleDashboard(String role) {
    if (!mounted || _hasNavigated) return;
    _hasNavigated = true;
    navigateToRoleDashboard(context, role);
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authStateProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isLoading = _isSubmitting || authState.status == AuthStatus.loading;
    final passwordStrength = _calculatePasswordStrength(_passwordController.text);

    ref.listen<AuthState>(authStateProvider, (prev, next) {
      if (ModalRoute.of(context)?.isCurrent != true) return;
      if (next.status == AuthStatus.authenticated && next.user != null && !_isSubmitting) {
        _navigateToRoleDashboard(next.user!.role);
      }
    });

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_ios_new,
            size: 20,
            color: isDark ? Colors.white : Colors.black87,
          ),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 8.0),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Header
                  Row(
                    children: [
                      const AppLogo(size: 44, borderRadius: 12, showGlow: false),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.tr('create_account'),
                              style: TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w900,
                                color: isDark ? Colors.white : const Color(0xFF0F172A),
                              ),
                            ),
                            Text(
                              context.tr('register_subtitle'),
                              style: TextStyle(
                                color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // ROLE SELECTOR: Strictly STUDENT or TEACHER
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setState(() => _selectedRole = 'student'),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              decoration: BoxDecoration(
                                color: _selectedRole == 'student'
                                    ? AppColors.primary
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(12),
                                boxShadow: _selectedRole == 'student'
                                    ? [
                                        BoxShadow(
                                          color: AppColors.primary.withValues(alpha: 0.3),
                                          blurRadius: 8,
                                          offset: const Offset(0, 2),
                                        ),
                                      ]
                                    : null,
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.school,
                                    size: 18,
                                    color: _selectedRole == 'student'
                                        ? Colors.white
                                        : (isDark ? Colors.grey.shade400 : Colors.grey.shade700),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    context.tr('student'),
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                      color: _selectedRole == 'student'
                                          ? Colors.white
                                          : (isDark ? Colors.grey.shade400 : Colors.grey.shade700),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setState(() => _selectedRole = 'teacher'),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              decoration: BoxDecoration(
                                color: _selectedRole == 'teacher'
                                    ? AppColors.primary
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(12),
                                boxShadow: _selectedRole == 'teacher'
                                    ? [
                                        BoxShadow(
                                          color: AppColors.primary.withValues(alpha: 0.3),
                                          blurRadius: 8,
                                          offset: const Offset(0, 2),
                                        ),
                                      ]
                                    : null,
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.co_present,
                                    size: 18,
                                    color: _selectedRole == 'teacher'
                                        ? Colors.white
                                        : (isDark ? Colors.grey.shade400 : Colors.grey.shade700),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    context.tr('teacher'),
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                      color: _selectedRole == 'teacher'
                                          ? Colors.white
                                          : (isDark ? Colors.grey.shade400 : Colors.grey.shade700),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Full Name
                  TextFormField(
                    controller: _nameController,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(
                      labelText: _selectedRole == 'student'
                          ? context.tr('student_full_name')
                          : context.tr('teacher_instructor_name'),
                      prefixIcon: const Icon(Icons.person_outline),
                      filled: true,
                      fillColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    validator: (val) {
                      if (val == null || val.trim().isEmpty) {
                        return context.tr('enter_full_name_error');
                      }
                      if (val.trim().length < 2) return context.tr('name_too_short_error');
                      return null;
                    },
                  ),
                  const SizedBox(height: 14),

                  // Email
                  TextFormField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: InputDecoration(
                      labelText: context.tr('email_address'),
                      prefixIcon: const Icon(Icons.email_outlined),
                      filled: true,
                      fillColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    validator: (val) {
                      final trimmed = (val ?? '').trim().toLowerCase();
                      if (trimmed.isEmpty) return context.tr('enter_an_email_error');
                      if (!RegExp(r'^[a-zA-Z0-9._%+\-]+@[a-zA-Z0-9.\-]+\.[a-zA-Z]{2,}$')
                          .hasMatch(trimmed)) {
                        return context.tr('valid_institutional_email_error');
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 14),

                  // Institution (School or University)
                  TextFormField(
                    controller: _institutionController,
                    decoration: InputDecoration(
                      labelText: _selectedRole == 'student'
                          ? context.tr('school_or_university_name')
                          : context.tr('institution_facility'),
                      hintText: _selectedRole == 'student'
                          ? context.tr('student_institution_hint')
                          : context.tr('teacher_institution_hint'),
                      prefixIcon: const Icon(Icons.account_balance_outlined),
                      filled: true,
                      fillColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // ROLE-SPECIFIC FIELDS
                  if (_selectedRole == 'student') ...[
                    // Student: Academic Level
                    DropdownButtonFormField<String>(
                      initialValue: _studentLevel,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: context.tr('ethiopian_academic_level'),
                        prefixIcon: const Icon(Icons.grade_outlined),
                        filled: true,
                        fillColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      items: [
                        DropdownMenuItem(value: 'Grade 9', child: Text(context.tr('grade_9_option'))),
                        DropdownMenuItem(value: 'Grade 10', child: Text(context.tr('grade_10_option'))),
                        DropdownMenuItem(value: 'Grade 11', child: Text(context.tr('grade_11_option'))),
                        DropdownMenuItem(value: 'Grade 12', child: Text(context.tr('grade_12_option'))),
                        DropdownMenuItem(value: 'University', child: Text(context.tr('university_option'))),
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          setState(() {
                            _studentLevel = val;
                            if (val == 'Grade 9' || val == 'Grade 10') {
                              _studentStream = 'General Curriculum';
                            } else if (val == 'Grade 11' || val == 'Grade 12') {
                              _studentStream = 'Natural Science';
                            } else {
                              _studentStream = 'Computer Science & Engineering';
                            }
                          });
                        }
                      },
                    ),
                    const SizedBox(height: 14),

                    // Student: Stream / Department
                    DropdownButtonFormField<String>(
                      initialValue: _studentStream,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: _studentLevel == 'University'
                            ? context.tr('university_program_dept')
                            : context.tr('academic_stream'),
                        prefixIcon: const Icon(Icons.category_outlined),
                        filled: true,
                        fillColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      items: (_studentLevel == 'Grade 9' || _studentLevel == 'Grade 10')
                          ? [
                              DropdownMenuItem(
                                value: 'General Curriculum',
                                child: Text(context.tr('general_curriculum_moe')),
                              ),
                            ]
                          : (_studentLevel == 'Grade 11' || _studentLevel == 'Grade 12')
                              ? [
                                  DropdownMenuItem(
                                    value: 'Natural Science',
                                    child: Text(context.tr('natural_science_stream')),
                                  ),
                                  DropdownMenuItem(
                                    value: 'Social Science',
                                    child: Text(context.tr('social_science_stream')),
                                  ),
                                ]
                              : [
                                  DropdownMenuItem(
                                    value: 'Computer Science & Engineering',
                                    child: Text('${context.trLabel('Computer Science')} & IT'),
                                  ),
                                  const DropdownMenuItem(
                                    value: 'Software Engineering',
                                    child: Text('Software Engineering'),
                                  ),
                                  const DropdownMenuItem(
                                    value: 'Electrical Engineering',
                                    child: Text('Electrical & Computer Eng.'),
                                  ),
                                  const DropdownMenuItem(
                                    value: 'Medicine & Health Sciences',
                                    child: Text('Medicine & Health Sciences'),
                                  ),
                                  const DropdownMenuItem(
                                    value: 'Business & Economics',
                                    child: Text('Business & Economics'),
                                  ),
                                  const DropdownMenuItem(value: 'Law', child: Text('School of Law')),
                                  DropdownMenuItem(
                                    value: 'Natural Sciences',
                                    child: Text(context.trLabel('Natural Science')),
                                  ),
                                ],
                      onChanged: (val) {
                        if (val != null) setState(() => _studentStream = val);
                      },
                    ),
                    const SizedBox(height: 14),

                    // Student: Academic Year
                    DropdownButtonFormField<String>(
                      initialValue: _academicYear,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: context.tr('academic_year_cohort'),
                        prefixIcon: const Icon(Icons.calendar_today_outlined),
                        filled: true,
                        fillColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      items: [
                        DropdownMenuItem(value: '2025/2026', child: Text(context.tr('year_2025_2026'))),
                        DropdownMenuItem(value: 'Freshman (Year 1)', child: Text(context.tr('freshman_year_1'))),
                        DropdownMenuItem(value: 'Sophomore (Year 2)', child: Text(context.tr('sophomore_year_2'))),
                        DropdownMenuItem(value: 'Junior (Year 3)', child: Text(context.tr('junior_year_3'))),
                        DropdownMenuItem(value: 'Senior (Year 4+)', child: Text(context.tr('senior_year_4_plus'))),
                      ],
                      onChanged: (val) {
                        if (val != null) setState(() => _academicYear = val);
                      },
                    ),
                  ] else ...[
                    // Teacher: Subject Specialization
                    DropdownButtonFormField<String>(
                      initialValue: _teacherSubject,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: context.tr('dept_subject_specialization'),
                        prefixIcon: const Icon(Icons.menu_book_outlined),
                        filled: true,
                        fillColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      items: _teacherDepartmentOptions
                          .map(
                            (opt) => DropdownMenuItem<String>(
                              value: opt.value,
                              child: Text(
                                context.trLabel(opt.label),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (val) {
                        if (val != null) setState(() => _teacherSubject = val);
                      },
                    ),
                    if (_teacherSubject == 'Other') ...[
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _otherSubjectController,
                        maxLength: 120,
                        textCapitalization: TextCapitalization.words,
                        decoration: InputDecoration(
                          labelText: 'Specify Department / Subject *',
                          hintText: 'Type your department or subject (e.g. Statistics, Pharmacy)',
                          prefixIcon: const Icon(Icons.edit_note_rounded),
                          counterText: '',
                          filled: true,
                          fillColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        validator: (val) {
                          if (_selectedRole == 'teacher' &&
                              _teacherSubject == 'Other' &&
                              (val == null || val.trim().isEmpty)) {
                            return 'Please type your department or subject specialization';
                          }
                          return null;
                        },
                      ),
                    ],
                    const SizedBox(height: 14),

                    // Teacher: Qualification
                    DropdownButtonFormField<String>(
                      initialValue: _teacherQualification,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: context.tr('highest_qualification'),
                        prefixIcon: const Icon(Icons.workspace_premium_outlined),
                        filled: true,
                        fillColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'BEd / BA / BSc', child: Text('Bachelor (BEd / BA / BSc)')),
                        DropdownMenuItem(value: 'MSc / MEd / MA', child: Text('Master (MSc / MEd / MA)')),
                        DropdownMenuItem(value: 'PhD / Doctorate', child: Text('PhD / Doctorate')),
                        DropdownMenuItem(value: 'Associate Professor', child: Text('Associate Professor')),
                        DropdownMenuItem(value: 'Full Professor', child: Text('Full Professor')),
                      ],
                      onChanged: (val) {
                        if (val != null) setState(() => _teacherQualification = val);
                      },
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _teacherUsernameController,
                      decoration: InputDecoration(
                        labelText: 'Unique Username (e.g. prof_abebe)',
                        prefixIcon: const Icon(Icons.alternate_email_rounded),
                        filled: true,
                        fillColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      validator: (val) {
                        final v = (val ?? '').trim().replaceFirst('@', '').toLowerCase();
                        if (v.isEmpty) return null;
                        if (!RegExp(r'^[a-z0-9._]{3,30}$').hasMatch(v)) {
                          return 'Use 3-30 lowercase letters, digits, dots, or underscores';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: TextFormField(
                            controller: _teacherTitleController,
                            decoration: InputDecoration(
                              labelText: 'Professional Title',
                              hintText: 'Senior Lecturer',
                              prefixIcon: const Icon(Icons.badge_outlined),
                              filled: true,
                              fillColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextFormField(
                            controller: _teacherExperienceController,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              labelText: 'Exp (yrs)',
                              filled: true,
                              fillColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _teacherPhoneController,
                      keyboardType: TextInputType.phone,
                      decoration: InputDecoration(
                        labelText: 'Phone Number (optional, private)',
                        prefixIcon: const Icon(Icons.phone_outlined),
                        filled: true,
                        fillColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _teacherBioController,
                      maxLines: 3,
                      decoration: InputDecoration(
                        labelText: 'Professional Biography & Teaching Background',
                        prefixIcon: const Icon(Icons.description_outlined),
                        filled: true,
                        fillColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF1E293B) : Colors.blue.shade50,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isDark ? Colors.white12 : Colors.blue.shade200,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'Private Verification Documents (Admin Review Only)',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Upload your CV and optional qualification certificates (PDF/DOCX/JPG/PNG, max 10 MB). Stored securely and never visible to students.',
                            style: TextStyle(fontSize: 11.5),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              OutlinedButton.icon(
                                onPressed: () async {
                                  final picked = await FilePicker.platform.pickFiles(
                                    type: FileType.custom,
                                    allowedExtensions: ['pdf', 'doc', 'docx', 'jpg', 'jpeg', 'png', 'webp'],
                                  );
                                  if (picked != null && picked.files.isNotEmpty) {
                                    setState(() => _selectedCvFile = picked.files.first);
                                  }
                                },
                                icon: const Icon(Icons.upload_file_rounded, size: 18),
                                label: Text(
                                  _selectedCvFile == null
                                      ? 'Upload CV'
                                      : 'CV: ${_selectedCvFile!.name}',
                                ),
                              ),
                              OutlinedButton.icon(
                                onPressed: () async {
                                  final picked = await FilePicker.platform.pickFiles(
                                    allowMultiple: true,
                                    type: FileType.custom,
                                    allowedExtensions: ['pdf', 'doc', 'docx', 'jpg', 'jpeg', 'png', 'webp'],
                                  );
                                  if (picked != null && picked.files.isNotEmpty) {
                                    setState(() {
                                      _selectedQualFiles.addAll(picked.files);
                                    });
                                  }
                                },
                                icon: const Icon(Icons.workspace_premium_outlined, size: 18),
                                label: Text(
                                  _selectedQualFiles.isEmpty
                                      ? 'Qualification Docs (Optional)'
                                      : '${_selectedQualFiles.length} Qual Doc(s)',
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),

                  // Password
                  TextFormField(
                    controller: _passwordController,
                    obscureText: _obscurePassword,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: context.tr('password'),
                      prefixIcon: const Icon(Icons.lock_outline),
                      suffixIcon: IconButton(
                        icon: Icon(_obscurePassword ? Icons.visibility_off : Icons.visibility),
                        onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                      ),
                      filled: true,
                      fillColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    validator: (val) {
                      if (val == null || val.isEmpty) return context.tr('create_password_error');
                      if (val.length < 8) return context.tr('password_min8_error');
                      return null;
                    },
                  ),
                  const SizedBox(height: 6),

                  // Live Password Strength Indicator
                  if (_passwordController.text.isNotEmpty) ...[
                    Row(
                      children: [
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: passwordStrength,
                              backgroundColor: isDark ? Colors.grey.shade800 : Colors.grey.shade300,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                _getStrengthColor(passwordStrength),
                              ),
                              minHeight: 4,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          _getStrengthLabel(context, passwordStrength),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: _getStrengthColor(passwordStrength),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                  ],

                  // Confirm Password
                  TextFormField(
                    controller: _confirmPasswordController,
                    obscureText: _obscureConfirmPassword,
                    decoration: InputDecoration(
                      labelText: context.tr('confirm_password'),
                      prefixIcon: const Icon(Icons.lock_reset),
                      suffixIcon: IconButton(
                        icon: Icon(_obscureConfirmPassword ? Icons.visibility_off : Icons.visibility),
                        onPressed: () => setState(() => _obscureConfirmPassword = !_obscureConfirmPassword),
                      ),
                      filled: true,
                      fillColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    validator: (val) {
                      if (val != _passwordController.text) return context.tr('passwords_no_match');
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),

                  // Terms & Privacy Acceptance
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 24,
                        height: 24,
                        child: Checkbox(
                          value: _agreedToTerms,
                          activeColor: AppColors.primary,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                          onChanged: (val) => setState(() => _agreedToTerms = val ?? true),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          context.tr('agree_terms'),
                          style: TextStyle(
                            fontSize: 12,
                            color: isDark ? Colors.grey.shade300 : Colors.grey.shade700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // Submit Registration Button
                  AnimatedPressable(
                    onTap: isLoading ? () {} : _submitRegistration,
                    child: Container(
                      height: 54,
                      decoration: BoxDecoration(
                        gradient: AppColors.primaryGradient,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.primary.withValues(alpha: 0.35),
                            blurRadius: 16,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Center(
                        child: isLoading
                            ? const SizedBox(
                                width: 24,
                                height: 24,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                  color: Colors.white,
                                ),
                              )
                            : Text(
                                _selectedRole == 'student'
                                    ? context.tr('complete_student_reg')
                                    : context.tr('complete_teacher_reg'),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 0.3,
                                ),
                              ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Login redirect
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: Text(
                          context.tr('already_have_account'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                          ),
                        ),
                      ),
                      GestureDetector(
                        onTap: () => Navigator.pop(context),
                        child: Text(
                          context.tr('sign_in'),
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

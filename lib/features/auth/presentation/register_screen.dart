import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/core/constants/app_colors.dart';
import 'package:smartlearn_ai/core/widgets/app_logo.dart';
import 'package:smartlearn_ai/core/widgets/animated_pressable.dart';
import 'package:smartlearn_ai/core/storage/credential_manager.dart';
import 'package:smartlearn_ai/features/auth/presentation/auth_provider.dart';
import 'package:smartlearn_ai/features/main_scaffold.dart';
import 'package:smartlearn_ai/features/teacher/presentation/teacher_dashboard_screen.dart';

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

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _institutionController.dispose();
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

  String _getStrengthLabel(double strength) {
    if (strength <= 0.0) return '';
    if (strength < 0.35) return 'Weak password';
    if (strength < 0.7) return 'Good password';
    return 'Strong password';
  }

  void _submitRegistration() async {
    if (!_agreedToTerms) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please accept the Terms of Service & Privacy Policy to continue.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    if (_formKey.currentState!.validate()) {
      FocusScope.of(context).unfocus();
      final email = _emailController.text.trim();
      final password = _passwordController.text;
      final fullName = _nameController.text.trim();
      final institution = _institutionController.text.trim();

      // Auto-save credentials for persistence
      await CredentialManager.saveCredentials(
        email: email,
        password: password,
        rememberMe: true,
      );

      final isStudent = _selectedRole == 'student';
      ref.read(authStateProvider.notifier).register(
            email: email,
            password: password,
            fullName: fullName,
            role: _selectedRole,
            institution: institution.isNotEmpty ? institution : (isStudent ? 'Ethiopian Academic Institution' : 'Ministry of Education'),
            educationLevel: isStudent ? _studentLevel : 'Higher Education',
            gradeOrYear: isStudent ? _academicYear : 'Faculty',
            department: isStudent ? _studentStream : _teacherSubject,
            qualification: isStudent ? null : _teacherQualification,
          );
    }
  }

  void _navigateToRoleDashboard(String role) {
    Widget target = role.toLowerCase().trim() == 'teacher'
        ? const TeacherDashboardScreen()
        : const MainScaffold();

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => target),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authStateProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isLoading = authState.status == AuthStatus.loading;
    final passwordStrength = _calculatePasswordStrength(_passwordController.text);

    ref.listen<AuthState>(authStateProvider, (prev, next) {
      if (next.status == AuthStatus.authenticated && next.user != null) {
        _navigateToRoleDashboard(next.user!.role);
      } else if (next.status == AuthStatus.unauthenticated && next.errorMessage != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(next.errorMessage!),
            backgroundColor: Colors.redAccent,
          ),
        );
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
                              'Create Account',
                              style: TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w900,
                                color: isDark ? Colors.white : const Color(0xFF0F172A),
                              ),
                            ),
                            Text(
                              'Ethiopian Academic Curriculum & AI Learning',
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
                                    'Student',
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
                                    'Teacher',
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
                      labelText: _selectedRole == 'student' ? 'Student Full Name' : 'Teacher / Instructor Name',
                      prefixIcon: const Icon(Icons.person_outline),
                      filled: true,
                      fillColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    validator: (val) {
                      if (val == null || val.trim().isEmpty) return 'Please enter your full name';
                      if (val.trim().length < 2) return 'Name is too short';
                      return null;
                    },
                  ),
                  const SizedBox(height: 14),

                  // Email
                  TextFormField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: InputDecoration(
                      labelText: 'Email Address',
                      prefixIcon: const Icon(Icons.email_outlined),
                      filled: true,
                      fillColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    validator: (val) {
                      if (val == null || val.trim().isEmpty) return 'Please enter an email';
                      if (!val.contains('@') || !val.contains('.')) return 'Enter a valid email address';
                      return null;
                    },
                  ),
                  const SizedBox(height: 14),

                  // Institution (School or University)
                  TextFormField(
                    controller: _institutionController,
                    decoration: InputDecoration(
                      labelText: _selectedRole == 'student'
                          ? 'School or University Name'
                          : 'Institution / Teaching Facility',
                      hintText: _selectedRole == 'student'
                          ? 'e.g. Bole Secondary School or AAU'
                          : 'e.g. Addis Ababa University or High School',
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
                      value: _studentLevel,
                      decoration: InputDecoration(
                        labelText: 'Ethiopian Academic Level',
                        prefixIcon: const Icon(Icons.grade_outlined),
                        filled: true,
                        fillColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'Grade 9', child: Text('Grade 9 (Secondary First Year)')),
                        DropdownMenuItem(value: 'Grade 10', child: Text('Grade 10 (Secondary Second Year)')),
                        DropdownMenuItem(value: 'Grade 11', child: Text('Grade 11 (Preparatory / Stream)')),
                        DropdownMenuItem(value: 'Grade 12', child: Text('Grade 12 (National Exam Candidate)')),
                        DropdownMenuItem(value: 'University', child: Text('University / College')),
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
                      value: _studentStream,
                      decoration: InputDecoration(
                        labelText: _studentLevel == 'University'
                            ? 'University Program / Department'
                            : 'Academic Stream',
                        prefixIcon: const Icon(Icons.category_outlined),
                        filled: true,
                        fillColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      items: (_studentLevel == 'Grade 9' || _studentLevel == 'Grade 10')
                          ? const [
                              DropdownMenuItem(value: 'General Curriculum', child: Text('General Curriculum (MoE)')),
                            ]
                          : (_studentLevel == 'Grade 11' || _studentLevel == 'Grade 12')
                              ? const [
                                  DropdownMenuItem(value: 'Natural Science', child: Text('Natural Science Stream')),
                                  DropdownMenuItem(value: 'Social Science', child: Text('Social Science Stream')),
                                ]
                              : const [
                                  DropdownMenuItem(value: 'Computer Science & Engineering', child: Text('Computer Science & IT')),
                                  DropdownMenuItem(value: 'Software Engineering', child: Text('Software Engineering')),
                                  DropdownMenuItem(value: 'Electrical Engineering', child: Text('Electrical & Computer Eng.')),
                                  DropdownMenuItem(value: 'Medicine & Health Sciences', child: Text('Medicine & Health Sciences')),
                                  DropdownMenuItem(value: 'Business & Economics', child: Text('Business & Economics')),
                                  DropdownMenuItem(value: 'Law', child: Text('School of Law')),
                                  DropdownMenuItem(value: 'Natural Sciences', child: Text('Natural Sciences (Math/Phys/Chem)')),
                                ],
                      onChanged: (val) {
                        if (val != null) setState(() => _studentStream = val);
                      },
                    ),
                    const SizedBox(height: 14),

                    // Student: Academic Year
                    DropdownButtonFormField<String>(
                      value: _academicYear,
                      decoration: InputDecoration(
                        labelText: 'Academic Year / Cohort',
                        prefixIcon: const Icon(Icons.calendar_today_outlined),
                        filled: true,
                        fillColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      items: const [
                        DropdownMenuItem(value: '2025/2026', child: Text('2025/2026 Academic Year')),
                        DropdownMenuItem(value: 'Freshman (Year 1)', child: Text('Freshman (Year 1)')),
                        DropdownMenuItem(value: 'Sophomore (Year 2)', child: Text('Sophomore (Year 2)')),
                        DropdownMenuItem(value: 'Junior (Year 3)', child: Text('Junior (Year 3)')),
                        DropdownMenuItem(value: 'Senior (Year 4+)', child: Text('Senior (Year 4+)')),
                      ],
                      onChanged: (val) {
                        if (val != null) setState(() => _academicYear = val);
                      },
                    ),
                  ] else ...[
                    // Teacher: Subject Specialization
                    DropdownButtonFormField<String>(
                      value: _teacherSubject,
                      decoration: InputDecoration(
                        labelText: 'Department / Subject Specialization',
                        prefixIcon: const Icon(Icons.menu_book_outlined),
                        filled: true,
                        fillColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'Mathematics', child: Text('Mathematics')),
                        DropdownMenuItem(value: 'Physics', child: Text('Physics')),
                        DropdownMenuItem(value: 'Chemistry', child: Text('Chemistry')),
                        DropdownMenuItem(value: 'Biology', child: Text('Biology')),
                        DropdownMenuItem(value: 'English', child: Text('English Language & Lit.')),
                        DropdownMenuItem(value: 'Computer Science & AI', child: Text('Computer Science & AI')),
                        DropdownMenuItem(value: 'Economics & Social Studies', child: Text('Economics & Social Studies')),
                        DropdownMenuItem(value: 'History & Civics', child: Text('History & Civics')),
                      ],
                      onChanged: (val) {
                        if (val != null) setState(() => _teacherSubject = val);
                      },
                    ),
                    const SizedBox(height: 14),

                    // Teacher: Qualification
                    DropdownButtonFormField<String>(
                      value: _teacherQualification,
                      decoration: InputDecoration(
                        labelText: 'Highest Qualification',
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
                  ],
                  const SizedBox(height: 14),

                  // Password
                  TextFormField(
                    controller: _passwordController,
                    obscureText: _obscurePassword,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: 'Password',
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
                      if (val == null || val.isEmpty) return 'Please create a password';
                      if (val.length < 8) return 'Password must be at least 8 characters';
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
                          _getStrengthLabel(passwordStrength),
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
                      labelText: 'Confirm Password',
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
                      if (val != _passwordController.text) return 'Passwords do not match';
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
                          'I agree to the Terms of Service & Privacy Policy',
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
                                    ? 'Complete Student Registration'
                                    : 'Complete Teacher Registration',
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
                      Text(
                        'Already have an account? ',
                        style: TextStyle(
                          fontSize: 13,
                          color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                        ),
                      ),
                      GestureDetector(
                        onTap: () => Navigator.pop(context),
                        child: const Text(
                          'Sign In',
                          style: TextStyle(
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

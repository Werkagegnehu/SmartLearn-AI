import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/core/constants/app_colors.dart';
import 'package:smartlearn_ai/core/widgets/app_logo.dart';
import 'package:smartlearn_ai/core/widgets/gradient_card.dart';
import 'package:smartlearn_ai/core/widgets/animated_pressable.dart';
import 'package:smartlearn_ai/core/storage/credential_manager.dart';
import 'package:smartlearn_ai/features/auth/presentation/auth_provider.dart';
import 'package:smartlearn_ai/features/auth/presentation/login_screen.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  String _selectedRole = 'student';
  String? _educationLevel = 'University';
  String? _gradeOrYear = 'Freshman (Year 1)';
  String? _department = 'Computer Science & IT';

  bool _obscurePassword = true;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _submitRegistration() async {
    if (_formKey.currentState!.validate()) {
      final email = _emailController.text.trim();
      final password = _passwordController.text;

      // Auto-save credentials for convenient future logins
      await CredentialManager.saveCredentials(
        email: email,
        password: password,
        rememberMe: true,
      );

      // Save into local accounts list for one-tap account picker
      await CredentialManager.addAccountToLocalList(
        email: email,
        fullName: _nameController.text.trim(),
        role: _selectedRole,
      );

      ref.read(authStateProvider.notifier).register(
            email: email,
            password: password,
            fullName: _nameController.text.trim(),
            role: _selectedRole,
            educationLevel: _educationLevel,
            gradeOrYear: _gradeOrYear,
            department: _department,
          );
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authStateProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // Listen to authentication status change: when registered, dismiss directly to dashboard
    ref.listen<AuthState>(authStateProvider, (prev, next) {
      if (next.status == AuthStatus.authenticated) {
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    });

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        elevation: 0,
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 12.0),
            child: AutofillGroup(
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                  // App Icon Header
                  Row(
                    children: [
                      const AppLogo(size: 48, borderRadius: 14, showGlow: false),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Create Account',
                              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
                            ),
                            Text(
                              'Join SmartLearn AI learning platform',
                              style: TextStyle(color: isDark ? Colors.grey.shade400 : Colors.grey.shade600, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // Error Message Banner
                  if (authState.errorMessage != null) ...[
                    Container(
                      padding: const EdgeInsets.all(14),
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: AppColors.error.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.error.withOpacity(0.3)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.error_outline, color: AppColors.error, size: 20),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              authState.errorMessage!,
                              style: const TextStyle(color: AppColors.error, fontSize: 12.5, fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  // Full Name
                  TextFormField(
                    controller: _nameController,
                    autofillHints: const [AutofillHints.name],
                    decoration: const InputDecoration(
                      labelText: 'Full Name',
                      hintText: 'e.g. Abebe Bikila',
                      prefixIcon: Icon(Icons.person_outline, color: AppColors.primary),
                    ),
                    validator: (val) {
                      if (val == null || val.trim().isEmpty) return 'Please enter your full name';
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),

                  // Email
                  TextFormField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email, AutofillHints.newUsername],
                    decoration: const InputDecoration(
                      labelText: 'Email Address',
                      hintText: 'student@smartlearn.ai',
                      prefixIcon: Icon(Icons.email_outlined, color: AppColors.primary),
                    ),
                    validator: (val) {
                      if (val == null || !val.contains('@')) return 'Please enter a valid email address';
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),

                  // Password
                  TextFormField(
                    controller: _passwordController,
                    obscureText: _obscurePassword,
                    autofillHints: const [AutofillHints.newPassword],
                    decoration: InputDecoration(
                      labelText: 'Password',
                      prefixIcon: const Icon(Icons.lock_outline, color: AppColors.primary),
                      suffixIcon: IconButton(
                        icon: Icon(_obscurePassword ? Icons.visibility_off : Icons.visibility, color: Colors.grey),
                        onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                      ),
                    ),
                    validator: (val) {
                      if (val == null || val.length < 6) return 'Password must be at least 6 characters';
                      return null;
                    },
                  ),
                  const SizedBox(height: 18),

                  // Role Selector
                  const Text('Select Your Role', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      _buildRoleOption('student', 'Student', Icons.school),
                      const SizedBox(width: 8),
                      _buildRoleOption('teacher', 'Instructor', Icons.person_search),
                    ],
                  ),
                  const SizedBox(height: 18),

                  // Academic Details for Students
                  if (_selectedRole == 'student') ...[
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(Icons.auto_stories, size: 16, color: AppColors.primary),
                              SizedBox(width: 6),
                              Text('Academic Profile', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                            ],
                          ),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<String>(
                            value: _educationLevel,
                            decoration: const InputDecoration(labelText: 'Education Level'),
                            items: const [
                              DropdownMenuItem(value: 'High School', child: Text('High School (Grades 9-12)')),
                              DropdownMenuItem(value: 'University', child: Text('University / College')),
                            ],
                            onChanged: (val) {
                              setState(() {
                                _educationLevel = val;
                                if (val == 'High School') {
                                  _gradeOrYear = 'Grade 12';
                                  _department = 'Natural Science';
                                } else {
                                  _gradeOrYear = 'Freshman (Year 1)';
                                  _department = 'Computer Science & IT';
                                }
                              });
                            },
                          ),
                          const SizedBox(height: 12),

                          if (_educationLevel == 'High School') ...[
                            DropdownButtonFormField<String>(
                              value: _gradeOrYear,
                              decoration: const InputDecoration(labelText: 'Grade'),
                              items: const [
                                DropdownMenuItem(value: 'Grade 9', child: Text('Grade 9')),
                                DropdownMenuItem(value: 'Grade 10', child: Text('Grade 10')),
                                DropdownMenuItem(value: 'Grade 11', child: Text('Grade 11')),
                                DropdownMenuItem(value: 'Grade 12', child: Text('Grade 12')),
                              ],
                              onChanged: (val) => setState(() => _gradeOrYear = val),
                            ),
                          ] else ...[
                            DropdownButtonFormField<String>(
                              value: _gradeOrYear,
                              decoration: const InputDecoration(labelText: 'Academic Year'),
                              items: const [
                                DropdownMenuItem(value: 'Freshman (Year 1)', child: Text('Freshman (Year 1)')),
                                DropdownMenuItem(value: 'Sophomore (Year 2)', child: Text('Sophomore (Year 2)')),
                                DropdownMenuItem(value: 'Junior (Year 3)', child: Text('Junior (Year 3)')),
                                DropdownMenuItem(value: 'Senior (Year 4)', child: Text('Senior (Year 4)')),
                              ],
                              onChanged: (val) => setState(() => _gradeOrYear = val),
                            ),
                            const SizedBox(height: 12),
                            DropdownButtonFormField<String>(
                              value: _department,
                              decoration: const InputDecoration(labelText: 'Department / Major'),
                              items: const [
                                DropdownMenuItem(value: 'Computer Science & IT', child: Text('Computer Science & IT')),
                                DropdownMenuItem(value: 'Engineering', child: Text('Engineering')),
                                DropdownMenuItem(value: 'Medicine & Health', child: Text('Medicine & Health')),
                                DropdownMenuItem(value: 'Business & Economics', child: Text('Business & Economics')),
                              ],
                              onChanged: (val) => setState(() => _department = val),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                  ],

                  // Submit Button
                  AnimatedPressable(
                    onTap: authState.status == AuthStatus.loading ? null : _submitRegistration,
                    child: Container(
                      width: double.infinity,
                      height: 54,
                      decoration: BoxDecoration(
                        gradient: AppColors.primaryGradient,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.primary.withOpacity(0.35),
                            blurRadius: 14,
                            offset: const Offset(0, 5),
                          ),
                        ],
                      ),
                      child: Center(
                        child: authState.status == AuthStatus.loading
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white),
                              )
                            : const Text(
                                'Create Account Now',
                                style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                              ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Already Have an Account Link
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'Already have an account?',
                        style: TextStyle(color: isDark ? Colors.grey.shade400 : Colors.grey.shade600, fontSize: 13),
                      ),
                      TextButton(
                        onPressed: () {
                          Navigator.pushReplacement(
                            context,
                            MaterialPageRoute(builder: (_) => const LoginScreen()),
                          );
                        },
                        child: const Text(
                          'Log In',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
  }

  Widget _buildRoleOption(String role, String label, IconData icon) {
    final isSelected = _selectedRole == role;
    return Expanded(
      child: AnimatedPressable(
        onTap: () {
          setState(() {
            _selectedRole = role;
          });
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: isSelected ? AppColors.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected ? AppColors.primary : Colors.grey.withOpacity(0.3),
            ),
          ),
          child: Column(
            children: [
              Icon(icon, size: 18, color: isSelected ? Colors.white : Colors.grey),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  color: isSelected ? Colors.white : Colors.grey.shade600,
                  fontSize: 11,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

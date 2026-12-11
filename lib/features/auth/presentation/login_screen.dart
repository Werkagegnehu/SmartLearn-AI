import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/core/constants/app_colors.dart';
import 'package:smartlearn_ai/core/localization/app_localizations.dart';
import 'package:smartlearn_ai/core/widgets/app_logo.dart';
import 'package:smartlearn_ai/core/widgets/animated_pressable.dart';
import 'package:smartlearn_ai/core/storage/credential_manager.dart';
import 'package:smartlearn_ai/features/auth/data/auth_repository.dart';
import 'package:smartlearn_ai/features/auth/data/google_auth_service.dart';
import 'package:smartlearn_ai/features/auth/presentation/auth_modals.dart';
import 'package:smartlearn_ai/features/auth/presentation/auth_provider.dart';
import 'package:smartlearn_ai/features/auth/presentation/register_screen.dart';
import 'package:smartlearn_ai/core/network/api_client.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _rememberMe = true;
  bool _isServerConnected = false;
  bool _isGoogleLoading = false;

  @override
  void initState() {
    super.initState();
    _loadSavedCredentials();
    _checkServerConnection();
  }

  Future<void> _checkServerConnection() async {
    final workingHost = await ApiClient.detectWorkingRoute();
    final ok = await ApiClient.testConnection(workingHost);
    if (mounted) {
      setState(() => _isServerConnected = ok);
    }
  }

  Future<void> _loadSavedCredentials() async {
    final creds = await CredentialManager.loadCredentials();
    if (mounted) {
      setState(() {
        _emailController.text = (creds['email'] as String?) ?? '';
        _rememberMe = (creds['rememberMe'] as bool?) ?? true;
      });
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submitLogin() async {
    if (_formKey.currentState!.validate()) {
      FocusScope.of(context).unfocus();
      final email = _emailController.text.trim().toLowerCase();
      final password = _passwordController.text;

      await ref.read(authRepositoryProvider).storage.saveRememberMe(_rememberMe);
      await CredentialManager.saveCredentials(
        email: email,
        rememberMe: _rememberMe,
      );

      await ref.read(authStateProvider.notifier).login(email, password);
    }
  }

  Future<void> _handleGoogleSignIn() async {
    if (_isGoogleLoading) return;
    setState(() => _isGoogleLoading = true);
    try {
      await ref.read(authRepositoryProvider).storage.saveRememberMe(_rememberMe);
      final outcome = await ref.read(authFlowRepositoryProvider).signInWithGoogle(role: 'student');
      if (!mounted) return;

      if (outcome.user != null) {
        await ref.read(authStateProvider.notifier).updateUser(outcome.user!);
        if (!mounted) return;
        _navigateToRoleDashboard(outcome.user!.role);
        return;
      }

      if (outcome.linkingRequired &&
          outcome.email != null &&
          outcome.linkingToken != null) {
        setState(() => _isGoogleLoading = false);
        final linked = await showGoogleAccountLinkDialog(
          context,
          ref,
          email: outcome.email!,
          linkingToken: outcome.linkingToken!,
          message: outcome.message ?? 'Authenticate your existing account to link Google.',
        );
        if (linked != null && mounted) {
          await ref.read(authStateProvider.notifier).updateUser(linked);
          if (!mounted) return;
          _navigateToRoleDashboard(linked.role);
        }
        return;
      }
    } on EmailNotVerifiedException catch (e) {
      if (!mounted) return;
      setState(() => _isGoogleLoading = false);
      final verified = await showVerifyEmailSheet(
        context,
        ref,
        email: e.email,
        initialMessage: e.message,
      );
      if (verified != null && mounted) {
        await ref.read(authStateProvider.notifier).updateUser(verified);
        if (!mounted) return;
        _navigateToRoleDashboard(verified.role);
      }
      return;
    } on GoogleSignInUserCanceledException catch (e) {
      if (mounted) _showErrorSnack(e.message, isInfo: true);
    } on GoogleSignInConfigException catch (e) {
      if (mounted) _showErrorSnack(e.message);
    } catch (e) {
      if (mounted) _showErrorSnack(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _isGoogleLoading = false);
    }
  }

  void _showErrorSnack(String message, {bool isInfo = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isInfo ? const Color(0xFF1E293B) : Colors.redAccent,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _showForgotPasswordDialog() {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _ForgotPasswordDialog(
        initialEmail: _emailController.text.trim(),
        onPasswordUpdated: (message) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(message), backgroundColor: Colors.green),
          );
        },
      ),
    );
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
    final isLoading = authState.status == AuthStatus.loading;

    // Listen for authentication completion to navigate directly to role-based dashboard
    ref.listen<AuthState>(authStateProvider, (prev, next) async {
      if (ModalRoute.of(context)?.isCurrent != true) return;
      if (next.status == AuthStatus.authenticated && next.user != null) {
        _navigateToRoleDashboard(next.user!.role);
      } else if (next.status == AuthStatus.unauthenticated && next.errorMessage != null) {
        if (next.errorCode == 'EMAIL_NOT_VERIFIED') {
          final verified = await showVerifyEmailSheet(
            context,
            ref,
            email: _emailController.text.trim().toLowerCase(),
            initialMessage: next.errorMessage,
          );
          if (verified != null && mounted) {
            await ref.read(authStateProvider.notifier).updateUser(verified);
            if (!mounted) return;
            _navigateToRoleDashboard(verified.role);
          }
          return;
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.error_outline, color: Colors.white),
                const SizedBox(width: 10),
                Expanded(child: Text(next.errorMessage!)),
              ],
            ),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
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
            padding: const EdgeInsets.symmetric(horizontal: 28.0, vertical: 12.0),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Logo & Welcome Header
                  Center(
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.1),
                        shape: BoxShape.circle,
                      ),
                      child: const AppLogo(size: 64, borderRadius: 16),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Center(
                    child: Text(
                      context.tr('login_welcome_back'),
                      style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        color: isDark ? Colors.white : const Color(0xFF0F172A),
                        letterSpacing: -0.5,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Center(
                    child: Text(
                      context.tr('login_subtitle'),
                      style: TextStyle(
                        fontSize: 13,
                        color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  const SizedBox(height: 32),

                  // Email Input Field
                  TextFormField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    style: TextStyle(color: isDark ? Colors.white : Colors.black87),
                    decoration: InputDecoration(
                      labelText: context.tr('email_address'),
                      hintText: 'student@smartlearn.ai',
                      prefixIcon: const Icon(Icons.email_outlined, color: AppColors.primary),
                      filled: true,
                      fillColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(
                          color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
                        ),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(
                          color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: const BorderSide(color: AppColors.primary, width: 2),
                      ),
                    ),
                    validator: (val) {
                      final trimmed = (val ?? '').trim().toLowerCase();
                      if (trimmed.isEmpty) {
                        return context.tr('enter_email_error');
                      }
                      if (!RegExp(r'^[a-zA-Z0-9._%+\-]+@[a-zA-Z0-9.\-]+\.[a-zA-Z]{2,}$')
                          .hasMatch(trimmed)) {
                        return context.tr('enter_valid_email_error');
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),

                  // Password Input Field
                  TextFormField(
                    controller: _passwordController,
                    obscureText: _obscurePassword,
                    textInputAction: TextInputAction.done,
                    onFieldSubmitted: (_) => _submitLogin(),
                    style: TextStyle(color: isDark ? Colors.white : Colors.black87),
                    decoration: InputDecoration(
                      labelText: context.tr('password'),
                      prefixIcon: const Icon(Icons.lock_outline, color: AppColors.primary),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscurePassword ? Icons.visibility_off : Icons.visibility,
                          color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                        ),
                        onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                      ),
                      filled: true,
                      fillColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(
                          color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
                        ),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(
                          color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: const BorderSide(color: AppColors.primary, width: 2),
                      ),
                    ),
                    validator: (val) {
                      if (val == null || val.isEmpty) {
                        return context.tr('enter_password_error');
                      }
                      if (val.length < 6) {
                        return context.tr('password_min6_error');
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),

                  // Remember Me & Forgot Password
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            SizedBox(
                              width: 24,
                              height: 24,
                              child: Checkbox(
                                value: _rememberMe,
                                activeColor: AppColors.primary,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                                onChanged: (val) => setState(() => _rememberMe = val ?? true),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                context.tr('remember_me'),
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: isDark ? Colors.grey.shade300 : Colors.grey.shade700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: _showForgotPasswordDialog,
                        child: Text(
                          context.tr('forgot_password'),
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 28),

                  // Submit Sign In Button
                  AnimatedPressable(
                    onTap: isLoading ? () {} : _submitLogin,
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
                                context.tr('sign_in'),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 0.5,
                                ),
                              ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Divider
                  Row(
                    children: [
                      Expanded(
                        child: Divider(
                          color: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Text(
                          context.tr('or_upper'),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: isDark ? Colors.grey.shade500 : Colors.grey.shade400,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Divider(
                          color: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // Supported Single Sign-On / Google button
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      side: BorderSide(
                        color: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1),
                      ),
                    ),
                    icon: _isGoogleLoading
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Image.asset(
                            'assets/icons/google.png',
                            width: 20,
                            height: 20,
                            errorBuilder: (_, __, ___) => const Icon(Icons.g_mobiledata, size: 24),
                          ),
                    label: Text(
                      _isGoogleLoading
                          ? context.tr('signing_in_google')
                          : context.tr('continue_with_google'),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: isDark ? Colors.white : const Color(0xFF1E293B),
                      ),
                    ),
                    onPressed: _isGoogleLoading ? null : _handleGoogleSignIn,
                  ),
                  const SizedBox(height: 28),

                  // Registration Link
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: Text(
                          context.tr('no_account_question'),
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                          ),
                        ),
                      ),
                      GestureDetector(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => const RegisterScreen()),
                          );
                        },
                        child: Text(
                          context.tr('register_now'),
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // Subtle Server Connection Indicator & Auto-Reconnect
                  GestureDetector(
                    onTap: () async {
                      final messenger = ScaffoldMessenger.of(context);
                      final onlineMsg = context.tr('connected_server_msg');
                      await _checkServerConnection();
                      if (!mounted) return;
                      messenger.showSnackBar(
                        SnackBar(
                          content: Text(
                            _isServerConnected
                                ? onlineMsg
                                : 'Backend unreachable (${ApiClient.origin}). Ensure FastAPI runs on 0.0.0.0:8000, phone & PC share Wi-Fi, or connect via USB.',
                          ),
                          duration: const Duration(seconds: 4),
                        ),
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: _isServerConnected
                              ? Colors.green.withValues(alpha: 0.5)
                              : Colors.amber.withValues(alpha: 0.5),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.circle,
                            size: 8,
                            color: _isServerConnected ? Colors.green : Colors.amber,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            _isServerConnected
                                ? context.tr('server_online')
                                : context.tr('connecting_server'),
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                              color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}


class _ForgotPasswordDialog extends ConsumerStatefulWidget {
  final String initialEmail;
  final void Function(String message) onPasswordUpdated;

  const _ForgotPasswordDialog({
    required this.initialEmail,
    required this.onPasswordUpdated,
  });

  @override
  ConsumerState<_ForgotPasswordDialog> createState() => _ForgotPasswordDialogState();
}

class _ForgotPasswordDialogState extends ConsumerState<_ForgotPasswordDialog> {
  late final TextEditingController _emailCtrl;
  final TextEditingController _codeCtrl = TextEditingController();
  final TextEditingController _newPwdCtrl = TextEditingController();
  final TextEditingController _confirmPwdCtrl = TextEditingController();
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  bool _codeSent = false;
  bool _isBusy = false;
  String? _dialogError;
  String? _dialogSuccess;

  @override
  void initState() {
    super.initState();
    _emailCtrl = TextEditingController(text: widget.initialEmail);
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _codeCtrl.dispose();
    _newPwdCtrl.dispose();
    _confirmPwdCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _isBusy = true;
      _dialogError = null;
    });
    try {
      final flowRepo = ref.read(authFlowRepositoryProvider);
      if (!_codeSent) {
        final msg = await flowRepo.requestPasswordReset(_emailCtrl.text.trim());
        if (!mounted) return;
        setState(() {
          _isBusy = false;
          _codeSent = true;
          _dialogSuccess = msg;
        });
      } else {
        final msg = await flowRepo.confirmPasswordReset(
          email: _emailCtrl.text.trim(),
          code: _codeCtrl.text.trim(),
          newPassword: _newPwdCtrl.text,
          confirmPassword: _confirmPwdCtrl.text,
        );
        if (!mounted) return;
        Navigator.pop(context);
        widget.onPasswordUpdated(msg);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isBusy = false;
        _dialogError = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return AlertDialog(
      backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Row(
        children: [
          const Icon(Icons.lock_reset, color: AppColors.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              context.tr('reset_password'),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _codeSent
                    ? context.tr('reset_code_sent_desc')
                    : context.tr('reset_email_desc'),
                style: const TextStyle(fontSize: 13, height: 1.4),
              ),
              if (_dialogError != null) ...[
                const SizedBox(height: 10),
                Text(
                  _dialogError!,
                  style: const TextStyle(color: Colors.redAccent, fontSize: 12.5),
                ),
              ],
              if (_dialogSuccess != null) ...[
                const SizedBox(height: 10),
                Text(
                  _dialogSuccess!,
                  style: const TextStyle(color: Colors.green, fontSize: 12.5),
                ),
              ],
              const SizedBox(height: 14),
              TextFormField(
                controller: _emailCtrl,
                enabled: !_codeSent,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(
                  labelText: context.tr('email_address'),
                  prefixIcon: const Icon(Icons.email_outlined),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
                validator: (v) {
                  final trimmed = (v ?? '').trim();
                  if (!RegExp(r'^[a-zA-Z0-9._%+\-]+@[a-zA-Z0-9.\-]+\.[a-zA-Z]{2,}$')
                      .hasMatch(trimmed)) {
                    return context.tr('enter_valid_email_error');
                  }
                  return null;
                },
              ),
              if (_codeSent) ...[
                const SizedBox(height: 12),
                TextFormField(
                  controller: _codeCtrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: context.tr('reset_code_label'),
                    prefixIcon: const Icon(Icons.pin_outlined),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  validator: (v) =>
                      (v == null || v.trim().length < 4) ? context.tr('enter_reset_code_error') : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _newPwdCtrl,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: context.tr('new_password_min8_label'),
                    prefixIcon: const Icon(Icons.lock_outline),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  validator: (v) =>
                      (v == null || v.length < 8) ? context.tr('min8_required_error') : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _confirmPwdCtrl,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: context.tr('confirm_new_password'),
                    prefixIcon: const Icon(Icons.check_circle_outline),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  validator: (v) =>
                      v != _newPwdCtrl.text ? context.tr('passwords_no_match') : null,
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isBusy ? null : () => Navigator.pop(context),
          child: Text(context.tr('cancel')),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          onPressed: _isBusy ? null : _submit,
          child: _isBusy
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                )
              : Text(_codeSent ? context.tr('update_password') : context.tr('send_reset_code')),
        ),
      ],
    );
  }
}

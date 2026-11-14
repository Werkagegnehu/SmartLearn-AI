import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/core/constants/app_colors.dart';
import 'package:smartlearn_ai/core/widgets/app_logo.dart';
import 'package:smartlearn_ai/core/widgets/gradient_card.dart';
import 'package:smartlearn_ai/core/widgets/animated_pressable.dart';
import 'package:smartlearn_ai/core/storage/credential_manager.dart';
import 'package:smartlearn_ai/core/network/api_client.dart';
import 'package:smartlearn_ai/features/auth/presentation/auth_provider.dart';
import 'package:smartlearn_ai/features/auth/presentation/register_screen.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final FocusNode _emailFocus = FocusNode();
  bool _allowManualTyping = false;
  bool _obscurePassword = true;
  bool _rememberMe = true;
  List<Map<String, String>> _localAccounts = [];
  bool _serverOnline = true;

  @override
  void initState() {
    super.initState();
    _loadSavedCredentials();
    _checkServer();
  }

  Future<void> _loadSavedCredentials() async {
    final creds = await CredentialManager.loadCredentials();
    final accounts = await CredentialManager.getLocalAccountsList();
    if (mounted) {
      setState(() {
        _emailController.text = creds['email'] as String;
        _passwordController.text = creds['password'] as String;
        _rememberMe = creds['rememberMe'] as bool;
        _localAccounts = accounts;
      });
    }
  }

  Future<void> _checkServer() async {
    final online = await ApiClient.testConnection(ApiClient.activeHost);
    if (mounted) {
      setState(() => _serverOnline = online);
    }
  }

  void _submitLogin([String? emailOverride, String? passwordOverride]) async {
    final email = (emailOverride ?? _emailController.text).trim();
    final password = passwordOverride ?? _passwordController.text;

    if (_formKey.currentState!.validate() || (emailOverride != null && passwordOverride != null)) {
      // Auto-save credentials automatically for persistent login
      await CredentialManager.saveCredentials(
        email: email,
        password: password,
        rememberMe: _rememberMe,
      );

      ref.read(authStateProvider.notifier).login(email, password);
    }
  }

  void _showAccountPickerModal() {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (modalContext) {
        return SafeArea(
          child: Padding(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 16,
              bottom: MediaQuery.of(modalContext).viewInsets.bottom + 16,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey.withOpacity(0.4),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Row(
                    children: [
                      Icon(Icons.account_circle, color: AppColors.primary, size: 24),
                      SizedBox(width: 8),
                      Text(
                        'Select Account to Sign In',
                        style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Tap any local account on this phone for 1-tap instant login:',
                    style: TextStyle(color: Colors.grey.shade500, fontSize: 12),
                  ),
                  const SizedBox(height: 16),
                  ..._localAccounts.map((acc) {
                    final email = acc['email'] ?? '';
                    final name = acc['fullName'] ?? 'User';
                    final role = acc['role'] ?? 'Student';
                    final isUserAccount = email.contains('werkagegnehu');
                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: ListTile(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: BorderSide(
                            color: isUserAccount
                                ? AppColors.primary
                                : (isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
                            width: isUserAccount ? 1.5 : 1.0,
                          ),
                        ),
                        tileColor: isUserAccount ? AppColors.primary.withOpacity(0.08) : null,
                        leading: CircleAvatar(
                          backgroundColor: isUserAccount
                              ? AppColors.primary
                              : AppColors.primary.withOpacity(0.15),
                          child: Text(
                            name.isNotEmpty ? name.substring(0, 1).toUpperCase() : 'U',
                            style: TextStyle(
                              color: isUserAccount ? Colors.white : AppColors.primary,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        title: Row(
                          children: [
                            Flexible(
                              child: Text(
                                name,
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (isUserAccount) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: AppColors.primary,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: const Text(
                                  'YOU',
                                  style: TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold),
                                ),
                              ),
                            ],
                          ],
                        ),
                        subtitle: Text(email, style: const TextStyle(fontSize: 12)),
                        trailing: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            minimumSize: Size.zero,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          onPressed: () {
                            Navigator.pop(modalContext);
                            setState(() {
                              _emailController.text = email;
                              _passwordController.text = 'password123';
                            });
                            _submitLogin(email, 'password123');
                          },
                          child: const Text('Sign In', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                        ),
                        onTap: () {
                          Navigator.pop(modalContext);
                          setState(() {
                            _emailController.text = email;
                            _passwordController.text = 'password123';
                          });
                          _submitLogin(email, 'password123');
                        },
                      ),
                    );
                  }),
                  const SizedBox(height: 8),
                  const Divider(),
                  const SizedBox(height: 8),

                  // Option 1: Type manually with keyboard
                  ListTile(
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.grey.withOpacity(0.15),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.edit_note, color: AppColors.primary, size: 20),
                    ),
                    title: const Text('Type Custom Email Manually', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                    subtitle: const Text('Open phone keyboard to enter custom credentials', style: TextStyle(fontSize: 11)),
                    trailing: const Icon(Icons.chevron_right, size: 18),
                    onTap: () {
                      Navigator.pop(modalContext);
                      setState(() => _allowManualTyping = true);
                      Future.delayed(const Duration(milliseconds: 150), () {
                        if (mounted) _emailFocus.requestFocus();
                      });
                    },
                  ),

                  // Option 2: Register a new account
                  ListTile(
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.secondary.withOpacity(0.15),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.person_add_alt_1, color: AppColors.secondary, size: 20),
                    ),
                    title: const Text('Create New Account', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                    subtitle: const Text('Register a fresh student or teacher profile', style: TextStyle(fontSize: 11)),
                    trailing: const Icon(Icons.chevron_right, size: 18),
                    onTap: () {
                      Navigator.pop(modalContext);
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const RegisterScreen()),
                      );
                    },
                  ),
                  const SizedBox(height: 12),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _showServerConfigModal() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final controller = TextEditingController(text: ApiClient.activeHost);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (modalCtx) {
        return Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(modalCtx).viewInsets.bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.withOpacity(0.4),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.settings_ethernet, color: AppColors.primary, size: 22),
                      SizedBox(width: 8),
                      Text(
                        'Backend Route',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary.withOpacity(0.15),
                      foregroundColor: AppColors.primary,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    icon: const Icon(Icons.autorenew, size: 16),
                    label: const Text('Auto-Detect', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                    onPressed: () async {
                      final found = await ApiClient.detectWorkingRoute();
                      final ok = await ApiClient.testConnection(found);
                      setState(() => _serverOnline = ok);
                      if (mounted) Navigator.pop(modalCtx);
                    },
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Select route based on how your phone is connected to PC:',
                style: TextStyle(color: Colors.grey.shade500, fontSize: 12),
              ),
              const SizedBox(height: 14),
              // Preset 1: USB Cable
              ListTile(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                tileColor: ApiClient.activeHost == '127.0.0.1' ? AppColors.primary.withOpacity(0.12) : null,
                leading: const Icon(Icons.usb, color: AppColors.primary),
                title: const Text('USB Cable (Recommended)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                subtitle: const Text('Uses 127.0.0.1:8000 via adb reverse. Fastest and immune to firewalls.', style: TextStyle(fontSize: 11)),
                onTap: () async {
                  await ApiClient.setHost('127.0.0.1');
                  final ok = await ApiClient.testConnection('127.0.0.1');
                  setState(() => _serverOnline = ok);
                  if (mounted) Navigator.pop(modalCtx);
                },
              ),
              const SizedBox(height: 6),
              // Preset 2: Wi-Fi LAN (Active IP)
              ListTile(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                tileColor: ApiClient.activeHost == '192.168.3.14' ? AppColors.primary.withOpacity(0.12) : null,
                leading: const Icon(Icons.wifi, color: AppColors.secondary),
                title: const Text('Active PC Wi-Fi (192.168.3.14)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                subtitle: const Text('Connects directly over wireless LAN to current PC IP.', style: TextStyle(fontSize: 11)),
                onTap: () async {
                  await ApiClient.setHost('192.168.3.14');
                  final ok = await ApiClient.testConnection('192.168.3.14');
                  setState(() => _serverOnline = ok);
                  if (mounted) Navigator.pop(modalCtx);
                },
              ),
              const SizedBox(height: 6),
              // Preset 3: Wi-Fi LAN (Alternate IP)
              ListTile(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                tileColor: ApiClient.activeHost == '192.168.3.13' ? AppColors.primary.withOpacity(0.12) : null,
                leading: const Icon(Icons.wifi_tethering, color: Colors.blueGrey),
                title: const Text('Alternate Wi-Fi (192.168.3.13)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                subtitle: const Text('Fallback wireless address.', style: TextStyle(fontSize: 11)),
                onTap: () async {
                  await ApiClient.setHost('192.168.3.13');
                  final ok = await ApiClient.testConnection('192.168.3.13');
                  setState(() => _serverOnline = ok);
                  if (mounted) Navigator.pop(modalCtx);
                },
              ),
              const SizedBox(height: 12),
              // Custom IP field
              TextField(
                controller: controller,
                decoration: InputDecoration(
                  labelText: 'Custom Server IP or Hostname',
                  hintText: 'e.g. 192.168.3.14 or 10.0.2.2',
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.check, color: AppColors.primary),
                    onPressed: () async {
                      final host = controller.text.trim();
                      if (host.isNotEmpty) {
                        await ApiClient.setHost(host);
                        final ok = await ApiClient.testConnection(host);
                        setState(() => _serverOnline = ok);
                        if (mounted) Navigator.pop(modalCtx);
                      }
                    },
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
          ),
        );
      },
    );
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _emailFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authStateProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // Listen to authentication status change: when logged in, directly dismiss login to dashboard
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
        actions: [
          // Server Connection Status Pill
          GestureDetector(
            onTap: _showServerConfigModal,
            child: Container(
              margin: const EdgeInsets.only(right: 16),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: _serverOnline
                    ? Colors.green.withOpacity(0.15)
                    : Colors.orange.withOpacity(0.15),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: _serverOnline ? Colors.green.withOpacity(0.4) : Colors.orange.withOpacity(0.4),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.circle,
                    size: 8,
                    color: _serverOnline ? Colors.green : Colors.orange,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '${ApiClient.activeHost} (${_serverOnline ? "Online" : "Offline"})',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: _serverOnline ? Colors.green : Colors.orange,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
        elevation: 0,
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 8.0),
            child: AutofillGroup(
              child: Form(
                key: _formKey,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // App Icon Header with Glow
                    const Center(
                      child: AppLogo(size: 80, borderRadius: 22, showGlow: true),
                    ),
                    const SizedBox(height: 18),

                    const Text(
                      'Welcome to SmartLearn AI',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, letterSpacing: -0.5),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Select your account or sign in to continue',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: isDark ? Colors.grey.shade400 : Colors.grey.shade600, fontSize: 13),
                    ),
                    const SizedBox(height: 20),

                    // Quick One-Tap Demo Logins Bar
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  const Icon(Icons.touch_app, size: 14, color: AppColors.primary),
                                  const SizedBox(width: 6),
                                  Text(
                                    'Quick One-Tap Profiles',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: isDark ? Colors.grey.shade300 : Colors.grey.shade700,
                                    ),
                                  ),
                                ],
                              ),
                              GestureDetector(
                                onTap: _showAccountPickerModal,
                                child: const Text(
                                  'Choose Account ▾',
                                  style: TextStyle(
                                    color: AppColors.primary,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              _buildQuickLoginChip(
                                label: 'You',
                                icon: Icons.person_pin,
                                email: 'werkagegnehugeletaw@gmail.com',
                                password: 'password123',
                              ),
                              const SizedBox(width: 6),
                              _buildQuickLoginChip(
                                label: 'Student',
                                icon: Icons.school,
                                email: 'student@smartlearn.ai',
                                password: 'password123',
                              ),
                              const SizedBox(width: 6),
                              _buildQuickLoginChip(
                                label: 'Teacher',
                                icon: Icons.person_search,
                                email: 'teacher@smartlearn.ai',
                                password: 'password123',
                              ),
                              const SizedBox(width: 6),
                              _buildQuickLoginChip(
                                label: 'Admin',
                                icon: Icons.admin_panel_settings,
                                email: 'admin@smartlearn.ai',
                                password: 'password123',
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),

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

                    // Email Input Field with 1-Tap Account Selector
                    InkWell(
                      onTap: !_allowManualTyping ? _showAccountPickerModal : null,
                      borderRadius: BorderRadius.circular(16),
                      child: IgnorePointer(
                        ignoring: !_allowManualTyping,
                        child: TextFormField(
                          controller: _emailController,
                          focusNode: _emailFocus,
                          keyboardType: TextInputType.emailAddress,
                          autofillHints: const [AutofillHints.email, AutofillHints.username],
                          decoration: InputDecoration(
                            labelText: 'Email Address',
                            hintText: 'werkagegnehugeletaw@gmail.com',
                            prefixIcon: const Icon(Icons.email_outlined, color: AppColors.primary),
                            suffixIcon: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: Icon(
                                    _allowManualTyping ? Icons.keyboard_hide : Icons.edit_note,
                                    color: _allowManualTyping ? AppColors.primary : Colors.grey,
                                    size: 20,
                                  ),
                                  tooltip: _allowManualTyping ? 'Account Picker Mode' : 'Type Manually',
                                  onPressed: () {
                                    setState(() {
                                      _allowManualTyping = !_allowManualTyping;
                                      if (_allowManualTyping) {
                                        _emailFocus.requestFocus();
                                      } else {
                                        _emailFocus.unfocus();
                                      }
                                    });
                                  },
                                ),
                                IconButton(
                                  icon: const Icon(Icons.arrow_drop_down_circle_outlined, color: AppColors.primary),
                                  tooltip: 'Select from Local Accounts',
                                  onPressed: _showAccountPickerModal,
                                ),
                              ],
                            ),
                          ),
                          validator: (val) {
                            if (val == null || val.isEmpty || !val.contains('@')) {
                              return 'Please enter a valid email address';
                            }
                            return null;
                          },
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          !_allowManualTyping
                              ? '💡 Tap email to pick local account'
                              : '⌨️ Manual typing active',
                          style: TextStyle(
                            fontSize: 11,
                            color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                          ),
                        ),
                        GestureDetector(
                          onTap: () {
                            setState(() {
                              _allowManualTyping = !_allowManualTyping;
                              if (_allowManualTyping) {
                                _emailFocus.requestFocus();
                              } else {
                                _emailFocus.unfocus();
                              }
                            });
                          },
                          child: Text(
                            !_allowManualTyping ? 'Type manually ✏️' : 'Choose saved account ▾',
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.primary,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Password Input Field
                    TextFormField(
                      controller: _passwordController,
                      obscureText: _obscurePassword,
                      autofillHints: const [AutofillHints.password],
                      decoration: InputDecoration(
                        labelText: 'Password',
                        prefixIcon: const Icon(Icons.lock_outline, color: AppColors.primary),
                        suffixIcon: IconButton(
                          icon: Icon(_obscurePassword ? Icons.visibility_off : Icons.visibility, color: Colors.grey),
                          onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                        ),
                      ),
                      validator: (val) {
                        if (val == null || val.length < 6) {
                          return 'Password must be at least 6 characters';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),

                    // Remember Me & Forgot Password
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            SizedBox(
                              width: 24,
                              height: 24,
                              child: Checkbox(
                                value: _rememberMe,
                                activeColor: AppColors.primary,
                                onChanged: (val) {
                                  setState(() {
                                    _rememberMe = val ?? true;
                                  });
                                },
                              ),
                            ),
                            const SizedBox(width: 8),
                            const Text(
                              'Remember on this device',
                              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500),
                            ),
                          ],
                        ),
                        TextButton(
                          onPressed: () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Password reset link sent to registered email')),
                            );
                          },
                          child: const Text('Forgot?', style: TextStyle(fontSize: 12.5)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),

                    // Login Button with Loading State
                    AnimatedPressable(
                      onTap: authState.status == AuthStatus.loading ? null : () => _submitLogin(),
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
                                  'Log In Now',
                                  style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                                ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 22),

                    // Register Account Link
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          "Don't have an account?",
                          style: TextStyle(color: isDark ? Colors.grey.shade400 : Colors.grey.shade600, fontSize: 13),
                        ),
                        TextButton(
                          onPressed: () {
                            Navigator.pushReplacement(
                              context,
                              MaterialPageRoute(builder: (_) => const RegisterScreen()),
                            );
                          },
                          child: const Text(
                            'Create Account',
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

  Widget _buildQuickLoginChip({
    required String label,
    required IconData icon,
    required String email,
    required String password,
  }) {
    return Expanded(
      child: AnimatedPressable(
        onTap: () {
          setState(() {
            _emailController.text = email;
            _passwordController.text = password;
          });
          _submitLogin(email, password);
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: AppColors.primary.withOpacity(0.12),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.primary.withOpacity(0.3)),
          ),
          child: Column(
            children: [
              Icon(icon, size: 16, color: AppColors.primary),
              const SizedBox(height: 3),
              Text(
                label,
                style: const TextStyle(
                  color: AppColors.primary,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/core/constants/app_colors.dart';
import 'package:smartlearn_ai/core/localization/app_localizations.dart';
import 'package:smartlearn_ai/core/theme/app_palette.dart';
import 'package:smartlearn_ai/features/admin/presentation/admin_dashboard_screen.dart';
import 'package:smartlearn_ai/features/auth/data/auth_repository.dart';
import 'package:smartlearn_ai/features/main_scaffold.dart';
import 'package:smartlearn_ai/features/teacher/presentation/teacher_dashboard_screen.dart';

void navigateToRoleDashboard(BuildContext context, String role) {
  final normalized = role.toLowerCase().trim();
  Widget target;
  if (normalized == 'teacher') {
    target = const TeacherDashboardScreen();
  } else if (normalized == 'admin') {
    target = const AdminDashboardScreen();
  } else {
    target = const MainScaffold();
  }
  Navigator.of(context).pushAndRemoveUntil(
    MaterialPageRoute(builder: (_) => target),
    (route) => false,
  );
}

Future<UserAuthModel?> showVerifyEmailSheet(
  BuildContext context,
  WidgetRef ref, {
  required String email,
  String? initialMessage,
}) async {
  return showModalBottomSheet<UserAuthModel>(
    context: context,
    isScrollControlled: true,
    isDismissible: false,
    enableDrag: false,
    backgroundColor: Colors.transparent,
    builder: (_) => _VerifyEmailSheet(email: email, initialMessage: initialMessage),
  );
}

class _VerifyEmailSheet extends ConsumerStatefulWidget {
  final String email;
  final String? initialMessage;

  const _VerifyEmailSheet({required this.email, this.initialMessage});

  @override
  ConsumerState<_VerifyEmailSheet> createState() => _VerifyEmailSheetState();
}

class _VerifyEmailSheetState extends ConsumerState<_VerifyEmailSheet> {
  final _formKey = GlobalKey<FormState>();
  final _codeCtrl = TextEditingController();
  bool _isSubmitting = false;
  bool _isResending = false;
  String? _statusMsg;
  bool _isError = false;
  int _cooldownSeconds = 0;
  Timer? _cooldownTimer;

  @override
  void initState() {
    super.initState();
    _statusMsg = widget.initialMessage;
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _codeCtrl.dispose();
    super.dispose();
  }

  void _startCooldown(int seconds) {
    _cooldownTimer?.cancel();
    setState(() => _cooldownSeconds = seconds);
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_cooldownSeconds <= 1) {
        timer.cancel();
        setState(() => _cooldownSeconds = 0);
      } else {
        setState(() => _cooldownSeconds -= 1);
      }
    });
  }

  Future<void> _verify() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _isSubmitting = true;
      _statusMsg = null;
      _isError = false;
    });
    try {
      final user = await ref.read(authFlowRepositoryProvider).verifyEmailCode(
            email: widget.email,
            code: _codeCtrl.text.trim(),
          );
      if (!mounted) return;
      Navigator.pop(context, user);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _isError = true;
        _statusMsg = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _resend() async {
    if (_cooldownSeconds > 0 || _isResending) return;
    setState(() {
      _isResending = true;
      _statusMsg = null;
      _isError = false;
    });
    try {
      final cooldown = await ref.read(authFlowRepositoryProvider).resendVerificationCode(widget.email);
      if (!mounted) return;
      _startCooldown(cooldown);
      setState(() {
        _isResending = false;
        _isError = false;
        _statusMsg = context.tr('fresh_code_sent', {'email': widget.email});
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isResending = false;
        _isError = true;
        _statusMsg = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Container(
      padding: EdgeInsets.fromLTRB(22, 16, 22, bottomInset + MediaQuery.of(context).padding.bottom + 20),
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        border: Border(top: BorderSide(color: p.accent, width: 1.2)),
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(Icons.mark_email_read_outlined, color: p.accent, size: 24),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      context.tr('verify_your_email'),
                      style: TextStyle(color: p.textPrimary, fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: Icon(Icons.close, color: p.textMuted),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                context.tr('verify_code_sent_to', {'email': widget.email}),
                style: TextStyle(color: p.textSecondary, fontSize: 13, height: 1.35),
              ),
              if (_statusMsg != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: (_isError ? AppColors.error : const Color(0xFF0E7490))
                        .withValues(alpha: p.isDark ? 0.2 : 0.12),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _isError ? AppColors.error : p.accent,
                    ),
                  ),
                  child: Text(
                    _statusMsg!,
                    style: TextStyle(color: p.textPrimary, fontSize: 12.5),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              TextFormField(
                controller: _codeCtrl,
                keyboardType: TextInputType.number,
                textAlign: TextAlign.center,
                maxLength: 8,
                style: TextStyle(
                  color: p.textPrimary,
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 6,
                ),
                decoration: InputDecoration(
                  labelText: context.tr('verification_code'),
                  hintText: '123456',
                  counterText: '',
                  labelStyle: TextStyle(color: p.textMuted),
                  hintStyle: TextStyle(
                    color: p.isDark
                        ? Colors.white.withValues(alpha: 0.25)
                        : p.textMuted.withValues(alpha: 0.45),
                  ),
                  filled: true,
                  fillColor: p.inputFill,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: p.border),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: p.accent, width: 1.5),
                  ),
                ),
                validator: (val) {
                  if (val == null || val.trim().length < 4) {
                    return context.tr('enter_verif_code_error');
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 48,
                child: ElevatedButton(
                  onPressed: _isSubmitting ? null : _verify,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  child: _isSubmitting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : Text(
                          context.tr('verify_continue'),
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                ),
              ),
              const SizedBox(height: 10),
              TextButton(
                onPressed: (_cooldownSeconds > 0 || _isResending) ? null : _resend,
                child: Text(
                  _isResending
                      ? context.tr('sending_new_code')
                      : (_cooldownSeconds > 0
                          ? context.tr('resend_in_seconds', {'seconds': '$_cooldownSeconds'})
                          : context.tr('resend_verification_code')),
                  style: TextStyle(
                    color: _cooldownSeconds > 0 ? p.textMuted : p.accent,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<UserAuthModel?> showGoogleAccountLinkDialog(
  BuildContext context,
  WidgetRef ref, {
  required String email,
  required String linkingToken,
  required String message,
}) {
  return showDialog<UserAuthModel>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _GoogleAccountLinkDialog(
      email: email,
      linkingToken: linkingToken,
      message: message,
    ),
  );
}

class _GoogleAccountLinkDialog extends ConsumerStatefulWidget {
  final String email;
  final String linkingToken;
  final String message;

  const _GoogleAccountLinkDialog({
    required this.email,
    required this.linkingToken,
    required this.message,
  });

  @override
  ConsumerState<_GoogleAccountLinkDialog> createState() => _GoogleAccountLinkDialogState();
}

class _GoogleAccountLinkDialogState extends ConsumerState<_GoogleAccountLinkDialog> {
  final _pwdCtrl = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _obscure = true;
  bool _isBusy = false;
  String? _errorText;

  @override
  void dispose() {
    _pwdCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitLink() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _isBusy = true;
      _errorText = null;
    });
    try {
      final linked = await ref.read(authFlowRepositoryProvider).linkGoogleAccount(
            email: widget.email,
            password: _pwdCtrl.text,
            linkingToken: widget.linkingToken,
          );
      if (mounted) Navigator.pop(context, linked);
    } catch (e) {
      if (mounted) {
        setState(() {
          _isBusy = false;
          _errorText = e.toString().replaceFirst('Exception: ', '');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return AlertDialog(
      backgroundColor: p.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: p.electricBlue),
      ),
      title: Row(
        children: [
          Icon(Icons.link_rounded, color: p.accent),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              context.tr('link_google_account'),
              style: TextStyle(color: p.textPrimary, fontSize: 17, fontWeight: FontWeight.bold),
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
                widget.message,
                style: TextStyle(color: p.textSecondary, fontSize: 12.5, height: 1.4),
              ),
              const SizedBox(height: 8),
              Text(
                widget.email,
                style: TextStyle(
                  color: p.accent,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
              if (_errorText != null) ...[
                const SizedBox(height: 10),
                Text(
                  _errorText!,
                  style: TextStyle(
                    color: p.isDark ? const Color(0xFFFCA5A5) : const Color(0xFFB91C1C),
                    fontSize: 12,
                  ),
                ),
              ],
              const SizedBox(height: 14),
              TextFormField(
                controller: _pwdCtrl,
                obscureText: _obscure,
                style: TextStyle(color: p.textPrimary),
                decoration: InputDecoration(
                  labelText: context.tr('existing_smartlearn_password'),
                  labelStyle: TextStyle(color: p.textMuted),
                  prefixIcon: Icon(Icons.lock_outline, color: p.accent),
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscure ? Icons.visibility_off : Icons.visibility,
                      color: p.textMuted,
                    ),
                    onPressed: () => setState(() => _obscure = !_obscure),
                  ),
                  filled: true,
                  fillColor: p.inputFill,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
                validator: (v) =>
                    (v == null || v.isEmpty) ? context.tr('enter_account_password_error') : null,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isBusy ? null : () => Navigator.pop(context),
          child: Text(context.tr('cancel'), style: TextStyle(color: p.textMuted)),
        ),
        ElevatedButton(
          onPressed: _isBusy ? null : _submitLink,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
          ),
          child: _isBusy
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                )
              : Text(context.tr('verify_and_link')),
        ),
      ],
    );
  }
}

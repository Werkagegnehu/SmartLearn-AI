import 'package:flutter/material.dart';
import 'package:smartlearn_ai/features/teacher/presentation/teacher_public_profile_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:smartlearn_ai/core/constants/app_colors.dart';
import 'package:smartlearn_ai/core/localization/app_localizations.dart';
import 'package:smartlearn_ai/core/theme/app_palette.dart';
import 'package:smartlearn_ai/core/widgets/user_avatar.dart';
import 'package:smartlearn_ai/features/auth/presentation/auth_provider.dart';
import 'package:smartlearn_ai/features/messages/data/messaging_models.dart';
import 'package:smartlearn_ai/features/messages/data/messaging_repository.dart';
import 'package:smartlearn_ai/features/messages/presentation/notifications_privacy_sheets.dart';

class FindConnectScreen extends ConsumerStatefulWidget {
  final Future<void> Function(ConversationSummaryModel conversation) onConversationStarted;

  const FindConnectScreen({super.key, required this.onConversationStarted});

  @override
  ConsumerState<FindConnectScreen> createState() => _FindConnectScreenState();
}

class _FindConnectScreenState extends ConsumerState<FindConnectScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  final TextEditingController _deptFilterCtrl = TextEditingController();
  final TextEditingController _instFilterCtrl = TextEditingController();

  String _mode = 'teachers'; // teachers, username, email_phone, students
  bool _isLoading = false;
  String? _errorMessage;
  List<ChatUserSummary> _results = const [];

  @override
  void initState() {
    super.initState();
    _loadInitialDirectory();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _deptFilterCtrl.dispose();
    _instFilterCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadInitialDirectory() async {
    await _runQuery();
  }

  Future<void> _runQuery() async {
    final repo = ref.read(messagingRepositoryProvider);
    final q = _searchCtrl.text.trim();

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      List<ChatUserSummary> list;
      final isExplicitUsername = q.startsWith('@') || q.startsWith('smartlearn://') || q.startsWith('http://') || q.startsWith('https://');

      if (isExplicitUsername || _mode == 'username') {
        if (q.isEmpty) {
          list = const [];
        } else if (q.startsWith('smartlearn://') || q.startsWith('http://') || q.startsWith('https://')) {
          final user = await repo.resolveInvite(q);
          list = [user];
        } else {
          list = await repo.searchUsers(query: q, mode: 'username');
          // If no match by exact/partial username, try name search fallback
          if (list.isEmpty) {
            final fallbackTerm = q.replaceFirst('@', '').trim();
            if (fallbackTerm.length >= 2) {
              list = await repo.searchUsers(query: fallbackTerm, mode: 'name');
            }
          }
        }
      } else if (_mode == 'teachers') {
        list = await repo.listTeacherDirectory(
          query: q,
          institution: _instFilterCtrl.text.trim(),
          department: _deptFilterCtrl.text.trim(),
        );
        // Fallback: if teacher directory found nothing and query was entered, also check usernames and people
        if (list.isEmpty && q.isNotEmpty && q.length >= 2) {
          list = await repo.searchUsers(query: q, mode: 'username');
          if (list.isEmpty) {
            list = await repo.searchUsers(query: q, mode: 'name');
          }
        }
      } else if (_mode == 'people') {
        list = await repo.searchUsers(query: q, mode: 'name');
        if (list.isEmpty && q.isNotEmpty && q.length >= 2) {
          list = await repo.searchUsers(query: q, mode: 'username');
        }
      } else if (_mode == 'students') {
        list = await repo.listAuthorizedStudentDirectory(query: q);
        if (list.isEmpty && q.isNotEmpty && q.length >= 2) {
          list = await repo.searchUsers(query: q, mode: 'username');
        }
      } else {
        if (q.length < 3) {
          list = const [];
        } else {
          final lookupMode = q.contains('@') ? 'email' : 'phone';
          list = await repo.searchUsers(query: q, mode: lookupMode);
        }
      }
      if (!mounted) return;
      setState(() {
        _results = list;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _results = const [];
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _startDirectChat(ChatUserSummary user) async {
    try {
      final conv = await ref
          .read(messagingRepositoryProvider)
          .createOrGetDirectConversation(targetUserId: user.id);
      if (!mounted) return;
      Navigator.pop(context);
      await widget.onConversationStarted(conv);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  Future<void> _showTeacherFilterDialog() async {
    await showDialog<void>(
      context: context,
      builder: (ctx) {
        final p = AppPalette.of(ctx);
        return AlertDialog(
          backgroundColor: p.card,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Text(ctx.tr('filter_teacher_directory'), style: TextStyle(color: p.textPrimary)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _instFilterCtrl,
                style: TextStyle(color: p.textPrimary),
                decoration: InputDecoration(
                  labelText: ctx.tr('institution_example_hint'),
                  labelStyle: TextStyle(color: p.textMuted),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _deptFilterCtrl,
                style: TextStyle(color: p.textPrimary),
                decoration: InputDecoration(
                  labelText: ctx.tr('dept_subject_example_hint'),
                  labelStyle: TextStyle(color: p.textMuted),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                _instFilterCtrl.clear();
                _deptFilterCtrl.clear();
                Navigator.pop(ctx);
                _runQuery();
              },
              child: Text(ctx.tr('clear_btn'), style: TextStyle(color: p.textMuted)),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(ctx);
                _runQuery();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: p.electricBlue,
                foregroundColor: Colors.white,
              ),
              child: Text(ctx.tr('apply_btn')),
            ),
          ],
        );
      },
    );
  }

  Future<void> _showQrInviteSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _UsernameQrInviteSheet(),
    );
  }

  Future<void> _showCreateClassGroupSheet() async {
    final created = await showModalBottomSheet<ConversationSummaryModel>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _CreateClassGroupSheet(),
    );
    if (created != null && mounted) {
      Navigator.pop(context);
      await widget.onConversationStarted(created);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final me = ref.watch(authStateProvider).user;
    final isTeacher = me?.role == 'teacher' || me?.role == 'admin';

    return Scaffold(
      backgroundColor: p.bgTop,
      appBar: AppBar(
        backgroundColor: p.isDark ? const Color(0xFF081432) : Colors.white,
        foregroundColor: p.textPrimary,
        elevation: 0,
        title: Text(
          context.tr('find_and_connect'),
          style: TextStyle(color: p.textPrimary, fontWeight: FontWeight.bold, fontSize: 18),
        ),
        actions: [
          IconButton(
            tooltip: context.tr('my_qr_invite_link'),
            onPressed: _showQrInviteSheet,
            icon: Icon(Icons.qr_code_2_rounded, color: p.accent),
          ),
          if (isTeacher)
            IconButton(
              tooltip: context.tr('create_class_group'),
              onPressed: _showCreateClassGroupSheet,
              icon: Icon(Icons.group_add_rounded, color: p.textPrimary),
            ),
          IconButton(
            tooltip: context.tr('discovery_privacy'),
            onPressed: () => showMessagingPrivacySheet(context, ref),
            icon: Icon(Icons.shield_outlined, color: p.textMuted),
          ),
        ],
      ),
      body: Column(
        children: [
          // Single Search Field
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            child: TextField(
              controller: _searchCtrl,
              onSubmitted: (_) => _runQuery(),
              style: TextStyle(color: p.textPrimary, fontSize: 14),
              decoration: InputDecoration(
                hintText: _hintForMode(),
                hintStyle: TextStyle(color: p.textMuted, fontSize: 13),
                prefixIcon: Icon(Icons.search_rounded, color: p.accent),
                suffixIcon: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_mode == 'teachers')
                      IconButton(
                        tooltip: context.tr('filter_inst_subject'),
                        icon: Icon(Icons.filter_list_rounded, color: p.textMuted),
                        onPressed: _showTeacherFilterDialog,
                      ),
                    IconButton(
                      tooltip: context.tr('search'),
                      icon: Icon(Icons.arrow_forward_rounded, color: p.accent),
                      onPressed: _runQuery,
                    ),
                  ],
                ),
                filled: true,
                fillColor: p.card,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(color: p.border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(color: p.border),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(color: p.accent),
                ),
              ),
            ),
          ),

          // Discovery Modes
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Row(
              children: [
                _buildModeChip('teachers', context.tr('teachers_directory'), Icons.co_present_rounded),
                const SizedBox(width: 8),
                _buildModeChip('people', 'Students & Teachers', Icons.people_alt_rounded),
                const SizedBox(width: 8),
                _buildModeChip('username', context.tr('exact_username_invite'), Icons.alternate_email_rounded),
                const SizedBox(width: 8),
                _buildModeChip('email_phone', context.tr('opt_in_email_phone'), Icons.contact_mail_outlined),
                if (isTeacher) ...[
                  const SizedBox(width: 8),
                  _buildModeChip('students', context.tr('my_students'), Icons.school_rounded),
                ],
              ],
            ),
          ),

          if (_errorMessage != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Text(
                _errorMessage!,
                style: const TextStyle(color: Colors.redAccent, fontSize: 12.5),
              ),
            ),

          Expanded(
            child: _isLoading
                ? Center(child: CircularProgressIndicator(color: p.accent))
                : _results.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            _emptyMessageForMode(),
                            textAlign: TextAlign.center,
                            style: TextStyle(color: p.textMuted, fontSize: 13.5, height: 1.45),
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                        itemCount: _results.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (_, idx) => _buildUserTile(_results[idx]),
                      ),
          ),
        ],
      ),
    );
  }

  String _hintForMode() {
    switch (_mode) {
      case 'people':
        return 'Search students or teachers by name or @username';
      case 'username':
        return context.tr('hint_username');
      case 'email_phone':
        return context.tr('hint_email_phone');
      case 'students':
        return context.tr('hint_students');
      default:
        return context.tr('hint_teachers');
    }
  }

  String _emptyMessageForMode() {
    switch (_mode) {
      case 'people':
        return 'No students or teachers matched your search yet.';
      case 'username':
        return context.tr('empty_username');
      case 'email_phone':
        return context.tr('empty_email_phone');
      case 'students':
        return context.tr('empty_students');
      default:
        return context.tr('empty_teachers');
    }
  }

  Widget _buildModeChip(String id, String label, IconData icon) {
    final p = AppPalette.of(context);
    final selected = _mode == id;
    return GestureDetector(
      onTap: () {
        setState(() {
          _mode = id;
          _results = const [];
          _errorMessage = null;
        });
        if (id == 'teachers' || id == 'students' || id == 'people') {
          _runQuery();
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
        decoration: BoxDecoration(
          gradient: selected
              ? const LinearGradient(colors: [Color(0xFF2563EB), Color(0xFF7C3AED)])
              : null,
          color: selected ? null : p.card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? p.accent : p.border,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: selected ? Colors.white : p.textMuted),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: selected ? Colors.white : p.textSecondary,
                fontSize: 12.5,
                fontWeight: selected ? FontWeight.bold : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUserTile(ChatUserSummary user) {
    final p = AppPalette.of(context);
    final isTeacher = user.role == 'teacher';
    final badgeColor = isTeacher ? const Color(0xFF7C3AED) : const Color(0xFF0891B2);
    final subtitleParts = <String>[
      if (user.username != null && user.username!.isNotEmpty) '@${user.username}',
      if (user.department != null && user.department!.isNotEmpty) user.department!,
      if (user.institution != null && user.institution!.isNotEmpty) user.institution!,
    ];

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: p.border),
      ),
      child: Row(
        children: [
          Stack(
            children: [
              SmartUserAvatar(
                avatarUrl: user.avatarUrl,
                fullName: user.fullName,
                size: 48,
                backgroundColor: badgeColor.withValues(alpha: p.isDark ? 0.25 : 0.14),
                textColor: p.isDark ? Colors.white : badgeColor,
                fontSize: 18,
              ),
              if (user.isOnline)
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      color: const Color(0xFF22C55E),
                      shape: BoxShape.circle,
                      border: Border.all(color: p.card, width: 2),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        user.fullName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: p.textPrimary,
                          fontWeight: FontWeight.bold,
                          fontSize: 14.5,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: badgeColor.withValues(alpha: p.isDark ? 0.2 : 0.12),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: badgeColor.withValues(alpha: 0.45)),
                      ),
                      child: Text(
                        context.trLabel(user.roleDisplay),
                        style: TextStyle(
                          color: p.isDark ? Colors.white : badgeColor,
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                if (subtitleParts.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    subtitleParts.join(' • '),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: p.textMuted, fontSize: 12),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (isTeacher)
            IconButton(
              tooltip: 'Teacher Profile',
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => TeacherPublicProfileScreen(
                      teacherId: user.id,
                      initialName: user.fullName,
                    ),
                  ),
                );
              },
              icon: Icon(Icons.verified_user_outlined, color: p.accent, size: 20),
            ),
          ElevatedButton(
            onPressed: () => _startDirectChat(user),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF2563EB),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: Text(context.tr('connect_btn'), style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }
}

class _UsernameQrInviteSheet extends ConsumerStatefulWidget {
  const _UsernameQrInviteSheet();

  @override
  ConsumerState<_UsernameQrInviteSheet> createState() => _UsernameQrInviteSheetState();
}

class _UsernameQrInviteSheetState extends ConsumerState<_UsernameQrInviteSheet> {
  final _usernameCtrl = TextEditingController();
  bool _loading = true;
  bool _saving = false;
  String? _username;
  String? _inviteLink;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _usernameCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final res = await ref.read(messagingRepositoryProvider).getMyInvite();
      if (!mounted) return;
      setState(() {
        _username = res.username;
        _inviteLink = res.inviteLink;
        _usernameCtrl.text = res.username ?? '';
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _claimUsername() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final res = await ref.read(messagingRepositoryProvider).claimUsername(_usernameCtrl.text.trim());
      if (!mounted) return;
      setState(() {
        _saving = false;
        _username = res.username;
        _inviteLink = res.inviteLink;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Container(
      padding: EdgeInsets.fromLTRB(
        20,
        16,
        20,
        MediaQuery.of(context).viewInsets.bottom + MediaQuery.of(context).padding.bottom + 20,
      ),
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        border: Border(top: BorderSide(color: p.accent, width: 1.2)),
      ),
      child: _loading
          ? SizedBox(
              height: 180,
              child: Center(child: CircularProgressIndicator(color: p.accent)),
            )
          : SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Icon(Icons.qr_code_2_rounded, color: p.accent),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          context.tr('share_qr_link'),
                          style: TextStyle(color: p.textPrimary, fontSize: 17, fontWeight: FontWeight.bold),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: Icon(Icons.close, color: p.textMuted),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (_inviteLink != null) ...[
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        border: p.isDark ? null : Border.all(color: p.border),
                      ),
                      child: QrImageView(
                        data: _inviteLink!,
                        version: QrVersions.auto,
                        size: 165,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      '@$_username',
                      style: TextStyle(
                        color: p.accent,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                      decoration: BoxDecoration(
                        color: p.inputFill,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: p.border),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              _inviteLink!,
                              style: TextStyle(color: p.textSecondary, fontSize: 12.5),
                            ),
                          ),
                          IconButton(
                            tooltip: context.tr('copy_invite_link'),
                            onPressed: () {
                              Clipboard.setData(ClipboardData(text: _inviteLink!));
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(context.tr('invite_link_copied'))),
                              );
                            },
                            icon: Icon(Icons.copy_rounded, color: p.accent, size: 18),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                  ] else
                    Text(
                      context.tr('choose_username_qr_desc'),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: p.textSecondary, fontSize: 13),
                    ),
                  if (_error != null) ...[
                    const SizedBox(height: 8),
                    Text(_error!, style: const TextStyle(color: Colors.redAccent, fontSize: 12.5)),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _usernameCtrl,
                          style: TextStyle(color: p.textPrimary),
                          decoration: InputDecoration(
                            prefixText: '@',
                            prefixStyle: TextStyle(color: p.accent),
                            labelText: _username == null ? context.tr('set_username') : context.tr('update_username'),
                            labelStyle: TextStyle(color: p.textMuted),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      ElevatedButton(
                        onPressed: _saving ? null : _claimUsername,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
                        ),
                        child: _saving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                              )
                            : Text(context.tr('save')),
                      ),
                    ],
                  ),
                ],
              ),
            ),
    );
  }
}

class _CreateClassGroupSheet extends ConsumerStatefulWidget {
  const _CreateClassGroupSheet();

  @override
  ConsumerState<_CreateClassGroupSheet> createState() => _CreateClassGroupSheetState();
}

class _CreateClassGroupSheetState extends ConsumerState<_CreateClassGroupSheet> {
  final _titleCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  bool _loadingStudents = true;
  bool _creating = false;
  List<ChatUserSummary> _students = const [];
  final Set<int> _selectedIds = {};
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadStudents();
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadStudents() async {
    try {
      final list = await ref.read(messagingRepositoryProvider).listAuthorizedStudentDirectory();
      if (mounted) {
        setState(() {
          _students = list;
          _loadingStudents = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loadingStudents = false;
          _error = e.toString().replaceFirst('Exception: ', '');
        });
      }
    }
  }

  Future<void> _createGroup() async {
    if (_titleCtrl.text.trim().length < 2) {
      setState(() => _error = context.tr('enter_group_name_err'));
      return;
    }
    setState(() {
      _creating = true;
      _error = null;
    });
    try {
      final conv = await ref.read(messagingRepositoryProvider).createGroupConversation(
            title: _titleCtrl.text.trim(),
            description: _descCtrl.text.trim(),
            memberUserIds: _selectedIds.toList(),
          );
      if (mounted) Navigator.pop(context, conv);
    } catch (e) {
      if (mounted) {
        setState(() {
          _creating = false;
          _error = e.toString().replaceFirst('Exception: ', '');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.85),
      padding: EdgeInsets.fromLTRB(
        18,
        14,
        18,
        MediaQuery.of(context).viewInsets.bottom + MediaQuery.of(context).padding.bottom + 16,
      ),
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        border: Border(top: BorderSide(color: p.accent, width: 1.2)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(Icons.groups_rounded, color: p.accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  context.tr('create_auth_class_group'),
                  style: TextStyle(color: p.textPrimary, fontSize: 17, fontWeight: FontWeight.bold),
                ),
              ),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: Icon(Icons.close, color: p.textMuted),
              ),
            ],
          ),
          TextField(
            controller: _titleCtrl,
            style: TextStyle(color: p.textPrimary),
            decoration: InputDecoration(
              labelText: context.tr('class_group_title'),
              labelStyle: TextStyle(color: p.textMuted),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _descCtrl,
            style: TextStyle(color: p.textPrimary),
            decoration: InputDecoration(
              labelText: context.tr('desc_optional'),
              labelStyle: TextStyle(color: p.textMuted),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              context.tr('select_enrolled_students'),
              style: TextStyle(color: p.textSecondary, fontWeight: FontWeight.w600, fontSize: 13),
            ),
          ),
          const SizedBox(height: 8),
          if (_error != null)
            Text(_error!, style: const TextStyle(color: Colors.redAccent, fontSize: 12)),
          Flexible(
            child: _loadingStudents
                ? const Center(child: CircularProgressIndicator())
                : _students.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.all(20),
                        child: Text(
                          context.tr('no_auth_students_yet'),
                          textAlign: TextAlign.center,
                          style: TextStyle(color: p.textMuted, fontSize: 12.5),
                        ),
                      )
                    : ListView.builder(
                        shrinkWrap: true,
                        itemCount: _students.length,
                        itemBuilder: (_, idx) {
                          final st = _students[idx];
                          final checked = _selectedIds.contains(st.id);
                          return CheckboxListTile(
                            activeColor: p.accent,
                            value: checked,
                            onChanged: (v) {
                              setState(() {
                                if (v == true) {
                                  _selectedIds.add(st.id);
                                } else {
                                  _selectedIds.remove(st.id);
                                }
                              });
                            },
                            title: Text(st.fullName, style: TextStyle(color: p.textPrimary, fontSize: 14)),
                            subtitle: Text(
                              st.department ?? st.institution ?? context.tr('student'),
                              style: TextStyle(color: p.textMuted, fontSize: 12),
                            ),
                          );
                        },
                      ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _creating ? null : _createGroup,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2563EB),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              child: _creating
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : Text(context.tr('create_private_group'), style: const TextStyle(fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
    );
  }
}

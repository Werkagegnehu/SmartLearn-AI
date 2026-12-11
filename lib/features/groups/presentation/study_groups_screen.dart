import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/core/theme/app_palette.dart';
import 'package:smartlearn_ai/features/auth/presentation/auth_provider.dart';
import 'package:smartlearn_ai/features/groups/data/study_group_repository.dart';
import 'package:smartlearn_ai/features/groups/presentation/study_group_detail_screen.dart';
import 'package:smartlearn_ai/features/messages/data/messaging_models.dart';
import 'package:smartlearn_ai/features/messages/presentation/chat_screen.dart';
import 'package:smartlearn_ai/features/teacher/data/teacher_repository.dart';

class StudyGroupsScreen extends ConsumerStatefulWidget {
  const StudyGroupsScreen({super.key});

  @override
  ConsumerState<StudyGroupsScreen> createState() => _StudyGroupsScreenState();
}

class _StudyGroupsScreenState extends ConsumerState<StudyGroupsScreen> {
  List<StudyGroupSummary> _groups = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await ref.read(studyGroupRepositoryProvider).listGroups();
      if (!mounted) return;
      setState(() {
        _groups = list;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  Future<void> _showJoinByCodeDialog() async {
    final result = await showDialog<StudyGroupSummary>(
      context: context,
      builder: (_) => const _JoinGroupByCodeDialog(),
    );
    if (result != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result.myStatus == 'active'
                ? 'Joined "${result.name}"!'
                : 'Join request sent to "${result.name}" for teacher approval.',
          ),
          backgroundColor: Colors.green,
        ),
      );
      _load();
    }
  }

  Future<void> _showCreateGroupModal() async {
    List<Map<String, dynamic>> assignedCourses = [];
    try {
      assignedCourses = await ref.read(teacherRepositoryProvider).getMyAssignedCourses();
    } catch (_) {}
    if (!mounted) return;

    final created = await showModalBottomSheet<StudyGroupSummary>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _CreateStudyGroupSheet(assignedCourses: assignedCourses),
    );
    if (created != null && mounted) {
      final codeHint = created.activeInviteCode != null ? ' • Invite code: ${created.activeInviteCode}' : '';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Created "${created.name}"$codeHint'),
          backgroundColor: Colors.green,
        ),
      );
      _load();
    }
  }

  void _openChat(StudyGroupSummary g) {
    final conv = ConversationSummaryModel(
      id: g.conversationId,
      kind: 'group',
      title: g.name,
      description: g.description,
      courseId: g.courseId,
      participantsCount: g.membersCount,
      unreadCount: g.unreadCount,
    );
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ChatScreen(conversation: conv, studyGroupId: g.id)),
    ).then((_) => _load());
  }

  void _openGroupDetail(StudyGroupSummary g) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => StudyGroupDetailScreen(groupId: g.id)),
    ).then((_) => _load());
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final user = ref.watch(authStateProvider).user;
    final canCreate =
        user != null && (user.role == 'admin' || (user.role == 'teacher' && user.verificationStatus == 'APPROVED'));

    return Scaffold(
      backgroundColor: p.bgTop,
      appBar: AppBar(
        title: const Text('Private Study Groups'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            key: const Key('appbar_join_invite_btn'),
            tooltip: 'Join with Invite Code',
            onPressed: _showJoinByCodeDialog,
            icon: const Icon(Icons.vpn_key_rounded),
          ),
        ],
      ),
      floatingActionButton: canCreate
          ? FloatingActionButton.extended(
              key: const Key('create_study_group_fab'),
              onPressed: _showCreateGroupModal,
              icon: const Icon(Icons.group_add_rounded),
              label: const Text('New Group'),
            )
          : null,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _load,
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(_error!, textAlign: TextAlign.center, style: TextStyle(color: p.textPrimary)),
                            const SizedBox(height: 12),
                            ElevatedButton(onPressed: _load, child: const Text('Retry')),
                          ],
                        ),
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 92),
                      children: [
                        // Prominent Invite Code Entry Banner for students & co-teachers
                        Material(
                          color: p.card,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                            side: BorderSide(color: p.accent.withValues(alpha: 0.35)),
                          ),
                          child: InkWell(
                            key: const Key('join_group_code_banner'),
                            borderRadius: BorderRadius.circular(16),
                            onTap: _showJoinByCodeDialog,
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    backgroundColor: p.accent.withValues(alpha: 0.16),
                                    child: Icon(Icons.vpn_key_rounded, color: p.accent),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Enter Group Invitation Code',
                                          style: TextStyle(color: p.textPrimary, fontWeight: FontWeight.bold, fontSize: 14.5),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          'Have a code (e.g. SLG-...) from your teacher? Tap here to join.',
                                          style: TextStyle(color: p.textMuted, fontSize: 12),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  const Icon(Icons.arrow_forward_ios_rounded, size: 16),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        if (_groups.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 42, horizontal: 16),
                            child: Column(
                              children: [
                                Icon(Icons.groups_2_outlined, size: 60, color: p.textMuted),
                                const SizedBox(height: 14),
                                Text(
                                  'No Private Study Groups Yet',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: p.textPrimary,
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  canCreate
                                      ? 'Create a study group to share an invitation code or add students directly.'
                                      : 'Ask your teacher for an invitation code (SLG-...) or have them add you directly to their group.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: p.textSecondary, height: 1.5),
                                ),
                                const SizedBox(height: 18),
                                Wrap(
                                  spacing: 10,
                                  runSpacing: 10,
                                  alignment: WrapAlignment.center,
                                  children: [
                                    OutlinedButton.icon(
                                      key: const Key('empty_join_code_btn'),
                                      onPressed: _showJoinByCodeDialog,
                                      icon: const Icon(Icons.vpn_key_rounded),
                                      label: const Text('Join with Invite Code'),
                                    ),
                                    if (canCreate)
                                      ElevatedButton.icon(
                                        key: const Key('empty_create_group_btn'),
                                        onPressed: _showCreateGroupModal,
                                        icon: const Icon(Icons.group_add_rounded),
                                        label: const Text('Create Teacher Group'),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          )
                        else
                          ..._groups.map((g) {
                            final isPending = g.myStatus == 'pending';
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: Material(
                                color: p.card,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                  side: BorderSide(color: p.border),
                                ),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(16),
                                  onTap: isPending
                                      ? () {
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            const SnackBar(
                                              content: Text('Waiting for the group teacher to approve your join request.'),
                                            ),
                                          );
                                        }
                                      : () => _openChat(g),
                                  child: Padding(
                                    padding: const EdgeInsets.all(14),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            CircleAvatar(
                                              backgroundColor: p.accent.withValues(alpha: 0.16),
                                              child: Text(
                                                g.name.isNotEmpty ? g.name[0].toUpperCase() : 'G',
                                                style: TextStyle(color: p.accent, fontWeight: FontWeight.bold),
                                              ),
                                            ),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Row(
                                                    children: [
                                                      Expanded(
                                                        child: Text(
                                                          g.name,
                                                          maxLines: 1,
                                                          overflow: TextOverflow.ellipsis,
                                                          style: TextStyle(
                                                            color: p.textPrimary,
                                                            fontWeight: FontWeight.bold,
                                                            fontSize: 15.5,
                                                          ),
                                                        ),
                                                      ),
                                                      const SizedBox(width: 6),
                                                      const Icon(Icons.lock_outline_rounded, size: 14, color: Colors.amber),
                                                    ],
                                                  ),
                                                  const SizedBox(height: 3),
                                                  Text(
                                                    '${g.courseTitle ?? 'General Teacher Group'} • ${g.membersCount} members${isPending ? ' • Awaiting Approval' : ''}',
                                                    style: TextStyle(color: p.textMuted, fontSize: 12),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            if (g.pendingRequestsCount > 0 && g.isModerator)
                                              Container(
                                                margin: const EdgeInsets.only(right: 4),
                                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                                decoration: BoxDecoration(
                                                  color: Colors.orange.withValues(alpha: 0.2),
                                                  borderRadius: BorderRadius.circular(10),
                                                ),
                                                child: Text(
                                                  '${g.pendingRequestsCount} req',
                                                  style: const TextStyle(color: Colors.orange, fontSize: 11, fontWeight: FontWeight.bold),
                                                ),
                                              ),
                                            IconButton(
                                              key: Key('group_info_btn_${g.id}'),
                                              tooltip: g.isModerator ? 'Manage Members & Invites' : 'Group Details',
                                              icon: Icon(Icons.info_outline_rounded, color: p.accent),
                                              onPressed: isPending ? null : () => _openGroupDetail(g),
                                            ),
                                          ],
                                        ),
                                        if (g.isModerator && (g.activeInviteCode ?? '').isNotEmpty) ...[
                                          const SizedBox(height: 8),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                            decoration: BoxDecoration(
                                              color: p.accent.withValues(alpha: 0.08),
                                              borderRadius: BorderRadius.circular(10),
                                            ),
                                            child: Row(
                                              children: [
                                                Icon(Icons.vpn_key_outlined, size: 15, color: p.accent),
                                                const SizedBox(width: 6),
                                                Expanded(
                                                  child: Text(
                                                    'Code: ${g.activeInviteCode}',
                                                    overflow: TextOverflow.ellipsis,
                                                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: p.textPrimary),
                                                  ),
                                                ),
                                                TextButton.icon(
                                                  key: Key('copy_invite_code_${g.id}'),
                                                  style: TextButton.styleFrom(
                                                    visualDensity: VisualDensity.compact,
                                                    padding: const EdgeInsets.symmetric(horizontal: 8),
                                                  ),
                                                  icon: const Icon(Icons.copy_rounded, size: 14),
                                                  label: const Text('Copy'),
                                                  onPressed: () {
                                                    Clipboard.setData(ClipboardData(text: g.activeInviteCode!));
                                                    ScaffoldMessenger.of(context).showSnackBar(
                                                      SnackBar(content: Text('Copied code: ${g.activeInviteCode}')),
                                                    );
                                                  },
                                                ),
                                                TextButton.icon(
                                                  key: Key('manage_members_btn_${g.id}'),
                                                  style: TextButton.styleFrom(
                                                    visualDensity: VisualDensity.compact,
                                                    padding: const EdgeInsets.symmetric(horizontal: 8),
                                                  ),
                                                  icon: const Icon(Icons.person_add_alt_1_rounded, size: 14),
                                                  label: const Text('Members'),
                                                  onPressed: () => _openGroupDetail(g),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }),
                      ],
                    ),
        ),
      ),
    );
  }
}

class _JoinGroupByCodeDialog extends ConsumerStatefulWidget {
  const _JoinGroupByCodeDialog();

  @override
  ConsumerState<_JoinGroupByCodeDialog> createState() => _JoinGroupByCodeDialogState();
}

class _JoinGroupByCodeDialogState extends ConsumerState<_JoinGroupByCodeDialog> {
  final TextEditingController _codeCtrl = TextEditingController();
  bool _submitting = false;
  String? _errorText;

  @override
  void dispose() {
    _codeCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final raw = _codeCtrl.text.trim();
    if (raw.length < 4) {
      setState(() => _errorText = 'Enter a valid invitation code (at least 4 characters).');
      return;
    }
    setState(() {
      _submitting = true;
      _errorText = null;
    });
    try {
      final grp = await ref.read(studyGroupRepositoryProvider).joinByCode(raw);
      if (!mounted) return;
      Navigator.pop(context, grp);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _errorText = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Join Private Study Group'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Paste the teacher invitation code (e.g. SLG-...) or invite link below:',
              style: TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 10),
            TextField(
              key: const Key('join_invite_code_input'),
              controller: _codeCtrl,
              autofocus: true,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submitting ? null : _submit(),
              decoration: InputDecoration(
                labelText: 'Teacher Invitation Code',
                hintText: 'SLG-...',
                errorText: _errorText,
                border: const OutlineInputBorder(),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          key: const Key('join_invite_submit_btn'),
          onPressed: _submitting ? null : _submit,
          child: _submitting
              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Join'),
        ),
      ],
    );
  }
}

class _CreateStudyGroupSheet extends ConsumerStatefulWidget {
  final List<Map<String, dynamic>> assignedCourses;

  const _CreateStudyGroupSheet({required this.assignedCourses});

  @override
  ConsumerState<_CreateStudyGroupSheet> createState() => _CreateStudyGroupSheetState();
}

class _CreateStudyGroupSheetState extends ConsumerState<_CreateStudyGroupSheet> {
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _descCtrl = TextEditingController();
  int? _selectedCourseId;
  bool _requiresApproval = false;
  bool _saving = false;
  String? _errorText;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    if (_nameCtrl.text.trim().length < 2) {
      setState(() => _errorText = 'Group name must be at least 2 characters.');
      return;
    }
    setState(() {
      _saving = true;
      _errorText = null;
    });
    try {
      final grp = await ref.read(studyGroupRepositoryProvider).createGroup(
            name: _nameCtrl.text,
            description: _descCtrl.text,
            courseId: _selectedCourseId,
            requiresApproval: _requiresApproval,
            autoCreateInvite: true,
          );
      if (!mounted) return;
      Navigator.pop(context, grp);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _errorText = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 20,
          bottom: MediaQuery.of(context).viewInsets.bottom + 24,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Create Private Study Group',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int?>(
                key: const Key('create_group_course_dropdown'),
                initialValue: _selectedCourseId,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Course Scope (Optional)',
                  border: OutlineInputBorder(),
                ),
                items: [
                  const DropdownMenuItem<int?>(
                    value: null,
                    child: Text('General Study Group (Any Invited Student)'),
                  ),
                  ...widget.assignedCourses.map(
                    (c) => DropdownMenuItem<int?>(
                      value: (c['id'] as num).toInt(),
                      child: Text(c['title']?.toString() ?? 'Course'),
                    ),
                  ),
                ],
                onChanged: (val) => setState(() => _selectedCourseId = val),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('create_group_name_input'),
                controller: _nameCtrl,
                decoration: InputDecoration(
                  labelText: 'Group Name',
                  errorText: _errorText,
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('create_group_desc_input'),
                controller: _descCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Description / Study Focus',
                  border: OutlineInputBorder(),
                ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Require teacher approval for invite code joins'),
                subtitle: Text(
                  _requiresApproval
                      ? 'Students wait for approval after entering invite code'
                      : 'Students with the invite code enter immediately',
                  style: const TextStyle(fontSize: 12),
                ),
                value: _requiresApproval,
                onChanged: (v) => setState(() => _requiresApproval = v),
              ),
              const SizedBox(height: 8),
              ElevatedButton(
                key: const Key('create_group_submit_btn'),
                onPressed: _saving ? null : _create,
                child: _saving
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('Create Private Group'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:smartlearn_ai/core/network/api_client.dart';
import 'package:smartlearn_ai/core/theme/app_palette.dart';
import 'package:smartlearn_ai/features/auth/presentation/auth_provider.dart';
import 'package:smartlearn_ai/features/calls/data/call_repository.dart';
import 'package:smartlearn_ai/features/calls/presentation/video_call_screen.dart';
import 'package:smartlearn_ai/features/groups/data/study_group_repository.dart';
import 'package:smartlearn_ai/features/teacher/presentation/teacher_public_profile_screen.dart';

class StudyGroupDetailScreen extends ConsumerStatefulWidget {
  final int groupId;

  const StudyGroupDetailScreen({super.key, required this.groupId});

  @override
  ConsumerState<StudyGroupDetailScreen> createState() => _StudyGroupDetailScreenState();
}

class _StudyGroupDetailScreenState extends ConsumerState<StudyGroupDetailScreen> {
  StudyGroupDetail? _detail;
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
      final d = await ref.read(studyGroupRepositoryProvider).getGroupDetail(widget.groupId);
      if (!mounted) return;
      setState(() {
        _detail = d;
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

  void _snack(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: error ? Colors.redAccent : Colors.green,
      ),
    );
  }

  Future<void> _createInvite() async {
    try {
      final inv = await ref.read(studyGroupRepositoryProvider).createInvitation(
            widget.groupId,
            expiresInHours: 168,
            maxUses: 100,
          );
      await Clipboard.setData(ClipboardData(text: inv.inviteCode));
      _snack('Invite code copied: ${inv.inviteCode}');
      _load();
    } catch (e) {
      _snack(e.toString().replaceFirst('Exception: ', ''), error: true);
    }
  }

  Future<void> _openAddMemberSheet() async {
    final added = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _AddGroupMemberSheet(groupId: widget.groupId),
    );
    if (added == true) {
      _load();
    }
  }

  Future<void> _postAnnouncementDialog() async {
    final titleCtrl = TextEditingController();
    final bodyCtrl = TextEditingController();
    bool pin = true;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Post Announcement'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Title')),
              const SizedBox(height: 8),
              TextField(controller: bodyCtrl, maxLines: 3, decoration: const InputDecoration(labelText: 'Message')),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Pin in group chat'),
                value: pin,
                onChanged: (v) => setS(() => pin = v ?? true),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                if (titleCtrl.text.trim().isEmpty || bodyCtrl.text.trim().isEmpty) return;
                try {
                  await ref.read(studyGroupRepositoryProvider).postAnnouncement(
                        widget.groupId,
                        title: titleCtrl.text,
                        body: bodyCtrl.text,
                        pin: pin,
                      );
                  if (!ctx.mounted) return;
                  Navigator.pop(ctx);
                  _snack('Announcement posted.');
                  _load();
                } catch (e) {
                  _snack(e.toString().replaceFirst('Exception: ', ''), error: true);
                }
              },
              child: const Text('Publish'),
            ),
          ],
        ),
      ),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      titleCtrl.dispose();
      bodyCtrl.dispose();
    });
  }

  Future<void> _scheduleClassDialog() async {
    final titleCtrl = TextEditingController();
    DateTime pickedDate = DateTime.now().add(const Duration(hours: 2));
    int duration = 45;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Schedule Video Class'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Session Topic')),
              const SizedBox(height: 10),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('Start: ${DateFormat('MMM d, HH:mm').format(pickedDate)}'),
                trailing: const Icon(Icons.edit_calendar_rounded),
                onTap: () async {
                  final d = await showDatePicker(
                    context: ctx,
                    initialDate: pickedDate,
                    firstDate: DateTime.now(),
                    lastDate: DateTime.now().add(const Duration(days: 180)),
                  );
                  if (d == null || !ctx.mounted) return;
                  final t = await showTimePicker(context: ctx, initialTime: TimeOfDay.fromDateTime(pickedDate));
                  if (t == null) return;
                  setS(() {
                    pickedDate = DateTime(d.year, d.month, d.day, t.hour, t.minute);
                  });
                },
              ),
              DropdownButtonFormField<int>(
                initialValue: duration,
                decoration: const InputDecoration(labelText: 'Duration (minutes)'),
                items: const [30, 45, 60, 90].map((m) => DropdownMenuItem(value: m, child: Text('$m min'))).toList(),
                onChanged: (v) {
                  if (v != null) setS(() => duration = v);
                },
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                if (titleCtrl.text.trim().isEmpty) return;
                try {
                  await ref.read(studyGroupRepositoryProvider).scheduleSession(
                        widget.groupId,
                        title: titleCtrl.text,
                        scheduledStart: pickedDate,
                        durationMinutes: duration,
                      );
                  if (!ctx.mounted) return;
                  Navigator.pop(ctx);
                  _snack('Live session scheduled.');
                  _load();
                } catch (e) {
                  _snack(e.toString().replaceFirst('Exception: ', ''), error: true);
                }
              },
              child: const Text('Schedule'),
            ),
          ],
        ),
      ),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => titleCtrl.dispose());
  }

  Future<void> _startGroupCall({int? scheduledSessionId}) async {
    try {
      final session = await ref.read(callRepositoryProvider).initiateCall(
            callType: 'group',
            mediaMode: 'video',
            groupId: widget.groupId,
            scheduledSessionId: scheduledSessionId,
          );
      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => VideoCallScreen(session: session)),
      );
    } on CallUnavailableException catch (e) {
      _snack(e.message, error: true);
    } catch (e) {
      _snack(e.toString().replaceFirst('Exception: ', ''), error: true);
    }
  }

  Future<void> _reportGroup() async {
    final reasonCtrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Report Group Issue'),
        content: TextField(
          controller: reasonCtrl,
          maxLines: 3,
          decoration: const InputDecoration(labelText: 'Reason', border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              if (reasonCtrl.text.trim().isEmpty) return;
              try {
                await ref.read(studyGroupRepositoryProvider).reportGroup(widget.groupId, reason: reasonCtrl.text);
                if (!ctx.mounted) return;
                Navigator.pop(ctx);
                _snack('Report submitted to platform administrators.');
              } catch (e) {
                _snack(e.toString().replaceFirst('Exception: ', ''), error: true);
              }
            },
            child: const Text('Submit Report'),
          ),
        ],
      ),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => reasonCtrl.dispose());
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final detail = _detail;
    final me = ref.watch(authStateProvider).user;
    final canModerate = detail != null && (detail.group.isModerator || me?.role == 'admin');

    return Scaffold(
      backgroundColor: p.bgTop,
      appBar: AppBar(
        title: Text(detail?.group.name ?? 'Group Details'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          if (detail != null)
            IconButton(
              tooltip: 'Report Issue',
              icon: const Icon(Icons.flag_outlined),
              onPressed: _reportGroup,
            ),
        ],
      ),
      body: SafeArea(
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
                    padding: const EdgeInsets.all(16),
                    children: [
                      // Header card
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: p.card,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: p.border),
                        ),
                        child: Column(
                          children: [
                            GestureDetector(
                              onTap: canModerate
                                  ? () async {
                                      final img = await ImagePicker().pickImage(source: ImageSource.gallery);
                                      if (img == null) return;
                                      try {
                                        await ref
                                            .read(studyGroupRepositoryProvider)
                                            .uploadGroupPhoto(widget.groupId, img.path, img.name);
                                        _snack('Group photo updated.');
                                        _load();
                                      } catch (e) {
                                        _snack(e.toString().replaceFirst('Exception: ', ''), error: true);
                                      }
                                    }
                                  : null,
                              child: CircleAvatar(
                                radius: 34,
                                backgroundColor: p.accent.withValues(alpha: 0.16),
                                backgroundImage: detail!.group.photoUrl != null
                                    ? NetworkImage(ApiClient.resolveMediaUrl(detail.group.photoUrl)!)
                                    : null,
                                child: detail.group.photoUrl == null
                                    ? Text(
                                        detail.group.name.isNotEmpty ? detail.group.name[0].toUpperCase() : 'G',
                                        style: TextStyle(color: p.accent, fontSize: 24, fontWeight: FontWeight.bold),
                                      )
                                    : null,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              detail.group.name,
                              textAlign: TextAlign.center,
                              style: TextStyle(color: p.textPrimary, fontSize: 19, fontWeight: FontWeight.bold),
                            ),
                            if (detail.group.description != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text(
                                  detail.group.description!,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: p.textSecondary),
                                ),
                              ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              alignment: WrapAlignment.center,
                              children: [
                                Chip(label: Text(detail.group.courseTitle ?? 'General Teacher Group')),
                                Chip(label: Text('Private • ${detail.group.membersCount} members')),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Moderator actions
                      if (canModerate) ...[
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            ElevatedButton.icon(
                              key: const Key('add_group_member_btn'),
                              onPressed: _openAddMemberSheet,
                              icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                              label: const Text('Add Member'),
                            ),
                            OutlinedButton.icon(
                              key: const Key('new_group_invite_btn'),
                              onPressed: _createInvite,
                              icon: const Icon(Icons.vpn_key_rounded, size: 18),
                              label: const Text('New Invite Code'),
                            ),
                            OutlinedButton.icon(
                              onPressed: _postAnnouncementDialog,
                              icon: const Icon(Icons.campaign_rounded, size: 18),
                              label: const Text('Announcement'),
                            ),
                            OutlinedButton.icon(
                              onPressed: _scheduleClassDialog,
                              icon: const Icon(Icons.video_call_rounded, size: 18),
                              label: const Text('Schedule Class'),
                            ),
                            OutlinedButton.icon(
                              onPressed: () => _startGroupCall(),
                              icon: const Icon(Icons.videocam_rounded, size: 18),
                              label: const Text('Start Live Call'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Material(
                          color: p.card,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                            side: BorderSide(color: p.border),
                          ),
                          child: SwitchListTile(
                            key: const Key('group_requires_approval_switch'),
                            title: const Text('Require approval when joining by code'),
                            subtitle: const Text('Disable to allow students with invite code to join instantly',
                                style: TextStyle(fontSize: 12)),
                            value: detail.group.requiresApproval,
                            onChanged: (v) async {
                              await ref.read(studyGroupRepositoryProvider).updateGroup(widget.groupId, requiresApproval: v);
                              _load();
                            },
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],

                      // Notification preferences
                      Material(
                        color: p.card,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: BorderSide(color: p.border),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                          child: Column(
                            children: [
                              SwitchListTile(
                                contentPadding: EdgeInsets.zero,
                                title: const Text('Notify new messages'),
                                value: detail.group.notifyMessages,
                                onChanged: (v) async {
                                  await ref
                                      .read(studyGroupRepositoryProvider)
                                      .updateNotificationPrefs(widget.groupId, notifyMessages: v);
                                  _load();
                                },
                              ),
                              SwitchListTile(
                                contentPadding: EdgeInsets.zero,
                                title: const Text('Notify teacher announcements'),
                                value: detail.group.notifyAnnouncements,
                                onChanged: (v) async {
                                  await ref
                                      .read(studyGroupRepositoryProvider)
                                      .updateNotificationPrefs(widget.groupId, notifyAnnouncements: v);
                                  _load();
                                },
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Upcoming Scheduled Sessions
                      Text(
                        'Upcoming Live Classes (${detail.upcomingSessions.length})',
                        style: TextStyle(color: p.textPrimary, fontWeight: FontWeight.bold, fontSize: 15),
                      ),
                      const SizedBox(height: 8),
                      if (detail.upcomingSessions.isEmpty)
                        Text('No live classes scheduled yet.', style: TextStyle(color: p.textMuted))
                      else
                        ...detail.upcomingSessions.map(
                          (s) => Card(
                            child: ListTile(
                              leading: Icon(Icons.video_camera_front_rounded, color: p.accent),
                              title: Text(s.title),
                              subtitle: Text(
                                '${DateFormat('MMM d, HH:mm').format(s.scheduledStart.toLocal())} • ${s.durationMinutes} min',
                              ),
                              trailing: canModerate
                                  ? TextButton(
                                      onPressed: () => _startGroupCall(scheduledSessionId: s.id),
                                      child: const Text('Start'),
                                    )
                                  : null,
                            ),
                          ),
                        ),
                      const SizedBox(height: 14),

                      // Active invitations (moderator)
                      if (canModerate) ...[
                        Wrap(
                          spacing: 8,
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              'Invite Codes (${detail.invitations.length})',
                              style: TextStyle(color: p.textPrimary, fontWeight: FontWeight.bold, fontSize: 15),
                            ),
                            TextButton.icon(
                              onPressed: _createInvite,
                              icon: const Icon(Icons.add, size: 16),
                              label: const Text('Generate'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        if (detail.invitations.isEmpty)
                          Card(
                            child: ListTile(
                              title: const Text('No active invitation codes'),
                              subtitle: const Text('Generate a shareable invitation code so students can join.'),
                              trailing: ElevatedButton(onPressed: _createInvite, child: const Text('Create Code')),
                            ),
                          )
                        else
                          ...detail.invitations.map(
                            (inv) => Card(
                              child: ListTile(
                                title: SelectableText(inv.inviteCode, style: const TextStyle(fontWeight: FontWeight.bold)),
                                subtitle: Text('Uses: ${inv.useCount}/${inv.maxUses ?? '∞'} • Status: ${inv.status}'),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      tooltip: 'Copy Invite Code',
                                      icon: const Icon(Icons.copy_rounded, size: 18),
                                      onPressed: () {
                                        Clipboard.setData(ClipboardData(text: inv.inviteCode));
                                        _snack('Copied ${inv.inviteCode}');
                                      },
                                    ),
                                    IconButton(
                                      tooltip: 'Revoke Code',
                                      icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                                      onPressed: () async {
                                        await ref
                                            .read(studyGroupRepositoryProvider)
                                            .revokeInvitation(widget.groupId, inv.id);
                                        _load();
                                      },
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        const SizedBox(height: 14),
                      ],

                      // Pending Join Requests (moderator — parsed from detail.pendingRequests!)
                      if (canModerate && detail.pendingRequests.isNotEmpty) ...[
                        Text(
                          'Pending Join Requests (${detail.pendingRequests.length})',
                          style: const TextStyle(color: Colors.orange, fontWeight: FontWeight.bold, fontSize: 15),
                        ),
                        const SizedBox(height: 8),
                        ...detail.pendingRequests.map(
                          (reqUser) => Card(
                            key: Key('pending_request_card_${reqUser.userId}'),
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor: Colors.orange.withValues(alpha: 0.2),
                                child: Text(reqUser.fullName.isNotEmpty ? reqUser.fullName[0].toUpperCase() : '?'),
                              ),
                              title: Text(reqUser.fullName, style: const TextStyle(fontWeight: FontWeight.w600)),
                              subtitle: Text(
                                '${reqUser.userRole}${reqUser.username != null ? ' • @${reqUser.username}' : ''} • Waiting approval',
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    key: Key('approve_member_btn_${reqUser.userId}'),
                                    tooltip: 'Approve',
                                    icon: const Icon(Icons.check_circle_rounded, color: Colors.green),
                                    onPressed: () async {
                                      try {
                                        await ref
                                            .read(studyGroupRepositoryProvider)
                                            .approveMember(widget.groupId, reqUser.userId);
                                        _snack('Approved ${reqUser.fullName}');
                                        _load();
                                      } catch (e) {
                                        _snack(e.toString().replaceFirst('Exception: ', ''), error: true);
                                      }
                                    },
                                  ),
                                  IconButton(
                                    key: Key('reject_member_btn_${reqUser.userId}'),
                                    tooltip: 'Reject',
                                    icon: const Icon(Icons.cancel_rounded, color: Colors.redAccent),
                                    onPressed: () async {
                                      try {
                                        await ref
                                            .read(studyGroupRepositoryProvider)
                                            .rejectMember(widget.groupId, reqUser.userId);
                                        _snack('Declined ${reqUser.fullName}');
                                        _load();
                                      } catch (e) {
                                        _snack(e.toString().replaceFirst('Exception: ', ''), error: true);
                                      }
                                    },
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],

                      // Active Members header + Add button
                      Wrap(
                        spacing: 8,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            'Members (${detail.members.length})',
                            style: TextStyle(color: p.textPrimary, fontWeight: FontWeight.bold, fontSize: 15),
                          ),
                          if (canModerate)
                            TextButton.icon(
                              onPressed: _openAddMemberSheet,
                              icon: const Icon(Icons.person_add_alt_1_rounded, size: 16),
                              label: const Text('Add'),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ...detail.members.map(
                        (m) => Card(
                          child: ListTile(
                            onTap: m.userRole == 'teacher'
                                ? () => Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => TeacherPublicProfileScreen(
                                          teacherId: m.userId,
                                          initialName: m.fullName,
                                        ),
                                      ),
                                    )
                                : null,
                            leading: CircleAvatar(
                              child: Text(m.fullName.isNotEmpty ? m.fullName[0].toUpperCase() : '?'),
                            ),
                            title: Text(m.fullName),
                            subtitle: Text(
                              '${m.groupRole} • ${m.status}${m.username != null ? ' • @${m.username}' : ''}',
                            ),
                            trailing: canModerate && m.userId != detail.group.ownerTeacherId
                                ? PopupMenuButton<String>(
                                    onSelected: (action) async {
                                      final repo = ref.read(studyGroupRepositoryProvider);
                                      if (action == 'co_teacher' || action == 'student') {
                                        await repo.setMemberRole(widget.groupId, m.userId, action);
                                        _load();
                                      } else if (action == 'remove') {
                                        await repo.removeMember(widget.groupId, m.userId);
                                        _load();
                                      }
                                    },
                                    itemBuilder: (_) => [
                                      if (m.userRole == 'teacher' && m.groupRole != 'co_teacher')
                                        const PopupMenuItem(
                                          value: 'co_teacher',
                                          child: Text('Appoint Co-Teacher'),
                                        ),
                                      if (m.groupRole == 'co_teacher')
                                        const PopupMenuItem(
                                          value: 'student',
                                          child: Text('Set Role: Student'),
                                        ),
                                      const PopupMenuItem(
                                        value: 'remove',
                                        child: Text('Remove Member'),
                                      ),
                                    ],
                                  )
                                : null,
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),

                      if (detail.group.myRole != 'owner')
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(foregroundColor: Colors.redAccent),
                          onPressed: () async {
                            try {
                              final nav = Navigator.of(context);
                              await ref.read(studyGroupRepositoryProvider).leaveGroup(widget.groupId);
                              if (!mounted) return;
                              nav.pop();
                            } catch (e) {
                              _snack(e.toString().replaceFirst('Exception: ', ''), error: true);
                            }
                          },
                          icon: const Icon(Icons.exit_to_app_rounded),
                          label: const Text('Leave Study Group'),
                        ),
                    ],
                  ),
      ),
    );
  }
}

class _AddGroupMemberSheet extends ConsumerStatefulWidget {
  final int groupId;

  const _AddGroupMemberSheet({required this.groupId});

  @override
  ConsumerState<_AddGroupMemberSheet> createState() => _AddGroupMemberSheetState();
}

class _AddGroupMemberSheetState extends ConsumerState<_AddGroupMemberSheet> {
  final TextEditingController _searchCtrl = TextEditingController();
  final TextEditingController _identifierCtrl = TextEditingController();
  List<GroupMemberCandidateItem> _candidates = [];
  bool _loading = true;
  bool _addingDirect = false;
  final Set<int> _addingIds = {};
  bool _anyAdded = false;
  String? _statusMsg;
  bool _isError = false;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _fetchCandidates('');
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    _identifierCtrl.dispose();
    super.dispose();
  }

  Future<void> _fetchCandidates(String q) async {
    setState(() => _loading = true);
    try {
      final list = await ref.read(studyGroupRepositoryProvider).listMemberCandidates(widget.groupId, q: q);
      if (!mounted) return;
      setState(() {
        _candidates = list;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _statusMsg = e.toString().replaceFirst('Exception: ', '');
        _isError = true;
      });
    }
  }

  Future<void> _addById(GroupMemberCandidateItem candidate) async {
    setState(() {
      _addingIds.add(candidate.userId);
      _statusMsg = null;
    });
    try {
      await ref.read(studyGroupRepositoryProvider).addMembers(widget.groupId, userId: candidate.userId);
      if (!mounted) return;
      setState(() {
        _addingIds.remove(candidate.userId);
        _candidates.removeWhere((c) => c.userId == candidate.userId);
        _anyAdded = true;
        _statusMsg = 'Added ${candidate.fullName} to the group.';
        _isError = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _addingIds.remove(candidate.userId);
        _statusMsg = e.toString().replaceFirst('Exception: ', '');
        _isError = true;
      });
    }
  }

  Future<void> _addByIdentifier() async {
    final raw = _identifierCtrl.text.trim();
    if (raw.isEmpty) return;
    setState(() {
      _addingDirect = true;
      _statusMsg = null;
    });
    try {
      final added = await ref.read(studyGroupRepositoryProvider).addMembers(widget.groupId, identifier: raw);
      if (!mounted) return;
      _identifierCtrl.clear();
      setState(() {
        _addingDirect = false;
        _anyAdded = true;
        final names = added.map((m) => m.fullName).join(', ');
        _statusMsg = names.isNotEmpty ? 'Added $names.' : 'Member added.';
        _isError = false;
      });
      _fetchCandidates(_searchCtrl.text);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _addingDirect = false;
        _statusMsg = e.toString().replaceFirst('Exception: ', '');
        _isError = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: FractionallySizedBox(
        heightFactor: 0.85,
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(context).viewInsets.bottom + 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Expanded(
                    child: Text('Add Members to Group', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                  ),
                  TextButton(
                    key: const Key('add_member_done_btn'),
                    onPressed: () => Navigator.pop(context, _anyAdded),
                    child: const Text('Done'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const Key('add_member_identifier_input'),
                      controller: _identifierCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Add by email or @username',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                      onSubmitted: (_) => _addingDirect ? null : _addByIdentifier(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    key: const Key('add_member_identifier_btn'),
                    onPressed: _addingDirect ? null : _addByIdentifier,
                    child: _addingDirect
                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Text('Add'),
                  ),
                ],
              ),
              if (_statusMsg != null) ...[
                const SizedBox(height: 8),
                Text(
                  _statusMsg!,
                  style: TextStyle(color: _isError ? Colors.redAccent : Colors.green, fontSize: 12.5),
                ),
              ],
              const SizedBox(height: 12),
              TextField(
                key: const Key('add_member_search_input'),
                controller: _searchCtrl,
                decoration: const InputDecoration(
                  hintText: 'Search students or teachers by name / @username...',
                  prefixIcon: Icon(Icons.search_rounded),
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
                onChanged: (v) {
                  _debounce?.cancel();
                  _debounce = Timer(const Duration(milliseconds: 250), () {
                    if (mounted) _fetchCandidates(v);
                  });
                },
              ),
              const SizedBox(height: 10),
              Expanded(
                child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : _candidates.isEmpty
                        ? const Center(
                            child: Text('No matching users available to add.'),
                          )
                        : ListView.builder(
                            itemCount: _candidates.length,
                            itemBuilder: (_, idx) {
                              final c = _candidates[idx];
                              final adding = _addingIds.contains(c.userId);
                              return ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: CircleAvatar(
                                  child: Text(c.fullName.isNotEmpty ? c.fullName[0].toUpperCase() : '?'),
                                ),
                                title: Text(c.fullName, style: const TextStyle(fontWeight: FontWeight.w600)),
                                subtitle: Text(
                                  '${c.userRole}${c.username != null ? ' • @${c.username}' : ''}${c.isEnrolled ? ' • Enrolled' : ''}',
                                ),
                                trailing: ElevatedButton(
                                  key: Key('add_candidate_btn_${c.userId}'),
                                  onPressed: adding ? null : () => _addById(c),
                                  child: adding
                                      ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                                      : const Text('Add'),
                                ),
                              );
                            },
                          ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

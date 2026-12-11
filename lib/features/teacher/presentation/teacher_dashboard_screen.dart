import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:smartlearn_ai/core/constants/app_colors.dart';
import 'package:smartlearn_ai/core/network/api_client.dart';
import 'package:smartlearn_ai/core/theme/app_palette.dart';
import 'package:smartlearn_ai/core/widgets/user_avatar.dart';
import 'package:smartlearn_ai/features/auth/presentation/auth_provider.dart';
import 'package:smartlearn_ai/features/calls/data/call_repository.dart';
import 'package:smartlearn_ai/features/calls/presentation/incoming_call_screen.dart';
import 'package:smartlearn_ai/features/calls/presentation/video_call_screen.dart';
import 'package:smartlearn_ai/features/groups/presentation/study_groups_screen.dart';
import 'package:smartlearn_ai/features/messages/data/messaging_repository.dart';
import 'package:smartlearn_ai/features/messages/presentation/chat_screen.dart';
import 'package:smartlearn_ai/features/messages/presentation/messages_screen.dart';
import 'package:smartlearn_ai/features/messages/presentation/messaging_provider.dart';
import 'package:smartlearn_ai/features/messages/presentation/notifications_privacy_sheets.dart';
import 'package:smartlearn_ai/features/profile/profile_screen.dart';
import 'package:smartlearn_ai/features/quizzes/presentation/quizzes_hub_screen.dart';
import 'package:smartlearn_ai/features/teacher/data/teacher_repository.dart';
import 'package:smartlearn_ai/features/teacher/presentation/teacher_public_profile_screen.dart';
import 'package:url_launcher/url_launcher.dart';

class TeacherDashboardScreen extends ConsumerStatefulWidget {
  const TeacherDashboardScreen({super.key});

  @override
  ConsumerState<TeacherDashboardScreen> createState() =>
      _TeacherDashboardScreenState();
}

class _TeacherDashboardScreenState extends ConsumerState<TeacherDashboardScreen> {
  int _navIndex = 0;
  int _quizInitialTab = 0;
  TeacherDashboardData? _dashboard;
  TeacherPrivateProfileModel? _profile;
  bool _loading = true;
  String? _error;
  final Set<int> _shownIncomingCallIds = {};
  bool _checkedInitialCalls = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _presentIncomingCall(CallSessionModel session) {
    if (!mounted || session.id <= 0) return;
    final myId = ref.read(authStateProvider).user?.id;
    if (session.initiatedById == myId || session.status != 'ringing') return;
    if (!_shownIncomingCallIds.add(session.id)) return;
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => IncomingCallScreen(session: session)),
    );
  }

  Future<void> _syncInitialIncomingCalls() async {
    if (_checkedInitialCalls) return;
    _checkedInitialCalls = true;
    final auth = ref.read(authStateProvider);
    if (auth.status != AuthStatus.authenticated || auth.user == null) return;
    try {
      final calls = await ref.read(callRepositoryProvider).listActiveCalls();
      for (final c in calls) {
        if (c.status == 'ringing' && c.initiatedById != auth.user!.id) {
          _presentIncomingCall(c);
          break;
        }
      }
    } catch (_) {}
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final repo = ref.read(teacherRepositoryProvider);
      final results = await Future.wait([
        repo.getDashboard(),
        repo.getMyProfile(),
      ]);
      if (!mounted) return;
      setState(() {
        _dashboard = results[0] as TeacherDashboardData;
        _profile = results[1] as TeacherPrivateProfileModel;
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

  Future<void> _uploadVerificationDoc(String docType) async {
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf', 'doc', 'docx', 'jpg', 'jpeg', 'png', 'webp'],
    );
    if (picked == null || picked.files.isEmpty || picked.files.first.path == null) {
      return;
    }
    final file = picked.files.first;
    try {
      await ref.read(teacherRepositoryProvider).uploadDocument(
            filePath: file.path!,
            filename: file.name,
            docType: docType,
          );
      _snack('Uploaded ${file.name} securely.');
      _load();
    } catch (e) {
      _snack(e.toString().replaceFirst('Exception: ', ''), error: true);
    }
  }

  Future<void> _openDocument(TeacherDocumentModel doc) async {
    try {
      final path = await ref
          .read(teacherRepositoryProvider)
          .downloadProtectedDocument(doc.downloadUrl, doc.originalFilename);
      if (!mounted) return;
      final file = File(path);
      if (await file.exists()) {
        await launchUrl(Uri.file(path), mode: LaunchMode.externalApplication);
      }
    } catch (e) {
      _snack(e.toString().replaceFirst('Exception: ', ''), error: true);
    }
  }

  Future<void> _resubmitVerificationDialog() async {
    final noteCtrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Resubmit Verification Application'),
        content: TextField(
          controller: noteCtrl,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Note for Admin Reviewer',
            hintText: 'Describe the updated CV/qualifications or changes made...',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              try {
                await ref
                    .read(teacherRepositoryProvider)
                    .resubmitVerification(note: noteCtrl.text);
                if (!ctx.mounted) return;
                Navigator.pop(ctx);
                _snack('Verification application resubmitted for review.');
                _load();
              } catch (e) {
                _snack(e.toString().replaceFirst('Exception: ', ''), error: true);
              }
            },
            child: const Text('Resubmit'),
          ),
        ],
      ),
    );
    noteCtrl.dispose();
  }

  Future<void> _editProfileDialog() async {
    final prof = _profile;
    if (prof == null) return;
    final nameCtrl = TextEditingController(text: prof.fullName);
    final usernameCtrl = TextEditingController(text: prof.username ?? '');
    final titleCtrl = TextEditingController(text: prof.professionalTitle ?? '');
    final bioCtrl = TextEditingController(text: prof.bio ?? '');
    final instCtrl = TextEditingController(text: prof.institution ?? '');
    final deptCtrl = TextEditingController(text: prof.department ?? '');
    final subjectsCtrl = TextEditingController(text: prof.teachingSubjects.join(', '));
    final qualCtrl = TextEditingController(text: prof.qualifications ?? '');
    final langsCtrl = TextEditingController(text: prof.languages.join(', '));
    final phoneCtrl = TextEditingController(text: prof.phone ?? '');
    final expCtrl = TextEditingController(text: '${prof.experienceYears}');
    bool publicEnabled = prof.isPublicProfileEnabled;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Edit Professional Teacher Profile'),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Full Name')),
                  TextField(controller: usernameCtrl, decoration: const InputDecoration(labelText: 'Unique Username (@handle)')),
                  TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Professional Title')),
                  TextField(controller: instCtrl, decoration: const InputDecoration(labelText: 'Institution')),
                  TextField(controller: deptCtrl, decoration: const InputDecoration(labelText: 'Department')),
                  TextField(controller: subjectsCtrl, decoration: const InputDecoration(labelText: 'Teaching Subjects (comma separated)')),
                  TextField(controller: qualCtrl, decoration: const InputDecoration(labelText: 'Qualifications')),
                  TextField(controller: expCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Experience (Years)')),
                  TextField(controller: langsCtrl, decoration: const InputDecoration(labelText: 'Languages (comma separated)')),
                  TextField(controller: phoneCtrl, decoration: const InputDecoration(labelText: 'Phone (Private)')),
                  TextField(controller: bioCtrl, maxLines: 3, decoration: const InputDecoration(labelText: 'Bio')),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Show student-facing public profile'),
                    value: publicEnabled,
                    onChanged: (v) => setS(() => publicEnabled = v),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                try {
                  final subjects = subjectsCtrl.text
                      .split(',')
                      .map((s) => s.trim())
                      .where((s) => s.isNotEmpty)
                      .toList();
                  final langs = langsCtrl.text
                      .split(',')
                      .map((s) => s.trim())
                      .where((s) => s.isNotEmpty)
                      .toList();
                  await ref.read(teacherRepositoryProvider).updateMyProfile(
                        fullName: nameCtrl.text,
                        username: usernameCtrl.text,
                        professionalTitle: titleCtrl.text,
                        bio: bioCtrl.text,
                        institution: instCtrl.text,
                        department: deptCtrl.text,
                        teachingSubjects: subjects,
                        qualifications: qualCtrl.text,
                        experienceYears: int.tryParse(expCtrl.text.trim()) ?? 0,
                        languages: langs,
                        phone: phoneCtrl.text,
                        isPublicProfileEnabled: publicEnabled,
                      );
                  if (!ctx.mounted) return;
                  Navigator.pop(ctx);
                  _snack('Teacher profile updated.');
                  _load();
                } catch (e) {
                  _snack(e.toString().replaceFirst('Exception: ', ''), error: true);
                }
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );

    nameCtrl.dispose();
    usernameCtrl.dispose();
    titleCtrl.dispose();
    bioCtrl.dispose();
    instCtrl.dispose();
    deptCtrl.dispose();
    subjectsCtrl.dispose();
    qualCtrl.dispose();
    langsCtrl.dispose();
    phoneCtrl.dispose();
    expCtrl.dispose();
  }

  Future<void> _requestCourseAssignmentDialog() async {
    List<Map<String, dynamic>> catalog = [];
    try {
      catalog = await ref.read(teacherRepositoryProvider).listCoursesCatalog();
    } catch (e) {
      _snack(e.toString().replaceFirst('Exception: ', ''), error: true);
      return;
    }
    if (!mounted) return;
    if (catalog.isEmpty) {
      _snack('No courses are currently available in the platform catalog.', error: true);
      return;
    }

    int selectedCourseId = (catalog.first['id'] as num).toInt();
    final reasonCtrl = TextEditingController();

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Request Course Assignment'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Only Platform Administrators can create or assign courses. Submit an assignment request below:',
                style: TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<int>(
                initialValue: selectedCourseId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Course'),
                items: catalog
                    .map((c) => DropdownMenuItem<int>(
                          value: (c['id'] as num).toInt(),
                          child: Text('${c['title']} (${c['level']})'),
                        ))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setS(() => selectedCourseId = v);
                },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: reasonCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Reason / Qualifications for this course',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                if (reasonCtrl.text.trim().length < 3) return;
                try {
                  await ref
                      .read(teacherRepositoryProvider)
                      .requestCourseAssignment(selectedCourseId, reason: reasonCtrl.text);
                  if (!ctx.mounted) return;
                  Navigator.pop(ctx);
                  _snack('Assignment request sent to Admin.');
                  _load();
                } catch (e) {
                  _snack(e.toString().replaceFirst('Exception: ', ''), error: true);
                }
              },
              child: const Text('Submit Request'),
            ),
          ],
        ),
      ),
    );
    reasonCtrl.dispose();
  }

  Future<void> _reportCourseIssueDialog(TeacherAssignedCourseModel course) async {
    final reasonCtrl = TextEditingController();
    final detailsCtrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Report Content Issue: ${course.title}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: reasonCtrl,
              decoration: const InputDecoration(labelText: 'Issue Summary'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: detailsCtrl,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Details for Admin'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              if (reasonCtrl.text.trim().length < 3) return;
              try {
                await ref.read(teacherRepositoryProvider).reportContentIssue(
                      courseId: course.id,
                      reason: reasonCtrl.text,
                      details: detailsCtrl.text,
                    );
                if (!ctx.mounted) return;
                Navigator.pop(ctx);
                _snack('Content issue reported to Administrators.');
              } catch (e) {
                _snack(e.toString().replaceFirst('Exception: ', ''), error: true);
              }
            },
            child: const Text('Send Report'),
          ),
        ],
      ),
    );
    reasonCtrl.dispose();
    detailsCtrl.dispose();
  }

  Future<void> _showCourseStudentsSheet(TeacherAssignedCourseModel course) async {
    List<Map<String, dynamic>> students = [];
    try {
      students = await ref.read(teacherRepositoryProvider).getCourseStudents(course.id);
    } catch (e) {
      _snack(e.toString().replaceFirst('Exception: ', ''), error: true);
      return;
    }
    if (!mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${course.title} — Enrolled Students (${students.length})',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 10),
              if (students.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: Text('No students are enrolled in this course yet.'),
                )
              else
                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: students.length,
                    itemBuilder: (_, idx) {
                      final s = students[idx];
                      final sid = (s['student_id'] as num).toInt();
                      final name = s['full_name']?.toString() ?? 'Student';
                      return ListTile(
                        leading: SmartUserAvatar(
                          fullName: name,
                          avatarUrl: ApiClient.resolveMediaUrl(s['avatar_url']?.toString()),
                        ),
                        title: Text(name),
                        subtitle: Text('Progress: ${s['progress_percentage']}%'),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'Message Student',
                              icon: const Icon(Icons.chat_bubble_outline_rounded),
                              onPressed: () async {
                                Navigator.pop(ctx);
                                await _openChatWithStudent(sid);
                              },
                            ),
                            IconButton(
                              tooltip: 'Video Call Student',
                              icon: const Icon(Icons.videocam_outlined),
                              onPressed: () async {
                                Navigator.pop(ctx);
                                await _startDirectCall(sid);
                              },
                            ),
                          ],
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

  Future<void> _openChatWithStudent(int studentId) async {
    try {
      final conv = await ref
          .read(messagingRepositoryProvider)
          .createOrGetDirectConversation(targetUserId: studentId);
      if (!mounted) return;
      await Navigator.push(context, MaterialPageRoute(builder: (_) => ChatScreen(conversation: conv)));
    } catch (e) {
      _snack(e.toString().replaceFirst('Exception: ', ''), error: true);
    }
  }

  Future<void> _startDirectCall(int studentId) async {
    try {
      final session = await ref.read(callRepositoryProvider).initiateCall(
            callType: 'direct',
            mediaMode: 'video',
            targetUserId: studentId,
          );
      if (!mounted) return;
      await Navigator.push(context, MaterialPageRoute(builder: (_) => VideoCallScreen(session: session)));
    } on CallUnavailableException catch (e) {
      _snack(e.message, error: true);
    } catch (e) {
      _snack(e.toString().replaceFirst('Exception: ', ''), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final dash = _dashboard;
    final prof = _profile;
    final status = dash?.verificationStatus ?? prof?.verificationStatus ?? 'PENDING';
    final isApproved = status == 'APPROVED';

    if (isApproved) {
      // Ensure WebSocket connects immediately on teacher login so incoming calls arrive from any tab
      ref.watch(messagingInboxProvider.select((s) => s.summary.totalBadgeCount));
      ref.listen<bool>(
        messagingInboxProvider.select((s) => s.wsConnected),
        (prev, connected) {
          if (connected && prev != true) {
            _syncInitialIncomingCalls();
          }
        },
      );
    }

    ref.listen<Map<String, dynamic>?>(incomingCallPayloadProvider, (prev, next) {
      if (next == null || !mounted) return;
      final session = CallSessionModel.fromJson(next);
      ref.read(incomingCallPayloadProvider.notifier).state = null;
      _presentIncomingCall(session);
    });

    Widget body;
    if (_loading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (_error != null) {
      body = Center(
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
      );
    } else if (_navIndex == 2) {
      body = isApproved
          ? const MessagesScreen()
          : _lockedFeatureView(
              p,
              title: 'Messaging Locked Pending Verification',
              subtitle: 'Complete your teacher verification profile & documents. Once approved by an Administrator, you can chat and start live video classes with enrolled students.',
            );
    } else if (_navIndex == 3) {
      body = isApproved
          ? QuizzesHubScreen(initialTabIndex: _quizInitialTab)
          : _lockedFeatureView(
              p,
              title: 'AI Quiz Builder Locked Pending Verification',
              subtitle: 'Your teacher account must be approved before generating, publishing, or grading quizzes.',
            );
    } else if (_navIndex == 4) {
      body = const ProfileScreen();
    } else if (_navIndex == 1) {
      body = _buildCoursesTab(p, dash!, isApproved);
    } else {
      body = _buildHomeTab(p, dash!, prof!, isApproved);
    }

    return Scaffold(
      backgroundColor: p.bgTop,
      appBar: (_navIndex == 2 || _navIndex == 3 || _navIndex == 4)
          ? null
          : AppBar(
              title: Text(
                isApproved ? 'Instructor Console' : 'Teacher Verification Portal',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
              ),
              backgroundColor: Colors.transparent,
              elevation: 0,
              actions: [
                if (dash != null && prof != null)
                  IconButton(
                    tooltip: 'Notifications',
                    onPressed: () => showNotificationsCenterSheet(
                      context,
                      ref,
                      onOpenConversation: (cid) async {
                        final nav = Navigator.of(context);
                        final conv = await ref.read(messagingRepositoryProvider).listConversations();
                        final match = conv.where((c) => c.id == cid).firstOrNull;
                        if (match != null && mounted) {
                          nav.push(
                            MaterialPageRoute(builder: (_) => ChatScreen(conversation: match)),
                          );
                        }
                      },
                    ),
                    icon: Badge(
                      isLabelVisible: dash.unreadNotificationsCount > 0,
                      label: Text('${dash.unreadNotificationsCount}'),
                      child: const Icon(Icons.notifications_none_rounded),
                    ),
                  ),
                IconButton(onPressed: _load, icon: const Icon(Icons.refresh_rounded)),
                IconButton(
                  tooltip: 'Sign Out',
                  icon: const Icon(Icons.logout_rounded),
                  onPressed: () => ref.read(authStateProvider.notifier).logout(),
                ),
              ],
            ),
      body: body,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _navIndex,
        onDestinationSelected: (idx) => setState(() {
          _navIndex = idx;
          if (idx != 3) _quizInitialTab = 0;
        }),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_rounded), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.menu_book_rounded), label: 'Courses'),
          NavigationDestination(icon: Icon(Icons.chat_bubble_rounded), label: 'Messages'),
          NavigationDestination(icon: Icon(Icons.quiz_rounded), label: 'Quizzes'),
          NavigationDestination(icon: Icon(Icons.person_rounded), label: 'Profile'),
        ],
      ),
    );
  }

  Widget _lockedFeatureView(
    AppPalette p, {
    required String title,
    required String subtitle,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.hourglass_top_rounded, size: 58, color: Colors.amber),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(color: p.textPrimary, fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(color: p.textSecondary, height: 1.5),
            ),
            const SizedBox(height: 18),
            ElevatedButton(
              onPressed: () => setState(() => _navIndex = 0),
              child: const Text('Go to Verification Dashboard'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHomeTab(
    AppPalette p,
    TeacherDashboardData dash,
    TeacherPrivateProfileModel prof,
    bool isApproved,
  ) {
    final statusColor = switch (dash.verificationStatus) {
      'APPROVED' => Colors.green,
      'REJECTED' => Colors.redAccent,
      _ => Colors.amber,
    };

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Profile & Verification Banner
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: p.card,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: statusColor.withValues(alpha: 0.45)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    SmartUserAvatar(
                      fullName: prof.fullName,
                      avatarUrl: ApiClient.resolveMediaUrl(prof.avatarUrl),
                      size: 56,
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
                                  prof.fullName,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: p.textPrimary,
                                    fontSize: 17,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              if (isApproved) ...[
                                const SizedBox(width: 5),
                                const Icon(Icons.verified_rounded, color: Color(0xFF00E5FF), size: 18),
                              ],
                            ],
                          ),
                          Text(
                            '${prof.professionalTitle ?? prof.qualifications ?? 'Educator'}${prof.username != null ? ' • @${prof.username}' : ''}',
                            style: TextStyle(color: p.textMuted, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        dash.verificationStatus,
                        style: TextStyle(color: statusColor, fontSize: 11, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
                if (dash.verificationStatus == 'PENDING') ...[
                  const SizedBox(height: 10),
                  const Text(
                    'Your teacher verification is pending Admin review. Complete your profile and upload your CV / qualification documents below.',
                    style: TextStyle(color: Colors.amber, fontSize: 12.5),
                  ),
                ],
                if (dash.verificationStatus == 'REJECTED') ...[
                  const SizedBox(height: 10),
                  Text(
                    'Rejection reason: ${dash.rejectionReason ?? 'Additional documentation requested.'}',
                    style: const TextStyle(color: Colors.redAccent, fontSize: 12.5, fontWeight: FontWeight.w600),
                  ),
                ],
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _editProfileDialog,
                      icon: const Icon(Icons.edit_outlined, size: 17),
                      label: const Text('Edit Teacher Profile'),
                    ),
                    if (isApproved)
                      OutlinedButton.icon(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => TeacherPublicProfileScreen(
                                teacherId: prof.userId,
                                initialName: prof.fullName,
                              ),
                            ),
                          );
                        },
                        icon: const Icon(Icons.visibility_outlined, size: 17),
                        label: const Text('Student View Profile'),
                      ),
                    if (dash.verificationStatus == 'REJECTED')
                      ElevatedButton.icon(
                        onPressed: _resubmitVerificationDialog,
                        icon: const Icon(Icons.send_rounded, size: 17),
                        label: const Text('Resubmit for Approval'),
                      ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // Private Verification Documents Manager (CV + Qualifications + Optional Public CV)
          Material(
            color: p.card,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(color: p.border),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Credentials & CV Documents (${prof.documents.length})',
                    style: TextStyle(color: p.textPrimary, fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Private CV & qualification certificates are accessible only to you and verified Admins.',
                    style: TextStyle(color: p.textMuted, fontSize: 11.5),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ElevatedButton.icon(
                        onPressed: () => _uploadVerificationDoc('cv'),
                        icon: const Icon(Icons.upload_file_rounded, size: 17),
                        label: const Text('Upload Private CV'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _uploadVerificationDoc('qualification'),
                        icon: const Icon(Icons.workspace_premium_outlined, size: 17),
                        label: const Text('Add Qualification'),
                      ),
                      if (isApproved)
                        OutlinedButton.icon(
                          onPressed: () => _uploadVerificationDoc('public_cv'),
                          icon: const Icon(Icons.public_rounded, size: 17),
                          label: const Text('Publish Public CV'),
                        ),
                    ],
                  ),
                  if (prof.documents.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    ...prof.documents.map(
                      (d) => ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          d.isPublic ? Icons.public_rounded : Icons.lock_outline_rounded,
                          color: d.isPublic ? Colors.green : p.accent,
                        ),
                        title: Text(d.originalFilename, style: TextStyle(color: p.textPrimary, fontSize: 13)),
                        subtitle: Text('${d.docType.toUpperCase()} • ${d.formattedSize}', style: TextStyle(color: p.textMuted, fontSize: 11)),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.download_rounded, size: 19),
                              onPressed: () => _openDocument(d),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline, color: Colors.redAccent, size: 19),
                              onPressed: () async {
                                await ref.read(teacherRepositoryProvider).deleteDocument(d.id);
                                _load();
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),

          if (isApproved) ...[
            const SizedBox(height: 14),
            // Real Teaching Analytics
            Row(
              children: [
                _statCard(
                  p,
                  '${dash.analytics['assigned_courses_count'] ?? dash.assignedCourses.length}',
                  'Courses',
                  Icons.menu_book_rounded,
                  AppColors.primary,
                  onTap: () => setState(() => _navIndex = 1),
                ),
                const SizedBox(width: 8),
                _statCard(
                  p,
                  '${dash.uniqueStudentsCount}',
                  'Students',
                  Icons.people_rounded,
                  Colors.teal,
                  onTap: () => setState(() => _navIndex = 1),
                ),
                const SizedBox(width: 8),
                _statCard(
                  p,
                  '${dash.studyGroups.length}',
                  'Groups',
                  Icons.groups_rounded,
                  Colors.indigo,
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const StudyGroupsScreen())).then((_) => _load()),
                ),
                const SizedBox(width: 8),
                _statCard(
                  p,
                  '${dash.pendingReviewsCount}',
                  'To Grade',
                  Icons.grading_rounded,
                  Colors.orange,
                  onTap: () => setState(() {
                    _quizInitialTab = 1;
                    _navIndex = 3;
                  }),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Quick Links Row
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ElevatedButton.icon(
                  onPressed: () {
                    Navigator.push(context, MaterialPageRoute(builder: (_) => const StudyGroupsScreen())).then((_) => _load());
                  },
                  icon: const Icon(Icons.groups_rounded, size: 18),
                  label: const Text('Manage Study Groups'),
                ),
                OutlinedButton.icon(
                  onPressed: () => setState(() => _navIndex = 3),
                  icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                  label: const Text('AI Quizzes & Grading'),
                ),
                OutlinedButton.icon(
                  onPressed: _requestCourseAssignmentDialog,
                  icon: const Icon(Icons.add_task_rounded, size: 18),
                  label: const Text('Request Course Assignment'),
                ),
              ],
            ),

            const SizedBox(height: 16),
            Text('Upcoming Live Sessions (${dash.upcomingSessions.length})', style: TextStyle(color: p.textPrimary, fontWeight: FontWeight.bold, fontSize: 15)),
            const SizedBox(height: 8),
            if (dash.upcomingSessions.isEmpty)
              Text('No upcoming scheduled sessions yet.', style: TextStyle(color: p.textMuted))
            else
              ...dash.upcomingSessions.map(
                (s) => Card(
                  child: ListTile(
                    leading: Icon(Icons.video_call_rounded, color: p.accent),
                    title: Text(s['title']?.toString() ?? 'Session'),
                    subtitle: Text(
                      s['scheduled_start'] != null
                          ? DateFormat('MMM d, HH:mm').format(DateTime.parse(s['scheduled_start'].toString()).toLocal())
                          : '',
                    ),
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildCoursesTab(
    AppPalette p,
    TeacherDashboardData dash,
    bool isApproved,
  ) {
    if (!isApproved) {
      return _lockedFeatureView(
        p,
        title: 'Course Access Pending Admin Approval',
        subtitle: 'Courses assigned by Administrators appear here once your verification status is APPROVED.',
      );
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.blue.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Text(
              'Course & video creation, editing, and publishing belong strictly to Platform Administrators. Teachers can teach assigned courses, message enrolled students, and report content issues.',
              style: TextStyle(fontSize: 12),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Assigned Courses (${dash.assignedCourses.length})',
                style: TextStyle(color: p.textPrimary, fontWeight: FontWeight.bold, fontSize: 16),
              ),
              TextButton.icon(
                onPressed: _requestCourseAssignmentDialog,
                icon: const Icon(Icons.add_circle_outline, size: 18),
                label: const Text('Request Course'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (dash.assignedCourses.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Text('No courses assigned yet. Submit a course assignment request to Admin.'),
              ),
            )
          else
            ...dash.assignedCourses.map(
              (c) => Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  title: Text(c.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text('${c.gradeLevel ?? c.level} • ${c.enrolledStudentsCount} students • ${c.roleInCourse}'),
                  trailing: PopupMenuButton<String>(
                    onSelected: (v) {
                      if (v == 'students') _showCourseStudentsSheet(c);
                      if (v == 'report') _reportCourseIssueDialog(c);
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'students', child: Text('View Students / Chat / Call')),
                      PopupMenuItem(value: 'report', child: Text('Report Content Issue')),
                    ],
                  ),
                  onTap: () => _showCourseStudentsSheet(c),
                ),
              ),
            ),
          if (dash.assignmentRequests.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text('My Assignment Requests', style: TextStyle(color: p.textPrimary, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            ...dash.assignmentRequests.map(
              (r) => Card(
                child: ListTile(
                  title: Text(r['course_title']?.toString() ?? 'Course #${r['course_id']}'),
                  subtitle: Text(r['review_note']?.toString() ?? r['reason']?.toString() ?? ''),
                  trailing: Chip(label: Text('${r['status']}'.toUpperCase())),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _statCard(
    AppPalette p,
    String val,
    String label,
    IconData icon,
    Color color, {
    VoidCallback? onTap,
  }) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
          decoration: BoxDecoration(
            color: p.card,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: p.border),
          ),
          child: Column(
            children: [
              Icon(icon, color: color, size: 20),
              const SizedBox(height: 4),
              Text(val, style: TextStyle(color: p.textPrimary, fontSize: 16, fontWeight: FontWeight.bold)),
              Text(label, style: TextStyle(color: p.textMuted, fontSize: 10.5)),
            ],
          ),
        ),
      ),
    );
  }
}

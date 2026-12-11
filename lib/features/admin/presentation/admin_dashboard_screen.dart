import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/core/localization/app_localizations.dart';
import 'package:smartlearn_ai/core/network/api_client.dart';
import 'package:smartlearn_ai/core/theme/app_palette.dart';
import 'package:smartlearn_ai/features/admin/data/admin_repository.dart';
import 'package:smartlearn_ai/features/auth/presentation/auth_provider.dart';
import 'package:smartlearn_ai/features/curriculum/presentation/admin_curriculum_manager_screen.dart';
import 'package:smartlearn_ai/features/library/presentation/admin_library_manager_screen.dart';
import 'package:smartlearn_ai/features/teacher/data/teacher_repository.dart';
import 'package:smartlearn_ai/features/videos/presentation/admin_video_manager_screen.dart';
import 'package:url_launcher/url_launcher.dart';

class AdminDashboardScreen extends ConsumerStatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  ConsumerState<AdminDashboardScreen> createState() =>
      _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends ConsumerState<AdminDashboardScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  AdminOverviewModel _overview = const AdminOverviewModel();
  List<TeacherApplicationModel> _applications = [];
  String _appStatusFilter = 'PENDING';
  List<Map<String, dynamic>> _assignmentRequests = [];
  List<Map<String, dynamic>> _courses = [];
  List<Map<String, dynamic>> _users = [];
  List<Map<String, dynamic>> _reports = [];
  List<Map<String, dynamic>> _groups = [];
  List<Map<String, dynamic>> _auditLogs = [];
  String _userRoleFilter = 'all';
  bool _includeDeletedUsers = false;

  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);
    _loadAll();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final repo = ref.read(adminRepositoryProvider);
      final results = await Future.wait([
        repo.getOverview(),
        repo.listTeacherVerifications(status: _appStatusFilter),
        repo.listCourseAssignmentRequests(status: 'pending'),
        repo.listCourses(includeUnpublished: true, includeDeleted: true),
        repo.listUsers(role: _userRoleFilter, includeDeleted: _includeDeletedUsers),
        repo.listReports(),
        repo.listGroups(),
        repo.listAuditLogs(),
      ]);
      if (!mounted) return;
      setState(() {
        _overview = results[0] as AdminOverviewModel;
        _applications = results[1] as List<TeacherApplicationModel>;
        _assignmentRequests = results[2] as List<Map<String, dynamic>>;
        _courses = results[3] as List<Map<String, dynamic>>;
        _users = results[4] as List<Map<String, dynamic>>;
        _reports = results[5] as List<Map<String, dynamic>>;
        _groups = results[6] as List<Map<String, dynamic>>;
        _auditLogs = results[7] as List<Map<String, dynamic>>;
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
      SnackBar(content: Text(msg), backgroundColor: error ? Colors.redAccent : Colors.green),
    );
  }

  Future<void> _openProtectedTeacherDoc(TeacherDocumentModel doc) async {
    try {
      final path = await ref
          .read(adminRepositoryProvider)
          .downloadProtectedTeacherDocument(doc.downloadUrl, doc.originalFilename);
      if (!mounted) return;
      if (await File(path).exists()) {
        await launchUrl(Uri.file(path), mode: LaunchMode.externalApplication);
      }
    } catch (e) {
      _snack(e.toString().replaceFirst('Exception: ', ''), error: true);
    }
  }

  Future<void> _rejectTeacherDialog(TeacherApplicationModel app) async {
    final reasonCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Reject ${app.fullName}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: reasonCtrl,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Rejection Reason (Required)',
                hintText: 'Specify missing credentials, blurry CV, etc.',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: notesCtrl,
              decoration: const InputDecoration(labelText: 'Internal Audit Note (Optional)'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent, foregroundColor: Colors.white),
            onPressed: () async {
              if (reasonCtrl.text.trim().isEmpty) {
                _snack('A clear rejection reason is required.', error: true);
                return;
              }
              try {
                await ref.read(adminRepositoryProvider).rejectTeacher(
                      app.userId,
                      reason: reasonCtrl.text,
                      adminNotes: notesCtrl.text,
                    );
                if (!ctx.mounted) return;
                Navigator.pop(ctx);
                _snack('Teacher application rejected and applicant notified.');
                _loadAll();
              } catch (e) {
                _snack(e.toString().replaceFirst('Exception: ', ''), error: true);
              }
            },
            child: const Text('Confirm Reject'),
          ),
        ],
      ),
    );
    reasonCtrl.dispose();
    notesCtrl.dispose();
  }

  Future<void> _showTeacherDetailsDialog(TeacherApplicationModel app) async {
    final p = AppPalette.of(context);
    final isApproved = app.verificationStatus == 'APPROVED';
    final isRejected = app.verificationStatus == 'REJECTED';
    final statusColor = isApproved
        ? const Color(0xFF16A34A)
        : (isRejected ? const Color(0xFFDC2626) : const Color(0xFFD97706));

    await showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        backgroundColor: p.card,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 580, maxHeight: 720),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header
              Container(
                padding: const EdgeInsets.fromLTRB(20, 16, 12, 16),
                decoration: BoxDecoration(
                  color: p.isDark ? const Color(0xFF0F1E40) : const Color(0xFFF1F5F9),
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 22,
                      backgroundColor: p.accent.withOpacity(0.18),
                      child: Text(
                        app.fullName.isNotEmpty ? app.fullName[0].toUpperCase() : 'T',
                        style: TextStyle(color: p.accent, fontWeight: FontWeight.bold, fontSize: 18),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            app.fullName,
                            style: TextStyle(
                              color: p.textPrimary,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              Text(
                                app.username != null ? '@${app.username}' : 'Teacher ID: ${app.userId}',
                                style: TextStyle(color: p.accent, fontSize: 12, fontWeight: FontWeight.w600),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: statusColor.withOpacity(0.15),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: statusColor.withOpacity(0.5)),
                                ),
                                child: Text(
                                  app.verificationStatus,
                                  style: TextStyle(
                                    color: statusColor,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.close_rounded, color: p.textMuted),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
              ),

              // Content
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Section 1: Contact & Account Info
                      _buildDetailSectionTitle('Contact & Account Details', Icons.contact_mail_outlined, p),
                      const SizedBox(height: 8),
                      _buildDetailRow('Email', app.email, Icons.email_outlined, p),
                      if (app.phone != null && app.phone!.isNotEmpty)
                        _buildDetailRow('Phone', app.phone!, Icons.phone_outlined, p),
                      if (app.username != null && app.username!.isNotEmpty)
                        _buildDetailRow('Username', '@${app.username}', Icons.alternate_email_rounded, p),
                      if (app.submittedAt != null)
                        _buildDetailRow(
                          'Applied Date',
                          '${app.submittedAt!.year}-${app.submittedAt!.month.toString().padLeft(2, '0')}-${app.submittedAt!.day.toString().padLeft(2, '0')}',
                          Icons.calendar_today_outlined,
                          p,
                        ),

                      const SizedBox(height: 16),
                      // Section 2: Academic & Teaching Profile
                      _buildDetailSectionTitle('Academic & Teaching Profile', Icons.school_outlined, p),
                      const SizedBox(height: 8),
                      _buildDetailRow('Institution', app.institution ?? 'Not specified', Icons.account_balance_outlined, p),
                      _buildDetailRow('Department / Subject', app.department ?? 'Not specified', Icons.menu_book_outlined, p),
                      _buildDetailRow('Qualification', app.qualification ?? 'Not specified', Icons.workspace_premium_outlined, p),
                      if (app.educationLevel != null && app.educationLevel!.isNotEmpty)
                        _buildDetailRow('Target Education Level', app.educationLevel!, Icons.layers_outlined, p),
                      if (app.gradeOrYear != null && app.gradeOrYear!.isNotEmpty)
                        _buildDetailRow('Grade / Year Taught', app.gradeOrYear!, Icons.grade_outlined, p),

                      if (app.bio != null && app.bio!.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        _buildDetailSectionTitle('Professional Statement / Bio', Icons.description_outlined, p),
                        const SizedBox(height: 8),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: p.inputFill,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: p.border),
                          ),
                          child: Text(
                            app.bio!,
                            style: TextStyle(color: p.textPrimary, fontSize: 13, height: 1.45),
                          ),
                        ),
                      ],

                      if (app.learningGoals != null && app.learningGoals!.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        _buildDetailSectionTitle('Teaching Objectives & Goals', Icons.flag_outlined, p),
                        const SizedBox(height: 8),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: p.inputFill,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: p.border),
                          ),
                          child: Text(
                            app.learningGoals!,
                            style: TextStyle(color: p.textPrimary, fontSize: 13, height: 1.45),
                          ),
                        ),
                      ],

                      const SizedBox(height: 16),
                      // Section 3: Verification Documents
                      _buildDetailSectionTitle('Verification Documents (${app.documents.length})', Icons.folder_shared_outlined, p),
                      const SizedBox(height: 8),
                      if (app.documents.isNotEmpty)
                        Column(
                          children: app.documents.map((d) {
                            return Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: p.inputFill,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: p.border),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: p.accent.withOpacity(0.12),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Icon(Icons.picture_as_pdf_outlined, color: p.accent, size: 20),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          d.originalFilename,
                                          style: TextStyle(
                                            color: p.textPrimary,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 13,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        Text(
                                          '${d.docType.toUpperCase()} • ${(d.fileSize / 1024).toStringAsFixed(1)} KB',
                                          style: TextStyle(color: p.textMuted, fontSize: 11),
                                        ),
                                      ],
                                    ),
                                  ),
                                  ElevatedButton.icon(
                                    onPressed: () => _openProtectedTeacherDoc(d),
                                    style: ElevatedButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                    ),
                                    icon: const Icon(Icons.open_in_new_rounded, size: 14),
                                    label: const Text('View Doc', style: TextStyle(fontSize: 11)),
                                  ),
                                ],
                              ),
                            );
                          }).toList(),
                        )
                      else
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.amber.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: Colors.amber.withOpacity(0.4)),
                          ),
                          child: const Row(
                            children: [
                              Icon(Icons.warning_amber_rounded, color: Colors.amber, size: 18),
                              SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'No verification documents uploaded yet.',
                                  style: TextStyle(color: Colors.amber, fontSize: 12),
                                ),
                              ),
                            ],
                          ),
                        ),

                      if (app.rejectionReason != null) ...[
                        const SizedBox(height: 16),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.redAccent.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: Colors.redAccent.withOpacity(0.4)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Rejection Reason:', style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold, fontSize: 12)),
                              const SizedBox(height: 4),
                              Text(app.rejectionReason!, style: TextStyle(color: p.textPrimary, fontSize: 12)),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),

              // Bottom Actions
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: p.isDark ? const Color(0xFF0F1E40) : const Color(0xFFF8FAFC),
                  borderRadius: const BorderRadius.vertical(bottom: Radius.circular(20)),
                  border: Border(top: BorderSide(color: p.border)),
                ),
                child: Row(
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: Text('Close', style: TextStyle(color: p.textMuted)),
                    ),
                    const Spacer(),
                    if (!isApproved) ...[
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.redAccent,
                          side: const BorderSide(color: Colors.redAccent),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        ),
                        onPressed: () {
                          Navigator.pop(ctx);
                          _rejectTeacherDialog(app);
                        },
                        icon: const Icon(Icons.close_rounded, size: 16),
                        label: const Text('Reject'),
                      ),
                      const SizedBox(width: 10),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF16A34A),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        ),
                        onPressed: () async {
                          Navigator.pop(ctx);
                          await ref.read(adminRepositoryProvider).approveTeacher(app.userId);
                          _snack('Approved ${app.fullName}.');
                          _loadAll();
                        },
                        icon: const Icon(Icons.check_rounded, size: 16),
                        label: const Text('Approve'),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDetailSectionTitle(String title, IconData icon, AppPalette p) {
    return Row(
      children: [
        Icon(icon, size: 16, color: p.accent),
        const SizedBox(width: 6),
        Text(
          title,
          style: TextStyle(
            color: p.textPrimary,
            fontWeight: FontWeight.bold,
            fontSize: 13.5,
          ),
        ),
      ],
    );
  }

  Widget _buildDetailRow(String label, String value, IconData icon, AppPalette p) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 14, color: p.textMuted),
          const SizedBox(width: 8),
          SizedBox(
            width: 130,
            child: Text(
              label,
              style: TextStyle(color: p.textMuted, fontSize: 12),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                color: p.textPrimary,
                fontWeight: FontWeight.w600,
                fontSize: 12.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showCreateCourseDialog() async {
    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    String level = 'Grade 12';
    String stream = 'Natural Science';
    bool publishNow = true;
    int? assignedTeacherId;

    final approvedTeachers = _users
        .where((u) => u['role'] == 'teacher' && u['verification_status'] == 'APPROVED' && u['deleted_at'] == null)
        .toList();

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Admin: Create Course'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Course Title')),
                const SizedBox(height: 8),
                TextField(controller: descCtrl, maxLines: 3, decoration: const InputDecoration(labelText: 'Description')),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: level,
                  decoration: const InputDecoration(labelText: 'Level'),
                  items: const ['Grade 9', 'Grade 10', 'Grade 11', 'Grade 12', 'University']
                      .map((l) => DropdownMenuItem(value: l, child: Text(l)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setS(() => level = v);
                  },
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: stream,
                  decoration: const InputDecoration(labelText: 'Academic Stream'),
                  items: const ['General', 'Natural Science', 'Social Science', 'Engineering & Tech']
                      .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setS(() => stream = v);
                  },
                ),
                const SizedBox(height: 8),
                if (approvedTeachers.isNotEmpty)
                  DropdownButtonFormField<int?>(
                    initialValue: assignedTeacherId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Assign Verified Teacher (Optional)'),
                    items: [
                      const DropdownMenuItem<int?>(value: null, child: Text('Unassigned')),
                      ...approvedTeachers.map((t) => DropdownMenuItem<int?>(
                            value: (t['id'] as num).toInt(),
                            child: Text(t['full_name']?.toString() ?? 'Teacher'),
                          )),
                    ],
                    onChanged: (v) => setS(() => assignedTeacherId = v),
                  ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Publish immediately'),
                  value: publishNow,
                  onChanged: (v) => setS(() => publishNow = v ?? true),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                if (titleCtrl.text.trim().length < 2 || descCtrl.text.trim().isEmpty) return;
                try {
                  await ref.read(adminRepositoryProvider).createCourse(
                        title: titleCtrl.text,
                        description: descCtrl.text,
                        level: level,
                        gradeLevel: level,
                        stream: stream,
                        isPublished: publishNow,
                        assignedTeacherId: assignedTeacherId,
                      );
                  if (!ctx.mounted) return;
                  Navigator.pop(ctx);
                  _snack('Course created.');
                  _loadAll();
                } catch (e) {
                  _snack(e.toString().replaceFirst('Exception: ', ''), error: true);
                }
              },
              child: const Text('Create'),
            ),
          ],
        ),
      ),
    );
    titleCtrl.dispose();
    descCtrl.dispose();
  }

  Future<void> _assignTeacherDialog(int courseId, String title) async {
    final approvedTeachers = _users
        .where((u) => u['role'] == 'teacher' && u['verification_status'] == 'APPROVED' && u['deleted_at'] == null)
        .toList();
    if (approvedTeachers.isEmpty) {
      _snack('No approved teachers available to assign.', error: true);
      return;
    }
    int selectedTid = (approvedTeachers.first['id'] as num).toInt();
    String roleIn = 'primary';

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text('Assign Teacher: $title'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<int>(
                initialValue: selectedTid,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Approved Teacher'),
                items: approvedTeachers
                    .map((t) => DropdownMenuItem<int>(
                          value: (t['id'] as num).toInt(),
                          child: Text('${t['full_name']} (${t['email']})'),
                        ))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setS(() => selectedTid = v);
                },
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: roleIn,
                decoration: const InputDecoration(labelText: 'Course Role'),
                items: const [
                  DropdownMenuItem(value: 'primary', child: Text('Primary Teacher')),
                  DropdownMenuItem(value: 'co_teacher', child: Text('Co-Teacher')),
                ],
                onChanged: (v) {
                  if (v != null) setS(() => roleIn = v);
                },
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                try {
                  await ref
                      .read(adminRepositoryProvider)
                      .assignTeacherToCourse(courseId, selectedTid, roleInCourse: roleIn);
                  if (!ctx.mounted) return;
                  Navigator.pop(ctx);
                  _snack('Teacher assigned.');
                  _loadAll();
                } catch (e) {
                  _snack(e.toString().replaceFirst('Exception: ', ''), error: true);
                }
              },
              child: const Text('Assign'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _enrollStudentDialog(int courseId, String title) async {
    final students = _users
        .where((u) => u['role'] == 'student' && u['deleted_at'] == null)
        .toList();
    if (students.isEmpty) {
      _snack('No student accounts found.', error: true);
      return;
    }
    int selectedSid = (students.first['id'] as num).toInt();

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text('Enroll Student in $title'),
          content: DropdownButtonFormField<int>(
            initialValue: selectedSid,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Student'),
            items: students
                .map((s) => DropdownMenuItem<int>(
                      value: (s['id'] as num).toInt(),
                      child: Text('${s['full_name']} (${s['email']})'),
                    ))
                .toList(),
            onChanged: (v) {
              if (v != null) setS(() => selectedSid = v);
            },
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                try {
                  await ref.read(adminRepositoryProvider).enrollStudentInCourse(courseId, selectedSid);
                  if (!ctx.mounted) return;
                  Navigator.pop(ctx);
                  _snack('Student enrolled.');
                  _loadAll();
                } catch (e) {
                  _snack(e.toString().replaceFirst('Exception: ', ''), error: true);
                }
              },
              child: const Text('Enroll'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _broadcastDialog() async {
    final titleCtrl = TextEditingController();
    final bodyCtrl = TextEditingController();
    String targetRole = 'all';

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Broadcast Platform Notification'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: targetRole,
                decoration: const InputDecoration(labelText: 'Audience'),
                items: const [
                  DropdownMenuItem(value: 'all', child: Text('All Active Users')),
                  DropdownMenuItem(value: 'student', child: Text('Students Only')),
                  DropdownMenuItem(value: 'teacher', child: Text('Teachers Only')),
                ],
                onChanged: (v) {
                  if (v != null) setS(() => targetRole = v);
                },
              ),
              const SizedBox(height: 8),
              TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Title')),
              const SizedBox(height: 8),
              TextField(controller: bodyCtrl, maxLines: 3, decoration: const InputDecoration(labelText: 'Message')),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                if (titleCtrl.text.trim().isEmpty || bodyCtrl.text.trim().isEmpty) return;
                try {
                  final cnt = await ref.read(adminRepositoryProvider).broadcastNotification(
                        title: titleCtrl.text,
                        body: bodyCtrl.text,
                        targetRole: targetRole,
                      );
                  if (!ctx.mounted) return;
                  Navigator.pop(ctx);
                  _snack('Notification dispatched to $cnt users.');
                } catch (e) {
                  _snack(e.toString().replaceFirst('Exception: ', ''), error: true);
                }
              },
              child: const Text('Send Broadcast'),
            ),
          ],
        ),
      ),
    );
    titleCtrl.dispose();
    bodyCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Scaffold(
      backgroundColor: p.bgTop,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(context.tr('admin_control_panel'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            Text(
              '${_overview.databaseEngine} • ${_overview.totalUsers} users • ${_overview.pendingTeacherVerifications} pending approvals',
              style: const TextStyle(fontSize: 11, color: Colors.grey),
            ),
          ],
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(tooltip: 'Broadcast', icon: const Icon(Icons.campaign_rounded), onPressed: _broadcastDialog),
          IconButton(tooltip: 'Refresh', icon: const Icon(Icons.refresh_rounded), onPressed: _loadAll),
          IconButton(
            tooltip: context.tr('sign_out'),
            icon: const Icon(Icons.logout, color: Colors.redAccent),
            onPressed: () => ref.read(authStateProvider.notifier).logout(),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          indicatorColor: const Color(0xFFDC2626),
          labelColor: const Color(0xFFDC2626),
          tabs: [
            const Tab(icon: Icon(Icons.dashboard_rounded), text: 'Overview'),
            Tab(icon: const Icon(Icons.verified_user_rounded), text: 'Approvals (${_overview.pendingTeacherVerifications})'),
            const Tab(icon: Icon(Icons.menu_book_rounded), text: 'Courses'),
            const Tab(icon: Icon(Icons.manage_accounts_rounded), text: 'Users & Reports'),
            const Tab(icon: Icon(Icons.security_rounded), text: 'Audit Logs'),
          ],
        ),
      ),
      body: Column(
        children: [
          if (_loading) const LinearProgressIndicator(minHeight: 2),
          if (_error != null)
            Container(
              width: double.infinity,
              color: Colors.red.withValues(alpha: 0.1),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  Expanded(child: Text(_error!, style: TextStyle(color: p.textPrimary, fontSize: 12))),
                  TextButton(onPressed: _loadAll, child: const Text('Retry')),
                ],
              ),
            ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildOverviewTab(),
                _buildApprovalsTab(),
                _buildCoursesTab(),
                _buildUsersAndReportsTab(),
                _buildAuditLogsTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showBackendConnectionDialog() async {
    final hostCtrl = TextEditingController(text: ApiClient.baseUrl);
    String? probeMsg;
    bool? probeOk;
    bool probing = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Backend & Video Server Endpoint'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Active API URL: ${ApiClient.baseUrl}',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: hostCtrl,
                  decoration: const InputDecoration(
                    labelText: 'PC LAN IP or HTTPS URL',
                    hintText: '192.168.3.17 or https://api.smartlearn.ai',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                if (probeMsg != null)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: (probeOk == true ? Colors.green : Colors.redAccent).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(probeMsg!, style: const TextStyle(fontSize: 12)),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: probing
                  ? null
                  : () async {
                      setS(() => probing = true);
                      await ApiClient.resetEndpointToAuto();
                      hostCtrl.text = ApiClient.baseUrl;
                      final ok = await ApiClient.testBaseUrl(ApiClient.baseUrl);
                      setS(() {
                        probing = false;
                        probeOk = ok;
                        probeMsg = ok
                            ? 'Auto-detected reachable server at ${ApiClient.baseUrl}'
                            : 'No server answered on local candidates (${ApiClient.baseUrl}).';
                      });
                    },
              child: const Text('Auto-Detect'),
            ),
            TextButton(
              onPressed: probing
                  ? null
                  : () async {
                      setS(() => probing = true);
                      final ok = await ApiClient.testConnection(hostCtrl.text.trim());
                      setS(() {
                        probing = false;
                        probeOk = ok;
                        probeMsg = ok
                            ? 'Reachable! Backend health check returned 200 OK.'
                            : 'Unreachable. Check PC LAN IP, uvicorn 0.0.0.0:8000, and Firewall port 8000.';
                      });
                    },
              child: const Text('Test'),
            ),
            ElevatedButton(
              onPressed: probing
                  ? null
                  : () async {
                      try {
                        await ApiClient.setCustomEndpoint(hostCtrl.text);
                        if (!ctx.mounted) return;
                        Navigator.pop(ctx);
                        _snack('Backend endpoint updated: ${ApiClient.baseUrl}');
                        _loadAll();
                      } catch (e) {
                        setS(() {
                          probeOk = false;
                          probeMsg = e.toString().replaceFirst('Exception: ', '');
                        });
                      }
                    },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    hostCtrl.dispose();
  }

  Widget _buildOverviewTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            _metricChip('Students', '${_overview.studentsCount}', Colors.blue),
            _metricChip('Approved Teachers', '${_overview.approvedTeachersCount}', Colors.green),
            _metricChip('Pending Teachers', '${_overview.pendingTeachersCount}', Colors.amber),
            _metricChip('Published Courses', '${_overview.coursesPublished}/${_overview.coursesTotal}', Colors.indigo),
            _metricChip('Videos', '${_overview.videosTotal}', Colors.purple),
            _metricChip('Library Books', '${_overview.libraryResourcesTotal}', Colors.teal),
            _metricChip('Study Groups', '${_overview.studyGroupsTotal}', Colors.cyan),
            _metricChip('Open Reports', '${_overview.openReports}', Colors.redAccent),
          ],
        ),
        const SizedBox(height: 18),
        Card(
          key: const Key('admin_curriculum_manager_card'),
          child: ListTile(
            leading: const Icon(Icons.school_rounded, color: Colors.deepPurple),
            title: const Text('Ethiopian Curriculum Manager', style: TextStyle(fontWeight: FontWeight.bold)),
            subtitle: const Text('Manage Grades 9-12 subjects, streams, units, lessons, PDFs, coverage & bulk import'),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const AdminCurriculumManagerScreen()),
            ),
          ),
        ),
        Card(
          key: const Key('admin_import_curriculum_books_card'),
          child: ListTile(
            leading: const Icon(Icons.menu_book_rounded, color: Colors.indigo),
            title: Text(context.tr('import_curriculum_books'), style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text(context.tr('admin_import_books_sub')),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const AdminLibraryManagerScreen()),
            ),
          ),
        ),
        Card(
          key: const Key('admin_manage_app_store_card'),
          child: ListTile(
            leading: const Icon(Icons.apps_rounded, color: Colors.blue),
            title: Text(context.tr('edu_app_store_catalog'), style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text(context.tr('admin_app_store_sub')),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const AdminLibraryManagerScreen(initialTabIndex: 4)),
            ),
          ),
        ),
        Card(
          key: const Key('admin_manage_videos_card'),
          child: ListTile(
            leading: const Icon(Icons.ondemand_video_rounded, color: Colors.purple),
            title: Text(context.tr('admin_video_manager'), style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: const Text('Add, edit, publish, soft-delete & restore course video lessons'),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const AdminVideoManagerScreen()),
            ),
          ),
        ),
        Card(
          key: const Key('admin_server_connection_card'),
          child: ListTile(
            leading: const Icon(Icons.lan_rounded, color: Colors.cyan),
            title: const Text('Backend & Video Server Connection', style: TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text(
              ApiClient.baseUrl,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: const Icon(Icons.tune_rounded, size: 18),
            onTap: _showBackendConnectionDialog,
          ),
        ),
        const SizedBox(height: 14),
        const Text('AI Provider Configuration (Backend Env)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
        const SizedBox(height: 8),
        ..._overview.aiProviders.map(
          (ap) => Card(
            child: ListTile(
              leading: Icon(
                ap['configured'] == true ? Icons.check_circle : Icons.highlight_off,
                color: ap['configured'] == true ? Colors.green : Colors.grey,
              ),
              title: Text(ap['name']?.toString() ?? 'Provider'),
              subtitle: Text(ap['configured'] == true ? 'API key configured on server' : 'Not configured'),
              trailing: ap['id'] == _overview.defaultAiProvider
                  ? const Chip(label: Text('DEFAULT'))
                  : null,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildApprovalsTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Wrap(
          spacing: 8,
          children: ['PENDING', 'REJECTED', 'APPROVED', 'ALL']
              .map(
                (st) => ChoiceChip(
                  label: Text(st),
                  selected: _appStatusFilter == st,
                  onSelected: (_) async {
                    setState(() => _appStatusFilter = st);
                    final apps = await ref.read(adminRepositoryProvider).listTeacherVerifications(status: st);
                    if (mounted) setState(() => _applications = apps);
                  },
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 12),
        if (_applications.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Text('No teacher applications match this status filter.'),
            ),
          )
        else
          ..._applications.map(
            (app) => Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            app.fullName,
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                          ),
                        ),
                        Chip(label: Text(app.verificationStatus)),
                      ],
                    ),
                    Text('${app.email}${app.username != null ? ' • @${app.username}' : ''}'),
                    if (app.phone != null) Text('Phone: ${app.phone}'),
                    Text('${app.institution ?? 'Institution'} • ${app.department ?? 'Subject'} • ${app.qualification ?? ''}'),
                    if (app.bio != null && app.bio!.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(app.bio!, style: const TextStyle(fontSize: 12.5)),
                      ),
                    if (app.rejectionReason != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text('Rejection reason: ${app.rejectionReason}', style: const TextStyle(color: Colors.redAccent)),
                      ),
                    const SizedBox(height: 8),
                    if (app.documents.isNotEmpty)
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: app.documents
                            .map(
                              (d) => ActionChip(
                                avatar: const Icon(Icons.description_outlined, size: 16),
                                label: Text('${d.docType.toUpperCase()}: ${d.originalFilename}'),
                                onPressed: () => _openProtectedTeacherDoc(d),
                              ),
                            )
                            .toList(),
                      )
                    else
                      const Text('No verification documents uploaded yet.', style: TextStyle(fontSize: 12, color: Colors.orange)),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        FilledButton.tonalIcon(
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          ),
                          onPressed: () => _showTeacherDetailsDialog(app),
                          icon: const Icon(Icons.visibility_rounded, size: 18),
                          label: const Text('View All Info'),
                        ),
                        if (app.verificationStatus != 'APPROVED') ...[
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF16A34A),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            ),
                            onPressed: () async {
                              await ref.read(adminRepositoryProvider).approveTeacher(app.userId);
                              _snack('Approved ${app.fullName}.');
                              _loadAll();
                            },
                            icon: const Icon(Icons.check_rounded, size: 18),
                            label: const Text('Approve'),
                          ),
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.redAccent,
                              side: const BorderSide(color: Colors.redAccent),
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            ),
                            onPressed: () => _rejectTeacherDialog(app),
                            icon: const Icon(Icons.close_rounded, size: 18),
                            label: const Text('Reject'),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),

        if (_assignmentRequests.isNotEmpty) ...[
          const SizedBox(height: 16),
          const Text('Course Assignment Requests', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
          const SizedBox(height: 8),
          ..._assignmentRequests.map(
            (req) => Card(
              child: ListTile(
                title: Text('${req['teacher_name']} -> ${req['course_title']}'),
                subtitle: Text(req['reason']?.toString() ?? ''),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.check_circle, color: Colors.green),
                      onPressed: () async {
                        await ref.read(adminRepositoryProvider).decideAssignmentRequest(
                              (req['id'] as num).toInt(),
                              decision: 'approve',
                            );
                        _loadAll();
                      },
                    ),
                    IconButton(
                      icon: const Icon(Icons.cancel, color: Colors.redAccent),
                      onPressed: () async {
                        await ref.read(adminRepositoryProvider).decideAssignmentRequest(
                              (req['id'] as num).toInt(),
                              decision: 'reject',
                            );
                        _loadAll();
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildCoursesTab() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Platform Courses (${_courses.length})', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
              ElevatedButton.icon(
                onPressed: _showCreateCourseDialog,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('New Course'),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: _courses.length,
            itemBuilder: (_, idx) {
              final c = _courses[idx];
              final cid = (c['id'] as num).toInt();
              final isPublished = c['is_published'] as bool? ?? false;
              final isDeleted = c['deleted_at'] != null;
              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  title: Text(c['title']?.toString() ?? 'Course', style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text(
                    '${c['level']} • ${isPublished ? 'Published' : 'Draft'}${isDeleted ? ' • DELETED' : ''} • ${c['enrollment_count'] ?? 0} students',
                  ),
                  trailing: PopupMenuButton<String>(
                    onSelected: (v) async {
                      final repo = ref.read(adminRepositoryProvider);
                      if (v == 'toggle_pub') {
                        await repo.updateCourse(cid, isPublished: !isPublished);
                        _loadAll();
                      } else if (v == 'assign') {
                        await _assignTeacherDialog(cid, c['title']?.toString() ?? 'Course');
                      } else if (v == 'enroll') {
                        await _enrollStudentDialog(cid, c['title']?.toString() ?? 'Course');
                      } else if (v == 'delete') {
                        await repo.softDeleteCourse(cid);
                        _loadAll();
                      } else if (v == 'restore') {
                        await repo.restoreCourse(cid);
                        _loadAll();
                      }
                    },
                    itemBuilder: (_) => [
                      PopupMenuItem(
                        value: 'toggle_pub',
                        child: Text(isPublished ? 'Unpublish' : 'Publish'),
                      ),
                      const PopupMenuItem(value: 'assign', child: Text('Assign Approved Teacher')),
                      const PopupMenuItem(value: 'enroll', child: Text('Enroll Student')),
                      if (!isDeleted)
                        const PopupMenuItem(value: 'delete', child: Text('Soft Delete')),
                      if (isDeleted)
                        const PopupMenuItem(value: 'restore', child: Text('Restore Course')),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildUsersAndReportsTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: _userRoleFilter,
                decoration: const InputDecoration(labelText: 'Filter Role', isDense: true),
                items: const [
                  DropdownMenuItem(value: 'all', child: Text('All Roles')),
                  DropdownMenuItem(value: 'student', child: Text('Students')),
                  DropdownMenuItem(value: 'teacher', child: Text('Teachers')),
                  DropdownMenuItem(value: 'admin', child: Text('Admins')),
                ],
                onChanged: (v) {
                  if (v != null) {
                    setState(() => _userRoleFilter = v);
                    _loadAll();
                  }
                },
              ),
            ),
            const SizedBox(width: 10),
            FilterChip(
              label: const Text('Show Deleted'),
              selected: _includeDeletedUsers,
              onSelected: (v) {
                setState(() => _includeDeletedUsers = v);
                _loadAll();
              },
            ),
          ],
        ),
        const SizedBox(height: 12),
        ..._users.map(
          (u) {
            final uid = (u['id'] as num).toInt();
            final isSuspended = u['is_suspended'] as bool? ?? false;
            final isDeleted = u['deleted_at'] != null;
            return Card(
              child: ListTile(
                title: Text('${u['full_name']} (${u['role']})', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5)),
                subtitle: Text(
                  '${u['email']}${isSuspended ? ' • SUSPENDED' : ''}${isDeleted ? ' • DELETED' : ''}',
                ),
                trailing: PopupMenuButton<String>(
                  onSelected: (action) async {
                    final repo = ref.read(adminRepositoryProvider);
                    if (action == 'suspend') {
                      await repo.suspendUser(uid, isSuspended: true, reason: 'Suspended by platform admin');
                    } else if (action == 'unsuspend') {
                      await repo.suspendUser(uid, isSuspended: false);
                    } else if (action == 'delete') {
                      await repo.softDeleteUser(uid);
                    } else if (action == 'restore') {
                      await repo.restoreUser(uid);
                    }
                    _loadAll();
                  },
                  itemBuilder: (_) => [
                    if (!isSuspended && !isDeleted)
                      const PopupMenuItem(value: 'suspend', child: Text('Suspend Account')),
                    if (isSuspended)
                      const PopupMenuItem(value: 'unsuspend', child: Text('Lift Suspension')),
                    if (!isDeleted)
                      const PopupMenuItem(value: 'delete', child: Text('Soft Delete')),
                    if (isDeleted)
                      const PopupMenuItem(value: 'restore', child: Text('Restore User')),
                  ],
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 16),
        Text('Study Groups Moderation (${_groups.length})', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
        const SizedBox(height: 8),
        ..._groups.map(
          (g) => Card(
            child: ListTile(
              title: Text(g['name']?.toString() ?? 'Group'),
              subtitle: Text('${g['course_title'] ?? ''} • Owner: ${g['owner_name'] ?? ''} • Status: ${g['status']}'),
              trailing: PopupMenuButton<String>(
                onSelected: (st) async {
                  await ref.read(adminRepositoryProvider).updateGroupStatus((g['id'] as num).toInt(), st);
                  _loadAll();
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'active', child: Text('Set Active')),
                  PopupMenuItem(value: 'suspended', child: Text('Suspend Group')),
                  PopupMenuItem(value: 'archived', child: Text('Archive Group')),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text('Reports Queue (${_reports.length})', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
        const SizedBox(height: 8),
        ..._reports.map(
          (r) => Card(
            child: ListTile(
              title: Text('[${r['report_type']}] ${r['reason']}'),
              subtitle: Text('Status: ${r['status']} • ${r['details'] ?? ''}'),
              trailing: r['status'] == 'open'
                  ? TextButton(
                      onPressed: () async {
                        await ref.read(adminRepositoryProvider).resolveReport(
                              (r['id'] as num).toInt(),
                              status: 'resolved',
                              source: r['source']?.toString() ?? 'report',
                              resolutionNote: 'Reviewed & resolved by Admin',
                            );
                        _loadAll();
                      },
                      child: const Text('Resolve'),
                    )
                  : Chip(label: Text('${r['status']}')),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAuditLogsTab() {
    if (_auditLogs.isEmpty) {
      return const Center(child: Text('No audit log events recorded yet.'));
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _auditLogs.length,
      itemBuilder: (_, idx) {
        final log = _auditLogs[idx];
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            leading: const Icon(Icons.shield_outlined, color: Colors.indigo),
            title: Text(
              '${log['action']}${log['decision'] != null ? ' -> ${log['decision']}' : ''}',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            ),
            subtitle: Text(
              '${log['actor_email'] ?? 'system'} • ${log['target_type'] ?? ''} #${log['target_id'] ?? '-'}${log['reason'] != null ? '\nReason: ${log['reason']}' : ''}',
              style: const TextStyle(fontSize: 11.5),
            ),
          ),
        );
      },
    );
  }

  Widget _metricChip(String label, String value, Color color) {
    return Container(
      width: 156,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: TextStyle(color: color, fontSize: 18, fontWeight: FontWeight.bold)),
          Text(label, style: const TextStyle(fontSize: 11.5)),
        ],
      ),
    );
  }
}

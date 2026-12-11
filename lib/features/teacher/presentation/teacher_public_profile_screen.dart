import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'dart:io';
import 'package:url_launcher/url_launcher.dart';
import 'package:smartlearn_ai/core/network/api_client.dart';
import 'package:smartlearn_ai/core/theme/app_palette.dart';
import 'package:smartlearn_ai/core/widgets/user_avatar.dart';
import 'package:smartlearn_ai/features/teacher/data/teacher_repository.dart';

class TeacherPublicProfileScreen extends ConsumerStatefulWidget {
  final int teacherId;
  final String? initialName;

  const TeacherPublicProfileScreen({
    super.key,
    required this.teacherId,
    this.initialName,
  });

  @override
  ConsumerState<TeacherPublicProfileScreen> createState() =>
      _TeacherPublicProfileScreenState();
}

class _TeacherPublicProfileScreenState
    extends ConsumerState<TeacherPublicProfileScreen> {
  TeacherPublicProfileModel? _profile;
  bool _loading = true;
  String? _error;
  bool _downloadingCv = false;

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
      final p = await ref.read(teacherRepositoryProvider).getPublicProfile(widget.teacherId);
      if (!mounted) return;
      setState(() {
        _profile = p;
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

  Future<void> _openPublicCv(String url) async {
    setState(() => _downloadingCv = true);
    try {
      final repo = ref.read(teacherRepositoryProvider);
      final localPath = await repo.downloadProtectedDocument(url, 'public_cv.pdf');
      if (!mounted) return;
      final file = File(localPath);
      if (await file.exists()) {
        await launchUrl(Uri.file(localPath), mode: LaunchMode.externalApplication);
      }
    } catch (e) {
      if (!mounted) return;
      final tmpDir = await getTemporaryDirectory();
      debugPrint('Public CV open failed ($tmpDir): $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: Colors.redAccent,
        ),
      );
    } finally {
      if (mounted) setState(() => _downloadingCv = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final profile = _profile;

    return Scaffold(
      backgroundColor: p.bgTop,
      appBar: AppBar(
        title: Text(profile?.fullName ?? widget.initialName ?? 'Teacher Profile'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.lock_person_rounded, size: 48, color: p.textMuted),
                        const SizedBox(height: 12),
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
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: p.card,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: p.border),
                      ),
                      child: Column(
                        children: [
                          SmartUserAvatar(
                            fullName: profile!.fullName,
                            avatarUrl: ApiClient.resolveMediaUrl(profile.avatarUrl),
                            size: 80,
                          ),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Flexible(
                                child: Text(
                                  profile.fullName,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: p.textPrimary,
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              if (profile.isVerifiedTeacher) ...[
                                const SizedBox(width: 6),
                                const Icon(Icons.verified_rounded, color: Color(0xFF00E5FF), size: 20),
                              ],
                            ],
                          ),
                          if (profile.username != null && profile.username!.isNotEmpty)
                            Text(
                              '@${profile.username}',
                              style: TextStyle(color: p.accent, fontSize: 13, fontWeight: FontWeight.w600),
                            ),
                          if (profile.professionalTitle != null && profile.professionalTitle!.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(
                                profile.professionalTitle!,
                                textAlign: TextAlign.center,
                                style: TextStyle(color: p.textSecondary, fontSize: 14),
                              ),
                            ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            alignment: WrapAlignment.center,
                            children: [
                              if (profile.institution != null)
                                _chip(p, Icons.account_balance_rounded, profile.institution!),
                              if (profile.department != null)
                                _chip(p, Icons.school_rounded, profile.department!),
                              if (profile.experienceYears > 0)
                                _chip(p, Icons.work_history_rounded, '${profile.experienceYears} yrs experience'),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (profile.bio != null && profile.bio!.trim().isNotEmpty)
                      _sectionCard(
                        p,
                        title: 'Biography',
                        icon: Icons.person_outline_rounded,
                        child: Text(profile.bio!, style: TextStyle(color: p.textSecondary, height: 1.5)),
                      ),
                    if (profile.qualifications != null && profile.qualifications!.trim().isNotEmpty) ...[
                      const SizedBox(height: 12),
                      _sectionCard(
                        p,
                        title: 'Qualifications',
                        icon: Icons.workspace_premium_rounded,
                        child: Text(profile.qualifications!, style: TextStyle(color: p.textPrimary)),
                      ),
                    ],
                    if (profile.teachingSubjects.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      _sectionCard(
                        p,
                        title: 'Teaching Subjects',
                        icon: Icons.menu_book_rounded,
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: profile.teachingSubjects
                              .map((s) => Chip(label: Text(s)))
                              .toList(),
                        ),
                      ),
                    ],
                    if (profile.languages.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      _sectionCard(
                        p,
                        title: 'Languages',
                        icon: Icons.translate_rounded,
                        child: Wrap(
                          spacing: 8,
                          children: profile.languages.map((l) => Chip(label: Text(l))).toList(),
                        ),
                      ),
                    ],
                    if (profile.publicCvDownloadUrl != null) ...[
                      const SizedBox(height: 12),
                      ElevatedButton.icon(
                        onPressed: _downloadingCv ? null : () => _openPublicCv(profile.publicCvDownloadUrl!),
                        icon: _downloadingCv
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.description_rounded),
                        label: const Text('View Published Public CV'),
                      ),
                    ],
                    const SizedBox(height: 12),
                    _sectionCard(
                      p,
                      title: 'Assigned Courses (${profile.assignedCourses.length})',
                      icon: Icons.class_rounded,
                      child: profile.assignedCourses.isEmpty
                          ? Text(
                              'No published courses assigned yet.',
                              style: TextStyle(color: p.textMuted),
                            )
                          : Column(
                              children: profile.assignedCourses
                                  .map(
                                    (c) => ListTile(
                                      contentPadding: EdgeInsets.zero,
                                      leading: Icon(Icons.menu_book, color: p.accent),
                                      title: Text(c.title, style: TextStyle(color: p.textPrimary, fontWeight: FontWeight.w600)),
                                      subtitle: Text(
                                        '${c.gradeLevel ?? c.level} • ${c.enrolledStudentsCount} students',
                                        style: TextStyle(color: p.textMuted, fontSize: 12),
                                      ),
                                    ),
                                  )
                                  .toList(),
                            ),
                    ),
                  ],
                ),
    );
  }

  Widget _chip(AppPalette p, IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: p.accent.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: p.accent),
          const SizedBox(width: 5),
          Text(label, style: TextStyle(color: p.textPrimary, fontSize: 12)),
        ],
      ),
    );
  }

  Widget _sectionCard(
    AppPalette p, {
    required String title,
    required IconData icon,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: p.accent),
              const SizedBox(width: 8),
              Text(
                title,
                style: TextStyle(color: p.textPrimary, fontWeight: FontWeight.bold, fontSize: 15),
              ),
            ],
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}

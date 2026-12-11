import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/core/constants/app_colors.dart';
import 'package:smartlearn_ai/core/localization/app_localizations.dart';
import 'package:smartlearn_ai/features/auth/presentation/auth_provider.dart';
import 'package:smartlearn_ai/features/library/data/library_repository.dart';
import 'package:smartlearn_ai/features/videos/data/video_repository.dart';
import 'package:smartlearn_ai/features/videos/presentation/video_provider.dart';

class AdminVideoManagerScreen extends ConsumerStatefulWidget {
  final int initialTabIndex;

  const AdminVideoManagerScreen({super.key, this.initialTabIndex = 0});

  @override
  ConsumerState<AdminVideoManagerScreen> createState() => _AdminVideoManagerScreenState();
}

class _AdminVideoManagerScreenState extends ConsumerState<AdminVideoManagerScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  // Lookup hierarchy shared with Library
  List<LibraryEducationLevelModel> _levels = [];
  List<LibraryGradeModel> _grades = [];
  List<LibraryStreamModel> _streams = [];
  List<LibrarySubjectModel> _subjects = [];
  List<LibraryInstitutionModel> _institutions = [];
  List<LibraryFacultyModel> _faculties = [];
  List<LibraryDepartmentModel> _departments = [];
  List<LibraryAcademicYearModel> _years = [];
  List<LibrarySemesterModel> _semesters = [];
  List<LibraryCourseModel> _courses = [];
  List<VideoSourceModel> _sources = [];

  bool _targetUniversity = false;
  int? _levelId;
  int? _gradeId;
  int? _streamId;
  int? _subjectId;
  int? _instId;
  int? _facultyId;
  int? _deptId;
  int? _yearId;
  int? _semesterId;
  int? _courseId;
  int? _sourceId;

  // Add Single Video form state
  final TextEditingController _urlCtrl = TextEditingController();
  final TextEditingController _titleCtrl = TextEditingController();
  final TextEditingController _channelCtrl = TextEditingController();
  final TextEditingController _unitCtrl = TextEditingController();
  final TextEditingController _thumbnailCtrl = TextEditingController();
  final TextEditingController _durationSecCtrl = TextEditingController();
  final TextEditingController _descCtrl = TextEditingController();
  final TextEditingController _transcriptCtrl = TextEditingController();
  String _sourceType = 'youtube';
  String _downloadPermission = 'none';
  String? _uploadedMediaToken;
  String? _uploadedMediaLabel;
  double _uploadProgress = 0.0;
  String _language = 'English';
  bool _published = true;
  bool _isInternationalRef = false;
  final bool _validateRemoteOnSave = true;
  bool _isBusy = false;
  VideoUrlValidationModel? _lastProbe;

  // Bulk import form state
  final TextEditingController _bulkUrlsCtrl = TextEditingController();
  final TextEditingController _bulkUnitCtrl = TextEditingController();

  // Manage existing videos state
  final TextEditingController _manageSearchCtrl = TextEditingController();
  String? _manageGradeFilter;
  List<VideoModel> _adminVideos = [];
  bool _loadingVideos = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 3,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, 2),
    );
    _loadLookups();
    _loadAdminVideos();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _urlCtrl.dispose();
    _titleCtrl.dispose();
    _channelCtrl.dispose();
    _unitCtrl.dispose();
    _thumbnailCtrl.dispose();
    _durationSecCtrl.dispose();
    _descCtrl.dispose();
    _transcriptCtrl.dispose();
    _bulkUrlsCtrl.dispose();
    _bulkUnitCtrl.dispose();
    _manageSearchCtrl.dispose();
    super.dispose();
  }

  bool get _needsStreamForSelectedLevel =>
      _levels.where((l) => l.id == _levelId).firstOrNull?.slug == 'preparatory';

  Future<void> _loadLookups() async {
    final libRepo = ref.read(libraryRepositoryProvider);
    final vidRepo = ref.read(videoRepositoryProvider);
    try {
      final lvls = await libRepo.getEducationLevels();
      final insts = await libRepo.getUniversityInstitutions();
      final srcs = await vidRepo.getSources();
      if (!mounted) return;
      final schoolLvl = lvls.where((l) => l.slug == 'high_school').firstOrNull ?? lvls.firstOrNull;
      setState(() {
        _levels = lvls;
        _institutions = insts;
        _sources = srcs;
        _levelId = schoolLvl?.id;
        _instId = insts.firstOrNull?.id;
      });
      if (_levelId != null) await _onLevelChanged(_levelId!);
      if (_instId != null) await _onInstitutionChanged(_instId!);
    } catch (_) {}
  }

  Future<void> _onLevelChanged(int lvlId) async {
    final libRepo = ref.read(libraryRepositoryProvider);
    final isPrep = _levels.where((l) => l.id == lvlId).firstOrNull?.slug == 'preparatory';
    final grades = await libRepo.getGrades(educationLevelId: lvlId);
    final streams = isPrep ? await libRepo.getStreams(educationLevelId: lvlId) : <LibraryStreamModel>[];
    if (!mounted) return;
    setState(() {
      _levelId = lvlId;
      _grades = grades;
      _streams = streams;
      _gradeId = grades.where((g) => g.gradeNumber == 10).firstOrNull?.id ?? grades.firstOrNull?.id;
      _streamId = streams.firstOrNull?.id;
      _subjects = [];
      _subjectId = null;
    });
    await _reloadSubjects();
  }

  Future<void> _reloadSubjects() async {
    if (_levelId == null) return;
    final subjs = await ref.read(libraryRepositoryProvider).getSubjects(
          educationLevelId: _levelId,
          gradeId: _gradeId,
          streamId: _needsStreamForSelectedLevel ? _streamId : null,
        );
    if (!mounted) return;
    setState(() {
      _subjects = subjs;
      _subjectId = subjs.firstOrNull?.id;
    });
  }

  Future<void> _onInstitutionChanged(int instId) async {
    final facs = await ref.read(libraryRepositoryProvider).getFaculties(institutionId: instId);
    if (!mounted) return;
    setState(() {
      _instId = instId;
      _faculties = facs;
      _facultyId = facs.firstOrNull?.id;
      _departments = [];
      _years = [];
      _semesters = [];
      _courses = [];
      _deptId = null;
      _yearId = null;
      _semesterId = null;
      _courseId = null;
    });
    if (_facultyId != null) await _onFacultyChanged(_facultyId!);
  }

  Future<void> _onFacultyChanged(int facId) async {
    if (_instId == null) return;
    final depts = await ref.read(libraryRepositoryProvider).getDepartments(
          institutionId: _instId!,
          facultyId: facId,
        );
    if (!mounted) return;
    setState(() {
      _facultyId = facId;
      _departments = depts;
      _deptId = depts.firstOrNull?.id;
      _years = [];
      _semesters = [];
      _courses = [];
      _yearId = null;
      _semesterId = null;
      _courseId = null;
    });
    if (_deptId != null) await _onDepartmentChanged(_deptId!);
  }

  Future<void> _onDepartmentChanged(int deptId) async {
    final yrs = await ref.read(libraryRepositoryProvider).getAcademicYears(departmentId: deptId);
    if (!mounted) return;
    setState(() {
      _deptId = deptId;
      _years = yrs;
      _yearId = yrs.firstOrNull?.id;
      _semesters = [];
      _courses = [];
      _semesterId = null;
      _courseId = null;
    });
    if (_yearId != null) await _onYearChanged(_yearId!);
  }

  Future<void> _onYearChanged(int yearId) async {
    final sems = await ref.read(libraryRepositoryProvider).getSemesters(academicYearId: yearId);
    if (!mounted) return;
    setState(() {
      _yearId = yearId;
      _semesters = sems;
      _semesterId = sems.firstOrNull?.id;
      _courses = [];
      _courseId = null;
    });
    if (_semesterId != null) await _reloadCourses();
  }

  Future<void> _reloadCourses() async {
    if (_semesterId == null) return;
    final courses = await ref.read(libraryRepositoryProvider).getUniversityCourses(
          semesterId: _semesterId,
          departmentId: _deptId,
        );
    if (!mounted) return;
    setState(() {
      _courses = courses;
      _courseId = courses.firstOrNull?.id;
    });
  }

  Future<void> _loadAdminVideos() async {
    setState(() => _loadingVideos = true);
    try {
      final list = await ref.read(videoRepositoryProvider).getVideos(
            gradeLevel: _manageGradeFilter,
            search: _manageSearchCtrl.text,
            isVerified: null,
            published: null,
            includeUnavailable: true,
            limit: 200,
          );
      if (mounted) setState(() => _adminVideos = list);
    } catch (_) {}
    if (mounted) setState(() => _loadingVideos = false);
  }

  Future<void> _validateSingleUrl() async {
    if (_urlCtrl.text.trim().isEmpty) {
      _showSnack('Enter a video URL to validate.', isError: true);
      return;
    }
    setState(() {
      _isBusy = true;
      _lastProbe = null;
    });
    try {
      final probe = await ref.read(videoRepositoryProvider).adminValidateVideoUrl(_urlCtrl.text);
      if (!mounted) return;
      setState(() {
        _lastProbe = probe;
        if (probe.sourceType == 'youtube' ||
            probe.sourceType == 'youtube_playlist' ||
            probe.sourceType == 'direct_media') {
          _sourceType = probe.sourceType;
          if (_sourceType == 'youtube' || _sourceType == 'youtube_playlist') {
            _downloadPermission = 'none';
          }
        }
        if (_titleCtrl.text.trim().isEmpty && (probe.detectedTitle ?? '').isNotEmpty) {
          _titleCtrl.text = probe.detectedTitle!;
        }
        if (_channelCtrl.text.trim().isEmpty && (probe.detectedAuthor ?? '').isNotEmpty) {
          _channelCtrl.text = probe.detectedAuthor!;
        }
        if (_thumbnailCtrl.text.trim().isEmpty && (probe.detectedThumbnailUrl ?? '').isNotEmpty) {
          _thumbnailCtrl.text = probe.detectedThumbnailUrl!;
        }
      });
      _showSnack(probe.message, isError: probe.isReachable == false);
    } catch (e) {
      _showSnack(e.toString().replaceFirst('Exception: ', ''), isError: true);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _pickAndUploadMedia() async {
    try {
      final picked = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['mp4', 'webm', 'mov', 'm4v'],
        withData: kIsWeb,
      );
      if (picked == null || picked.files.isEmpty) return;
      final file = picked.files.first;
      if (!kIsWeb && (file.path == null || file.path!.isEmpty) && file.bytes == null) {
        _showSnack('Could not read selected media file.', isError: true);
        return;
      }
      setState(() {
        _isBusy = true;
        _uploadProgress = 0.0;
      });
      final res = await ref.read(videoRepositoryProvider).adminUploadVideoMedia(
            filename: file.name,
            bytes: kIsWeb ? file.bytes : null,
            filePath: kIsWeb ? null : file.path,
            onSendProgress: (sent, total) {
              if (mounted && total > 0) {
                setState(() => _uploadProgress = sent / total);
              }
            },
          );
      if (!mounted) return;
      setState(() {
        _uploadedMediaToken = res['media_token']?.toString();
        _uploadedMediaLabel = file.name;
        _sourceType = 'backend_hosted';
        _isBusy = false;
        _uploadProgress = 1.0;
        if (_titleCtrl.text.trim().isEmpty) {
          _titleCtrl.text = file.name.replaceAll(RegExp(r'\.[^.]+$'), '');
        }
      });
      _showSnack('Uploaded ${file.name} to private media storage.');
    } catch (e) {
      if (mounted) {
        setState(() => _isBusy = false);
        _showSnack(e.toString().replaceFirst('Exception: ', ''), isError: true);
      }
    }
  }

  Future<void> _openEditVideoDialog(VideoModel video) async {
    final titleCtrl = TextEditingController(text: video.title);
    final urlCtrl = TextEditingController(text: video.sourceUrl);
    final thumbCtrl = TextEditingController(text: video.thumbnailUrl);
    final durCtrl = TextEditingController(text: video.durationSeconds?.toString() ?? '');
    final unitCtrl = TextEditingController(text: video.unitTitle);
    String srcType = video.sourceType ?? 'youtube';
    String dlPerm = video.downloadPermission;
    bool pub = video.published;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDlgState) {
            final isYt = srcType == 'youtube' || srcType == 'youtube_playlist';
            if (isYt && dlPerm != 'none') dlPerm = 'none';
            return AlertDialog(
              title: const Text('Edit Video Lesson'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: titleCtrl,
                      decoration: const InputDecoration(labelText: 'Title', border: OutlineInputBorder()),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue: const ['youtube', 'youtube_playlist', 'direct_media', 'backend_hosted'].contains(srcType)
                          ? srcType
                          : 'youtube',
                      decoration: const InputDecoration(labelText: 'Source Type', border: OutlineInputBorder()),
                      items: const [
                        DropdownMenuItem(value: 'youtube', child: Text('YouTube Video')),
                        DropdownMenuItem(value: 'youtube_playlist', child: Text('YouTube Playlist')),
                        DropdownMenuItem(value: 'direct_media', child: Text('Direct MP4 / HLS')),
                        DropdownMenuItem(value: 'backend_hosted', child: Text('Backend-Hosted Video')),
                      ],
                      onChanged: (v) => setDlgState(() => srcType = v ?? 'youtube'),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: urlCtrl,
                      decoration: const InputDecoration(labelText: 'Source URL', border: OutlineInputBorder()),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: unitCtrl,
                      decoration: const InputDecoration(labelText: 'Unit / Chapter', border: OutlineInputBorder()),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: thumbCtrl,
                      decoration: const InputDecoration(labelText: 'Thumbnail URL (optional)', border: OutlineInputBorder()),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: durCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Duration (seconds)', border: OutlineInputBorder()),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue: dlPerm,
                      decoration: InputDecoration(
                        labelText: isYt ? 'Offline Download (Not Allowed for YouTube)' : 'Offline Download Permission',
                        border: const OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'none', child: Text('Streaming Only (No Offline Download)')),
                        DropdownMenuItem(value: 'enrolled_students', child: Text('Enrolled Students Only')),
                        DropdownMenuItem(value: 'all_authenticated', child: Text('All Authenticated Students')),
                      ],
                      onChanged: isYt ? null : (v) => setDlgState(() => dlPerm = v ?? 'none'),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Published'),
                      value: pub,
                      onChanged: (v) => setDlgState(() => pub = v),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                ElevatedButton(
                  onPressed: () async {
                    try {
                      final dur = int.tryParse(durCtrl.text.trim());
                      await ref.read(videoRepositoryProvider).adminUpdateVideoLesson(video.id, {
                        'title': titleCtrl.text.trim(),
                        'source_type': srcType,
                        if (urlCtrl.text.trim().isNotEmpty) 'source_url': urlCtrl.text.trim(),
                        'unit_title': unitCtrl.text.trim(),
                        'thumbnail_url': thumbCtrl.text.trim(),
                        if (dur != null && dur > 0) 'duration_seconds': dur,
                        'download_permission': isYt ? 'none' : dlPerm,
                        'published': pub,
                      });
                      if (ctx.mounted) Navigator.pop(ctx, true);
                    } catch (e) {
                      if (mounted) _showSnack(e.toString().replaceFirst('Exception: ', ''), isError: true);
                    }
                  },
                  child: const Text('Save Changes'),
                ),
              ],
            );
          },
        );
      },
    );
    titleCtrl.dispose();
    urlCtrl.dispose();
    thumbCtrl.dispose();
    durCtrl.dispose();
    unitCtrl.dispose();
    if (saved == true) {
      _invalidateVideoProviders();
      await _loadAdminVideos();
      _showSnack('Updated video lesson.');
    }
  }

  Map<String, dynamic> _currentPlacementPayload() {
    if (_targetUniversity) {
      final deptName = _departments.where((d) => d.id == _deptId).firstOrNull?.name;
      return {
        'grade_level': 'University',
        if (_instId != null) 'institution_id': _instId,
        if (_facultyId != null) 'faculty_id': _facultyId,
        if (_deptId != null) 'department_id': _deptId,
        if (deptName != null) 'department_name': deptName,
        if (_yearId != null) 'academic_year_id': _yearId,
        if (_semesterId != null) 'semester_id': _semesterId,
        if (_courseId != null) 'library_course_id': _courseId,
      };
    }
    final gradeName = _grades.where((g) => g.id == _gradeId).firstOrNull?.name ?? 'Grade 10';
    final subjName = _subjects.where((s) => s.id == _subjectId).firstOrNull?.name;
    return {
      'grade_level': gradeName,
      if (_gradeId != null) 'grade_id': _gradeId,
      if (_needsStreamForSelectedLevel && _streamId != null) 'stream_id': _streamId,
      if (_subjectId != null) 'subject_id': _subjectId,
      if (subjName != null) 'subject': subjName,
    };
  }

  Future<void> _submitSingleVideo() async {
    final hasUrl = _urlCtrl.text.trim().isNotEmpty;
    final hasUpload = _sourceType == 'backend_hosted' && (_uploadedMediaToken?.isNotEmpty ?? false);
    if ((!hasUrl && !hasUpload) || _titleCtrl.text.trim().length < 2) {
      _showSnack('Provide a video title and either a public URL or an uploaded MP4 file.', isError: true);
      return;
    }
    final durParsed = int.tryParse(_durationSecCtrl.text.trim());
    final effectiveDlPerm =
        (_sourceType == 'youtube' || _sourceType == 'youtube_playlist') ? 'none' : _downloadPermission;
    setState(() => _isBusy = true);
    try {
      await ref.read(videoRepositoryProvider).adminCreateVideoLesson({
        'title': _titleCtrl.text.trim(),
        if (hasUrl) 'source_url': _urlCtrl.text.trim(),
        'source_type': _sourceType,
        if (hasUpload) 'media_token': _uploadedMediaToken,
        'download_permission': effectiveDlPerm,
        if (_thumbnailCtrl.text.trim().isNotEmpty) 'thumbnail_url': _thumbnailCtrl.text.trim(),
        if (durParsed != null && durParsed > 0) 'duration_seconds': durParsed,
        'channel_title': _channelCtrl.text.trim().isEmpty ? null : _channelCtrl.text.trim(),
        'unit_title': _unitCtrl.text.trim().isEmpty ? null : _unitCtrl.text.trim(),
        'description': _descCtrl.text.trim().isEmpty ? null : _descCtrl.text.trim(),
        'transcript_text': _transcriptCtrl.text.trim().isEmpty ? null : _transcriptCtrl.text.trim(),
        'language': _language,
        if (_sourceId != null) 'source_id': _sourceId,
        'published': _published,
        'is_international_reference': _isInternationalRef,
        'validate_remote': _validateRemoteOnSave,
        ..._currentPlacementPayload(),
      });
      _urlCtrl.clear();
      _titleCtrl.clear();
      _thumbnailCtrl.clear();
      _durationSecCtrl.clear();
      _descCtrl.clear();
      _transcriptCtrl.clear();
      _uploadedMediaToken = null;
      _uploadedMediaLabel = null;
      _uploadProgress = 0.0;
      _lastProbe = null;
      _invalidateVideoProviders();
      await _loadAdminVideos();
      _showSnack('Video lesson saved cleanly.');
    } catch (e) {
      _showSnack(e.toString().replaceFirst('Exception: ', ''), isError: true);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _submitBulkImport() async {
    final lines = _bulkUrlsCtrl.text
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();
    if (lines.isEmpty) {
      _showSnack('Paste at least one video URL line.', isError: true);
      return;
    }

    final placement = _currentPlacementPayload();
    final lessons = <Map<String, dynamic>>[];
    for (int i = 0; i < lines.length; i++) {
      final line = lines[i];
      String title = 'Lesson ${i + 1}';
      String url = line;
      if (line.contains('|')) {
        final parts = line.split('|');
        title = parts.first.trim();
        url = parts.sublist(1).join('|').trim();
      }
      lessons.add({
        'title': title,
        'source_url': url,
        'unit_title': _bulkUnitCtrl.text.trim().isEmpty ? null : _bulkUnitCtrl.text.trim(),
        'language': _language,
        if (_sourceId != null) 'source_id': _sourceId,
        'published': _published,
        'is_international_reference': _isInternationalRef,
        'order': i + 1,
        ...placement,
      });
    }

    setState(() => _isBusy = true);
    try {
      final res = await ref.read(videoRepositoryProvider).adminBulkImportVideos(lessons: lessons);
      _bulkUrlsCtrl.clear();
      _invalidateVideoProviders();
      await _loadAdminVideos();
      _showSnack(
        'Imported ${res['created_count']} lessons (skipped ${res['skipped_count']}, errors ${res['error_count']}).',
        isError: (res['created_count'] as int? ?? 0) == 0 && (res['error_count'] as int? ?? 0) > 0,
      );
    } catch (e) {
      _showSnack(e.toString().replaceFirst('Exception: ', ''), isError: true);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  void _invalidateVideoProviders() {
    ref.invalidate(videoListProvider);
    ref.invalidate(grade9VideoListProvider);
    ref.invalidate(videoSourcesProvider);
    ref.invalidate(videoDepartmentTracksProvider);
  }

  void _showSnack(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? AppColors.error : AppColors.success,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authStateProvider).user;
    final role = (user?.role ?? 'student').toLowerCase();
    if (role != 'admin') {
      return Scaffold(
        appBar: AppBar(title: Text(context.tr('admin_video_manager'))),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Administrator authorization is required to manage official course videos.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('admin_video_manager')),
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          tabs: [
            Tab(icon: const Icon(Icons.video_call_rounded), text: context.tr('add_video_url')),
            Tab(icon: const Icon(Icons.playlist_add_rounded), text: context.tr('bulk_import_urls')),
            Tab(icon: const Icon(Icons.video_settings_rounded), text: context.tr('manage_all_tab')),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildAddVideoTab(),
          _buildBulkImportTab(),
          _buildManageVideosTab(),
        ],
      ),
    );
  }

  Widget _buildTargetPlacementCard() {
    final schoolLevels = _levels.where((l) => l.slug != 'university').toList();
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(context.tr('curriculum_target_fallback'), style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            SegmentedButton<bool>(
              key: const Key('admin_video_target_segment'),
              segments: [
                ButtonSegment(value: false, label: Text(context.tr('school_9_12')), icon: const Icon(Icons.school)),
                ButtonSegment(value: true, label: Text(context.tr('university_label')), icon: const Icon(Icons.account_balance)),
              ],
              selected: {_targetUniversity},
              onSelectionChanged: (s) => setState(() => _targetUniversity = s.first),
            ),
            const SizedBox(height: 12),
            if (!_targetUniversity) ...[
              if (schoolLevels.isNotEmpty)
                DropdownButtonFormField<int>(
                  key: const Key('admin_video_level_dropdown'),
                  initialValue: _levelId,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: context.tr('education_level_label'), border: const OutlineInputBorder()),
                  items: schoolLevels.map((l) => DropdownMenuItem(value: l.id, child: Text(l.name, overflow: TextOverflow.ellipsis))).toList(),
                  onChanged: (v) {
                    if (v != null) _onLevelChanged(v);
                  },
                ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      key: Key('admin_video_grade_$_gradeId'),
                      initialValue: _gradeId,
                      isExpanded: true,
                      decoration: InputDecoration(labelText: context.tr('grade_filter'), border: const OutlineInputBorder()),
                      items: _grades.map((g) => DropdownMenuItem(value: g.id, child: Text(g.name))).toList(),
                      onChanged: (v) {
                        setState(() => _gradeId = v);
                        _reloadSubjects();
                      },
                    ),
                  ),
                  if (_needsStreamForSelectedLevel) ...[
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        key: Key('admin_video_stream_$_streamId'),
                        initialValue: _streamId,
                        isExpanded: true,
                        decoration: InputDecoration(labelText: context.tr('stream_11_12'), border: const OutlineInputBorder()),
                        items: _streams.map((s) => DropdownMenuItem(value: s.id, child: Text(s.name))).toList(),
                        onChanged: (v) {
                          setState(() => _streamId = v);
                          _reloadSubjects();
                        },
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<int>(
                key: Key('admin_video_subject_$_subjectId'),
                initialValue: _subjectId,
                isExpanded: true,
                decoration: InputDecoration(labelText: context.tr('subject_label'), border: const OutlineInputBorder()),
                items: _subjects.map((s) => DropdownMenuItem(value: s.id, child: Text(s.name))).toList(),
                onChanged: (v) => setState(() => _subjectId = v),
              ),
            ] else ...[
              DropdownButtonFormField<int>(
                initialValue: _instId,
                isExpanded: true,
                decoration: InputDecoration(labelText: context.tr('institution_label'), border: const OutlineInputBorder()),
                items: _institutions.map((i) => DropdownMenuItem(value: i.id, child: Text('${i.code} — ${i.name}', overflow: TextOverflow.ellipsis))).toList(),
                onChanged: (v) {
                  if (v != null) _onInstitutionChanged(v);
                },
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<int>(
                initialValue: _facultyId,
                isExpanded: true,
                decoration: InputDecoration(labelText: context.tr('faculty_label'), border: const OutlineInputBorder()),
                items: _faculties.map((f) => DropdownMenuItem(value: f.id, child: Text(f.name, overflow: TextOverflow.ellipsis))).toList(),
                onChanged: (v) {
                  if (v != null) _onFacultyChanged(v);
                },
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<int>(
                initialValue: _deptId,
                isExpanded: true,
                decoration: InputDecoration(labelText: context.tr('department_label'), border: const OutlineInputBorder()),
                items: _departments.map((d) => DropdownMenuItem(value: d.id, child: Text('${d.name} (${d.programType})', overflow: TextOverflow.ellipsis))).toList(),
                onChanged: (v) {
                  if (v != null) _onDepartmentChanged(v);
                },
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      initialValue: _yearId,
                      isExpanded: true,
                      decoration: InputDecoration(labelText: context.tr('year_label'), border: const OutlineInputBorder()),
                      items: _years.map((y) => DropdownMenuItem(value: y.id, child: Text(y.name))).toList(),
                      onChanged: (v) {
                        if (v != null) _onYearChanged(v);
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      initialValue: _semesterId,
                      isExpanded: true,
                      decoration: InputDecoration(labelText: context.tr('semester_label'), border: const OutlineInputBorder()),
                      items: _semesters.map((s) => DropdownMenuItem(value: s.id, child: Text(s.name))).toList(),
                      onChanged: (v) {
                        setState(() => _semesterId = v);
                        _reloadCourses();
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<int>(
                initialValue: _courseId,
                isExpanded: true,
                decoration: InputDecoration(labelText: context.tr('course_word'), border: const OutlineInputBorder()),
                items: _courses.map((c) => DropdownMenuItem(value: c.id, child: Text('${c.code} — ${c.title}', overflow: TextOverflow.ellipsis))).toList(),
                onChanged: (v) => setState(() => _courseId = v),
              ),
            ],
            if (_sources.isNotEmpty) ...[
              const SizedBox(height: 10),
              DropdownButtonFormField<int?>(
                initialValue: _sourceId,
                isExpanded: true,
                decoration: InputDecoration(labelText: context.tr('source_collection_label'), border: const OutlineInputBorder()),
                items: [
                  const DropdownMenuItem<int?>(value: null, child: Text('Direct / Standalone Video')),
                  ..._sources.map((s) => DropdownMenuItem<int?>(value: s.id, child: Text(s.name, overflow: TextOverflow.ellipsis))),
                ],
                onChanged: (v) => setState(() => _sourceId = v),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildAddVideoTab() {
    final isYouTubeType = _sourceType == 'youtube' || _sourceType == 'youtube_playlist';
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 80),
      children: [
        _buildTargetPlacementCard(),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(context.tr('add_video_url'), style: const TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  key: const Key('admin_video_source_type_dropdown'),
                  initialValue: _sourceType,
                  decoration: const InputDecoration(
                    labelText: 'Source Type',
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'youtube', child: Text('YouTube Video')),
                    DropdownMenuItem(value: 'youtube_playlist', child: Text('YouTube Playlist')),
                    DropdownMenuItem(value: 'direct_media', child: Text('Direct MP4 / HLS Stream')),
                    DropdownMenuItem(value: 'backend_hosted', child: Text('Backend-Hosted Private Video')),
                  ],
                  onChanged: (v) {
                    setState(() {
                      _sourceType = v ?? 'youtube';
                      if (_sourceType == 'youtube' || _sourceType == 'youtube_playlist') {
                        _downloadPermission = 'none';
                      }
                    });
                  },
                ),
                const SizedBox(height: 10),
                if (_sourceType == 'backend_hosted') ...[
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          key: const Key('admin_video_upload_media_btn'),
                          onPressed: _isBusy ? null : _pickAndUploadMedia,
                          icon: const Icon(Icons.upload_file_rounded),
                          label: Text(
                            _uploadedMediaLabel != null
                                ? 'Uploaded: $_uploadedMediaLabel'
                                : 'Upload MP4 / WebM / MOV File',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_isBusy && _uploadProgress > 0 && _uploadProgress < 1) ...[
                    const SizedBox(height: 6),
                    LinearProgressIndicator(value: _uploadProgress),
                  ],
                  const SizedBox(height: 10),
                ],
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        key: const Key('admin_video_url_field'),
                        controller: _urlCtrl,
                        decoration: InputDecoration(
                          labelText: _sourceType == 'backend_hosted'
                              ? 'Stream URL (optional when file uploaded)'
                              : context.tr('youtube_url_hint'),
                          border: const OutlineInputBorder(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton(
                      key: const Key('admin_video_validate_btn'),
                      onPressed: _isBusy ? null : _validateSingleUrl,
                      child: Text(context.tr('validate_url')),
                    ),
                  ],
                ),
                if (_lastProbe != null) ...[
                  const SizedBox(height: 8),
                  Container(
                    key: const Key('admin_video_probe_result'),
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: (_lastProbe!.isReachable == false || !_lastProbe!.isEmbeddable
                              ? Colors.amber
                              : AppColors.success)
                          .withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'URL Format: ${_lastProbe!.isSafePublicUrl ? "Valid" : "Rejected"} • '
                          'Remote Check: ${_lastProbe!.embedCheckStatus}'
                          '${_lastProbe!.isReachable == true ? " (Reachable)" : (_lastProbe!.isReachable == false ? " (Unreachable)" : "")} • '
                          '${_lastProbe!.isEmbeddable ? "Embeddable" : "Watch on YouTube"}',
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 4),
                        Text(_lastProbe!.message, style: const TextStyle(fontSize: 12)),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                TextField(
                  key: const Key('admin_video_title_field'),
                  controller: _titleCtrl,
                  decoration: InputDecoration(labelText: context.tr('title_label'), border: const OutlineInputBorder()),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _channelCtrl,
                        decoration: InputDecoration(labelText: context.tr('author_channel_inst'), border: const OutlineInputBorder()),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _unitCtrl,
                        decoration: const InputDecoration(labelText: 'Unit / Chapter', border: OutlineInputBorder()),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: _thumbnailCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Thumbnail URL (Optional)',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _durationSecCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Duration (sec)',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  key: const Key('admin_video_download_perm_dropdown'),
                  initialValue: isYouTubeType ? 'none' : _downloadPermission,
                  decoration: InputDecoration(
                    labelText: isYouTubeType
                        ? 'Offline Download (Streaming Only for YouTube)'
                        : 'Offline Download Permission',
                    border: const OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'none', child: Text('Streaming Only (No Offline Download)')),
                    DropdownMenuItem(value: 'enrolled_students', child: Text('Enrolled Students Only')),
                    DropdownMenuItem(value: 'all_authenticated', child: Text('All Authenticated Students')),
                  ],
                  onChanged: isYouTubeType ? null : (v) => setState(() => _downloadPermission = v ?? 'none'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: _language,
                  decoration: InputDecoration(labelText: context.tr('language_label'), border: const OutlineInputBorder()),
                  items: const [
                    DropdownMenuItem(value: 'English', child: Text('English')),
                    DropdownMenuItem(value: 'Amharic', child: Text('Amharic')),
                    DropdownMenuItem(value: 'Amharic/English', child: Text('Amharic / English')),
                    DropdownMenuItem(value: 'Afaan Oromoo', child: Text('Afaan Oromoo')),
                    DropdownMenuItem(value: 'Tigrigna', child: Text('Tigrigna')),
                  ],
                  onChanged: (v) => setState(() => _language = v ?? 'English'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _descCtrl,
                  maxLines: 2,
                  decoration: InputDecoration(labelText: context.tr('notes_description'), border: const OutlineInputBorder()),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _transcriptCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Authorized Transcript (Optional)',
                    hintText: 'Only paste verified captions/transcript text.',
                    border: OutlineInputBorder(),
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(context.tr('publish_immediately')),
                  value: _published,
                  onChanged: (v) => setState(() => _published = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(context.tr('intl_reference_badge')),
                  value: _isInternationalRef,
                  onChanged: (v) => setState(() => _isInternationalRef = v),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton.icon(
                    key: const Key('admin_video_submit_btn'),
                    onPressed: _isBusy ? null : _submitSingleVideo,
                    icon: const Icon(Icons.publish_rounded),
                    label: Text(context.tr('save_resource')),
                    style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, foregroundColor: Colors.white),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBulkImportTab() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 80),
      children: [
        _buildTargetPlacementCard(),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(context.tr('bulk_import_urls'), style: const TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                const Text(
                  'Enter one entry per line as "Lesson Title | https://youtube.com/watch?v=..." or raw approved URLs.',
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _bulkUnitCtrl,
                  decoration: const InputDecoration(labelText: 'Unit / Chapter (for batch)', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 10),
                TextField(
                  key: const Key('admin_video_bulk_field'),
                  controller: _bulkUrlsCtrl,
                  maxLines: 8,
                  decoration: const InputDecoration(
                    hintText: 'Part 1: Functions | https://youtu.be/...\nPart 2: Inverse | https://youtu.be/...',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton.icon(
                    key: const Key('admin_video_bulk_submit_btn'),
                    onPressed: _isBusy ? null : _submitBulkImport,
                    icon: const Icon(Icons.playlist_add_check_rounded),
                    label: Text(context.tr('bulk_import_urls')),
                    style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, foregroundColor: Colors.white),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildManageVideosTab() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _manageSearchCtrl,
                  decoration: InputDecoration(
                    hintText: context.tr('filter_resources_hint'),
                    prefixIcon: const Icon(Icons.search),
                    isDense: true,
                    border: const OutlineInputBorder(),
                  ),
                  onSubmitted: (_) => _loadAdminVideos(),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(icon: const Icon(Icons.refresh), onPressed: _loadAdminVideos),
            ],
          ),
        ),
        SizedBox(
          height: 36,
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            scrollDirection: Axis.horizontal,
            children: [
              for (final g in const [null, 'Grade 9', 'Grade 10', 'Grade 11', 'Grade 12', 'University'])
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(g ?? context.tr('all_grades'), style: const TextStyle(fontSize: 11)),
                    selected: _manageGradeFilter == g,
                    onSelected: (_) {
                      setState(() => _manageGradeFilter = g);
                      _loadAdminVideos();
                    },
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: _loadingVideos
              ? const Center(child: CircularProgressIndicator())
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
                  itemCount: _adminVideos.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (_, idx) {
                    final v = _adminVideos[idx];
                    return Card(
                      child: ListTile(
                        title: Text(v.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                        subtitle: Text(
                          '${v.gradeLevel} • ${v.subject} • ${v.published ? context.tr('published_word') : context.tr('draft_word')}'
                          '${v.sourceType != null ? ' • ${v.sourceType}' : ''}'
                          '${!v.isEmbeddable ? ' • EXTERNAL ONLY' : ''}'
                          '${v.isAvailable ? '' : ' • UNAVAILABLE'}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: PopupMenuButton<String>(
                          onSelected: (act) async {
                            final repo = ref.read(videoRepositoryProvider);
                            if (act == 'edit') {
                              await _openEditVideoDialog(v);
                            } else if (act == 'toggle_pub') {
                              await repo.adminUpdateVideoLesson(v.id, {'published': !v.published});
                              _invalidateVideoProviders();
                              await _loadAdminVideos();
                            } else if (act == 'check') {
                              final res = await repo.adminCheckAvailability(v.id);
                              final probe = res['probe'] as Map?;
                              _showSnack(probe?['message']?.toString() ?? 'Checked link');
                              await _loadAdminVideos();
                            } else if (act == 'delete') {
                              await repo.adminDeleteVideoLesson(v.id);
                              _invalidateVideoProviders();
                              await _loadAdminVideos();
                            }
                          },
                          itemBuilder: (_) => [
                            const PopupMenuItem(
                              value: 'edit',
                              child: Text('Edit Details'),
                            ),
                            PopupMenuItem(
                              value: 'toggle_pub',
                              child: Text(v.published ? context.tr('unpublish') : context.tr('publish')),
                            ),
                            PopupMenuItem(value: 'check', child: Text(context.tr('check_availability'))),
                            PopupMenuItem(
                              value: 'delete',
                              child: Text(context.tr('delete'), style: const TextStyle(color: Colors.redAccent)),
                            ),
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
}

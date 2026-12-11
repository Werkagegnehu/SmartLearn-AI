import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/core/constants/app_colors.dart';
import 'package:smartlearn_ai/core/localization/app_localizations.dart';
import 'package:smartlearn_ai/features/auth/presentation/auth_provider.dart';
import 'package:smartlearn_ai/features/library/data/curriculum_picker_service.dart';
import 'package:smartlearn_ai/features/library/data/library_repository.dart';
import 'package:smartlearn_ai/features/library/presentation/library_provider.dart';
import 'package:smartlearn_ai/features/library/presentation/widgets/admin_app_store_tab.dart';

enum _QueueItemStatus { pending, uploading, uploaded, duplicate, error }

class _ImportQueueItem {
  final PickedCurriculumFile picked;
  final TextEditingController titleCtrl;
  _QueueItemStatus status = _QueueItemStatus.pending;
  double progress = 0.0;
  String? message;
  String? targetSummary;
  int? resolvedGradeId;
  int? resolvedStreamId;
  int? resolvedSubjectId;

  _ImportQueueItem({required this.picked})
      : titleCtrl = TextEditingController(text: picked.hint.suggestedTitle);

  void dispose() => titleCtrl.dispose();
}

class AdminLibraryManagerScreen extends ConsumerStatefulWidget {
  final int? preselectedSubjectId;
  final int? preselectedCourseId;
  final int initialTabIndex;

  const AdminLibraryManagerScreen({
    super.key,
    this.preselectedSubjectId,
    this.preselectedCourseId,
    this.initialTabIndex = 0,
  });

  @override
  ConsumerState<AdminLibraryManagerScreen> createState() => _AdminLibraryManagerScreenState();
}

class _AdminLibraryManagerScreenState extends ConsumerState<AdminLibraryManagerScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  // Shared lookup lists
  List<LibraryEducationLevelModel> _levels = [];
  List<LibraryGradeModel> _allGrades = [];
  List<LibraryGradeModel> _grades = [];
  List<LibraryStreamModel> _allStreams = [];
  List<LibraryStreamModel> _streams = [];
  List<LibrarySubjectModel> _subjects = [];
  List<LibrarySubjectModel> _allSchoolSubjects = [];
  List<LibraryInstitutionModel> _institutions = [];
  List<LibraryFacultyModel> _faculties = [];
  List<LibraryDepartmentModel> _departments = [];
  List<LibraryAcademicYearModel> _years = [];
  List<LibrarySemesterModel> _semesters = [];
  List<LibraryCourseModel> _courses = [];
  List<LibraryResourceCategoryModel> _categories = [];

  // Target selection (High School: Grade -> Subject; Preparatory: Grade -> Stream -> Subject)
  bool _targetUniversity = false;
  int? _levelId;
  int? _gradeId;
  int? _streamId;
  int? _subjectId;
  int? _instId;
  String _programType = 'Undergraduate';
  int? _facultyId;
  int? _deptId;
  int? _yearId;
  int? _semesterId;
  int? _courseId;
  int? _categoryId;

  // Multi-file & Folder import queue
  final List<_ImportQueueItem> _queue = [];
  bool _autoMatchFromPaths = true;
  final TextEditingController _authorCtrl = TextEditingController(text: 'Ethiopian Ministry of Education');
  final TextEditingController _editionCtrl = TextEditingController(text: '2023 MoE Edition');
  final TextEditingController _sourceCtrl = TextEditingController(text: 'Exported Ethiopian Textbook App PDF');
  final TextEditingController _descCtrl = TextEditingController();
  String _language = 'en';
  bool _isDownloadPermitted = true;
  bool _isPublished = true;
  bool _allowDuplicate = false;

  bool _isUploading = false;
  int _doneCount = 0;
  int _dupCount = 0;
  int _errCount = 0;

  // Source collections, classification & license metadata
  List<LibraryResourceSourceModel> _sources = [];
  List<String> _disciplines = const [
    'Computer Science',
    'Mathematics',
    'Physics',
    'Chemistry',
    'Biology',
    'Engineering',
    'Medicine and Health Sciences',
    'Business and Economics',
    'Education',
    'Social Sciences',
    'Language and Literature',
  ];
  int? _sourceId;
  String? _discipline;
  String _uploadResourceType = 'TEXTBOOK';
  String _linkResourceType = 'WEBSITE';
  bool _importUrlFileToServer = false;
  final TextEditingController _licenseCtrl = TextEditingController();

  // Source collection creator state
  final TextEditingController _newSourceNameCtrl = TextEditingController();
  final TextEditingController _newSourceUrlCtrl = TextEditingController();
  final TextEditingController _newSourceOwnerCtrl = TextEditingController();
  final TextEditingController _newSourceLicenseCtrl =
      TextEditingController(text: 'Verify license before redistribution');
  String _newSourceType = 'ethiopian_curriculum';
  bool _savingSource = false;

  // Online link / website / video state
  final TextEditingController _linkTitleCtrl = TextEditingController();
  final TextEditingController _urlCtrl = TextEditingController();
  String _linkResourceKind = 'url';

  // Manage existing resources state
  final TextEditingController _manageSearchCtrl = TextEditingController();
  List<LibraryResourceModel> _adminResources = [];
  bool _loadingResources = false;

  // University builder controllers
  final TextEditingController _newInstNameCtrl = TextEditingController();
  final TextEditingController _newInstCodeCtrl = TextEditingController();
  final TextEditingController _newFacNameCtrl = TextEditingController();
  final TextEditingController _newDeptNameCtrl = TextEditingController();
  final TextEditingController _newDeptDegCtrl = TextEditingController(text: 'BSc');
  final TextEditingController _newCourseCodeCtrl = TextEditingController();
  final TextEditingController _newCourseTitleCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 5,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, 4),
    );
    _subjectId = widget.preselectedSubjectId;
    _courseId = widget.preselectedCourseId;
    if (_courseId != null) _targetUniversity = true;
    _loadInitialLookups();
    _loadAdminResources();
  }

  @override
  void dispose() {
    for (final q in _queue) {
      q.dispose();
    }
    _tabController.dispose();
    _authorCtrl.dispose();
    _editionCtrl.dispose();
    _sourceCtrl.dispose();
    _descCtrl.dispose();
    _licenseCtrl.dispose();
    _newSourceNameCtrl.dispose();
    _newSourceUrlCtrl.dispose();
    _newSourceOwnerCtrl.dispose();
    _newSourceLicenseCtrl.dispose();
    _linkTitleCtrl.dispose();
    _urlCtrl.dispose();
    _manageSearchCtrl.dispose();
    _newInstNameCtrl.dispose();
    _newInstCodeCtrl.dispose();
    _newFacNameCtrl.dispose();
    _newDeptNameCtrl.dispose();
    _newDeptDegCtrl.dispose();
    _newCourseCodeCtrl.dispose();
    _newCourseTitleCtrl.dispose();
    super.dispose();
  }

  LibraryEducationLevelModel? get _selectedSchoolLevel =>
      _levels.where((l) => l.id == _levelId).firstOrNull;

  bool get _needsStreamForSelectedLevel => _selectedSchoolLevel?.slug == 'preparatory';

  Future<void> _loadInitialLookups() async {
    final repo = ref.read(libraryRepositoryProvider);
    try {
      final lvls = await repo.getEducationLevels();
      final cats = await repo.getCategories();
      final insts = await repo.getUniversityInstitutions();
      final allSubjs = await repo.getSubjects();
      List<LibraryResourceSourceModel> sources = [];
      try {
        sources = await repo.adminListSources();
      } catch (_) {}
      List<String> discNames = _disciplines;
      try {
        final discs = await repo.getDisciplines();
        if (discs.isNotEmpty) {
          discNames = discs.map((d) => d.name).toList();
        }
      } catch (_) {}
      final allGrades = <LibraryGradeModel>[];
      final allStreams = <LibraryStreamModel>[];
      for (final lvl in lvls.where((l) => l.slug != 'university')) {
        try {
          allGrades.addAll(await repo.getGrades(educationLevelId: lvl.id));
        } catch (_) {}
        if (lvl.slug == 'preparatory') {
          try {
            allStreams.addAll(await repo.getStreams(educationLevelId: lvl.id));
          } catch (_) {}
        }
      }
      if (!mounted) return;

      final schoolLvl = lvls.where((l) => l.slug == 'high_school').firstOrNull ??
          lvls.where((l) => l.slug != 'university').firstOrNull;
      setState(() {
        _levels = lvls;
        _categories = cats;
        _institutions = insts;
        _allSchoolSubjects = allSubjs;
        _sources = sources;
        _disciplines = discNames;
        _allGrades = allGrades;
        _allStreams = allStreams;
        _categoryId = cats.where((c) => c.slug == 'official_textbook').firstOrNull?.id ?? cats.firstOrNull?.id;
        _levelId = schoolLvl?.id;
        _instId = insts.firstOrNull?.id;
      });
      if (_levelId != null) {
        await _onLevelChanged(_levelId!);
      }
      if (_instId != null) {
        await _onInstitutionChanged(_instId!);
      }
    } catch (_) {}
  }

  Future<void> _refreshSources() async {
    try {
      final list = await ref.read(libraryRepositoryProvider).adminListSources();
      if (mounted) {
        setState(() {
          _sources = list;
          if (_sourceId != null && !list.any((s) => s.id == _sourceId)) {
            _sourceId = null;
          }
        });
      }
    } catch (_) {}
  }

  Future<void> _onLevelChanged(int lvlId) async {
    final repo = ref.read(libraryRepositoryProvider);
    final lvl = _levels.where((l) => l.id == lvlId).firstOrNull;
    final grades = await repo.getGrades(educationLevelId: lvlId);
    final streams = (lvl?.slug == 'preparatory')
        ? await repo.getStreams(educationLevelId: lvlId)
        : <LibraryStreamModel>[];
    if (!mounted) return;
    setState(() {
      _levelId = lvlId;
      _grades = grades;
      _streams = streams;
      _gradeId = grades.firstOrNull?.id;
      _streamId = streams.firstOrNull?.id;
      _subjects = [];
    });
    await _reloadSubjects();
  }

  Future<void> _reloadSubjects() async {
    if (_levelId == null) return;
    final repo = ref.read(libraryRepositoryProvider);
    final subjs = await repo.getSubjects(
      educationLevelId: _levelId,
      gradeId: _gradeId,
      streamId: _needsStreamForSelectedLevel ? _streamId : null,
    );
    if (!mounted) return;
    setState(() {
      _subjects = subjs;
      if (_subjectId == null || !subjs.any((s) => s.id == _subjectId)) {
        _subjectId = subjs.firstOrNull?.id;
      }
    });
    _refreshQueueAutoMatches();
  }

  Future<void> _onInstitutionChanged(int instId) async {
    final repo = ref.read(libraryRepositoryProvider);
    final facs = await repo.getFaculties(institutionId: instId, programType: _programType);
    if (!mounted) return;
    setState(() {
      _instId = instId;
      _faculties = facs;
      _facultyId = facs.firstOrNull?.id;
      _departments = [];
      _deptId = null;
      _years = [];
      _yearId = null;
      _semesters = [];
      _semesterId = null;
      _courses = [];
      _courseId = null;
    });
    if (_facultyId != null) await _onFacultyChanged(_facultyId!);
  }

  Future<void> _onFacultyChanged(int facId) async {
    if (_instId == null) return;
    final repo = ref.read(libraryRepositoryProvider);
    final depts = await repo.getDepartments(
      institutionId: _instId!,
      facultyId: facId,
      programType: _programType,
    );
    if (!mounted) return;
    setState(() {
      _facultyId = facId;
      _departments = depts;
      _deptId = depts.firstOrNull?.id;
    });
    if (_deptId != null) await _onDepartmentChanged(_deptId!);
  }

  Future<void> _onDepartmentChanged(int deptId) async {
    final repo = ref.read(libraryRepositoryProvider);
    final yrs = await repo.getAcademicYears(departmentId: deptId);
    if (!mounted) return;
    setState(() {
      _deptId = deptId;
      _years = yrs;
      _yearId = yrs.firstOrNull?.id;
    });
    if (_yearId != null) await _onYearChanged(_yearId!);
  }

  Future<void> _onYearChanged(int yearId) async {
    final repo = ref.read(libraryRepositoryProvider);
    final sems = await repo.getSemesters(academicYearId: yearId);
    if (!mounted) return;
    setState(() {
      _yearId = yearId;
      _semesters = sems;
      _semesterId = sems.firstOrNull?.id;
    });
    if (_semesterId != null) await _onSemesterChanged(_semesterId!);
  }

  Future<void> _onSemesterChanged(int semId) async {
    final repo = ref.read(libraryRepositoryProvider);
    final courses = await repo.getUniversityCourses(
      departmentId: _deptId,
      academicYearId: _yearId,
      semesterId: semId,
    );
    if (!mounted) return;
    setState(() {
      _semesterId = semId;
      _courses = courses;
      _courseId = courses.firstOrNull?.id;
    });
  }

  void _assignTargetToQueueItem(_ImportQueueItem item) {
    if (_targetUniversity) {
      final course = _courses.where((c) => c.id == _courseId).firstOrNull;
      item.resolvedGradeId = null;
      item.resolvedStreamId = null;
      item.resolvedSubjectId = null;
      item.targetSummary = course != null
          ? '${context.tr('university_label')} • ${course.code}'
          : context.tr('select_univ_course');
      return;
    }

    LibrarySubjectModel? matchedSubj;
    int? targetGradeId = _gradeId;
    int? targetStreamId = _needsStreamForSelectedLevel ? _streamId : null;

    if (_autoMatchFromPaths && _allSchoolSubjects.isNotEmpty) {
      final hint = item.picked.hint;
      if (hint.gradeNumber != null) {
        final gradeObj = _allGrades.where((g) => g.gradeNumber == hint.gradeNumber).firstOrNull;
        if (gradeObj != null) targetGradeId = gradeObj.id;
      }
      if (hint.gradeNumber == 11 || hint.gradeNumber == 12) {
        final streamPool = _allStreams.isNotEmpty ? _allStreams : _streams;
        final streamObj = streamPool.where((s) => s.slug == hint.streamSlug).firstOrNull;
        if (streamObj != null) targetStreamId = streamObj.id;
      } else if (hint.gradeNumber == 9 || hint.gradeNumber == 10) {
        targetStreamId = null;
      }
      if (hint.subjectKeyword != null && targetGradeId != null) {
        final kw = hint.subjectKeyword!.toLowerCase();
        matchedSubj = _allSchoolSubjects.where((s) {
          if (s.gradeId != targetGradeId) return false;
          if (targetStreamId != null && s.streamId != targetStreamId) return false;
          return s.name.toLowerCase() == kw || s.name.toLowerCase().contains(kw);
        }).firstOrNull;
      }
    }

    matchedSubj ??= _subjects.where((s) => s.id == _subjectId).firstOrNull;
    if (matchedSubj != null) {
      item.resolvedSubjectId = matchedSubj.id;
      item.resolvedGradeId = matchedSubj.gradeId;
      item.resolvedStreamId = matchedSubj.streamId;
      final gName = matchedSubj.gradeName ??
          _allGrades.where((g) => g.id == matchedSubj!.gradeId).firstOrNull?.name ??
          context.tr('grade_filter');
      final stName = matchedSubj.streamName;
      item.targetSummary = stName != null
          ? '${context.trLabel(gName)} > ${context.trLabel(stName)} > ${context.trLabel(matchedSubj.name)}'
          : '${context.trLabel(gName)} > ${context.trLabel(matchedSubj.name)}';
    } else {
      item.resolvedSubjectId = null;
      item.targetSummary = context.tr('could_not_resolve_target');
    }
  }

  void _refreshQueueAutoMatches() {
    for (final q in _queue) {
      if (q.status == _QueueItemStatus.pending) {
        _assignTargetToQueueItem(q);
      }
    }
    if (mounted) setState(() {});
  }

  Future<void> _pickDocuments() async {
    try {
      final picked = await ref.read(curriculumPickerServiceProvider).pickMultipleDocuments();
      if (picked.isEmpty || !mounted) return;
      setState(() {
        for (final p in picked) {
          final qi = _ImportQueueItem(picked: p);
          _assignTargetToQueueItem(qi);
          _queue.add(qi);
        }
      });
    } catch (e) {
      _showSnack(e.toString().replaceFirst('Exception: ', ''), isError: true);
    }
  }

  Future<void> _pickFolder() async {
    try {
      final picked = await ref.read(curriculumPickerServiceProvider).pickFolderDocuments();
      if (!mounted) return;
      if (picked.isEmpty) {
        _showSnack(context.tr('no_supported_docs_folder'));
        return;
      }
      setState(() {
        for (final p in picked) {
          final qi = _ImportQueueItem(picked: p);
          _assignTargetToQueueItem(qi);
          _queue.add(qi);
        }
      });
      _showSnack(context.tr('added_files_folder', {'count': '${picked.length}'}));
    } catch (e) {
      _showSnack(e.toString().replaceFirst('Exception: ', ''), isError: true);
    }
  }

  void _syncQueueCounts() {
    _doneCount = _queue.where((q) => q.status == _QueueItemStatus.uploaded).length;
    _dupCount = _queue.where((q) => q.status == _QueueItemStatus.duplicate).length;
    _errCount = _queue.where((q) => q.status == _QueueItemStatus.error).length;
  }

  Future<void> _startQueueUpload({bool retryErrorsOnly = false}) async {
    if (_queue.isEmpty) {
      _showSnack(context.tr('pick_pdfs_first'), isError: true);
      return;
    }
    if (_categoryId == null) {
      _showSnack(context.tr('select_resource_category'), isError: true);
      return;
    }

    final targets = _queue
        .where((q) => retryErrorsOnly ? q.status == _QueueItemStatus.error : q.status == _QueueItemStatus.pending)
        .toList();
    if (targets.isEmpty) {
      _showSnack(context.tr('all_queued_processed'));
      return;
    }

    setState(() {
      _isUploading = true;
      _syncQueueCounts();
    });

    final repo = ref.read(libraryRepositoryProvider);
    for (final item in targets) {
      _assignTargetToQueueItem(item);
      if (!_targetUniversity && item.resolvedSubjectId == null) {
        setState(() {
          item.status = _QueueItemStatus.error;
          item.message = context.tr('could_not_resolve_target');
          _syncQueueCounts();
        });
        continue;
      }
      if (_targetUniversity && _courseId == null) {
        setState(() {
          item.status = _QueueItemStatus.error;
          item.message = context.tr('select_univ_course');
          _syncQueueCounts();
        });
        continue;
      }

      setState(() {
        item.status = _QueueItemStatus.uploading;
        item.progress = 0.05;
        item.message = null;
      });

      final title = item.titleCtrl.text.trim().isNotEmpty
          ? item.titleCtrl.text.trim()
          : item.picked.hint.suggestedTitle;
      try {
        await repo.adminUploadDocumentWithMeta(
          file: item.picked.file,
          title: title,
          author: _authorCtrl.text,
          categoryId: _categoryId!,
          sourceId: _sourceId,
          gradeId: _targetUniversity ? null : item.resolvedGradeId,
          streamId: _targetUniversity ? null : item.resolvedStreamId,
          subjectId: _targetUniversity ? null : item.resolvedSubjectId,
          courseId: _targetUniversity ? _courseId : null,
          edition: _editionCtrl.text,
          language: _language,
          source: _sourceCtrl.text,
          license: _licenseCtrl.text,
          discipline: _discipline,
          resourceType: _uploadResourceType,
          description: _descCtrl.text,
          isDownloadPermitted: _isDownloadPermitted,
          isPublished: _isPublished,
          allowDuplicate: _allowDuplicate,
          onProgress: (sent, total) {
            if (mounted && total > 0) {
              setState(() => item.progress = (sent / total).clamp(0.05, 1.0));
            }
          },
        );
        if (!mounted) return;
        setState(() {
          item.status = _QueueItemStatus.uploaded;
          item.progress = 1.0;
          item.message = context.tr('imported_published_to', {'target': item.targetSummary ?? ''});
          _syncQueueCounts();
        });
      } catch (e) {
        if (!mounted) return;
        final msg = e.toString().replaceFirst('Exception: ', '');
        final isDup = msg.toLowerCase().contains('duplicate');
        setState(() {
          item.status = isDup ? _QueueItemStatus.duplicate : _QueueItemStatus.error;
          item.progress = 0.0;
          item.message = msg;
          _syncQueueCounts();
        });
      }
    }

    if (!mounted) return;
    setState(() {
      _isUploading = false;
      _syncQueueCounts();
    });
    await _loadAdminResources();
    await ref.read(libraryExplorerProvider.notifier).refreshCurrentResources();
    if (!mounted) return;
    _showSnack(
      context.tr('import_complete_summary', {
        'done': '$_doneCount',
        'dup': '$_dupCount',
        'err': '$_errCount',
      }),
      isError: _doneCount == 0 && _errCount > 0,
    );
  }

  Future<void> _submitLinkResource() async {
    if (_linkTitleCtrl.text.trim().length < 2) {
      _showSnack(context.tr('enter_resource_title'), isError: true);
      return;
    }
    final rawUrl = _urlCtrl.text.trim();
    if (rawUrl.isEmpty && (_importUrlFileToServer || _linkResourceKind != 'notes')) {
      _showSnack(context.tr('enter_authorized_url'), isError: true);
      return;
    }
    if (_categoryId == null) return;
    setState(() => _isUploading = true);
    final effectiveStreamId = (!_targetUniversity && _needsStreamForSelectedLevel) ? _streamId : null;
    try {
      final repo = ref.read(libraryRepositoryProvider);
      if (_importUrlFileToServer) {
        await repo.adminImportFromUrl(
          url: rawUrl,
          title: _linkTitleCtrl.text,
          author: _authorCtrl.text,
          categoryId: _categoryId!,
          sourceId: _sourceId,
          gradeId: _targetUniversity ? null : _gradeId,
          streamId: effectiveStreamId,
          subjectId: _targetUniversity ? null : _subjectId,
          courseId: _targetUniversity ? _courseId : null,
          edition: _editionCtrl.text,
          language: _language,
          source: _sourceCtrl.text,
          license: _licenseCtrl.text,
          discipline: _discipline,
          resourceType: (_linkResourceType == 'WEBSITE' || _linkResourceType == 'VIDEO')
              ? 'PDF'
              : _linkResourceType,
          description: _descCtrl.text,
          isDownloadPermitted: _isDownloadPermitted,
          isPublished: _isPublished,
          allowDuplicate: _allowDuplicate,
        );
      } else {
        await repo.adminCreateLinkResource(
          title: _linkTitleCtrl.text,
          author: _authorCtrl.text,
          categoryId: _categoryId!,
          sourceId: _sourceId,
          gradeId: _targetUniversity ? null : _gradeId,
          streamId: effectiveStreamId,
          subjectId: _targetUniversity ? null : _subjectId,
          courseId: _targetUniversity ? _courseId : null,
          resourceKind: _linkResourceKind,
          resourceType: _linkResourceType,
          externalUrl: rawUrl,
          edition: _editionCtrl.text,
          language: _language,
          source: _sourceCtrl.text,
          license: _licenseCtrl.text,
          discipline: _discipline,
          description: _descCtrl.text,
          isDownloadPermitted: _isDownloadPermitted,
          isPublished: _isPublished,
          allowDuplicate: _allowDuplicate,
        );
      }
      _linkTitleCtrl.clear();
      _urlCtrl.clear();
      _descCtrl.clear();
      await _loadAdminResources();
      await _refreshSources();
      await ref.read(libraryExplorerProvider.notifier).refreshCurrentResources();
      if (!mounted) return;
      _showSnack(context.tr('authorized_link_added'));
    } catch (e) {
      _showSnack(e.toString().replaceFirst('Exception: ', ''), isError: true);
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  Future<void> _createSourceCollection() async {
    if (_newSourceNameCtrl.text.trim().length < 2 || _newSourceUrlCtrl.text.trim().isEmpty) {
      _showSnack(context.tr('enter_authorized_url'), isError: true);
      return;
    }
    setState(() => _savingSource = true);
    try {
      final created = await ref.read(libraryRepositoryProvider).adminCreateSource(
            name: _newSourceNameCtrl.text,
            collectionUrl: _newSourceUrlCtrl.text,
            sourceType: _newSourceType,
            ownerOrganization: _newSourceOwnerCtrl.text,
            licenseSummary: _newSourceLicenseCtrl.text,
          );
      _newSourceNameCtrl.clear();
      _newSourceUrlCtrl.clear();
      _newSourceOwnerCtrl.clear();
      await _refreshSources();
      if (mounted) {
        setState(() => _sourceId = created.id);
        _showSnack(created.name);
      }
    } catch (e) {
      _showSnack(e.toString().replaceFirst('Exception: ', ''), isError: true);
    } finally {
      if (mounted) setState(() => _savingSource = false);
    }
  }

  Future<void> _deleteSourceCollection(LibraryResourceSourceModel src) async {
    try {
      await ref.read(libraryRepositoryProvider).adminDeleteSource(src.id);
      await _refreshSources();
      if (mounted) {
        _showSnack(context.tr('deleted_named_item', {'name': src.name}));
      }
    } catch (e) {
      _showSnack(e.toString().replaceFirst('Exception: ', ''), isError: true);
    }
  }

  Future<void> _loadAdminResources() async {
    setState(() => _loadingResources = true);
    try {
      final page = await ref.read(libraryRepositoryProvider).adminListResources(
            search: _manageSearchCtrl.text,
            limit: 60,
          );
      if (mounted) setState(() => _adminResources = page.items);
    } catch (_) {}
    if (mounted) setState(() => _loadingResources = false);
  }

  Future<void> _replaceResourceFile(LibraryResourceModel res) async {
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['pdf', 'docx', 'pptx'],
    );
    if (picked == null || picked.files.single.path == null) return;
    try {
      await ref.read(libraryRepositoryProvider).adminReplacePdfFile(
            res.id,
            File(picked.files.single.path!),
          );
      await _loadAdminResources();
      await ref.read(libraryExplorerProvider.notifier).refreshCurrentResources();
      if (!mounted) return;
      _showSnack(context.tr('file_replaced_for', {'title': res.title}));
    } catch (e) {
      _showSnack(e.toString().replaceFirst('Exception: ', ''), isError: true);
    }
  }

  Future<void> _editResourceMetadata(LibraryResourceModel res) async {
    final tCtrl = TextEditingController(text: res.title);
    final aCtrl = TextEditingController(text: res.author);
    final eCtrl = TextEditingController(text: res.edition ?? '');
    final sCtrl = TextEditingController(text: res.source ?? '');
    final lCtrl = TextEditingController(text: res.license ?? '');
    bool pub = res.isPublished;
    String editType = const [
      'TEXTBOOK',
      'REFERENCE_BOOK',
      'PDF',
      'DOCUMENT',
      'WEBSITE',
      'RESEARCH_PAPER',
      'VIDEO',
    ].contains(res.resourceType)
        ? res.resourceType
        : 'PDF';
    String? editDisc = _disciplines.contains(res.discipline) ? res.discipline : null;
    int? editSourceId = _sources.any((s) => s.id == res.sourceId) ? res.sourceId : null;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDState) => AlertDialog(
          title: Text(ctx.tr('edit_resource_metadata')),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: tCtrl, decoration: InputDecoration(labelText: ctx.tr('title_label'))),
                TextField(controller: aCtrl, decoration: InputDecoration(labelText: ctx.tr('author_publisher'))),
                TextField(controller: eCtrl, decoration: InputDecoration(labelText: ctx.tr('edition_label'))),
                TextField(controller: sCtrl, decoration: InputDecoration(labelText: ctx.tr('source_label'))),
                TextField(controller: lCtrl, decoration: InputDecoration(labelText: ctx.tr('license_label'))),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: editType,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: ctx.tr('resource_type_label'), isDense: true),
                  items: const [
                    DropdownMenuItem(value: 'TEXTBOOK', child: Text('TEXTBOOK', overflow: TextOverflow.ellipsis)),
                    DropdownMenuItem(value: 'REFERENCE_BOOK', child: Text('REFERENCE_BOOK', overflow: TextOverflow.ellipsis)),
                    DropdownMenuItem(value: 'PDF', child: Text('PDF', overflow: TextOverflow.ellipsis)),
                    DropdownMenuItem(value: 'DOCUMENT', child: Text('DOCUMENT', overflow: TextOverflow.ellipsis)),
                    DropdownMenuItem(value: 'WEBSITE', child: Text('WEBSITE', overflow: TextOverflow.ellipsis)),
                    DropdownMenuItem(value: 'RESEARCH_PAPER', child: Text('RESEARCH_PAPER', overflow: TextOverflow.ellipsis)),
                    DropdownMenuItem(value: 'VIDEO', child: Text('VIDEO', overflow: TextOverflow.ellipsis)),
                  ],
                  onChanged: (v) => setDState(() => editType = v ?? editType),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String?>(
                  initialValue: editDisc,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: ctx.tr('discipline_label'), isDense: true),
                  items: [
                    DropdownMenuItem<String?>(value: null, child: Text(ctx.tr('all_word'), overflow: TextOverflow.ellipsis)),
                    ..._disciplines.map((d) => DropdownMenuItem<String?>(value: d, child: Text(d, overflow: TextOverflow.ellipsis))),
                  ],
                  onChanged: (v) => setDState(() => editDisc = v),
                ),
                if (_sources.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  DropdownButtonFormField<int?>(
                    initialValue: editSourceId,
                    isExpanded: true,
                    decoration: InputDecoration(labelText: ctx.tr('source_collection_label'), isDense: true),
                    items: [
                      const DropdownMenuItem<int?>(value: null, child: Text('None', overflow: TextOverflow.ellipsis)),
                      ..._sources.map((s) => DropdownMenuItem<int?>(value: s.id, child: Text(s.name, overflow: TextOverflow.ellipsis))),
                    ],
                    onChanged: (v) => setDState(() => editSourceId = v),
                  ),
                ],
                SwitchListTile(
                  title: Text(ctx.tr('published_word')),
                  value: pub,
                  onChanged: (v) => setDState(() => pub = v),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(ctx.tr('cancel'))),
            ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: Text(ctx.tr('save'))),
          ],
        ),
      ),
    );
    if (saved == true) {
      try {
        await ref.read(libraryRepositoryProvider).adminUpdateResource(
              res.id,
              title: tCtrl.text,
              author: aCtrl.text,
              edition: eCtrl.text,
              source: sCtrl.text,
              license: lCtrl.text,
              discipline: editDisc,
              resourceType: editType,
              sourceId: editSourceId,
              isPublished: pub,
            );
        await _loadAdminResources();
        await ref.read(libraryExplorerProvider.notifier).refreshCurrentResources();
        if (!mounted) return;
        _showSnack(context.tr('updated_metadata'));
      } catch (e) {
        _showSnack(e.toString().replaceFirst('Exception: ', ''), isError: true);
      }
    }
  }

  Future<void> _confirmDeleteResource(LibraryResourceModel res) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ctx.tr('delete_library_resource_q')),
        content: Text(ctx.tr('delete_resource_confirm', {'title': res.title})),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(ctx.tr('cancel'))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(ctx.tr('delete')),
          ),
        ],
      ),
    );
    if (ok == true) {
      try {
        await ref.read(libraryRepositoryProvider).adminDeleteResource(res.id);
        await _loadAdminResources();
        await ref.read(libraryExplorerProvider.notifier).refreshCurrentResources();
        if (!mounted) return;
        _showSnack(context.tr('deleted_named_item', {'name': res.title}));
      } catch (e) {
        _showSnack(e.toString().replaceFirst('Exception: ', ''), isError: true);
      }
    }
  }

  void _showSnack(String msg, {bool isError = false}) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.clearSnackBars();
    messenger.showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? AppColors.error : const Color(0xFF0E7490),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  String _previewFolderPath() {
    if (_targetUniversity) {
      final inst = _institutions.where((i) => i.id == _instId).firstOrNull?.code ?? 'Institution';
      final dept = _departments.where((d) => d.id == _deptId).firstOrNull?.name ?? 'Department';
      final course = _courses.where((c) => c.id == _courseId).firstOrNull?.code ?? 'Course';
      return 'Curriculum/University/$inst/$dept/$course/';
    }
    final grade = _grades.where((g) => g.id == _gradeId).firstOrNull?.name ?? 'Grade';
    final subj = _subjects.where((s) => s.id == _subjectId).firstOrNull?.name ?? 'Subject';
    if (_needsStreamForSelectedLevel) {
      final stream = _streams.where((s) => s.id == _streamId).firstOrNull?.name ?? 'Stream';
      return 'Curriculum/$grade/$stream/$subj/';
    }
    return 'Curriculum/$grade/$subj/';
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authStateProvider).user;
    final role = (user?.role ?? 'student').toLowerCase();
    if (role != 'admin' && role != 'teacher') {
      return Scaffold(
        appBar: AppBar(title: Text(context.tr('import_curriculum_books'))),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              context.tr('admin_teacher_required'),
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('import_curriculum_books')),
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          tabs: [
            Tab(icon: const Icon(Icons.upload_file_rounded), text: context.tr('import_books_tab')),
            Tab(icon: const Icon(Icons.link_rounded), text: context.tr('online_web_tab')),
            Tab(icon: const Icon(Icons.library_books_rounded), text: context.tr('manage_all_tab')),
            Tab(icon: const Icon(Icons.account_balance_rounded), text: context.tr('university_tab')),
            Tab(icon: const Icon(Icons.apps_rounded), text: context.tr('app_store_admin_tab')),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildImportBooksTab(),
          _buildOnlineLinkTab(),
          _buildManageAllTab(),
          _buildUniversityBuilderTab(isAdmin: role == 'admin'),
          AdminAppStoreTab(isAdmin: role == 'admin'),
        ],
      ),
    );
  }

  Widget _buildTargetPlacementSelector() {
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
              segments: [
                ButtonSegment(value: false, label: Text(context.tr('school_9_12')), icon: const Icon(Icons.school)),
                ButtonSegment(value: true, label: Text(context.tr('university_label')), icon: const Icon(Icons.account_balance)),
              ],
              selected: {_targetUniversity},
              onSelectionChanged: (sel) {
                setState(() => _targetUniversity = sel.first);
                _refreshQueueAutoMatches();
              },
            ),
            const SizedBox(height: 12),
            if (!_targetUniversity) ...[
              if (schoolLevels.isNotEmpty)
                DropdownButtonFormField<int>(
                  key: ValueKey('lvl_$_levelId'),
                  initialValue: schoolLevels.any((l) => l.id == _levelId) ? _levelId : null,
                  decoration: InputDecoration(labelText: context.tr('education_track'), border: const OutlineInputBorder()),
                  items: schoolLevels
                      .map((l) => DropdownMenuItem(value: l.id, child: Text(context.trLabel(l.name))))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) _onLevelChanged(v);
                  },
                ),
              const SizedBox(height: 10),
              DropdownButtonFormField<int>(
                key: ValueKey('grade_${_levelId}_$_gradeId'),
                initialValue: _grades.any((g) => g.id == _gradeId) ? _gradeId : null,
                decoration: InputDecoration(labelText: context.tr('grade_level'), border: const OutlineInputBorder()),
                items: _grades
                    .map((g) => DropdownMenuItem(value: g.id, child: Text(context.trLabel(g.name))))
                    .toList(),
                onChanged: (v) {
                  setState(() => _gradeId = v);
                  _reloadSubjects();
                },
              ),
              if (_needsStreamForSelectedLevel) ...[
                const SizedBox(height: 10),
                DropdownButtonFormField<int>(
                  key: ValueKey('stream_${_levelId}_$_streamId'),
                  initialValue: _streams.any((s) => s.id == _streamId) ? _streamId : null,
                  decoration: InputDecoration(labelText: context.tr('stream_11_12'), border: const OutlineInputBorder()),
                  items: _streams
                      .map((s) => DropdownMenuItem(value: s.id, child: Text(context.trLabel(s.name))))
                      .toList(),
                  onChanged: (v) {
                    setState(() => _streamId = v);
                    _reloadSubjects();
                  },
                ),
              ],
              const SizedBox(height: 10),
              DropdownButtonFormField<int>(
                key: ValueKey('subj_${_gradeId}_${_streamId}_$_subjectId'),
                initialValue: _subjects.any((s) => s.id == _subjectId) ? _subjectId : null,
                decoration: InputDecoration(labelText: context.tr('subject_label'), border: const OutlineInputBorder()),
                items: _subjects
                    .map((s) => DropdownMenuItem(value: s.id, child: Text('${context.trLabel(s.name)} (${s.code})')))
                    .toList(),
                onChanged: (v) {
                  setState(() => _subjectId = v);
                  _refreshQueueAutoMatches();
                },
              ),
            ] else ...[
              DropdownButtonFormField<int>(
                key: ValueKey('inst_$_instId'),
                initialValue: _institutions.any((i) => i.id == _instId) ? _instId : null,
                decoration: InputDecoration(labelText: context.tr('institution_label'), border: const OutlineInputBorder()),
                items: _institutions
                    .map((i) => DropdownMenuItem(value: i.id, child: Text('${i.code} — ${i.name}')))
                    .toList(),
                onChanged: (v) {
                  if (v != null) _onInstitutionChanged(v);
                },
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                key: ValueKey('prog_$_programType'),
                initialValue: _programType,
                decoration: InputDecoration(labelText: context.tr('program_type'), border: const OutlineInputBorder()),
                items: ['Undergraduate', 'Postgraduate', 'Diploma / TVET']
                    .map((p) => DropdownMenuItem(value: p, child: Text(context.trLabel(p))))
                    .toList(),
                onChanged: (v) {
                  if (v != null) {
                    setState(() => _programType = v);
                    if (_instId != null) _onInstitutionChanged(_instId!);
                  }
                },
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<int>(
                key: ValueKey('fac_${_instId}_$_facultyId'),
                initialValue: _faculties.any((f) => f.id == _facultyId) ? _facultyId : null,
                decoration: InputDecoration(labelText: context.tr('college_faculty'), border: const OutlineInputBorder()),
                items: _faculties
                    .map((f) => DropdownMenuItem(value: f.id, child: Text(f.name)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) _onFacultyChanged(v);
                },
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<int>(
                key: ValueKey('dept_${_facultyId}_$_deptId'),
                initialValue: _departments.any((d) => d.id == _deptId) ? _deptId : null,
                decoration: InputDecoration(labelText: context.tr('department_label'), border: const OutlineInputBorder()),
                items: _departments
                    .map((d) => DropdownMenuItem(value: d.id, child: Text('${d.name} (${d.degreeAwarded})')))
                    .toList(),
                onChanged: (v) {
                  if (v != null) _onDepartmentChanged(v);
                },
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      key: ValueKey('yr_${_deptId}_$_yearId'),
                      initialValue: _years.any((y) => y.id == _yearId) ? _yearId : null,
                      decoration: InputDecoration(labelText: context.tr('year_label'), border: const OutlineInputBorder()),
                      items: _years
                          .map((y) => DropdownMenuItem(value: y.id, child: Text(y.name)))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) _onYearChanged(v);
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      key: ValueKey('sem_${_yearId}_$_semesterId'),
                      initialValue: _semesters.any((s) => s.id == _semesterId) ? _semesterId : null,
                      decoration: InputDecoration(labelText: context.tr('semester_label'), border: const OutlineInputBorder()),
                      items: _semesters
                          .map((s) => DropdownMenuItem(value: s.id, child: Text(s.name)))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) _onSemesterChanged(v);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<int>(
                key: ValueKey('course_${_semesterId}_$_courseId'),
                initialValue: _courses.any((c) => c.id == _courseId) ? _courseId : null,
                decoration: InputDecoration(labelText: context.tr('course_label'), border: const OutlineInputBorder()),
                items: _courses
                    .map((c) => DropdownMenuItem(value: c.id, child: Text('${c.code} — ${c.title}')))
                    .toList(),
                onChanged: (v) {
                  setState(() => _courseId = v);
                  _refreshQueueAutoMatches();
                },
              ),
            ],
            const SizedBox(height: 10),
            DropdownButtonFormField<int>(
              key: ValueKey('cat_$_categoryId'),
              initialValue: _categories.any((c) => c.id == _categoryId) ? _categoryId : null,
              decoration: InputDecoration(labelText: context.tr('resource_category'), border: const OutlineInputBorder()),
              items: _categories
                  .map((c) => DropdownMenuItem(value: c.id, child: Text(context.trLabel(c.name))))
                  .toList(),
              onChanged: (v) => setState(() => _categoryId = v),
            ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.blueGrey.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                context.tr('target_organization', {'path': _previewFolderPath()}),
                style: const TextStyle(fontSize: 11.5, fontFamily: 'monospace'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildImportBooksTab() {
    final hasErrors = _queue.any((q) => q.status == _QueueItemStatus.error);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 84),
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.verified_user_outlined, size: 20, color: AppColors.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  context.tr('admin_import_banner'),
                  style: const TextStyle(fontSize: 12.2, height: 1.4),
                ),
              ),
            ],
          ),
        ),
        _buildTargetPlacementSelector(),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(context.tr('select_pdfs_or_folder'), style: const TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const Key('admin_pick_pdfs_button'),
                        onPressed: _isUploading ? null : _pickDocuments,
                        icon: const Icon(Icons.picture_as_pdf_rounded),
                        label: Text(context.tr('select_pdfs')),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const Key('admin_pick_folder_button'),
                        onPressed: _isUploading ? null : _pickFolder,
                        icon: const Icon(Icons.create_new_folder_outlined),
                        label: Text(context.tr('import_folder')),
                      ),
                    ),
                  ],
                ),
                if (!_targetUniversity)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(context.tr('auto_assign_grade_subject'), style: const TextStyle(fontSize: 13)),
                    subtitle: Text(context.tr('auto_assign_subtitle'), style: const TextStyle(fontSize: 11.5)),
                    value: _autoMatchFromPaths,
                    onChanged: (v) {
                      setState(() => _autoMatchFromPaths = v);
                      _refreshQueueAutoMatches();
                    },
                  ),
                if (_queue.isNotEmpty) ...[
                  const Divider(),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        context.tr('import_queue_count', {'count': '${_queue.length}'}),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      if (!_isUploading)
                        TextButton(
                          onPressed: () => setState(() {
                            for (final q in _queue) {
                              q.dispose();
                            }
                            _queue.clear();
                          }),
                          child: Text(context.tr('clear_queue')),
                        ),
                    ],
                  ),
                  ..._queue.map((item) => _buildQueueItemTile(item)),
                  const Divider(),
                ],
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _authorCtrl,
                        decoration: InputDecoration(labelText: context.tr('author_publisher'), border: const OutlineInputBorder()),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _editionCtrl,
                        decoration: InputDecoration(labelText: context.tr('edition_hint'), border: const OutlineInputBorder()),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        key: ValueKey('lang_$_language'),
                        initialValue: _language,
                        decoration: InputDecoration(labelText: context.tr('language_label'), border: const OutlineInputBorder()),
                        items: const [
                          DropdownMenuItem(value: 'en', child: Text('English')),
                          DropdownMenuItem(value: 'am', child: Text('አማርኛ')),
                          DropdownMenuItem(value: 'om', child: Text('Afaan Oromoo')),
                          DropdownMenuItem(value: 'ti', child: Text('ትግርኛ')),
                        ],
                        onChanged: (v) => setState(() => _language = v ?? 'en'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _sourceCtrl,
                        decoration: InputDecoration(labelText: context.tr('source_license'), border: const OutlineInputBorder()),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ..._buildClassificationMetaFields(forUpload: true),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(context.tr('permit_offline_download')),
                  value: _isDownloadPermitted,
                  onChanged: (v) => setState(() => _isDownloadPermitted = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(context.tr('publish_immediately')),
                  value: _isPublished,
                  onChanged: (v) => setState(() => _isPublished = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(context.tr('allow_duplicate_files')),
                  subtitle: Text(context.tr('allow_duplicate_subtitle')),
                  value: _allowDuplicate,
                  onChanged: (v) => setState(() => _allowDuplicate = v),
                ),
                if (_isUploading || (_doneCount + _dupCount + _errCount) > 0) ...[
                  const SizedBox(height: 6),
                  Text(
                    context.tr('upload_status_line', {
                      'done': '$_doneCount',
                      'dup': '$_dupCount',
                      'err': '$_errCount',
                    }),
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                  ),
                ],
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: ElevatedButton.icon(
                          key: const Key('admin_start_import_button'),
                          onPressed: (_isUploading || _queue.isEmpty) ? null : () => _startQueueUpload(),
                          icon: const Icon(Icons.cloud_upload_rounded),
                          label: Text(
                            _isUploading
                                ? context.tr('importing_dots')
                                : context.tr('upload_n_files', {'count': '${_queue.length}'}),
                          ),
                          style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, foregroundColor: Colors.white),
                        ),
                      ),
                    ),
                    if (hasErrors && !_isUploading) ...[
                      const SizedBox(width: 10),
                      SizedBox(
                        height: 48,
                        child: OutlinedButton(
                          onPressed: () => _startQueueUpload(retryErrorsOnly: true),
                          child: Text(context.tr('retry_failed')),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildQueueItemTile(_ImportQueueItem item) {
    final (Color badgeColor, IconData badgeIcon, String statusLabel) = switch (item.status) {
      _QueueItemStatus.pending => (Colors.blueGrey, Icons.schedule_rounded, context.tr('status_ready')),
      _QueueItemStatus.uploading => (AppColors.primary, Icons.sync_rounded, '${(item.progress * 100).round()}%'),
      _QueueItemStatus.uploaded => (AppColors.success, Icons.check_circle_rounded, context.tr('status_imported')),
      _QueueItemStatus.duplicate => (Colors.amber.shade700, Icons.warning_amber_rounded, context.tr('status_duplicate')),
      _QueueItemStatus.error => (AppColors.error, Icons.error_rounded, context.tr('status_error')),
    };
    final sizeMb = (item.picked.sizeBytes / (1024 * 1024)).toStringAsFixed(1);

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: badgeColor.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(badgeIcon, size: 18, color: badgeColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  item.picked.relativePath,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: badgeColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(statusLabel, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: badgeColor)),
              ),
              if (!_isUploading && item.status == _QueueItemStatus.pending)
                IconButton(
                  constraints: const BoxConstraints(),
                  padding: const EdgeInsets.only(left: 6),
                  icon: const Icon(Icons.close, size: 17),
                  onPressed: () => setState(() {
                    item.dispose();
                    _queue.remove(item);
                  }),
                ),
            ],
          ),
          const SizedBox(height: 4),
          if (item.status == _QueueItemStatus.pending && !_isUploading)
            TextField(
              controller: item.titleCtrl,
              decoration: InputDecoration(
                isDense: true,
                labelText: context.tr('book_title'),
                border: const OutlineInputBorder(),
              ),
            ),
          const SizedBox(height: 4),
          Text(
            '${item.targetSummary ?? context.tr('unassigned')} • $sizeMb MB',
            style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
          ),
          if (item.status == _QueueItemStatus.uploading) ...[
            const SizedBox(height: 6),
            LinearProgressIndicator(value: item.progress, minHeight: 4),
          ],
          if (item.message != null) ...[
            const SizedBox(height: 4),
            Text(
              item.message!,
              style: TextStyle(fontSize: 11, color: badgeColor, fontWeight: FontWeight.w500),
            ),
          ],
        ],
      ),
    );
  }

  List<Widget> _buildClassificationMetaFields({required bool forUpload}) {
    final activeType = forUpload ? _uploadResourceType : _linkResourceType;
    return [
      Row(
        children: [
          Expanded(
            child: DropdownButtonFormField<String>(
              key: ValueKey('rtype_${forUpload}_$activeType'),
              initialValue: activeType,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: context.tr('resource_type_label'),
                border: const OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem(value: 'TEXTBOOK', child: Text('Textbook', overflow: TextOverflow.ellipsis)),
                DropdownMenuItem(value: 'REFERENCE_BOOK', child: Text('Reference Book', overflow: TextOverflow.ellipsis)),
                DropdownMenuItem(value: 'PDF', child: Text('PDF', overflow: TextOverflow.ellipsis)),
                DropdownMenuItem(value: 'DOCUMENT', child: Text('Document', overflow: TextOverflow.ellipsis)),
                DropdownMenuItem(value: 'WEBSITE', child: Text('Website', overflow: TextOverflow.ellipsis)),
                DropdownMenuItem(value: 'RESEARCH_PAPER', child: Text('Research Paper', overflow: TextOverflow.ellipsis)),
                DropdownMenuItem(value: 'VIDEO', child: Text('Video', overflow: TextOverflow.ellipsis)),
              ],
              onChanged: (v) {
                if (v == null) return;
                setState(() {
                  if (forUpload) {
                    _uploadResourceType = v;
                  } else {
                    _linkResourceType = v;
                  }
                });
              },
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: DropdownButtonFormField<String?>(
              key: ValueKey('disc_$_discipline'),
              initialValue: _discipline,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: context.tr('discipline_label'),
                border: const OutlineInputBorder(),
              ),
              items: [
                DropdownMenuItem<String?>(value: null, child: Text(context.tr('all_word'), overflow: TextOverflow.ellipsis)),
                ..._disciplines.map(
                  (d) => DropdownMenuItem<String?>(
                    value: d,
                    child: Text(d, overflow: TextOverflow.ellipsis),
                  ),
                ),
              ],
              onChanged: (v) => setState(() => _discipline = v),
            ),
          ),
        ],
      ),
      const SizedBox(height: 10),
      if (_sources.isNotEmpty) ...[
        DropdownButtonFormField<int?>(
          key: ValueKey('src_$_sourceId'),
          initialValue: _sourceId,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: context.tr('source_collection_label'),
            border: const OutlineInputBorder(),
          ),
          items: [
            const DropdownMenuItem<int?>(value: null, child: Text('Standalone / Direct Upload')),
            ..._sources.map(
              (s) => DropdownMenuItem<int?>(
                value: s.id,
                child: Text('${s.name} (${s.licenseSummary})', overflow: TextOverflow.ellipsis),
              ),
            ),
          ],
          onChanged: (v) => setState(() => _sourceId = v),
        ),
        const SizedBox(height: 10),
      ],
      TextField(
        controller: _licenseCtrl,
        decoration: InputDecoration(
          labelText: context.tr('license_label'),
          hintText: 'CC BY 4.0 / Public Domain / MoE Educational Use',
          border: const OutlineInputBorder(),
        ),
      ),
    ];
  }

  Widget _buildOnlineLinkTab() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 84),
      children: [
        _buildTargetPlacementSelector(),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(context.tr('online_resource_step2'), style: const TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 10),
                SwitchListTile(
                  key: const Key('admin_import_url_switch'),
                  contentPadding: EdgeInsets.zero,
                  title: Text(context.tr('import_from_url')),
                  subtitle: Text(
                    context.tr('authorized_url_hint'),
                    style: const TextStyle(fontSize: 11.5),
                  ),
                  value: _importUrlFileToServer,
                  onChanged: (v) => setState(() {
                    _importUrlFileToServer = v;
                    if (v) {
                      _linkResourceKind = 'url';
                      _linkResourceType = 'PDF';
                    }
                  }),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  key: ValueKey('kind_$_linkResourceKind'),
                  initialValue: _linkResourceKind,
                  decoration: InputDecoration(labelText: context.tr('resource_format'), border: const OutlineInputBorder()),
                  items: [
                    DropdownMenuItem(value: 'url', child: Text(context.tr('format_url'))),
                    DropdownMenuItem(value: 'website', child: Text(context.tr('format_website'))),
                    DropdownMenuItem(value: 'video', child: Text(context.tr('format_video'))),
                    if (!_importUrlFileToServer)
                      DropdownMenuItem(value: 'notes', child: Text(context.tr('format_notes'))),
                  ],
                  onChanged: (v) {
                    final next = v ?? 'url';
                    setState(() {
                      _linkResourceKind = next;
                      if (next == 'video') {
                        _linkResourceType = 'VIDEO';
                      } else if (next == 'website') {
                        _linkResourceType = 'WEBSITE';
                      } else if (next == 'notes') {
                        _linkResourceType = 'DOCUMENT';
                      } else {
                        _linkResourceType = 'PDF';
                      }
                    });
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  key: const Key('admin_online_title_field'),
                  controller: _linkTitleCtrl,
                  decoration: InputDecoration(labelText: context.tr('title_label'), border: const OutlineInputBorder()),
                ),
                const SizedBox(height: 10),
                if (_importUrlFileToServer || _linkResourceKind != 'notes') ...[
                  TextField(
                    key: const Key('admin_online_url_field'),
                    controller: _urlCtrl,
                    decoration: InputDecoration(
                      labelText: _linkResourceKind == 'video'
                          ? context.tr('youtube_url_hint')
                          : context.tr('authorized_url_hint'),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                TextField(
                  controller: _authorCtrl,
                  decoration: InputDecoration(labelText: context.tr('author_channel_inst'), border: const OutlineInputBorder()),
                ),
                const SizedBox(height: 10),
                ..._buildClassificationMetaFields(forUpload: false),
                const SizedBox(height: 10),
                TextField(
                  controller: _descCtrl,
                  maxLines: 3,
                  decoration: InputDecoration(labelText: context.tr('notes_description'), border: const OutlineInputBorder()),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(context.tr('permit_offline_download')),
                  value: _isDownloadPermitted,
                  onChanged: (v) => setState(() => _isDownloadPermitted = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(context.tr('publish_immediately')),
                  value: _isPublished,
                  onChanged: (v) => setState(() => _isPublished = v),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton.icon(
                    key: const Key('admin_save_online_resource_btn'),
                    onPressed: _isUploading ? null : _submitLinkResource,
                    icon: Icon(_importUrlFileToServer ? Icons.cloud_download_rounded : Icons.add_link),
                    label: Text(
                      _importUrlFileToServer
                          ? context.tr('import_from_url')
                          : context.tr('save_resource'),
                    ),
                    style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, foregroundColor: Colors.white),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Card(
          child: ExpansionTile(
            key: const Key('admin_manage_sources_tile'),
            leading: const Icon(Icons.public_rounded, color: AppColors.primary),
            title: Text(
              '${context.tr('manage_sources_tab')} (${_sources.length})',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: Text(context.tr('add_source_collection'), style: const TextStyle(fontSize: 12)),
            childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
            children: [
              TextField(
                key: const Key('admin_source_name_field'),
                controller: _newSourceNameCtrl,
                decoration: InputDecoration(
                  labelText: context.tr('title_label'),
                  hintText: 'e.g. OpenStax Subjects',
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                key: const Key('admin_source_url_field'),
                controller: _newSourceUrlCtrl,
                decoration: InputDecoration(
                  labelText: context.tr('collection_url_label'),
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _newSourceType,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: context.tr('resource_type_label'),
                        border: const OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'ethiopian_curriculum', child: Text('Ethiopian Curriculum', overflow: TextOverflow.ellipsis)),
                        DropdownMenuItem(value: 'international_oer', child: Text('International OER', overflow: TextOverflow.ellipsis)),
                        DropdownMenuItem(value: 'institutional', child: Text('University / Institutional', overflow: TextOverflow.ellipsis)),
                      ],
                      onChanged: (v) => setState(() => _newSourceType = v ?? 'ethiopian_curriculum'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _newSourceOwnerCtrl,
                      decoration: InputDecoration(
                        labelText: context.tr('author_publisher'),
                        border: const OutlineInputBorder(),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _newSourceLicenseCtrl,
                decoration: InputDecoration(
                  labelText: context.tr('license_label'),
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  key: const Key('admin_create_source_btn'),
                  onPressed: _savingSource ? null : _createSourceCollection,
                  icon: const Icon(Icons.add_circle_outline),
                  label: Text(context.tr('add_source_collection')),
                ),
              ),
              if (_sources.isNotEmpty) ...[
                const Divider(height: 20),
                ..._sources.map(
                  (src) => ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.collections_bookmark_outlined, size: 20),
                    title: Text(src.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text(
                      '${src.collectionUrl}\n${src.licenseSummary} • ${src.verificationStatus}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11.5),
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline, color: Colors.redAccent, size: 20),
                      onPressed: () => _deleteSourceCollection(src),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildManageAllTab() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(14),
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
                  onSubmitted: (_) => _loadAdminResources(),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                icon: const Icon(Icons.refresh),
                onPressed: _loadAdminResources,
              ),
            ],
          ),
        ),
        Expanded(
          child: _loadingResources
              ? const Center(child: CircularProgressIndicator())
              : _adminResources.isEmpty
                  ? Center(child: Text(context.tr('no_resources_admin')))
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
                      itemCount: _adminResources.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (_, idx) {
                        final res = _adminResources[idx];
                        return Card(
                          child: ListTile(
                            title: Text(res.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                            subtitle: Text(
                              '${res.categoryName != null ? context.trLabel(res.categoryName!) : res.resourceKind.toUpperCase()} • ${res.isPublished ? context.tr('published_word') : context.tr('draft_word')} • ${res.author}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            trailing: PopupMenuButton<String>(
                              onSelected: (act) async {
                                if (act == 'edit') {
                                  await _editResourceMetadata(res);
                                } else if (act == 'replace') {
                                  await _replaceResourceFile(res);
                                } else if (act == 'toggle_pub') {
                                  await ref.read(libraryRepositoryProvider).adminUpdateResource(
                                        res.id,
                                        isPublished: !res.isPublished,
                                      );
                                  await _loadAdminResources();
                                  await ref.read(libraryExplorerProvider.notifier).refreshCurrentResources();
                                } else if (act == 'delete') {
                                  await _confirmDeleteResource(res);
                                }
                              },
                              itemBuilder: (_) => [
                                PopupMenuItem(value: 'edit', child: Text(context.tr('edit_metadata'))),
                                PopupMenuItem(value: 'replace', child: Text(context.tr('replace_file'))),
                                PopupMenuItem(
                                  value: 'toggle_pub',
                                  child: Text(res.isPublished ? context.tr('unpublish') : context.tr('publish')),
                                ),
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

  Widget _buildUniversityBuilderTab({required bool isAdmin}) {
    if (!isAdmin) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            context.tr('admin_univ_only'),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    final repo = ref.read(libraryRepositoryProvider);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(context.tr('create_institution'), style: const TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                TextField(
                  controller: _newInstNameCtrl,
                  decoration: InputDecoration(labelText: context.tr('institution_name_hint'), border: const OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _newInstCodeCtrl,
                  decoration: InputDecoration(labelText: context.tr('code_hint'), border: const OutlineInputBorder()),
                ),
                const SizedBox(height: 10),
                ElevatedButton(
                  onPressed: () async {
                    if (_newInstNameCtrl.text.trim().isEmpty || _newInstCodeCtrl.text.trim().isEmpty) return;
                    try {
                      final created = await repo.adminCreateInstitution(
                        name: _newInstNameCtrl.text,
                        code: _newInstCodeCtrl.text,
                      );
                      _newInstNameCtrl.clear();
                      _newInstCodeCtrl.clear();
                      await _loadInitialLookups();
                      if (!mounted) return;
                      setState(() => _instId = created.id);
                      _showSnack(context.tr('created_named', {'name': created.name}));
                    } catch (e) {
                      _showSnack(e.toString().replaceFirst('Exception: ', ''), isError: true);
                    }
                  },
                  child: Text(context.tr('create_institution')),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(context.tr('add_faculty_dept'), style: const TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                DropdownButtonFormField<int>(
                  key: ValueKey('univ_inst_$_instId'),
                  initialValue: _institutions.any((i) => i.id == _instId) ? _instId : null,
                  decoration: InputDecoration(labelText: context.tr('target_institution'), border: const OutlineInputBorder()),
                  items: _institutions
                      .map((i) => DropdownMenuItem(value: i.id, child: Text('${i.code} — ${i.name}')))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) _onInstitutionChanged(v);
                  },
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _newFacNameCtrl,
                  decoration: InputDecoration(labelText: context.tr('faculty_college_name'), border: const OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _newDeptNameCtrl,
                  decoration: InputDecoration(labelText: context.tr('department_name'), border: const OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _newDeptDegCtrl,
                  decoration: InputDecoration(labelText: context.tr('degree_hint'), border: const OutlineInputBorder()),
                ),
                const SizedBox(height: 10),
                ElevatedButton(
                  onPressed: () async {
                    if (_instId == null || _newFacNameCtrl.text.trim().isEmpty || _newDeptNameCtrl.text.trim().isEmpty) return;
                    try {
                      final fac = await repo.adminCreateFaculty(
                        institutionId: _instId!,
                        name: _newFacNameCtrl.text,
                      );
                      await repo.adminCreateDepartment(
                        institutionId: _instId!,
                        facultyId: fac.id,
                        programType: _programType,
                        name: _newDeptNameCtrl.text,
                        degreeAwarded: _newDeptDegCtrl.text.trim().isEmpty ? 'BSc' : _newDeptDegCtrl.text.trim(),
                      );
                      _newFacNameCtrl.clear();
                      _newDeptNameCtrl.clear();
                      await _onInstitutionChanged(_instId!);
                      if (!mounted) return;
                      _showSnack(context.tr('added_faculty_dept_snack'));
                    } catch (e) {
                      _showSnack(e.toString().replaceFirst('Exception: ', ''), isError: true);
                    }
                  },
                  child: Text(context.tr('add_faculty_dept')),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(context.tr('add_course_year_sem'), style: const TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                TextField(
                  controller: _newCourseCodeCtrl,
                  decoration: InputDecoration(labelText: context.tr('course_code_hint'), border: const OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _newCourseTitleCtrl,
                  decoration: InputDecoration(labelText: context.tr('course_title_hint'), border: const OutlineInputBorder()),
                ),
                const SizedBox(height: 10),
                ElevatedButton(
                  onPressed: () async {
                    if (_deptId == null || _yearId == null || _semesterId == null) {
                      _showSnack(context.tr('select_dept_year_sem'), isError: true);
                      return;
                    }
                    if (_newCourseCodeCtrl.text.trim().isEmpty || _newCourseTitleCtrl.text.trim().isEmpty) return;
                    try {
                      await repo.adminCreateCourse(
                        departmentId: _deptId!,
                        academicYearId: _yearId!,
                        semesterId: _semesterId!,
                        code: _newCourseCodeCtrl.text,
                        title: _newCourseTitleCtrl.text,
                      );
                      _newCourseCodeCtrl.clear();
                      _newCourseTitleCtrl.clear();
                      await _onSemesterChanged(_semesterId!);
                      if (!mounted) return;
                      _showSnack(context.tr('created_univ_course'));
                    } catch (e) {
                      _showSnack(e.toString().replaceFirst('Exception: ', ''), isError: true);
                    }
                  },
                  child: Text(context.tr('add_university_course')),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/core/constants/app_colors.dart';
import 'package:smartlearn_ai/core/localization/app_localizations.dart';
import 'package:smartlearn_ai/features/library/data/library_repository.dart';
import 'package:smartlearn_ai/features/library/presentation/edu_apps_provider.dart';
import 'package:smartlearn_ai/features/library/presentation/widgets/edu_app_card.dart';

class AdminAppStoreTab extends ConsumerStatefulWidget {
  final bool isAdmin;

  const AdminAppStoreTab({super.key, required this.isAdmin});

  @override
  ConsumerState<AdminAppStoreTab> createState() => _AdminAppStoreTabState();
}

class _AdminAppStoreTabState extends ConsumerState<AdminAppStoreTab> {
  List<EduAppCategoryModel> _categories = [];
  List<EduAppModel> _apps = [];
  List<LibraryGradeModel> _grades = [];
  List<LibraryStreamModel> _streams = [];
  List<LibrarySubjectModel> _subjects = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.isAdmin) {
      _loadData();
    } else {
      _loading = false;
    }
  }

  Future<void> _loadData() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final repo = ref.read(libraryRepositoryProvider);
    try {
      final cats = await repo.getAppCategories();
      final apps = await repo.adminListEduApps();
      final lvls = await repo.getEducationLevels();
      final grades = <LibraryGradeModel>[];
      List<LibraryStreamModel> streams = const [];
      for (final lvl in lvls.where((l) => l.slug != 'university')) {
        try {
          grades.addAll(await repo.getGrades(educationLevelId: lvl.id));
        } catch (_) {}
        if (lvl.slug == 'preparatory') {
          try {
            streams = await repo.getStreams(educationLevelId: lvl.id);
          } catch (_) {}
        }
      }
      grades.sort((a, b) => a.gradeNumber.compareTo(b.gradeNumber));
      final subjs = await repo.getSubjects();
      if (!mounted) return;
      setState(() {
        _categories = cats;
        _apps = apps;
        _grades = grades;
        _streams = streams;
        _subjects = subjs;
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

  void _showSnack(String msg, {bool isError = false}) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.clearSnackBars();
    messenger.showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? AppColors.error : AppColors.success,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _openAppEditor({EduAppModel? existing}) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final devCtrl = TextEditingController(text: existing?.developer ?? '');
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    final pkgCtrl = TextEditingController(text: existing?.androidPackageName ?? '');
    final iconUrlCtrl = TextEditingController(text: existing?.iconUrl ?? '');
    final iosUrlCtrl = TextEditingController(text: existing?.iosAppStoreUrl ?? '');
    final webUrlCtrl = TextEditingController(text: existing?.webAlternativeUrl ?? '');
    final disclaimerCtrl = TextEditingController(
      text: existing?.disclaimerNote ??
          'Separate Google Play application. SmartLearn AI does not access or import its private files.',
    );

    String catSlug = existing?.categorySlug ?? (_categories.firstOrNull?.slug ?? 'ethiopian_textbooks');
    bool published = existing?.published ?? true;
    final selectedGrades = <int>{...(existing?.supportedGrades ?? const <int>[])};
    for (final l in existing?.curriculumLinks ?? const <EduAppCurriculumLinkModel>[]) {
      if (l.gradeNumber != null) selectedGrades.add(l.gradeNumber!);
    }
    bool natSci = existing?.supportsNaturalScience ?? false;
    bool socSci = existing?.supportsSocialScience ?? false;
    final selectedSubjectIds = <int>{
      for (final l in existing?.curriculumLinks ?? const <EduAppCurriculumLinkModel>[])
        if (l.subjectId != null) l.subjectId!,
    };

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final hasPrepSelected = selectedGrades.contains(11) || selectedGrades.contains(12);
            final pkgPreview = pkgCtrl.text.trim();
            final playUrlPreview = pkgPreview.isEmpty
                ? 'https://play.google.com/store/apps/details?id=...'
                : 'https://play.google.com/store/apps/details?id=$pkgPreview';

            final candidateSubjects = _subjects.where((s) {
              final gNum = _grades.where((g) => g.id == s.gradeId).firstOrNull?.gradeNumber;
              return gNum != null && selectedGrades.contains(gNum);
            }).toList();

            return Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                16,
                16,
                MediaQuery.of(ctx).viewInsets.bottom + 16,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      existing == null
                          ? ctx.tr('add_app_to_catalog')
                          : ctx.tr('edit_named_app', {'name': existing.name}),
                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: _categories.any((c) => c.slug == catSlug) ? catSlug : null,
                      decoration: InputDecoration(
                        labelText: ctx.tr('category'),
                        border: const OutlineInputBorder(),
                      ),
                      items: _categories
                          .map((c) => DropdownMenuItem(value: c.slug, child: Text(ctx.trLabel(c.name))))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setModalState(() => catSlug = v);
                      },
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      key: const Key('admin_app_name_field'),
                      controller: nameCtrl,
                      decoration: InputDecoration(
                        labelText: ctx.tr('app_name_required'),
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: devCtrl,
                      decoration: InputDecoration(
                        labelText: ctx.tr('developer_publisher'),
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      key: const Key('admin_app_pkg_field'),
                      controller: pkgCtrl,
                      onChanged: (_) => setModalState(() {}),
                      decoration: InputDecoration(
                        labelText: ctx.tr('android_pkg_required'),
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      ctx.tr('play_store_url_preview', {'url': playUrlPreview}),
                      style: const TextStyle(fontSize: 11, fontFamily: 'monospace'),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      key: const Key('admin_app_desc_field'),
                      controller: descCtrl,
                      maxLines: 3,
                      decoration: InputDecoration(
                        labelText: ctx.tr('description_required'),
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: iconUrlCtrl,
                      decoration: InputDecoration(
                        labelText: ctx.tr('icon_url_optional'),
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: iosUrlCtrl,
                      decoration: InputDecoration(
                        labelText: ctx.tr('ios_url_optional'),
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: webUrlCtrl,
                      decoration: InputDecoration(
                        labelText: ctx.tr('website_url_optional'),
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(ctx.tr('grade_associations'), style: const TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final g in [9, 10, 11, 12])
                          FilterChip(
                            label: Text(ctx.tr('grade_n', {'n': '$g'})),
                            selected: selectedGrades.contains(g),
                            onSelected: (sel) => setModalState(() {
                              if (sel) {
                                selectedGrades.add(g);
                              } else {
                                selectedGrades.remove(g);
                              }
                              if (!selectedGrades.contains(11) && !selectedGrades.contains(12)) {
                                natSci = false;
                                socSci = false;
                              }
                            }),
                          ),
                      ],
                    ),
                    if (hasPrepSelected) ...[
                      const SizedBox(height: 8),
                      Text(
                        ctx.tr('prep_stream_only'),
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5),
                      ),
                      Wrap(
                        spacing: 8,
                        children: [
                          FilterChip(
                            label: Text(ctx.tr('natural_science')),
                            selected: natSci,
                            onSelected: (v) => setModalState(() => natSci = v),
                          ),
                          FilterChip(
                            label: Text(ctx.tr('social_science')),
                            selected: socSci,
                            onSelected: (v) => setModalState(() => socSci = v),
                          ),
                        ],
                      ),
                    ],
                    if (candidateSubjects.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        ctx.tr('associated_subjects'),
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: candidateSubjects.take(16).map((s) {
                          final gNum = _grades.where((g) => g.id == s.gradeId).firstOrNull?.gradeNumber ?? 0;
                          return FilterChip(
                            label: Text(
                              'G$gNum ${ctx.trLabel(s.name)}',
                              style: const TextStyle(fontSize: 11),
                            ),
                            selected: selectedSubjectIds.contains(s.id),
                            onSelected: (sel) => setModalState(() {
                              if (sel) {
                                selectedSubjectIds.add(s.id);
                              } else {
                                selectedSubjectIds.remove(s.id);
                              }
                            }),
                          );
                        }).toList(),
                      ),
                    ],
                    const SizedBox(height: 10),
                    TextField(
                      controller: disclaimerCtrl,
                      decoration: InputDecoration(
                        labelText: ctx.tr('external_app_notice'),
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(ctx.tr('published_student_library')),
                      value: published,
                      onChanged: (v) => setModalState(() => published = v),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      height: 46,
                      child: ElevatedButton(
                        key: const Key('admin_app_save_button'),
                        onPressed: () async {
                          final name = nameCtrl.text.trim();
                          final pkg = pkgCtrl.text.trim();
                          final desc = descCtrl.text.trim();
                          if (name.length < 2 || pkg.length < 3 || desc.length < 8) {
                            ScaffoldMessenger.of(ctx).showSnackBar(
                              SnackBar(content: Text(ctx.tr('enter_valid_app_fields'))),
                            );
                            return;
                          }

                          final links = <Map<String, dynamic>>[];
                          if (selectedSubjectIds.isNotEmpty) {
                            for (final sid in selectedSubjectIds) {
                              final subj = _subjects.where((s) => s.id == sid).firstOrNull;
                              if (subj == null) continue;
                              final gNum = _grades.where((g) => g.id == subj.gradeId).firstOrNull?.gradeNumber;
                              links.add({
                                'grade_id': subj.gradeId,
                                // Enforce NO stream on Grade 9-10
                                'stream_id': (gNum == 11 || gNum == 12) ? subj.streamId : null,
                                'subject_id': subj.id,
                              });
                            }
                          } else {
                            for (final gNum in selectedGrades) {
                              final gradeObj = _grades.where((g) => g.gradeNumber == gNum).firstOrNull;
                              if (gradeObj == null) continue;
                              if ((gNum == 11 || gNum == 12) && (natSci || socSci)) {
                                for (final st in _streams) {
                                  if ((st.slug == 'natural_science' && natSci) || (st.slug == 'social_science' && socSci)) {
                                    links.add({'grade_id': gradeObj.id, 'stream_id': st.id});
                                  }
                                }
                              } else {
                                links.add({'grade_id': gradeObj.id, 'stream_id': null});
                              }
                            }
                          }

                          final payload = <String, dynamic>{
                            'name': name,
                            'developer': devCtrl.text.trim().isEmpty ? null : devCtrl.text.trim(),
                            'description': desc,
                            'category_slug': catSlug,
                            'android_package_name': pkg,
                            'play_store_url': 'https://play.google.com/store/apps/details?id=$pkg',
                            if (iconUrlCtrl.text.trim().isNotEmpty) 'icon_url': iconUrlCtrl.text.trim(),
                            if (iosUrlCtrl.text.trim().isNotEmpty) 'ios_app_store_url': iosUrlCtrl.text.trim(),
                            if (webUrlCtrl.text.trim().isNotEmpty) 'web_alternative_url': webUrlCtrl.text.trim(),
                            'supports_grade_9': selectedGrades.contains(9),
                            'supports_grade_10': selectedGrades.contains(10),
                            'supports_grade_11': selectedGrades.contains(11),
                            'supports_grade_12': selectedGrades.contains(12),
                            'supports_natural_science': hasPrepSelected && natSci,
                            'supports_social_science': hasPrepSelected && socSci,
                            if (disclaimerCtrl.text.trim().isNotEmpty) 'disclaimer_note': disclaimerCtrl.text.trim(),
                            'published': published,
                            'curriculum_links': links,
                          };

                          try {
                            final repo = ref.read(libraryRepositoryProvider);
                            if (existing == null) {
                              await repo.adminCreateEduApp(payload);
                            } else {
                              await repo.adminUpdateEduApp(existing.id, payload);
                            }
                            if (ctx.mounted) Navigator.pop(ctx, true);
                          } catch (e) {
                            if (ctx.mounted) {
                              ScaffoldMessenger.of(ctx).showSnackBar(
                                SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
                              );
                            }
                          }
                        },
                        style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, foregroundColor: Colors.white),
                        child: Text(existing == null ? ctx.tr('publish_app_entry') : ctx.tr('save_changes')),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    nameCtrl.dispose();
    devCtrl.dispose();
    descCtrl.dispose();
    pkgCtrl.dispose();
    iconUrlCtrl.dispose();
    iosUrlCtrl.dispose();
    webUrlCtrl.dispose();
    disclaimerCtrl.dispose();

    if (saved == true) {
      await _loadData();
      await ref.read(eduAppsStoreProvider.notifier).loadStore();
      if (!mounted) return;
      _showSnack(existing == null ? context.tr('added_app_store') : context.tr('updated_catalog_app'));
    }
  }

  Future<void> _deleteApp(EduAppModel app) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ctx.tr('remove_catalog_app_q')),
        content: Text(ctx.tr('delete_app_confirm', {'name': app.name, 'pkg': app.androidPackageName})),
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
        await ref.read(libraryRepositoryProvider).adminDeleteEduApp(app.id);
        await _loadData();
        await ref.read(eduAppsStoreProvider.notifier).loadStore();
        if (!mounted) return;
        _showSnack(context.tr('deleted_named_item', {'name': app.name}));
      } catch (e) {
        _showSnack(e.toString().replaceFirst('Exception: ', ''), isError: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.isAdmin) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            context.tr('only_admins_app_store'),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!, textAlign: TextAlign.center),
            const SizedBox(height: 10),
            ElevatedButton(onPressed: _loadData, child: Text(context.tr('retry'))),
          ],
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
      children: [
        SizedBox(
          height: 48,
          child: ElevatedButton.icon(
            key: const Key('admin_add_edu_app_button'),
            onPressed: () => _openAppEditor(),
            icon: const Icon(Icons.add_circle_outline_rounded),
            label: Text(context.tr('add_edu_app_catalog')),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, foregroundColor: Colors.white),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          context.tr('catalog_entries_count', {'count': '${_apps.length}'}),
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        ..._apps.map(
          (app) => Card(
            margin: const EdgeInsets.only(bottom: 10),
            child: ListTile(
              leading: buildEduAppAvatar(app, size: 42, radius: 11),
              title: Text(app.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
              subtitle: Text(
                '${context.trLabel(app.category)} • ${app.androidPackageName}\n${app.published ? context.tr('published_word') : context.tr('draft_word')}${app.gradeRangeBadge != null ? " • ${app.gradeRangeBadge}" : ""}',
                style: const TextStyle(fontSize: 12),
              ),
              isThreeLine: true,
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Switch(
                    value: app.published,
                    onChanged: (v) async {
                      try {
                        await ref.read(libraryRepositoryProvider).adminUpdateEduApp(app.id, {'published': v});
                        await _loadData();
                        await ref.read(eduAppsStoreProvider.notifier).loadStore();
                      } catch (e) {
                        _showSnack(e.toString().replaceFirst('Exception: ', ''), isError: true);
                      }
                    },
                  ),
                  IconButton(
                    icon: const Icon(Icons.edit_outlined, size: 20),
                    onPressed: () => _openAppEditor(existing: app),
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline_rounded, size: 20, color: AppColors.error),
                    onPressed: () => _deleteApp(app),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

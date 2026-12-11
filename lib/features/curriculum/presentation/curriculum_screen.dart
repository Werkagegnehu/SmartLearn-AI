import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/core/constants/app_colors.dart';
import 'package:smartlearn_ai/core/localization/app_localizations.dart';
import 'package:smartlearn_ai/features/curriculum/data/curriculum_repository.dart';
import 'package:smartlearn_ai/features/curriculum/presentation/curriculum_provider.dart';
import 'package:smartlearn_ai/features/curriculum/presentation/subject_detail_screen.dart';

class CurriculumScreen extends ConsumerStatefulWidget {
  const CurriculumScreen({super.key});

  @override
  ConsumerState<CurriculumScreen> createState() => _CurriculumScreenState();
}

class _CurriculumScreenState extends ConsumerState<CurriculumScreen> {
  final TextEditingController _searchCtrl = TextEditingController();

  final List<String> _gradeLevels = const [
    'Grade 12',
    'Grade 11',
    'Grade 10',
    'Grade 9',
    'University',
  ];

  final List<String> _streams = const [
    'Natural Science',
    'Social Science',
  ];

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Color _parseHex(String hex) {
    final clean = hex.replaceFirst('#', '').trim();
    if (clean.length == 6) {
      return Color(int.tryParse('FF$clean', radix: 16) ?? 0xFF4338CA);
    }
    return AppColors.primary;
  }

  IconData _subjectIcon(String? iconName, String subjectName) {
    final low = '${iconName ?? ''} $subjectName'.toLowerCase();
    if (low.contains('math')) return Icons.calculate_rounded;
    if (low.contains('phys')) return Icons.bolt_rounded;
    if (low.contains('chem')) return Icons.science_rounded;
    if (low.contains('bio')) return Icons.biotech_rounded;
    if (low.contains('geog')) return Icons.public_rounded;
    if (low.contains('hist')) return Icons.history_edu_rounded;
    if (low.contains('econ') || low.contains('bus')) return Icons.trending_up_rounded;
    if (low.contains('ict') || low.contains('info')) return Icons.computer_rounded;
    if (low.contains('agri')) return Icons.eco_rounded;
    if (low.contains('draw')) return Icons.architecture_rounded;
    if (low.contains('civ') || low.contains('cit')) return Icons.account_balance_rounded;
    if (low.contains('eng') || low.contains('amh') || low.contains('afaan')) return Icons.translate_rounded;
    if (low.contains('health') || low.contains('physical')) return Icons.fitness_center_rounded;
    return Icons.menu_book_rounded;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final selectedGrade = ref.watch(selectedGradeFilterProvider);
    final selectedStream = ref.watch(selectedStreamFilterProvider);
    final hasContentOnly = ref.watch(subjectHasContentOnlyProvider);
    final subjectsAsync = ref.watch(curriculumSubjectsProvider);
    final continueAsync = ref.watch(curriculumContinueLearningProvider);
    final universityCoursesAsync = ref.watch(universityCoursesProvider);

    final requiresStream = selectedGrade == 'Grade 11' || selectedGrade == 'Grade 12';

    return Scaffold(
      appBar: AppBar(
        title: Text(
          context.tr('ethiopian_curriculum'),
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh curriculum',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () {
              ref.invalidate(curriculumSubjectsProvider);
              ref.invalidate(curriculumContinueLearningProvider);
            },
          ),
        ],
      ),
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Continue Learning Strip (when student has active subjects/lessons)
                    continueAsync.when(
                      data: (items) {
                        if (items.isEmpty) return const SizedBox.shrink();
                        final top = items.first;
                        return Container(
                          margin: const EdgeInsets.only(bottom: 14),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                AppColors.primary.withValues(alpha: 0.16),
                                AppColors.secondary.withValues(alpha: 0.10),
                              ],
                            ),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: AppColors.primary.withValues(alpha: 0.35)),
                          ),
                          child: InkWell(
                            key: const Key('curriculum_continue_card'),
                            borderRadius: BorderRadius.circular(16),
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => SubjectDetailScreen(
                                    subject: CurriculumSubjectModel(
                                      id: top.subjectId,
                                      name: top.subjectName,
                                      code: '',
                                      gradeLevel: top.gradeLevel,
                                      stream: top.stream,
                                      progressPercentage: top.progressPercentage,
                                    ),
                                  ),
                                ),
                              );
                            },
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: AppColors.primary,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: const Icon(Icons.play_arrow_rounded, color: Colors.white),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          'Continue Learning',
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.primary,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          top.title,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14.5),
                                        ),
                                        Text(
                                          top.subtitle,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(fontSize: 12, color: theme.textTheme.bodySmall?.color),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    '${top.progressPercentage.round()}%',
                                    style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.primary),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                      loading: () => const SizedBox.shrink(),
                      error: (_, __) => const SizedBox.shrink(),
                    ),

                    // Grade Level Selector (Grade 9, 10, 11, 12, University / College)
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: _gradeLevels.map((level) {
                        final isSelected = selectedGrade == level;
                        final label = level == 'University' ? context.tr('university_college_tab') : level;
                        return ChoiceChip(
                          key: Key('grade_chip_$level'),
                          label: Text(label),
                          selected: isSelected,
                          onSelected: (_) {
                            ref.read(selectedGradeFilterProvider.notifier).state = level;
                          },
                        );
                      }).toList(),
                    ),

                    // Stream Selector ONLY for Grade 11 and Grade 12 (never shown for Grade 9 or Grade 10)
                    if (requiresStream) ...[
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _streams.map((st) {
                          final isSelected = selectedStream == st;
                          return ChoiceChip(
                            key: Key('stream_chip_$st'),
                            avatar: Icon(
                              st == 'Natural Science' ? Icons.science_outlined : Icons.balance_rounded,
                              size: 16,
                            ),
                            label: Text(st),
                            selected: isSelected,
                            onSelected: (_) {
                              ref.read(selectedStreamFilterProvider.notifier).state = st;
                            },
                          );
                        }).toList(),
                      ),
                    ] else if (selectedGrade == 'Grade 9' || selectedGrade == 'Grade 10') ...[
                      const SizedBox(height: 6),
                      Text(
                        '$selectedGrade • General Secondary Curriculum (All common subjects)',
                        style: TextStyle(fontSize: 12.5, color: theme.textTheme.bodySmall?.color),
                      ),
                    ],

                    const SizedBox(height: 12),

                    // Search Field (single TextField for widget test compatibility) + Content Filter
                    TextField(
                      key: const Key('curriculum_search_field'),
                      controller: _searchCtrl,
                      decoration: InputDecoration(
                        hintText: 'Search Ethiopian curriculum subjects...',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: _searchCtrl.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear_rounded),
                                onPressed: () {
                                  _searchCtrl.clear();
                                  ref.read(subjectSearchFilterProvider.notifier).state = '';
                                  setState(() {});
                                },
                              )
                            : null,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                        isDense: true,
                      ),
                      onChanged: (val) {
                        ref.read(subjectSearchFilterProvider.notifier).state = val;
                        setState(() {});
                      },
                    ),

                    const SizedBox(height: 10),

                    if (selectedGrade != 'University')
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          FilterChip(
                            key: const Key('curriculum_ready_only_chip'),
                            label: const Text('Ready with Materials Only'),
                            selected: hasContentOnly,
                            onSelected: (v) {
                              ref.read(subjectHasContentOnlyProvider.notifier).state = v;
                            },
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),

            if (selectedGrade == 'University')
              universityCoursesAsync.when(
                data: (courses) {
                  if (courses.isEmpty) {
                    return const SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(
                        child: Padding(
                          padding: EdgeInsets.all(24),
                          child: Text('Learning materials are not available yet.'),
                        ),
                      ),
                    );
                  }
                  return SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                    sliver: SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, index) {
                          final c = courses[index];
                          return Card(
                            margin: const EdgeInsets.only(bottom: 10),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor: AppColors.primary.withValues(alpha: 0.14),
                                child: const Icon(Icons.school_rounded, color: AppColors.primary),
                              ),
                              title: Text(c.courseTitle, style: const TextStyle(fontWeight: FontWeight.bold)),
                              subtitle: Text(
                                '${c.courseCode} • Year ${c.yearLevel}, Sem ${c.semester} • ${c.creditHours} Cr.Hr',
                              ),
                            ),
                          );
                        },
                        childCount: courses.length,
                      ),
                    ),
                  );
                },
                loading: () => const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (err, _) => SliverFillRemaining(
                  hasScrollBody: false,
                  child: _CurriculumErrorState(
                    message: err.toString().replaceFirst('Exception: ', ''),
                    onRetry: () => ref.invalidate(universityCoursesProvider),
                  ),
                ),
              )
            else
              subjectsAsync.when(
                data: (subjects) {
                  if (subjects.isEmpty) {
                    return SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.menu_book_outlined, size: 52, color: theme.colorScheme.outline),
                              const SizedBox(height: 12),
                              Text(
                                hasContentOnly
                                    ? 'No subjects with uploaded materials yet for $selectedGrade.'
                                    : 'No subjects found for $selectedGrade.',
                                textAlign: TextAlign.center,
                                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }
                  return SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                    sliver: SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, idx) => _SubjectCatalogCard(
                          subject: subjects[idx],
                          accentColor: _parseHex(subjects[idx].colorHex),
                          iconData: _subjectIcon(subjects[idx].icon, subjects[idx].name),
                        ),
                        childCount: subjects.length,
                      ),
                    ),
                  );
                },
                loading: () => const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (err, _) => SliverFillRemaining(
                  hasScrollBody: false,
                  child: _CurriculumErrorState(
                    message: err.toString().replaceFirst('Exception: ', ''),
                    onRetry: () => ref.invalidate(curriculumSubjectsProvider),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SubjectCatalogCard extends StatelessWidget {
  final CurriculumSubjectModel subject;
  final Color accentColor;
  final IconData iconData;

  const _SubjectCatalogCard({
    required this.subject,
    required this.accentColor,
    required this.iconData,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final subtitleColor = theme.textTheme.bodySmall?.color;

    return Card(
      key: Key('subject_card_${subject.code.isNotEmpty ? subject.code : subject.id}'),
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: theme.dividerColor.withValues(alpha: 0.4)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => SubjectDetailScreen(subject: subject)),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(
                      color: accentColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Icon(iconData, color: accentColor, size: 24),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.trLabel(subject.name),
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 3),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            if (subject.code.isNotEmpty)
                              Text(
                                subject.code,
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: subtitleColor),
                              ),
                            if (subject.isCommon)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(
                                  color: Colors.teal.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: const Text(
                                  'Common Subject',
                                  style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Colors.teal),
                                ),
                              ),
                            if (subject.verifiedTextbooksCount > 0)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(
                                  color: AppColors.success.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: const Text(
                                  'PDF Ready',
                                  style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: AppColors.success),
                                ),
                              )
                            else if (!subject.hasApprovedContent)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(
                                  color: Colors.amber.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  'Materials Pending',
                                  style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: Colors.amber.shade800),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded),
                ],
              ),
              if ((subject.description ?? '').isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  subject.description!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, color: subtitleColor),
                ),
              ],
              const SizedBox(height: 10),
              // Real counts row — never fabricated
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  _StatPill(icon: Icons.layers_outlined, label: '${subject.unitsCount} Units'),
                  _StatPill(icon: Icons.article_outlined, label: '${subject.lessonsCount} Lessons'),
                  _StatPill(
                    icon: Icons.picture_as_pdf_outlined,
                    label: '${subject.verifiedTextbooksCount} Textbooks',
                    highlighted: subject.verifiedTextbooksCount > 0,
                  ),
                  if (subject.videosCount > 0)
                    _StatPill(icon: Icons.play_circle_outline, label: '${subject.videosCount} Videos'),
                  if (subject.quizzesCount > 0)
                    _StatPill(icon: Icons.quiz_outlined, label: '${subject.quizzesCount} Quizzes'),
                ],
              ),
              if (subject.progressPercentage > 0) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: (subject.progressPercentage / 100).clamp(0.0, 1.0),
                          minHeight: 6,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${subject.progressPercentage.round()}%',
                      style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool highlighted;

  const _StatPill({
    required this.icon,
    required this.label,
    this.highlighted = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bg = highlighted
        ? AppColors.primary.withValues(alpha: 0.12)
        : theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.65);
    final fg = highlighted ? AppColors.primary : theme.textTheme.bodyMedium?.color;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13.5, color: fg),
          const SizedBox(width: 4),
          Text(label, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: fg)),
        ],
      ),
    );
  }
}

class _CurriculumErrorState extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _CurriculumErrorState({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline_rounded, size: 48, color: AppColors.error),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14),
            ),
            const SizedBox(height: 14),
            ElevatedButton.icon(
              key: const Key('curriculum_retry_btn'),
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}

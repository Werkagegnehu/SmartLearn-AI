import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/core/constants/app_colors.dart';
import 'package:smartlearn_ai/features/curriculum/presentation/curriculum_provider.dart';
import 'package:smartlearn_ai/features/curriculum/data/curriculum_repository.dart';
import 'package:smartlearn_ai/features/ai_tutor/ai_tutor_screen.dart';
import 'package:url_launcher/url_launcher.dart';

class SubjectDetailScreen extends ConsumerStatefulWidget {
  final CurriculumSubjectModel subject;

  const SubjectDetailScreen({super.key, required this.subject});

  @override
  ConsumerState<SubjectDetailScreen> createState() => _SubjectDetailScreenState();
}

class _SubjectDetailScreenState extends ConsumerState<SubjectDetailScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _openResourceUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri != null && await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Opening resource: $url')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final detailAsync = ref.watch(subjectDetailProvider(widget.subject.id));

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: Text(widget.subject.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        backgroundColor: const Color(0xFF4338CA),
        foregroundColor: Colors.white,
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.amberAccent,
          indicatorWeight: 3,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white60,
          tabs: const [
            Tab(icon: Icon(Icons.list_alt, size: 18), text: 'Units & Syllabus'),
            Tab(icon: Icon(Icons.menu_book, size: 18), text: 'Learning Resources'),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.smart_toy, size: 20),
        label: const Text('Ask AI Tutor', style: TextStyle(fontWeight: FontWeight.bold)),
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => const AiTutorScreen(),
            ),
          );
        },
      ),
      body: detailAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, stack) => Center(child: Text('Error: $err')),
        data: (detail) {
          final unitsRaw = detail['units'] as List? ?? [];
          final resourcesRaw = detail['resources'] as List? ?? [];
          final units = unitsRaw.map((u) => CurriculumUnitModel.fromJson(u as Map<String, dynamic>)).toList();
          final resources = resourcesRaw.map((r) => CurriculumResourceModel.fromJson(r as Map<String, dynamic>)).toList();

          return TabBarView(
            controller: _tabController,
            children: [
              // TAB 1: UNITS & LESSONS
              ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  // Header Info Card
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF4338CA), Color(0xFF6366F1)],
                      ),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: Colors.amberAccent,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                widget.subject.gradeLevel,
                                style: const TextStyle(color: Colors.black87, fontWeight: FontWeight.bold, fontSize: 11),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                widget.subject.stream,
                                style: const TextStyle(color: Colors.white, fontSize: 11),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          widget.subject.description ?? 'Official curriculum units and learning outcomes.',
                          style: const TextStyle(color: Colors.white, fontSize: 13, height: 1.4),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Units Expansion Tiles
                  ...units.map((unit) => Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        child: ExpansionTile(
                          initiallyExpanded: unit.unitNumber == 1,
                          leading: CircleAvatar(
                            backgroundColor: const Color(0xFF4338CA).withValues(alpha: 0.15),
                            child: Text(
                              '${unit.unitNumber}',
                              style: const TextStyle(color: Color(0xFF4338CA), fontWeight: FontWeight.bold),
                            ),
                          ),
                          title: Text(
                            unit.title,
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                          ),
                          subtitle: Text(
                            '${unit.estimatedPeriods} Periods • ${unit.lessons.length} Lessons',
                            style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                          ),
                          children: [
                            if (unit.competencies != null)
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                child: Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: Colors.amber.withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: Colors.amber.withValues(alpha: 0.3)),
                                  ),
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Icon(Icons.stars, color: Colors.amber, size: 16),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          'Competencies: ${unit.competencies}',
                                          style: const TextStyle(fontSize: 11.5, height: 1.3),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ...unit.lessons.map((lesson) => ListTile(
                                  dense: true,
                                  leading: const Icon(Icons.play_circle_outline, color: Color(0xFF4338CA), size: 18),
                                  title: Text(lesson.title, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                                  subtitle: lesson.keyConcepts != null
                                      ? Text(lesson.keyConcepts!, style: const TextStyle(fontSize: 11, color: Colors.grey))
                                      : null,
                                )),
                          ],
                        ),
                      )),
                  const SizedBox(height: 70),
                ],
              ),

              // TAB 2: RESOURCES
              ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Verified Study Materials',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: Colors.green.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text('MoE & EUEE Verified', style: TextStyle(color: Colors.green, fontSize: 11, fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ...resources.map((res) => Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        child: ListTile(
                          contentPadding: const EdgeInsets.all(14),
                          leading: CircleAvatar(
                            radius: 22,
                            backgroundColor: res.resourceType == 'Textbook'
                                ? Colors.blue.withValues(alpha: 0.15)
                                : res.resourceType == 'Past Exam'
                                    ? Colors.red.withValues(alpha: 0.15)
                                    : Colors.purple.withValues(alpha: 0.15),
                            child: Icon(
                              res.resourceType == 'Textbook'
                                  ? Icons.menu_book
                                  : res.resourceType == 'Past Exam'
                                      ? Icons.quiz
                                      : Icons.video_library,
                              color: res.resourceType == 'Textbook'
                                  ? Colors.blue
                                  : res.resourceType == 'Past Exam'
                                      ? Colors.red
                                      : Colors.purple,
                            ),
                          ),
                          title: Text(
                            res.title,
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SizedBox(height: 4),
                              Text('${res.author} • ${res.publicationYear}', style: const TextStyle(fontSize: 11)),
                              const SizedBox(height: 2),
                              Row(
                                children: [
                                  const Icon(Icons.verified, color: Colors.green, size: 13),
                                  const SizedBox(width: 4),
                                  Text(
                                    res.verificationStatus,
                                    style: const TextStyle(color: Colors.green, fontSize: 10.5, fontWeight: FontWeight.bold),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          trailing: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF4338CA),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              minimumSize: Size.zero,
                            ),
                            onPressed: () => _openResourceUrl(res.resourceUrl),
                            child: const Text('Open', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                          ),
                        ),
                      )),
                  const SizedBox(height: 70),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

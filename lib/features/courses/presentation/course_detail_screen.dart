import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/core/localization/app_localizations.dart';
import 'package:smartlearn_ai/features/courses/data/course_repository.dart';
import 'package:smartlearn_ai/features/courses/presentation/course_provider.dart';
import 'package:smartlearn_ai/features/courses/presentation/lesson_player_screen.dart';

class CourseDetailScreen extends ConsumerWidget {
  final int courseId;

  const CourseDetailScreen({super.key, required this.courseId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final courseAsync = ref.watch(courseDetailProvider(courseId));

    return Scaffold(
      appBar: AppBar(title: Text(context.tr('course_details'))),
      body: courseAsync.when(
        data: (course) => _buildDetail(context, ref, course),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, stack) => Center(child: Text('${context.tr('error_generic')}\n$err')),
      ),
    );
  }

  Widget _buildDetail(BuildContext context, WidgetRef ref, CourseModel course) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Banner / Header Card
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Theme.of(context).colorScheme.primary, Theme.of(context).colorScheme.secondary],
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Chip(
                  label: Text(
                    context.trLabel(course.level),
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                  backgroundColor: Colors.white.withValues(alpha: 0.2),
                  labelStyle: const TextStyle(color: Colors.white),
                ),
                const SizedBox(height: 12),
                Text(
                  course.title,
                  style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Text(
                  course.description,
                  style: const TextStyle(color: Colors.white70, fontSize: 14),
                ),
                const SizedBox(height: 16),
                if (course.isEnrolled) ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        context.tr('course_progress'),
                        style: const TextStyle(color: Colors.white, fontSize: 13),
                      ),
                      Text(
                        '${course.progressPercentage.toInt()}%',
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  LinearProgressIndicator(
                    value: course.progressPercentage / 100,
                    backgroundColor: Colors.white30,
                    valueColor: const AlwaysStoppedAnimation<Color>(Colors.amber),
                  ),
                ] else ...[
                  ElevatedButton.icon(
                    icon: const Icon(Icons.school),
                    label: Text(context.tr('enroll_in_course')),
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.amber, foregroundColor: Colors.black),
                    onPressed: () async {
                      await ref.read(courseRepositoryProvider).enrollCourse(course.id);
                      ref.invalidate(courseDetailProvider(courseId));
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(context.tr('enrolled_successfully'))),
                        );
                      }
                    },
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Course Syllabus / Modules
          Text(
            context.tr('course_modules_lessons'),
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),

          if (course.modules.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20.0),
              child: Center(child: Text(context.tr('no_modules_yet'))),
            )
          else
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: course.modules.length,
              itemBuilder: (context, mIdx) {
                final module = course.modules[mIdx];
                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: ExpansionTile(
                    initiallyExpanded: true,
                    title: Text(module.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text(context.tr('lessons_count', {'count': '${module.lessons.length}'})),
                    children: module.lessons.map((lesson) {
                      return ListTile(
                        leading: CircleAvatar(
                          backgroundColor: lesson.isCompleted ? Colors.green.withValues(alpha: 0.1) : Colors.indigo.withValues(alpha: 0.1),
                          child: Icon(
                            lesson.isCompleted ? Icons.check_circle : Icons.play_arrow,
                            color: lesson.isCompleted ? Colors.green : Colors.indigo,
                          ),
                        ),
                        title: Text(lesson.title, style: const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text(
                          context.tr('mins_video_lesson', {'mins': '${lesson.durationMinutes}'}),
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => LessonPlayerScreen(lesson: lesson, courseId: course.id),
                            ),
                          );
                        },
                      );
                    }).toList(),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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
      appBar: AppBar(title: const Text('Course Details')),
      body: courseAsync.when(
        data: (course) => _buildDetail(context, ref, course),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, stack) => Center(child: Text('Error loading course: $err')),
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
                  label: Text(course.level, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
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
                      const Text('Course Progress', style: TextStyle(color: Colors.white, fontSize: 13)),
                      Text('${course.progressPercentage.toInt()}%', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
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
                    label: const Text('Enroll in Course'),
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.amber, foregroundColor: Colors.black),
                    onPressed: () async {
                      await ref.read(courseRepositoryProvider).enrollCourse(course.id);
                      ref.invalidate(courseDetailProvider(courseId));
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enrolled successfully!')));
                      }
                    },
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Course Syllabus / Modules
          const Text('Course Modules & Lessons', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),

          if (course.modules.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20.0),
              child: Center(child: Text('No modules added yet for this course.')),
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
                    subtitle: Text('${module.lessons.length} Lessons'),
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
                        subtitle: Text('${lesson.durationMinutes} mins • Video Lesson'),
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

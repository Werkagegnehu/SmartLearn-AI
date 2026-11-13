import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/core/localization/language_provider.dart';
import 'package:smartlearn_ai/features/courses/data/course_repository.dart';
import 'package:smartlearn_ai/features/courses/presentation/course_provider.dart';
import 'package:smartlearn_ai/features/courses/presentation/course_detail_screen.dart';

class CoursesScreen extends ConsumerStatefulWidget {
  const CoursesScreen({super.key});

  @override
  ConsumerState<CoursesScreen> createState() => _CoursesScreenState();
}

class _CoursesScreenState extends ConsumerState<CoursesScreen> {
  final TextEditingController _searchController = TextEditingController();
  String? _searchQuery;

  @override
  Widget build(BuildContext context) {
    final coursesAsync = ref.watch(coursesListProvider(_searchQuery));

    return Scaffold(
      appBar: AppBar(
        title: Text(ref.watch(translationProvider('courses'))),
      ),
      body: Column(
        children: [
          // Search Bar
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search courses by topic, title, or keyword...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _searchQuery = null);
                        },
                      )
                    : null,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onSubmitted: (val) {
                setState(() => _searchQuery = val.trim());
              },
            ),
          ),

          Expanded(
            child: coursesAsync.when(
              data: (courses) {
                if (courses.isEmpty) {
                  return const Center(child: Text('No courses found matching your query.'));
                }
                return ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  itemCount: courses.length,
                  itemBuilder: (context, index) {
                    final course = courses[index];
                    return _CourseItem(course: course);
                  },
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, stack) => Center(child: Text('Error loading courses: $err')),
            ),
          ),
        ],
      ),
    );
  }
}

class _CourseItem extends StatelessWidget {
  final CourseModel course;

  const _CourseItem({required this.course});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Chip(
                  label: Text(course.level, style: const TextStyle(fontSize: 11)),
                  backgroundColor: Colors.indigo.withValues(alpha: 0.1),
                  labelStyle: const TextStyle(color: Colors.indigo),
                  padding: EdgeInsets.zero,
                ),
                if (course.isEnrolled)
                  const Chip(
                    label: Text('Enrolled', style: TextStyle(fontSize: 11, color: Colors.green)),
                    backgroundColor: Colors.greenAccent,
                    padding: EdgeInsets.zero,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(course.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text(course.description, style: TextStyle(color: Colors.grey[600], fontSize: 13), maxLines: 2, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('${course.modules.length} Modules • Video & Text', style: TextStyle(color: Colors.grey[500], fontSize: 12)),
                ElevatedButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => CourseDetailScreen(courseId: course.id),
                      ),
                    );
                  },
                  child: Text(course.isEnrolled ? 'Continue' : 'View Course'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

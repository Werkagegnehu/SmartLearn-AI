import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/core/localization/language_provider.dart';

class CoursesScreen extends ConsumerWidget {
  const CoursesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: Text(ref.watch(translationProvider('courses'))),
        actions: [
          IconButton(icon: const Icon(Icons.search), onPressed: () {}),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _CourseItem(
            title: 'Advanced Machine Learning & AI',
            instructor: 'Dr. Samuel Kebede',
            category: 'Artificial Intelligence',
            rating: 4.9,
            lessonsCount: 24,
          ),
          const SizedBox(height: 12),
          _CourseItem(
            title: 'Full-Stack Flutter & FastAPI Architecture',
            instructor: 'Eng. Hana Tadesse',
            category: 'Software Engineering',
            rating: 4.8,
            lessonsCount: 18,
          ),
          const SizedBox(height: 12),
          _CourseItem(
            title: 'PostgreSQL 18, pgvector & RAG Systems',
            instructor: 'Dr. Dawit Mengistu',
            category: 'Database Systems',
            rating: 4.9,
            lessonsCount: 15,
          ),
        ],
      ),
    );
  }
}

class _CourseItem extends StatelessWidget {
  final String title;
  final String instructor;
  final String category;
  final double rating;
  final int lessonsCount;

  const _CourseItem({
    required this.title,
    required this.instructor,
    required this.category,
    required this.rating,
    required this.lessonsCount,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Chip(
                  label: Text(category, style: const TextStyle(fontSize: 11)),
                  backgroundColor: Colors.indigo.withValues(alpha: 0.1),
                  labelStyle: const TextStyle(color: Colors.indigo),
                  padding: EdgeInsets.zero,
                ),
                Row(
                  children: [
                    const Icon(Icons.star, size: 16, color: Colors.amber),
                    const SizedBox(width: 4),
                    Text('$rating', style: const TextStyle(fontWeight: FontWeight.bold)),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text('Instructor: $instructor', style: TextStyle(color: Colors.grey[600], fontSize: 13)),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('$lessonsCount Lessons • YouTube & PDF Included', style: TextStyle(color: Colors.grey[500], fontSize: 12)),
                ElevatedButton(
                  onPressed: () {},
                  style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8)),
                  child: const Text('Enroll / View'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

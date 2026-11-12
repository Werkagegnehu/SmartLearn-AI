import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/core/localization/language_provider.dart';

class LibraryScreen extends ConsumerWidget {
  const LibraryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: Text(ref.watch(translationProvider('library'))),
        actions: [
          IconButton(icon: const Icon(Icons.upload_file), onPressed: () {}),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('Digital Library & RAG Documents', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          _LibraryItem(
            title: 'PostgreSQL 18 Architecture & pgvector Guide.pdf',
            category: 'Database Systems',
            size: '4.2 MB',
            pages: 142,
            progress: 0.60,
          ),
          const SizedBox(height: 12),
          _LibraryItem(
            title: 'Flutter Clean Architecture & Riverpod Handbook.pdf',
            category: 'Software Engineering',
            size: '2.8 MB',
            pages: 98,
            progress: 0.25,
          ),
          const SizedBox(height: 12),
          _LibraryItem(
            title: 'Advanced Machine Learning Lecture Notes.pdf',
            category: 'Artificial Intelligence',
            size: '7.5 MB',
            pages: 210,
            progress: 0.90,
          ),
        ],
      ),
    );
  }
}

class _LibraryItem extends StatelessWidget {
  final String title;
  final String category;
  final String size;
  final int pages;
  final double progress;

  const _LibraryItem({
    required this.title,
    required this.category,
    required this.size,
    required this.pages,
    required this.progress,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: const CircleAvatar(
          backgroundColor: Colors.redAccent,
          child: Icon(Icons.picture_as_pdf, color: Colors.white),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14), maxLines: 2, overflow: TextOverflow.ellipsis),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            Text('$category • $size • $pages Pages', style: TextStyle(color: Colors.grey[600], fontSize: 12)),
            const SizedBox(height: 8),
            LinearProgressIndicator(value: progress),
          ],
        ),
        trailing: IconButton(
          icon: const Icon(Icons.menu_book),
          onPressed: () {
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Opening PDF Reader for: $title')));
          },
        ),
      ),
    );
  }
}

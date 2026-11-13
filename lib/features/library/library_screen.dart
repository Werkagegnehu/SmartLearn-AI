import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/core/localization/language_provider.dart';
import 'package:smartlearn_ai/features/library/data/library_repository.dart';
import 'package:smartlearn_ai/features/library/presentation/library_provider.dart';
import 'package:smartlearn_ai/features/library/presentation/pdf_reader_screen.dart';

class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  final TextEditingController _searchController = TextEditingController();
  String? _searchQuery;

  @override
  Widget build(BuildContext context) {
    final params = _searchQuery != null ? {'search': _searchQuery!} : null;
    final docsAsync = ref.watch(documentsListProvider(params));

    return Scaffold(
      appBar: AppBar(
        title: Text(ref.watch(translationProvider('library'))),
      ),
      body: Column(
        children: [
          // Search & Filter
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search digital library PDFs, textbooks, & notes...',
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
            child: docsAsync.when(
              data: (documents) {
                if (documents.isEmpty) {
                  return const Center(child: Text('No documents found in library.'));
                }
                return ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  itemCount: documents.length,
                  itemBuilder: (context, index) {
                    final doc = documents[index];
                    return _LibraryItem(doc: doc);
                  },
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, stack) => Center(child: Text('Error loading documents: $err')),
            ),
          ),
        ],
      ),
    );
  }
}

class _LibraryItem extends StatelessWidget {
  final DocumentModel doc;

  const _LibraryItem({required this.doc});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        contentPadding: const EdgeInsets.all(12),
        leading: const CircleAvatar(
          backgroundColor: Colors.redAccent,
          radius: 24,
          child: Icon(Icons.picture_as_pdf, color: Colors.white),
        ),
        title: Text(doc.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14), maxLines: 2, overflow: TextOverflow.ellipsis),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            Text('${doc.category} • ${doc.fileSizeMb} MB • ${doc.pagesCount} Pages', style: TextStyle(color: Colors.grey[600], fontSize: 12)),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(child: LinearProgressIndicator(value: doc.currentPage / doc.pagesCount)),
                const SizedBox(width: 8),
                Text('Page ${doc.currentPage}/${doc.pagesCount}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
              ],
            ),
          ],
        ),
        trailing: IconButton(
          icon: const Icon(Icons.menu_book, color: Colors.indigo),
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => PdfReaderScreen(document: doc),
              ),
            );
          },
        ),
      ),
    );
  }
}

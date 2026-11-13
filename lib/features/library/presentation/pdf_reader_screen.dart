import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/features/library/data/library_repository.dart';
import 'package:smartlearn_ai/features/ai_tutor/data/rag_repository.dart';

class PdfReaderScreen extends ConsumerStatefulWidget {
  final DocumentModel document;

  const PdfReaderScreen({super.key, required this.document});

  @override
  ConsumerState<PdfReaderScreen> createState() => _PdfReaderScreenState();
}

class _PdfReaderScreenState extends ConsumerState<PdfReaderScreen> {
  late int _currentPage;
  late int _totalPages;
  double _fontSize = 15.0;
  bool _isBookmarked = false;

  @override
  void initState() {
    super.initState();
    _currentPage = widget.document.currentPage;
    _totalPages = widget.document.pagesCount;
  }

  void _nextPage() {
    if (_currentPage < _totalPages) {
      setState(() => _currentPage++);
      _saveProgress();
    }
  }

  void _prevPage() {
    if (_currentPage > 1) {
      setState(() => _currentPage--);
      _saveProgress();
    }
  }

  void _saveProgress() {
    ref.read(libraryRepositoryProvider).updateReadingProgress(
          widget.document.id,
          _currentPage,
          _totalPages,
          _currentPage == _totalPages,
        );
  }

  void _summarizePageWithRAG() async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => const Center(child: CircularProgressIndicator()),
    );

    try {
      final response = await ref.read(ragRepositoryProvider).askDocument(
            query: 'Please summarize the contents of page $_currentPage for me.',
            documentId: widget.document.id,
          );

      if (mounted) {
        Navigator.pop(context); // close loading
        showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
          builder: (ctx) {
            return DraggableScrollableSheet(
              expand: false,
              initialChildSize: 0.5,
              maxChildSize: 0.9,
              builder: (_, scrollController) {
                return Padding(
                  padding: const EdgeInsets.all(20.0),
                  child: ListView(
                    controller: scrollController,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.auto_awesome, color: Colors.indigo),
                          SizedBox(width: 8),
                          Text('AI Page Summary', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                        ],
                      ),
                      const Divider(),
                      const SizedBox(height: 12),
                      Text(response.answer, style: const TextStyle(fontSize: 15, height: 1.5)),
                      const SizedBox(height: 24),
                      if (response.sources.isNotEmpty) ...[
                        const Text('Grounded Sources:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.grey)),
                        const SizedBox(height: 8),
                        ...response.sources.map((s) => Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: Colors.grey.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: Colors.grey.withValues(alpha: 0.2)),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('${s.documentTitle} (Page ${s.pageNumber})', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.indigo)),
                                  const SizedBox(height: 4),
                                  Text('"...${s.textContent}..."', style: const TextStyle(fontSize: 12, fontStyle: FontStyle.italic)),
                                ],
                              ),
                            )),
                      ]
                    ],
                  ),
                );
              },
            );
          },
        );
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to generate summary: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(
          children: [
            Text(widget.document.title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold), maxLines: 1, overflow: TextOverflow.ellipsis),
            Text('Page $_currentPage of $_totalPages', style: TextStyle(fontSize: 12, color: Colors.grey[400])),
          ],
        ),
        actions: [
          IconButton(
            icon: Icon(_isBookmarked ? Icons.bookmark : Icons.bookmark_border, color: _isBookmarked ? Colors.amber : null),
            onPressed: () {
              setState(() => _isBookmarked = !_isBookmarked);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(_isBookmarked ? 'Page $_currentPage bookmarked!' : 'Bookmark removed')),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.zoom_in),
            onPressed: () => setState(() => _fontSize = (_fontSize + 2).clamp(12.0, 24.0)),
          ),
          IconButton(
            icon: const Icon(Icons.zoom_out),
            onPressed: () => setState(() => _fontSize = (_fontSize - 2).clamp(12.0, 24.0)),
          ),
        ],
      ),
      body: Column(
        children: [
          // Linear Reading Progress Bar
          LinearProgressIndicator(value: _currentPage / _totalPages),

          // Main Reading Content Viewer
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.indigo.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      'Page $_currentPage / $_totalPages • ${widget.document.category}',
                      style: const TextStyle(color: Colors.indigo, fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Chapter Page $_currentPage: Technical Reference & Deep Dive',
                    style: TextStyle(fontSize: _fontSize + 4, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'In this section of "${widget.document.title}", we explore foundational concepts, operational constraints, and architectural best practices.\n\n'
                    'PostgreSQL and pgvector enable seamless similarity search across high-dimensional embeddings, bridging structured SQL database tables with generative AI retrieval augmented generation (RAG).\n\n'
                    'When designing clean Flutter mobile applications, state management models like Riverpod ensure deterministic state flow, reactive dependency injection, and clean separation between UI components and domain repositories.',
                    style: TextStyle(fontSize: _fontSize, height: 1.6),
                  ),
                  const SizedBox(height: 24),

                  // AI Grounded Document Assistant Callout
                  Card(
                    color: Theme.of(context).colorScheme.primaryContainer.withValues(alpha: 0.3),
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(Icons.psychology, color: Colors.indigo),
                              SizedBox(width: 8),
                              Text('SmartLearn AI PDF Assistant', style: TextStyle(fontWeight: FontWeight.bold)),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Ask AI Tutor to summarize Page $_currentPage, explain difficult terms, or generate practice flashcards from this chapter.',
                            style: const TextStyle(fontSize: 13),
                          ),
                          const SizedBox(height: 10),
                          ElevatedButton.icon(
                            icon: const Icon(Icons.auto_awesome, size: 18),
                            label: const Text('Summarize Page with AI'),
                            onPressed: _summarizePageWithRAG,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Bottom Navigation Controls
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 4, offset: const Offset(0, -2))],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                ElevatedButton.icon(
                  icon: const Icon(Icons.arrow_back),
                  label: const Text('Previous'),
                  onPressed: _currentPage > 1 ? _prevPage : null,
                ),
                Text('$_currentPage / $_totalPages', style: const TextStyle(fontWeight: FontWeight.bold)),
                ElevatedButton.icon(
                  icon: const Icon(Icons.arrow_forward),
                  label: const Text('Next Page'),
                  onPressed: _currentPage < _totalPages ? _nextPage : null,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

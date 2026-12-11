import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:smartlearn_ai/core/localization/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/core/constants/app_colors.dart';
import 'package:smartlearn_ai/features/ai_tutor/ai_tutor_screen.dart';
import 'package:smartlearn_ai/features/library/data/library_repository.dart';
import 'package:smartlearn_ai/features/library/data/pdf_renderer_service.dart';
import 'package:smartlearn_ai/features/library/presentation/library_provider.dart';
import 'package:url_launcher/url_launcher.dart';

class PdfReaderScreen extends ConsumerStatefulWidget {
  final LibraryResourceModel? resource;
  final DocumentModel? document;

  const PdfReaderScreen({super.key, this.resource, this.document})
      : assert(resource != null || document != null, 'Provide either a LibraryResourceModel or DocumentModel');

  @override
  ConsumerState<PdfReaderScreen> createState() => _PdfReaderScreenState();
}

class _PdfReaderScreenState extends ConsumerState<PdfReaderScreen> {
  final Map<int, Uint8List> _pageCache = {};
  final Map<int, String> _textCache = {};
  final Map<int, bool> _pageScannedNoOcr = {};
  final TextEditingController _aiQuestionCtrl = TextEditingController();
  final TextEditingController _searchInDocCtrl = TextEditingController();
  final TransformationController _pdfTransformCtrl = TransformationController();

  late int _currentPage;
  late int _totalPages;
  late bool _isBookmarked;
  double _textFontSize = 15.5;
  double _pdfScale = 1.0;

  String? _localPdfPath;
  bool _isLoadingPdf = true;
  bool _isRenderingPage = false;
  bool _textMode = false;
  bool _isOfflineSaved = false;
  bool _isSavingOffline = false;
  String? _loadError;
  double _downloadProgress = 0.0;

  LibraryResourceModel get _effectiveResource {
    if (widget.resource != null) return widget.resource!;
    final d = widget.document!;
    return LibraryResourceModel(
      id: d.id,
      title: d.title,
      author: d.author,
      categoryId: 0,
      categoryName: d.category,
      description: d.description,
      pagesCount: d.pagesCount,
      currentPage: d.currentPage,
      progressPercentage: d.progressPercentage,
      isCompleted: d.isCompleted,
      hasFile: d.filePath.startsWith('/api/') || d.filePath.contains('/library/resources/'),
      fileUrl: d.filePath.startsWith('/api/') ? d.filePath : null,
      externalUrl: d.filePath.startsWith('http') ? d.filePath : null,
    );
  }

  @override
  void initState() {
    super.initState();
    final res = _effectiveResource;
    _currentPage = res.currentPage.clamp(1, res.pagesCount > 0 ? res.pagesCount : 1);
    _totalPages = res.pagesCount > 0 ? res.pagesCount : 1;
    _isBookmarked = res.isBookmarked;

    Future.microtask(() {
      if (widget.resource != null && mounted) {
        ref.read(libraryExplorerProvider.notifier).recordOpenedResource(widget.resource!);
      }
      _checkOfflineStatus();
      _prepareDocument();
    });
  }

  @override
  void dispose() {
    _aiQuestionCtrl.dispose();
    _searchInDocCtrl.dispose();
    _pdfTransformCtrl.dispose();
    super.dispose();
  }

  Future<void> _checkOfflineStatus() async {
    try {
      final path = await ref.read(libraryRepositoryProvider).getLocalOfflineFilePath(_effectiveResource.id);
      if (mounted) {
        setState(() => _isOfflineSaved = path != null);
      }
    } catch (_) {}
  }

  void _adjustPdfZoom(double delta) {
    final next = (_pdfScale + delta).clamp(1.0, 4.0);
    setState(() {
      _pdfScale = next;
      _pdfTransformCtrl.value = Matrix4.diagonal3Values(next, next, 1.0);
    });
  }

  void _resetPdfZoom() {
    setState(() {
      _pdfScale = 1.0;
      _pdfTransformCtrl.value = Matrix4.identity();
    });
  }

  Future<void> _prepareDocument() async {
    final res = _effectiveResource;
    setState(() {
      _isLoadingPdf = true;
      _loadError = null;
      _downloadProgress = 0.0;
    });

    try {
      final repo = ref.read(libraryRepositoryProvider);
      if (res.isPdf) {
        String? localPath = await repo.getLocalOfflineFilePath(res.id);
        final hasDownloadSource = res.hasFile || (res.externalUrl ?? '').startsWith('http');

        if (localPath == null && hasDownloadSource) {
          localPath = await repo.downloadResourcePdfToLocal(
            resource: res,
            saveOffline: false,
            onProgress: (received, total) {
              if (!mounted || total <= 0) return;
              setState(() => _downloadProgress = received / total);
            },
          );
        }

        if (localPath != null && PdfRendererService.isNativeSupported) {
          final nativeCount = await PdfRendererService.getPageCount(localPath);
          if (nativeCount != null && nativeCount > 0) {
            _totalPages = nativeCount;
            if (_currentPage > _totalPages) _currentPage = _totalPages;
            _textMode = false;
          } else {
            _textMode = true;
          }
        } else {
          _textMode = true;
        }
        _localPdfPath = localPath;
      } else {
        // Word documents (.docx), lecture slides (.pptx), notes & external links open in section/slide reader
        _textMode = true;
      }

      if (!mounted) return;
      setState(() {
        _isLoadingPdf = false;
      });
      await _loadCurrentPageContent();
      _saveProgress();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoadingPdf = false;
        _textMode = true;
        _loadError = e.toString().replaceFirst('Exception: ', '');
      });
      await _loadPageTextOnly(_currentPage);
    }
  }

  Future<void> _loadCurrentPageContent() async {
    if (!_textMode && _localPdfPath != null && PdfRendererService.isNativeSupported) {
      if (!_pageCache.containsKey(_currentPage)) {
        setState(() => _isRenderingPage = true);
        final bytes = await PdfRendererService.renderPage(
          filePath: _localPdfPath!,
          pageIndex: _currentPage - 1,
          widthPx: 1120,
        );
        if (mounted) {
          if (bytes != null && bytes.isNotEmpty) {
            _pageCache[_currentPage] = bytes;
          } else {
            _textMode = true;
          }
          setState(() => _isRenderingPage = false);
        }
      }
    }
    await _loadPageTextOnly(_currentPage);
  }

  Future<void> _loadPageTextOnly(int page) async {
    if (_textCache.containsKey(page)) return;
    final res = _effectiveResource;
    final repo = ref.read(libraryRepositoryProvider);
    try {
      final pageData = await repo.getResourcePageText(res.id, page);
      final trimmed = pageData.textContent.trim();
      if (trimmed.isNotEmpty) {
        await repo.cacheExtractedPageText(res.id, page, pageData.textContent);
      }
      if (mounted) {
        setState(() {
          _textCache[page] = pageData.textContent;
          _pageScannedNoOcr[page] = pageData.isScannedWithoutOcr || !pageData.hasExtractedText;
          if (pageData.totalPages > _totalPages) {
            _totalPages = pageData.totalPages;
          }
        });
      }
    } catch (_) {
      final cached = await repo.getCachedOfflinePageText(res.id, page);
      if (cached != null && cached.trim().isNotEmpty && mounted) {
        setState(() {
          _textCache[page] = cached;
          _pageScannedNoOcr[page] = false;
        });
      }
    }
  }

  Future<void> _toggleOfflineSave() async {
    final res = _effectiveResource;
    final canDownloadPdf = res.hasFile || (res.isPdf && (res.externalUrl ?? '').startsWith('http'));
    if (!canDownloadPdf || !res.isDownloadPermitted || _isSavingOffline) return;
    final repo = ref.read(libraryRepositoryProvider);
    setState(() => _isSavingOffline = true);
    try {
      if (_isOfflineSaved) {
        await repo.removeLocalOfflineFile(res.id);
        await ref.read(libraryExplorerProvider.notifier).refreshOfflineDownloads();
        if (!mounted) return;
        setState(() => _isOfflineSaved = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.tr('offline_copy_removed'))),
        );
      } else {
        await repo.downloadResourcePdfToLocal(resource: res, saveOffline: true);
        for (final entry in _textCache.entries) {
          if (entry.value.trim().isNotEmpty) {
            await repo.cacheExtractedPageText(res.id, entry.key, entry.value);
          }
        }
        await ref.read(libraryExplorerProvider.notifier).refreshOfflineDownloads();
        if (!mounted) return;
        setState(() => _isOfflineSaved = true);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.success,
            content: Text(context.tr('downloaded_offline_snack', {'title': res.title})),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.error,
            content: Text(e.toString().replaceFirst('Exception: ', '')),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSavingOffline = false);
    }
  }

  Future<void> _openPageJumpDialog() async {
    if (_totalPages <= 1) return;
    final target = await showDialog<int>(
      context: context,
      builder: (_) => _PageJumpDialog(
        currentPage: _currentPage,
        totalPages: _totalPages,
      ),
    );
    if (target != null && mounted) {
      _goToPage(target);
    }
  }

  void _goToPage(int nextPage) {
    final target = nextPage.clamp(1, _totalPages);
    if (target == _currentPage) return;
    setState(() => _currentPage = target);
    _loadCurrentPageContent();
    _saveProgress();
  }

  void _saveProgress() {
    ref.read(libraryRepositoryProvider).updateReadingProgress(
          resourceId: _effectiveResource.id,
          currentPage: _currentPage,
          totalPages: _totalPages,
          isCompleted: _currentPage >= _totalPages,
        );
  }

  Future<void> _toggleBookmark() async {
    final nextVal = !_isBookmarked;
    setState(() => _isBookmarked = nextVal);
    try {
      final repo = ref.read(libraryRepositoryProvider);
      if (nextVal) {
        await repo.upsertBookmark(
          resourceId: _effectiveResource.id,
          pageNumber: _currentPage,
          isFavorite: true,
        );
      } else {
        await repo.removeBookmark(resourceId: _effectiveResource.id);
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              nextVal
                  ? context.tr('bookmarked_page_n', {'page': '$_currentPage'})
                  : context.tr('bookmark_removed'),
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isBookmarked = !nextVal);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    }
  }

  String _buildAiTutorSeedPrompt(String? userQuestion) {
    final res = _effectiveResource;
    final pageText = _textCache[_currentPage]?.trim() ?? '';
    final isScannedNoOcr = _pageScannedNoOcr[_currentPage] == true || pageText.isEmpty;
    final buffer = StringBuffer()
      ..writeln('Study Resource: ${res.title}')
      ..writeln('Author / Publisher: ${res.author}')
      ..writeln('Page: $_currentPage of $_totalPages');
    if ((res.edition ?? '').isNotEmpty) {
      buffer.writeln('Edition: ${res.edition}');
    }
    if ((res.source ?? '').isNotEmpty) {
      buffer.writeln('Source: ${res.source}');
    }
    if (!isScannedNoOcr) {
      final excerpt = pageText.length > 1800 ? pageText.substring(0, 1800) : pageText;
      buffer
        ..writeln('')
        ..writeln('Extracted text from Page $_currentPage:')
        ..writeln(excerpt);
    } else {
      buffer
        ..writeln('')
        ..writeln(
          'Note: No selectable/OCR text was extracted for Page $_currentPage of this PDF. '
          'Do not fabricate verbatim quotes from unextracted scanned page images.',
        );
      if ((res.description ?? '').trim().isNotEmpty) {
        buffer.writeln('Verified resource description: ${res.description}');
      }
    }
    if (userQuestion != null && userQuestion.trim().isNotEmpty) {
      buffer
        ..writeln('')
        ..writeln('Student question: ${userQuestion.trim()}');
    } else {
      buffer
        ..writeln('')
        ..writeln('Please help me understand key concepts from Page $_currentPage of ${res.title}.');
    }
    return buffer.toString();
  }

  void _openSearchSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        ResourceTextSearchResultModel? searchResult;
        bool searching = false;
        String? searchError;

        return StatefulBuilder(
          builder: (ctx, setModalState) {
            Future<void> runSearch(String raw) async {
              final q = raw.trim();
              if (q.isEmpty) return;
              setModalState(() {
                searching = true;
                searchError = null;
              });
              final res = _effectiveResource;
              final repo = ref.read(libraryRepositoryProvider);
              try {
                final remote = await repo.searchInsideResource(res.id, q);
                setModalState(() {
                  searchResult = remote;
                  searching = false;
                });
              } catch (e) {
                // Offline fallback across cached pages in memory / SharedPreferences
                final lower = q.toLowerCase();
                final hits = <ResourceTextSearchHitModel>[];
                for (int p = 1; p <= _totalPages; p++) {
                  final txt = _textCache[p] ?? await repo.getCachedOfflinePageText(res.id, p);
                  if (txt == null || txt.isEmpty) continue;
                  final idx = txt.toLowerCase().indexOf(lower);
                  if (idx >= 0) {
                    final start = (idx - 40).clamp(0, txt.length);
                    final end = (idx + lower.length + 80).clamp(0, txt.length);
                    hits.add(
                      ResourceTextSearchHitModel(
                        pageNumber: p,
                        snippet: txt.substring(start, end).replaceAll('\n', ' ').trim(),
                      ),
                    );
                  }
                }
                setModalState(() {
                  searchResult = ResourceTextSearchResultModel(
                    resourceId: res.id,
                    query: q,
                    hasExtractedText: _textCache.values.any((t) => t.trim().isNotEmpty),
                    isScannedWithoutOcr: _pageScannedNoOcr[_currentPage] == true,
                    hits: hits,
                  );
                  searchError = hits.isEmpty ? e.toString().replaceFirst('Exception: ', '') : null;
                  searching = false;
                });
              }
            }

            return Material(
              color: Theme.of(context).brightness == Brightness.dark
                  ? const Color(0xFF0A142E)
                  : Colors.white,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  16,
                  20,
                  MediaQuery.of(ctx).viewInsets.bottom + MediaQuery.of(ctx).padding.bottom + 20,
                ),
                child: SingleChildScrollView(
                  child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.search_rounded, color: AppColors.primary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            ctx.tr('search_inside_pdf'),
                            style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            key: const Key('pdf_search_input'),
                            controller: _searchInDocCtrl,
                            decoration: InputDecoration(
                              hintText: ctx.tr('search_inside_pdf'),
                              isDense: true,
                              border: const OutlineInputBorder(),
                            ),
                            onSubmitted: searching ? null : runSearch,
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                          onPressed: searching ? null : () => runSearch(_searchInDocCtrl.text),
                          style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, foregroundColor: Colors.white),
                          child: const Icon(Icons.search, size: 20),
                        ),
                      ],
                    ),
                    if (searching) ...[
                      const SizedBox(height: 14),
                      const Center(child: CircularProgressIndicator()),
                    ],
                    if (searchError != null && searchResult == null) ...[
                      const SizedBox(height: 12),
                      Text(searchError!, style: const TextStyle(color: AppColors.error, fontSize: 13)),
                    ],
                    if (searchResult != null) ...[
                      const SizedBox(height: 12),
                      if (searchResult!.isScannedWithoutOcr)
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          margin: const EdgeInsets.only(bottom: 10),
                          decoration: BoxDecoration(
                            color: Colors.amber.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.amber.withValues(alpha: 0.45)),
                          ),
                          child: Text(
                            ctx.tr('scanned_pdf_no_ocr_notice'),
                            style: const TextStyle(fontSize: 12.5),
                          ),
                        ),
                      if (searchResult!.hits.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Text(
                            ctx.tr('no_text_matches', {'query': searchResult!.query}),
                            style: TextStyle(fontSize: 13, color: Colors.grey.shade500),
                          ),
                        )
                      else
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxHeight: 280),
                          child: ListView.separated(
                            shrinkWrap: true,
                            itemCount: searchResult!.hits.length,
                            separatorBuilder: (_, __) => const Divider(height: 1),
                            itemBuilder: (_, idx) {
                              final hit = searchResult!.hits[idx];
                              return ListTile(
                                dense: true,
                                leading: CircleAvatar(
                                  radius: 14,
                                  backgroundColor: AppColors.primary.withValues(alpha: 0.14),
                                  child: Text(
                                    '${hit.pageNumber}',
                                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.primary),
                                  ),
                                ),
                                title: Text('Page ${hit.pageNumber}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                                subtitle: Text(hit.snippet, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)),
                                onTap: () {
                                  Navigator.pop(ctx);
                                  _goToPage(hit.pageNumber);
                                },
                              );
                            },
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            ),
            );
          },
        );
      },
    );
  }

  void _openAskAiSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        ResourceAiAnswerModel? aiResult;
        bool busy = false;
        String? error;
        final initialNoOcr = _pageScannedNoOcr[_currentPage] == true;

        return StatefulBuilder(
          builder: (ctx, setModalState) {
            Future<void> sendQuestion(String q) async {
              if (q.trim().isEmpty) return;
              setModalState(() {
                busy = true;
                error = null;
              });
              try {
                final reply = await ref.read(libraryRepositoryProvider).askAiAboutResourceDetailed(
                      resourceId: _effectiveResource.id,
                      question: q.trim(),
                      pageNumber: _currentPage,
                    );
                setModalState(() {
                  aiResult = reply;
                  busy = false;
                });
              } catch (e) {
                setModalState(() {
                  error = e.toString().replaceFirst('Exception: ', '');
                  busy = false;
                });
              }
            }

            final showNoOcrBanner = aiResult != null
                ? (aiResult!.isScannedWithoutOcr && !aiResult!.usedExtractedText)
                : initialNoOcr;

            return Material(
              color: Theme.of(context).brightness == Brightness.dark
                  ? const Color(0xFF0A142E)
                  : Colors.white,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  16,
                  20,
                  MediaQuery.of(ctx).viewInsets.bottom + MediaQuery.of(ctx).padding.bottom + 20,
                ),
                child: SingleChildScrollView(
                  child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.auto_awesome, color: AppColors.primary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            ctx.tr('ask_ai_tutor_page', {'page': '$_currentPage'}),
                            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _effectiveResource.title,
                      style: TextStyle(fontSize: 12.5, color: Colors.grey.shade500),
                    ),
                    if (showNoOcrBanner) ...[
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.amber.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.amber.withValues(alpha: 0.45)),
                        ),
                        child: Text(
                          ctx.tr('scanned_pdf_no_ocr_notice'),
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        ActionChip(
                          label: Text(ctx.tr('summarize_this_page')),
                          onPressed: busy
                              ? null
                              : () => sendQuestion(
                                    ctx.tr('summarize_page_prompt', {'page': '$_currentPage'}),
                                  ),
                        ),
                        ActionChip(
                          label: Text(ctx.tr('key_definitions')),
                          onPressed: busy
                              ? null
                              : () => sendQuestion(
                                    ctx.tr('key_defs_prompt', {'page': '$_currentPage'}),
                                  ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _aiQuestionCtrl,
                            decoration: InputDecoration(
                              hintText: ctx.tr('ask_any_question_resource'),
                              isDense: true,
                              border: const OutlineInputBorder(),
                            ),
                            onSubmitted: busy ? null : sendQuestion,
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                          onPressed: busy ? null : () => sendQuestion(_aiQuestionCtrl.text),
                          style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, foregroundColor: Colors.white),
                          child: Text(ctx.tr('ask_btn')),
                        ),
                      ],
                    ),
                    if (busy) ...[
                      const SizedBox(height: 16),
                      const Center(child: CircularProgressIndicator()),
                    ],
                    if (error != null) ...[
                      const SizedBox(height: 12),
                      Text(error!, style: const TextStyle(color: AppColors.error, fontSize: 13)),
                    ],
                    if (aiResult != null) ...[
                      const SizedBox(height: 14),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.primary.withValues(alpha: 0.25)),
                        ),
                        child: SelectableText(
                          aiResult!.answer,
                          style: const TextStyle(fontSize: 14, height: 1.5),
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        key: const Key('open_in_ai_tutor_btn'),
                        icon: const Icon(Icons.smart_toy_outlined, size: 18),
                        label: Text(ctx.tr('open_in_main_ai_tutor')),
                        onPressed: () {
                          final prompt = _buildAiTutorSeedPrompt(_aiQuestionCtrl.text);
                          Navigator.pop(ctx);
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => AiTutorScreen(initialPrompt: prompt),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final res = _effectiveResource;
    final pageBytes = _pageCache[_currentPage];
    final pageText = _textCache[_currentPage];
    final progress = (_currentPage / (_totalPages > 0 ? _totalPages : 1)).clamp(0.0, 1.0);
    final unitName = res.isSlides
        ? context.tr('slide_unit')
        : (res.isWordDoc ? context.tr('section_unit') : context.tr('page_unit'));

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              res.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
            Text(
              context.tr('unit_page_of_total', {
                'unit': unitName,
                'cur': '$_currentPage',
                'tot': '$_totalPages',
              }),
              style: TextStyle(fontSize: 11.5, color: Colors.grey.shade400),
            ),
          ],
        ),
        actions: [
          IconButton(
            key: const Key('pdf_reader_search_btn'),
            icon: const Icon(Icons.search_rounded),
            tooltip: context.tr('search_inside_pdf'),
            onPressed: _openSearchSheet,
          ),
          if ((res.hasFile || (res.isPdf && (res.externalUrl ?? '').startsWith('http'))) && res.isDownloadPermitted)
            IconButton(
              key: const Key('pdf_reader_offline_btn'),
              icon: _isSavingOffline
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Icon(
                      _isOfflineSaved ? Icons.offline_pin : Icons.download_for_offline_outlined,
                      color: _isOfflineSaved ? AppColors.success : null,
                    ),
              tooltip: _isOfflineSaved
                  ? context.tr('offline_saved')
                  : context.tr('download_offline_tooltip'),
              onPressed: _isSavingOffline ? null : _toggleOfflineSave,
            ),
          IconButton(
            icon: Icon(
              _isBookmarked ? Icons.bookmark : Icons.bookmark_border,
              color: _isBookmarked ? Colors.amber : null,
            ),
            tooltip: _isBookmarked ? context.tr('remove_bookmark') : context.tr('bookmark_page'),
            onPressed: _toggleBookmark,
          ),
          if (_localPdfPath != null && PdfRendererService.isNativeSupported)
            IconButton(
              icon: Icon(_textMode ? Icons.picture_as_pdf : Icons.text_fields),
              tooltip: _textMode ? context.tr('pdf_page_view') : context.tr('extracted_text_view'),
              onPressed: () => setState(() => _textMode = !_textMode),
            ),
          if (_textMode) ...[
            IconButton(
              icon: const Icon(Icons.zoom_in),
              tooltip: context.tr('zoom_in'),
              onPressed: () => setState(() => _textFontSize = (_textFontSize + 2).clamp(12.0, 26.0)),
            ),
            IconButton(
              icon: const Icon(Icons.zoom_out),
              tooltip: context.tr('zoom_out'),
              onPressed: () => setState(() => _textFontSize = (_textFontSize - 2).clamp(12.0, 26.0)),
            ),
          ] else if (pageBytes != null) ...[
            IconButton(
              icon: const Icon(Icons.zoom_in),
              tooltip: context.tr('zoom_in'),
              onPressed: () => _adjustPdfZoom(0.5),
            ),
            IconButton(
              icon: const Icon(Icons.zoom_out),
              tooltip: context.tr('zoom_out'),
              onPressed: () => _adjustPdfZoom(-0.5),
            ),
            if (_pdfScale > 1.01)
              IconButton(
                icon: const Icon(Icons.center_focus_strong_outlined),
                tooltip: context.tr('reset_zoom'),
                onPressed: _resetPdfZoom,
              ),
          ],
          IconButton(
            key: const Key('pdf_reader_ask_ai_btn'),
            icon: const Icon(Icons.auto_awesome),
            tooltip: context.tr('ask_ai_tutor'),
            onPressed: _openAskAiSheet,
          ),
        ],
      ),
      body: Column(
        children: [
          LinearProgressIndicator(value: progress, minHeight: 4),
          Expanded(
            child: _isLoadingPdf
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const CircularProgressIndicator(),
                        const SizedBox(height: 12),
                        Text(
                          _downloadProgress > 0
                              ? context.tr('loading_pdf_pct', {'pct': '${(_downloadProgress * 100).round()}'})
                              : context.tr('opening_document'),
                        ),
                      ],
                    ),
                  )
                : (!_textMode && pageBytes != null)
                    ? InteractiveViewer(
                        transformationController: _pdfTransformCtrl,
                        minScale: 1.0,
                        maxScale: 4.0,
                        onInteractionEnd: (_) {
                          _pdfScale = _pdfTransformCtrl.value.getMaxScaleOnAxis();
                        },
                        child: Center(
                          child: _isRenderingPage
                              ? const CircularProgressIndicator()
                              : Image.memory(
                                  pageBytes,
                                  fit: BoxFit.contain,
                                ),
                        ),
                      )
                    : SingleChildScrollView(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (_isRenderingPage)
                              const Padding(
                                padding: EdgeInsets.only(bottom: 12),
                                child: LinearProgressIndicator(),
                              ),
                            if (_loadError != null)
                              Container(
                                key: const Key('pdf_reader_error_banner'),
                                margin: const EdgeInsets.only(bottom: 14),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Colors.amber.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: Colors.amber.withValues(alpha: 0.4)),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(_loadError!, style: const TextStyle(fontSize: 12.5)),
                                    ),
                                    const SizedBox(width: 8),
                                    TextButton.icon(
                                      key: const Key('pdf_reader_retry_btn'),
                                      onPressed: _prepareDocument,
                                      icon: const Icon(Icons.refresh, size: 16),
                                      label: const Text('Retry'),
                                    ),
                                  ],
                                ),
                              ),
                            if (_pageScannedNoOcr[_currentPage] == true)
                              Container(
                                key: const Key('scanned_no_ocr_banner'),
                                margin: const EdgeInsets.only(bottom: 14),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Colors.amber.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: Colors.amber.withValues(alpha: 0.45)),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Icon(Icons.document_scanner_outlined, size: 18, color: Colors.amber),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        context.tr('scanned_pdf_no_ocr_notice'),
                                        style: const TextStyle(fontSize: 12.5),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: AppColors.primary.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                '$unitName $_currentPage / $_totalPages • ${context.trLabel(res.categoryName ?? res.subjectName ?? 'Library')}',
                                style: const TextStyle(
                                  color: AppColors.primary,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            SelectableText(
                              (pageText != null && pageText.trim().isNotEmpty)
                                  ? pageText
                                  : (res.description?.isNotEmpty == true
                                      ? res.description!
                                      : '${res.title}\n${context.tr('by_author', {'author': res.author})}'),
                              style: TextStyle(fontSize: _textFontSize, height: 1.6),
                            ),
                            if (!res.hasFile && (res.externalUrl ?? '').isNotEmpty) ...[
                              const SizedBox(height: 20),
                              ElevatedButton.icon(
                                icon: const Icon(Icons.open_in_new),
                                label: Text(context.tr('open_authorized_source_url')),
                                onPressed: () async {
                                  final uri = Uri.tryParse(res.externalUrl!);
                                  if (uri != null && await canLaunchUrl(uri)) {
                                    await launchUrl(uri, mode: LaunchMode.externalApplication);
                                  }
                                },
                              ),
                            ],
                          ],
                        ),
                      ),
          ),
          Container(
            padding: EdgeInsets.fromLTRB(16, 10, 16, MediaQuery.of(context).padding.bottom + 10),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.08),
                  blurRadius: 6,
                  offset: const Offset(0, -2),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_totalPages > 1)
                  Slider(
                    value: _currentPage.toDouble().clamp(1, _totalPages.toDouble()),
                    min: 1,
                    max: _totalPages.toDouble(),
                    divisions: _totalPages > 1 ? _totalPages - 1 : 1,
                    label: context.tr('page_n_label', {'page': '$_currentPage'}),
                    onChanged: (v) => _goToPage(v.round()),
                  ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    ElevatedButton.icon(
                      icon: const Icon(Icons.arrow_back, size: 18),
                      label: Text(context.tr('previous_word')),
                      onPressed: _currentPage > 1 ? () => _goToPage(_currentPage - 1) : null,
                    ),
                    InkWell(
                      key: const Key('pdf_page_jump_btn'),
                      borderRadius: BorderRadius.circular(8),
                      onTap: _totalPages > 1 ? _openPageJumpDialog : null,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        child: Text('$_currentPage / $_totalPages', style: const TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ),
                    ElevatedButton.icon(
                      icon: const Icon(Icons.arrow_forward, size: 18),
                      label: Text(context.tr('next_word')),
                      onPressed: _currentPage < _totalPages ? () => _goToPage(_currentPage + 1) : null,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PageJumpDialog extends StatefulWidget {
  final int currentPage;
  final int totalPages;

  const _PageJumpDialog({required this.currentPage, required this.totalPages});

  @override
  State<_PageJumpDialog> createState() => _PageJumpDialogState();
}

class _PageJumpDialogState extends State<_PageJumpDialog> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: '${widget.currentPage}');
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Go to Page'),
      content: TextField(
        key: const Key('pdf_page_jump_input'),
        controller: _ctrl,
        keyboardType: TextInputType.number,
        autofocus: true,
        decoration: InputDecoration(
          labelText: 'Page (1 - ${widget.totalPages})',
          border: const OutlineInputBorder(),
        ),
        onSubmitted: (val) => Navigator.pop(context, int.tryParse(val.trim())),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        ElevatedButton(
          key: const Key('pdf_page_jump_confirm_btn'),
          onPressed: () => Navigator.pop(context, int.tryParse(_ctrl.text.trim())),
          child: const Text('Go'),
        ),
      ],
    );
  }
}

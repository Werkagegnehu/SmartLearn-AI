import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:smartlearn_ai/core/localization/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/core/constants/app_colors.dart';
import 'package:smartlearn_ai/features/library/data/library_repository.dart';
import 'package:smartlearn_ai/features/library/presentation/library_provider.dart';
import 'package:smartlearn_ai/features/library/presentation/pdf_reader_screen.dart';
import 'package:url_launcher/url_launcher.dart';

class BookDetailScreen extends ConsumerStatefulWidget {
  final LibraryResourceModel? resource;
  final DocumentModel? book;

  const BookDetailScreen({super.key, this.resource, this.book})
      : assert(resource != null || book != null, 'Provide either resource or book');

  @override
  ConsumerState<BookDetailScreen> createState() => _BookDetailScreenState();
}

class _BookDetailScreenState extends ConsumerState<BookDetailScreen> {
  bool _isDownloaded = false;
  bool _isDownloading = false;
  double _downloadProgress = 0.0;
  CancelToken? _cancelToken;
  late LibraryResourceModel _resource;

  @override
  void initState() {
    super.initState();
    _resource = widget.resource ??
        LibraryResourceModel(
          id: widget.book!.id,
          title: widget.book!.title,
          author: widget.book!.author,
          categoryId: 0,
          categoryName: widget.book!.category,
          description: widget.book!.description,
          pagesCount: widget.book!.pagesCount,
          currentPage: widget.book!.currentPage,
          progressPercentage: widget.book!.progressPercentage,
          isCompleted: widget.book!.isCompleted,
          fileSizeMb: widget.book!.fileSizeMb,
          hasFile: widget.book!.filePath.startsWith('/api/'),
          fileUrl: widget.book!.filePath.startsWith('/api/') ? widget.book!.filePath : null,
          externalUrl: widget.book!.filePath.startsWith('http') ? widget.book!.filePath : null,
        );
    _checkDownloadStatus();
  }

  @override
  void dispose() {
    if (_cancelToken != null && !_cancelToken!.isCancelled) {
      _cancelToken!.cancel();
    }
    super.dispose();
  }

  Future<void> _checkDownloadStatus() async {
    final path = await ref.read(libraryRepositoryProvider).getLocalOfflineFilePath(_resource.id);
    if (mounted) {
      setState(() => _isDownloaded = path != null);
    }
  }

  Future<void> _startDownload() async {
    if (!_resource.isDownloadPermitted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.tr('offline_download_restricted'))),
      );
      return;
    }
    _cancelToken = CancelToken();
    setState(() {
      _isDownloading = true;
      _downloadProgress = 0.05;
    });

    try {
      await ref.read(libraryRepositoryProvider).downloadResourcePdfToLocal(
            resource: _resource,
            saveOffline: true,
            cancelToken: _cancelToken,
            onProgress: (received, total) {
              if (!mounted || total <= 0) return;
              setState(() => _downloadProgress = (received / total).clamp(0.05, 1.0));
            },
          );
      await ref.read(libraryExplorerProvider.notifier).refreshOfflineDownloads();
      if (!mounted) return;
      setState(() {
        _isDownloading = false;
        _isDownloaded = true;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.success,
          content: Text(context.tr('downloaded_offline_snack', {'title': _resource.title})),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isDownloading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.error,
          content: Text(e.toString().replaceFirst('Exception: ', '')),
        ),
      );
    }
  }

  Future<void> _removeOfflineCopy() async {
    await ref.read(libraryRepositoryProvider).removeLocalOfflineFile(_resource.id);
    await ref.read(libraryExplorerProvider.notifier).refreshOfflineDownloads();
    if (mounted) {
      setState(() => _isDownloaded = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.tr('offline_copy_removed'))),
      );
    }
  }

  Future<void> _toggleBookmark() async {
    await ref.read(libraryExplorerProvider.notifier).toggleBookmark(_resource);
    setState(() {
      _resource = _resource.copyWith(
        isBookmarked: !_resource.isBookmarked,
        isFavorite: !_resource.isFavorite,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final thumbUrl = _resource.resolvedThumbnailUrl;

    return Scaffold(
      appBar: AppBar(
        title: Text(_resource.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            icon: Icon(
              _resource.isBookmarked ? Icons.bookmark : Icons.bookmark_border,
              color: _resource.isBookmarked ? Colors.amber : null,
            ),
            onPressed: _toggleBookmark,
          ),
          if (_resource.hasFile || (_resource.externalUrl ?? '').endsWith('.pdf'))
            IconButton(
              icon: Icon(
                _isDownloaded ? Icons.download_done : Icons.download_outlined,
                color: _isDownloaded ? AppColors.success : null,
              ),
              tooltip: _isDownloaded ? context.tr('delete_download') : context.tr('download_offline_tooltip'),
              onPressed: _isDownloaded ? _removeOfflineCopy : (_isDownloading ? null : _startDownload),
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Hero(
              tag: 'lib_cover_${_resource.id}',
              child: Container(
                height: 235,
                width: 165,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.3),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: thumbUrl != null
                      ? CachedNetworkImage(
                          imageUrl: thumbUrl,
                          fit: BoxFit.cover,
                          placeholder: (_, __) => _FallbackCoverCard(resource: _resource),
                          errorWidget: (_, __, ___) => _FallbackCoverCard(resource: _resource),
                        )
                      : _FallbackCoverCard(resource: _resource),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              _resource.title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 21, fontWeight: FontWeight.bold, height: 1.3),
            ),
            const SizedBox(height: 6),
            Text(
              context.tr('by_author', {'author': _resource.author}),
              textAlign: TextAlign.center,
              style: TextStyle(
                color: isDark ? Colors.grey.shade400 : Colors.grey.shade700,
                fontSize: 14.5,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                _BadgeChip(
                  Icons.auto_stories,
                  context.tr('n_pages_chip', {'count': '${_resource.pagesCount}'}),
                  AppColors.primary,
                ),
                if (_resource.fileSizeMb > 0)
                  _BadgeChip(Icons.storage, '${_resource.fileSizeMb.toStringAsFixed(1)} MB', AppColors.secondary),
                _BadgeChip(
                  _isDownloaded ? Icons.offline_pin : Icons.verified_outlined,
                  _isDownloaded ? context.tr('offline_ready') : _resource.verificationStatus,
                  _isDownloaded ? AppColors.success : Colors.teal,
                ),
                if ((_resource.edition ?? '').isNotEmpty)
                  _BadgeChip(Icons.bookmark_added_outlined, _resource.edition!, Colors.amber.shade700),
              ],
            ),
            if (_isDownloading) ...[
              const SizedBox(height: 18),
              LinearProgressIndicator(value: _downloadProgress, minHeight: 6),
              const SizedBox(height: 6),
              Text(
                context.tr('downloading_pct', {'pct': '${(_downloadProgress * 100).round()}'}),
                style: const TextStyle(fontSize: 12),
              ),
            ],
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: SizedBox(
                    height: 50,
                    child: ElevatedButton.icon(
                      onPressed: () async {
                        if (_resource.hasFile || !_resource.isVideo) {
                          await Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => PdfReaderScreen(resource: _resource),
                            ),
                          );
                          if (mounted) {
                            await _checkDownloadStatus();
                          }
                        } else if ((_resource.externalUrl ?? '').isNotEmpty) {
                          final uri = Uri.tryParse(_resource.externalUrl!);
                          if (uri != null) launchUrl(uri, mode: LaunchMode.externalApplication);
                        }
                      },
                      icon: Icon(_resource.isSlides
                          ? Icons.slideshow_rounded
                          : (_resource.isWordDoc ? Icons.article_rounded : Icons.chrome_reader_mode)),
                      label: Text(
                        _resource.currentPage > 1
                            ? context.tr('continue_pos', {
                                'unit': _resource.isSlides ? context.tr('slide_unit') : context.tr('page_unit'),
                                'page': '${_resource.currentPage}',
                              })
                            : (_resource.isSlides
                                ? context.tr('view_slides')
                                : (_resource.isWordDoc ? context.tr('read_document') : context.tr('open_reader'))),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                    ),
                  ),
                ),
                if (_resource.hasFile && _resource.isDownloadPermitted) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: SizedBox(
                      height: 50,
                      child: OutlinedButton.icon(
                        onPressed: _isDownloading ? null : (_isDownloaded ? _removeOfflineCopy : _startDownload),
                        icon: Icon(
                          _isDownloaded ? Icons.offline_pin : Icons.download_for_offline_outlined,
                          color: _isDownloaded ? AppColors.success : AppColors.secondary,
                        ),
                        label: Text(_isDownloaded ? context.tr('offline_word') : context.tr('download_word')),
                        style: OutlinedButton.styleFrom(
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
            if (_resource.currentPage > 1 || _resource.progressPercentage > 0) ...[
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.tr('reading_progress_line', {
                        'pct': _resource.progressPercentage.toStringAsFixed(0),
                        'cur': '${_resource.currentPage}',
                        'tot': '${_resource.pagesCount}',
                      }),
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                    const SizedBox(height: 8),
                    LinearProgressIndicator(
                      value: (_resource.progressPercentage / 100.0).clamp(0.0, 1.0),
                      minHeight: 6,
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 20),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                context.tr('resource_details_title'),
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF0A142E) : Colors.grey.shade100,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    (_resource.description ?? '').isNotEmpty
                        ? _resource.description!
                        : context.tr('default_resource_desc'),
                    style: const TextStyle(height: 1.5, fontSize: 14),
                  ),
                  const Divider(height: 22),
                  _MetaRow(
                    context.tr('category_word'),
                    context.trLabel(_resource.categoryName ?? 'Resource'),
                  ),
                  _MetaRow(context.tr('resource_type_label'), _resource.resourceType),
                  if ((_resource.discipline ?? '').isNotEmpty)
                    _MetaRow(context.tr('discipline_label'), _resource.discipline!),
                  if (_resource.subjectName != null)
                    _MetaRow(context.tr('subject_label'), context.trLabel(_resource.subjectName!)),
                  if (_resource.gradeName != null)
                    _MetaRow(context.tr('grade_filter'), context.trLabel(_resource.gradeName!)),
                  if (_resource.courseTitle != null)
                    _MetaRow(context.tr('course_word'), '${_resource.courseCode ?? ''} ${_resource.courseTitle}'.trim()),
                  if ((_resource.sourceName ?? '').isNotEmpty)
                    _MetaRow(context.tr('source_collection_label'), _resource.sourceName!),
                  if ((_resource.source ?? '').isNotEmpty)
                    _MetaRow(context.tr('source_label'), _resource.source!),
                  if ((_resource.license ?? '').isNotEmpty)
                    _MetaRow(context.tr('license_label'), _resource.license!),
                  _MetaRow(context.tr('language_label'), _resource.language.toUpperCase()),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BadgeChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  const _BadgeChip(this.icon, this.label, this.color);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 5),
          Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: color)),
        ],
      ),
    );
  }
}

class _MetaRow extends StatelessWidget {
  final String label;
  final String value;
  const _MetaRow(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(color: Colors.grey.shade500, fontSize: 13)),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

class _FallbackCoverCard extends StatelessWidget {
  final LibraryResourceModel resource;
  const _FallbackCoverCard({required this.resource});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1E3A8A), Color(0xFF0A142E)],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Icon(Icons.menu_book_rounded, color: Color(0xFF00E5FF), size: 30),
          Text(
            resource.title,
            maxLines: 5,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
          ),
          Text(
            resource.categoryName ?? 'PDF',
            style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 11),
          ),
        ],
      ),
    );
  }
}

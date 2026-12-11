import 'package:flutter/material.dart';
import 'package:smartlearn_ai/core/constants/app_colors.dart';
import 'package:smartlearn_ai/core/localization/app_localizations.dart';
import 'package:smartlearn_ai/features/library/data/library_repository.dart';
import 'package:smartlearn_ai/features/library/presentation/widgets/library_cover_widget.dart';

class LibraryResourceCard extends StatelessWidget {
  final LibraryResourceModel resource;
  final VoidCallback onTap;
  final VoidCallback onToggleBookmark;
  final VoidCallback? onAskAi;

  const LibraryResourceCard({
    super.key,
    required this.resource,
    required this.onTap,
    required this.onToggleBookmark,
    this.onAskAi,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF0A142E) : Colors.white;
    final borderColor = isDark ? const Color(0xFF1E2E5D) : const Color(0xFFE2E8F0);
    final muted = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    return Material(
      color: cardBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: borderColor, width: 1.1),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Hero(
                tag: 'lib_cover_${resource.id}',
                child: LibraryCoverWidget(
                  resource: resource,
                  width: 74,
                  height: 102,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            resource.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14.5,
                              height: 1.25,
                            ),
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                          icon: Icon(
                            resource.isBookmarked ? Icons.bookmark : Icons.bookmark_border_rounded,
                            color: resource.isBookmarked ? Colors.amber : muted,
                            size: 20,
                          ),
                          onPressed: onToggleBookmark,
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      resource.author,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: muted, fontSize: 12),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        _MiniTag(
                          label: resource.categoryName != null
                              ? context.trLabel(resource.categoryName!)
                              : resource.resourceKind.toUpperCase(),
                          color: resource.isVideo ? const Color(0xFFEC4899) : AppColors.primary,
                        ),
                        if (resource.gradeName != null)
                          _MiniTag(label: context.trLabel(resource.gradeName!), color: const Color(0xFF0891B2)),
                        if (resource.courseCode != null)
                          _MiniTag(label: resource.courseCode!, color: const Color(0xFF7C3AED)),
                        if (resource.hasFile && resource.fileSizeMb > 0)
                          _MiniTag(
                            label: context.tr('pages_size_meta', {
                              'pages': '${resource.pagesCount}',
                              'size': resource.fileSizeMb.toStringAsFixed(1),
                            }),
                            color: const Color(0xFF059669),
                          ),
                        if (resource.isSample)
                          _MiniTag(label: context.tr('sample_badge'), color: Colors.amber),
                      ],
                    ),
                    if (resource.currentPage > 1 || resource.progressPercentage > 0) ...[
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: (resource.progressPercentage / 100.0).clamp(0.0, 1.0),
                          minHeight: 4,
                          backgroundColor: isDark ? Colors.white10 : Colors.grey.shade200,
                          valueColor: const AlwaysStoppedAnimation(Color(0xFF00E5FF)),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        context.tr('page_of_progress', {
                          'current': '${resource.currentPage}',
                          'total': '${resource.pagesCount}',
                          'percent': resource.progressPercentage.toStringAsFixed(0),
                        }),
                        style: TextStyle(color: muted, fontSize: 10.5),
                      ),
                    ],
                    if (onAskAi != null && !resource.isVideo) ...[
                      const SizedBox(height: 6),
                      Align(
                        alignment: Alignment.centerRight,
                        child: InkWell(
                          onTap: onAskAi,
                          borderRadius: BorderRadius.circular(8),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.auto_awesome, size: 13, color: Color(0xFF00E5FF)),
                                const SizedBox(width: 4),
                                Text(
                                  context.tr('ask_ai_tutor'),
                                  style: const TextStyle(
                                    color: Color(0xFF00E5FF),
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniTag extends StatelessWidget {
  final String label;
  final Color color;
  const _MiniTag({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: color,
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class LibraryResourceGridTile extends StatelessWidget {
  final LibraryResourceModel resource;
  final VoidCallback onTap;
  final VoidCallback onToggleBookmark;
  final VoidCallback? onAskAi;

  const LibraryResourceGridTile({
    super.key,
    required this.resource,
    required this.onTap,
    required this.onToggleBookmark,
    this.onAskAi,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF0A142E) : Colors.white;
    final borderColor = isDark ? const Color(0xFF1E2E5D) : const Color(0xFFE2E8F0);
    final muted = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    return Material(
      color: cardBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: borderColor, width: 1.1),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: LibraryCoverWidget(
                        resource: resource,
                        width: double.infinity,
                        height: double.infinity,
                        borderRadius: BorderRadius.circular(13),
                      ),
                    ),
                    Positioned(
                      top: 6,
                      right: 6,
                      child: Material(
                        color: Colors.black.withValues(alpha: 0.55),
                        shape: const CircleBorder(),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: onToggleBookmark,
                          child: Padding(
                            padding: const EdgeInsets.all(5),
                            child: Icon(
                              resource.isBookmarked ? Icons.bookmark : Icons.bookmark_border_rounded,
                              color: resource.isBookmarked ? Colors.amber : Colors.white,
                              size: 16,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Text(
                resource.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.8, height: 1.2),
              ),
              const SizedBox(height: 2),
              Text(
                resource.discipline ?? resource.subjectName ?? resource.author,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11, color: muted),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: _MiniTag(
                      label: resource.resourceType,
                      color: resource.isVideo ? const Color(0xFFEC4899) : AppColors.primary,
                    ),
                  ),
                  if (onAskAi != null && !resource.isVideo) ...[
                    const SizedBox(width: 4),
                    InkWell(
                      onTap: onAskAi,
                      borderRadius: BorderRadius.circular(8),
                      child: const Padding(
                        padding: EdgeInsets.all(3),
                        child: Icon(Icons.auto_awesome, size: 15, color: Color(0xFF00E5FF)),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

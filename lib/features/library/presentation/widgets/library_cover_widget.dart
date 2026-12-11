import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:smartlearn_ai/core/localization/app_localizations.dart';
import 'package:smartlearn_ai/core/utils/youtube_utils.dart';
import 'package:smartlearn_ai/features/library/data/library_repository.dart';

/// Displays a real cover thumbnail (backend generated PDF cover / YouTube thumbnail)
/// and guarantees a rich typographic cover fallback rather than a blank black box.
class LibraryCoverWidget extends StatelessWidget {
  final LibraryResourceModel resource;
  final double width;
  final double height;
  final BorderRadius borderRadius;

  const LibraryCoverWidget({
    super.key,
    required this.resource,
    this.width = 76,
    this.height = 104,
    this.borderRadius = const BorderRadius.all(Radius.circular(14)),
  });

  String? _resolveCoverImageUrl() {
    final thumb = resource.resolvedThumbnailUrl;
    if (thumb != null && thumb.isNotEmpty) return thumb;

    if (resource.isVideo && (resource.externalUrl ?? '').isNotEmpty) {
      final ytId = YouTubeUtils.extractVideoId(resource.externalUrl!);
      if (ytId != null && ytId.isNotEmpty) {
        return YouTubeUtils.getThumbnailUrl(ytId);
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final url = _resolveCoverImageUrl();
    return ClipRRect(
      borderRadius: borderRadius,
      child: SizedBox(
        width: width,
        height: height,
        child: url != null
            ? CachedNetworkImage(
                imageUrl: url,
                fit: BoxFit.cover,
                placeholder: (_, __) => _TypographicFallbackCover(resource: resource),
                errorWidget: (_, __, ___) => _TypographicFallbackCover(resource: resource),
              )
            : _TypographicFallbackCover(resource: resource),
      ),
    );
  }
}

class _TypographicFallbackCover extends StatelessWidget {
  final LibraryResourceModel resource;
  const _TypographicFallbackCover({required this.resource});

  @override
  Widget build(BuildContext context) {
    final colors = resource.isVideo
        ? const [Color(0xFF991B1B), Color(0xFF1E1B4B)]
        : (resource.isSlides
            ? const [Color(0xFFC2410C), Color(0xFF1E1B4B)]
            : (resource.isWordDoc
                ? const [Color(0xFF1D4ED8), Color(0xFF0F172A)]
                : (resource.isTextbookCategory
                    ? const [Color(0xFF1E40AF), Color(0xFF0B1633)]
                    : const [Color(0xFF0F766E), Color(0xFF0F172A)])));

    final formatIcon = resource.isVideo
        ? Icons.play_circle_fill_rounded
        : (resource.isSlides
            ? Icons.slideshow_rounded
            : (resource.isWordDoc
                ? Icons.article_rounded
                : (resource.isTextbookCategory
                    ? Icons.menu_book_rounded
                    : (resource.resourceKind == 'url' || resource.resourceKind == 'website'
                        ? Icons.public_rounded
                        : Icons.picture_as_pdf_rounded))));

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < 60 || constraints.maxHeight < 80) {
            return Center(
              child: Icon(
                formatIcon,
                color: const Color(0xFF38BDF8),
                size: 22,
              ),
            );
          }

          return Padding(
            padding: const EdgeInsets.all(8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Icon(
                      formatIcon,
                      color: const Color(0xFF38BDF8),
                      size: 18,
                    ),
                    if (resource.pagesCount > 1)
                      Flexible(
                        child: Text(
                          resource.isSlides ? '${resource.pagesCount}s' : '${resource.pagesCount}p',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white70, fontSize: 9.5, fontWeight: FontWeight.bold),
                        ),
                      ),
                  ],
                ),
                Flexible(
                  child: Text(
                    resource.title,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      height: 1.2,
                    ),
                  ),
                ),
                Text(
                  resource.categoryName != null
                      ? context.trLabel(resource.categoryName!)
                      : resource.resourceKind.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Color(0xFF7DD3FC), fontSize: 9),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

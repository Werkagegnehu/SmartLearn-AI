import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:smartlearn_ai/core/network/api_client.dart';

/// Displays a user's uploaded profile photo or external avatar URL reactively.
///
/// Re-resolves relative backend avatar URLs whenever [ApiClient.activeHostNotifier]
/// updates during startup route detection, and gracefully falls back to initials
/// or an optional widget/asset if no image is configured or loading fails.
class SmartUserAvatar extends StatelessWidget {
  final String? avatarUrl;
  final String fullName;
  final double? size;
  final Color backgroundColor;
  final Color textColor;
  final double? fontSize;
  final BoxBorder? border;
  final List<BoxShadow>? boxShadow;
  final Widget? fallbackWidget;
  final String? fallbackAsset;
  final BorderRadius? borderRadius;

  const SmartUserAvatar({
    super.key,
    required this.avatarUrl,
    required this.fullName,
    this.size = 40,
    this.backgroundColor = const Color(0xFF0E214D),
    this.textColor = const Color(0xFF00E5FF),
    this.fontSize,
    this.border,
    this.boxShadow,
    this.fallbackWidget,
    this.fallbackAsset,
    this.borderRadius,
  });

  static String initialsFor(String fullName) {
    final parts = fullName.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.length >= 2) {
      return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
    }
    if (parts.isNotEmpty) {
      return parts.first[0].toUpperCase();
    }
    return '?';
  }

  @override
  Widget build(BuildContext context) {
    final isCircular = borderRadius == null;
    final content = isCircular
        ? ClipOval(child: _buildReactiveImage())
        : ClipRRect(borderRadius: borderRadius!, child: _buildReactiveImage());

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: isCircular ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: borderRadius,
        border: border,
        boxShadow: boxShadow,
      ),
      child: size == null ? SizedBox.expand(child: content) : content,
    );
  }

  Widget _buildReactiveImage() {
    if (avatarUrl == null || avatarUrl!.trim().isEmpty) {
      return _buildFallback();
    }

    return ValueListenableBuilder<String>(
      valueListenable: ApiClient.activeHostNotifier,
      builder: (context, _, __) {
        final resolved = ApiClient.resolveMediaUrl(avatarUrl);
        if (resolved == null || resolved.isEmpty) {
          return _buildFallback();
        }
        if (resolved.startsWith('http://') || resolved.startsWith('https://')) {
          return Image.network(
            resolved,
            key: ValueKey<String>(resolved),
            width: size,
            height: size,
            fit: BoxFit.cover,
            gaplessPlayback: true,
            errorBuilder: (_, __, ___) => _buildFallback(),
          );
        }
        if (!kIsWeb) {
          final file = File(resolved.replaceFirst('file://', ''));
          if (file.existsSync()) {
            return Image.file(
              file,
              width: size,
              height: size,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => _buildFallback(),
            );
          }
        }
        return _buildFallback();
      },
    );
  }

  Widget _buildFallback() {
    if (fallbackWidget != null) {
      return ColoredBox(
        color: backgroundColor,
        child: Center(child: fallbackWidget),
      );
    }
    if (fallbackAsset != null && fallbackAsset!.isNotEmpty) {
      return Image.asset(
        fallbackAsset!,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _buildInitialsBox(),
      );
    }
    return _buildInitialsBox();
  }

  Widget _buildInitialsBox() {
    final effectiveSize = size ?? 80.0;
    return Container(
      color: backgroundColor,
      alignment: Alignment.center,
      child: Text(
        initialsFor(fullName),
        style: TextStyle(
          color: textColor,
          fontSize: fontSize ?? (effectiveSize * 0.36).clamp(12.0, 36.0),
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:smartlearn_ai/core/constants/app_colors.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// Dedicated in-app viewer for curriculum webpages (`textbook_webpage` / `external_website`)
/// so external HTML portals are never mislabeled or opened as PDF files.
class WebResourceScreen extends StatefulWidget {
  final String title;
  final String url;
  final String? sourceName;
  final String categoryLabel;
  final bool isVerified;

  const WebResourceScreen({
    super.key,
    required this.title,
    required this.url,
    this.sourceName,
    this.categoryLabel = 'Textbook Webpage',
    this.isVerified = false,
  });

  @override
  State<WebResourceScreen> createState() => _WebResourceScreenState();
}

class _WebResourceScreenState extends State<WebResourceScreen> {
  WebViewController? _controller;
  double _progress = 0;
  bool _hasError = false;
  String? _errorMsg;
  bool get _useWebView => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  @override
  void initState() {
    super.initState();
    if (_useWebView) {
      try {
        final uri = Uri.tryParse(widget.url);
        if (uri != null && (uri.scheme == 'http' || uri.scheme == 'https')) {
          final ctrl = WebViewController()
            ..setJavaScriptMode(JavaScriptMode.unrestricted)
            ..setNavigationDelegate(
              NavigationDelegate(
                onProgress: (p) {
                  if (mounted) setState(() => _progress = p / 100.0);
                },
                onPageStarted: (_) {
                  if (mounted) {
                    setState(() {
                      _hasError = false;
                      _errorMsg = null;
                    });
                  }
                },
                onWebResourceError: (err) {
                  if (mounted && err.isForMainFrame == true) {
                    setState(() {
                      _hasError = true;
                      _errorMsg = err.description;
                    });
                  }
                },
              ),
            )
            ..loadRequest(uri);
          _controller = ctrl;
        }
      } catch (e) {
        _hasError = true;
        _errorMsg = e.toString();
      }
    }
  }

  Future<void> _openExternal() async {
    final uri = Uri.tryParse(widget.url);
    if (uri == null) return;
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not launch external browser for this URL.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final host = Uri.tryParse(widget.url)?.host ?? widget.url;
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
            Text(
              '${widget.categoryLabel} • $host',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11.5, color: Theme.of(context).textTheme.bodySmall?.color),
            ),
          ],
        ),
        actions: [
          if (_controller != null)
            IconButton(
              key: const Key('web_resource_reload_btn'),
              icon: const Icon(Icons.refresh_rounded),
              tooltip: 'Reload page',
              onPressed: () {
                setState(() {
                  _hasError = false;
                  _errorMsg = null;
                });
                _controller?.reload();
              },
            ),
          IconButton(
            key: const Key('web_resource_open_external_btn'),
            icon: const Icon(Icons.open_in_new_rounded),
            tooltip: 'Open in browser',
            onPressed: _openExternal,
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (_useWebView && _progress < 1.0 && !_hasError)
              LinearProgressIndicator(value: _progress > 0 ? _progress : null, minHeight: 3),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              color: (widget.isVerified ? AppColors.success : Colors.amber).withValues(alpha: 0.12),
              child: Row(
                children: [
                  Icon(
                    widget.isVerified ? Icons.verified_outlined : Icons.public_rounded,
                    size: 16,
                    color: widget.isVerified ? AppColors.success : Colors.amber.shade700,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      widget.isVerified
                          ? 'External webpage (${widget.categoryLabel}) — use Open in Browser if a portal requires external downloads.'
                          : 'Unverified external webpage — review portal authenticity before downloading materials.',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: _hasError || !_useWebView || _controller == null
                  ? Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _hasError ? Icons.wifi_off_rounded : Icons.language_rounded,
                              size: 52,
                              color: _hasError ? AppColors.error : AppColors.primary,
                            ),
                            const SizedBox(height: 14),
                            Text(
                              widget.title,
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 8),
                            SelectableText(
                              widget.url,
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 12.5, color: Theme.of(context).textTheme.bodySmall?.color),
                            ),
                            if (_errorMsg != null) ...[
                              const SizedBox(height: 10),
                              Text(
                                _errorMsg!,
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: AppColors.error, fontSize: 12.5),
                              ),
                            ],
                            const SizedBox(height: 20),
                            Wrap(
                              spacing: 10,
                              runSpacing: 10,
                              alignment: WrapAlignment.center,
                              children: [
                                if (_controller != null)
                                  OutlinedButton.icon(
                                    onPressed: () {
                                      setState(() {
                                        _hasError = false;
                                        _errorMsg = null;
                                      });
                                      _controller?.reload();
                                    },
                                    icon: const Icon(Icons.refresh_rounded),
                                    label: const Text('Retry'),
                                  ),
                                ElevatedButton.icon(
                                  key: const Key('web_resource_launch_cta'),
                                  onPressed: _openExternal,
                                  icon: const Icon(Icons.open_in_new_rounded),
                                  label: const Text('Open Webpage in Browser'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    )
                  : WebViewWidget(controller: _controller!),
            ),
          ],
        ),
      ),
    );
  }
}

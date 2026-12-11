import 'dart:io';
import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:smartlearn_ai/features/calls/data/call_repository.dart';
import 'package:smartlearn_ai/features/calls/presentation/video_call_screen.dart';
import 'package:smartlearn_ai/features/groups/presentation/study_group_detail_screen.dart';
import 'package:smartlearn_ai/features/teacher/presentation/teacher_public_profile_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:smartlearn_ai/core/constants/app_colors.dart';
import 'package:smartlearn_ai/core/localization/app_localizations.dart';
import 'package:smartlearn_ai/core/theme/app_palette.dart';
import 'package:smartlearn_ai/core/widgets/user_avatar.dart';
import 'package:smartlearn_ai/features/auth/presentation/auth_provider.dart';
import 'package:smartlearn_ai/features/messages/data/messaging_models.dart';
import 'package:smartlearn_ai/features/messages/data/messaging_repository.dart';
import 'package:smartlearn_ai/features/messages/presentation/messaging_provider.dart';
import 'package:url_launcher/url_launcher.dart';

class _DownloadState {
  final double progress;
  final bool isDownloading;
  final String? savedPath;
  final String? error;
  final CancelToken? cancelToken;

  const _DownloadState({
    this.progress = 0.0,
    this.isDownloading = false,
    this.savedPath,
    this.error,
    this.cancelToken,
  });
}

class ChatScreen extends ConsumerStatefulWidget {
  final ConversationSummaryModel conversation;
  final int? studyGroupId;

  const ChatScreen({
    super.key,
    required this.conversation,
    this.studyGroupId,
  });

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final TextEditingController _composerCtrl = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final ImagePicker _imagePicker = ImagePicker();

  late ConversationSummaryModel _conv;
  late final StateController<int?> _openConvCtrl;
  final Map<int, _DownloadState> _downloads = {};
  Map<String, String> _authHeaders = const {};

  bool _showEmojiPicker = false;
  bool _showScrollToLatest = false;
  bool _isNearBottom = true;
  int _lastKnownMsgCount = 0;

  static const Map<String, List<String>> _emojiCategories = {
    'Study': ['📚', '📝', '🎓', '🧮', '🔬', '⚛️', '📐', '💡', '💻', '📊', '✅', '❓', '📌', '📖', '🧠', '🏆'],
    'Faces': ['😀', '😊', '😄', '😁', '🤔', '🤓', '😅', '🙏', '👏', '🎉', '🔥', '💯', '👍', '🤝', '❤️', '🌟'],
    'Math': ['➕', '➖', '✖️', '➗', '♾️', '✔️', '⚡', '📈', '📉', '🔍', '📎', '📄', '📷', '🕒', '🔔', '🚀'],
  };
  String _emojiTab = 'Study';

  @override
  void initState() {
    super.initState();
    _conv = widget.conversation;
    _openConvCtrl = ref.read(currentlyOpenConversationIdProvider.notifier);
    Future.microtask(() {
      if (mounted) _openConvCtrl.state = _conv.id;
    });
    _scrollController.addListener(_handleScroll);
    _loadAuthHeaders();
  }

  Future<void> _loadAuthHeaders() async {
    final headers = await ref.read(messagingRepositoryProvider).getAuthHeaders();
    if (mounted) setState(() => _authHeaders = headers);
  }

  @override
  void dispose() {
    Future.microtask(() {
      if (_openConvCtrl.mounted && _openConvCtrl.state == _conv.id) {
        _openConvCtrl.state = null;
      }
    });
    _scrollController.removeListener(_handleScroll);
    _scrollController.dispose();
    _composerCtrl.dispose();
    for (final dl in _downloads.values) {
      if (dl.isDownloading && dl.cancelToken != null && !dl.cancelToken!.isCancelled) {
        dl.cancelToken!.cancel();
      }
    }
    super.dispose();
  }

  void _handleScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    final distanceFromBottom = pos.maxScrollExtent - pos.pixels;
    final nearBottom = distanceFromBottom < 120;
    final shouldShowBtn = distanceFromBottom > 260;

    if (pos.pixels <= 80) {
      ref.read(chatThreadProvider(_conv.id).notifier).loadOlder();
    }

    if (nearBottom != _isNearBottom || shouldShowBtn != _showScrollToLatest) {
      setState(() {
        _isNearBottom = nearBottom;
        _showScrollToLatest = shouldShowBtn;
      });
    }
  }

  void _scrollToBottom({bool animated = true}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      final max = _scrollController.position.maxScrollExtent;
      if (animated) {
        _scrollController.animateTo(
          max,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOut,
        );
      } else {
        _scrollController.jumpTo(max);
      }
    });
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final picked = await _imagePicker.pickImage(
        source: source,
        imageQuality: 85,
        maxWidth: 1920,
      );
      if (picked == null) return;
      final name = picked.name.isNotEmpty ? picked.name : 'photo_${DateTime.now().millisecondsSinceEpoch}.jpg';
      await ref.read(chatThreadProvider(_conv.id).notifier).stageFile(
            filePath: picked.path,
            filename: name,
            isImage: true,
          );
    } catch (e) {
      if (mounted) _showSnack(context.tr('could_not_select_image', {'error': '$e'}), isError: true);
    }
  }

  Future<void> _pickDocument() async {
    try {
      final res = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'docx', 'pptx', 'txt'],
      );
      if (res == null || res.files.isEmpty) return;
      final file = res.files.first;
      if (file.path == null) {
        if (mounted) _showSnack(context.tr('file_no_readable_path'), isError: true);
        return;
      }
      await ref.read(chatThreadProvider(_conv.id).notifier).stageFile(
            filePath: file.path!,
            filename: file.name,
            isImage: false,
          );
    } catch (e) {
      if (mounted) _showSnack(context.tr('could_not_select_document', {'error': '$e'}), isError: true);
    }
  }

  void _showAttachmentPickerSheet() {
    final p = AppPalette.of(context);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: p.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        final sp = AppPalette.of(ctx);
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 10),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: sp.isDark ? Colors.white24 : const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 10),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFF1D4ED8),
                  child: Icon(Icons.photo_library_outlined, color: Colors.white),
                ),
                title: Text(ctx.tr('gallery_image'), style: TextStyle(color: sp.textPrimary)),
                subtitle: Text(ctx.tr('jpg_png_webp_20mb'), style: TextStyle(color: sp.textMuted, fontSize: 12)),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickImage(ImageSource.gallery);
                },
              ),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFF7C3AED),
                  child: Icon(Icons.camera_alt_outlined, color: Colors.white),
                ),
                title: Text(ctx.tr('camera_capture'), style: TextStyle(color: sp.textPrimary)),
                subtitle: Text(ctx.tr('take_photo_notes_sub'), style: TextStyle(color: sp.textMuted, fontSize: 12)),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickImage(ImageSource.camera);
                },
              ),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFF0891B2),
                  child: Icon(Icons.description_outlined, color: Colors.white),
                ),
                title: Text(ctx.tr('document_file'), style: TextStyle(color: sp.textPrimary)),
                subtitle: Text(ctx.tr('pdf_docx_pptx_20mb'), style: TextStyle(color: sp.textMuted, fontSize: 12)),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickDocument();
                },
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  Future<void> _sendMessage() async {
    final text = _composerCtrl.text;
    _composerCtrl.clear();
    await ref.read(chatThreadProvider(_conv.id).notifier).sendMessage(text);
    _scrollToBottom();
  }

  Future<void> _downloadAttachment(ChatAttachmentModel att) async {
    final token = CancelToken();
    setState(() {
      _downloads[att.id] = _DownloadState(isDownloading: true, progress: 0.05, cancelToken: token);
    });
    try {
      final path = await ref.read(messagingRepositoryProvider).downloadAttachment(
            attachment: att,
            cancelToken: token,
            onProgress: (received, total) {
              if (!mounted || total <= 0) return;
              setState(() {
                _downloads[att.id] = _DownloadState(
                  isDownloading: true,
                  progress: (received / total).clamp(0.0, 1.0),
                  cancelToken: token,
                );
              });
            },
          );
      if (!mounted) return;
      setState(() {
        _downloads[att.id] = _DownloadState(
          isDownloading: false,
          progress: 1.0,
          savedPath: path,
        );
      });
      _showSnack(context.tr('saved_named', {'name': att.originalFilename}));
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _downloads[att.id] = _DownloadState(
          isDownloading: false,
          error: e.toString().replaceFirst('Exception: ', ''),
        );
      });
    }
  }

  void _cancelDownload(int attId) {
    final dl = _downloads[attId];
    if (dl != null && dl.isDownloading && dl.cancelToken != null && !dl.cancelToken!.isCancelled) {
      dl.cancelToken!.cancel();
    }
    setState(() => _downloads.remove(attId));
  }

  Future<void> _openSavedAttachment(ChatAttachmentModel att, String localPath) async {
    if (att.originalFilename.toLowerCase().endsWith('.txt')) {
      final content = await File(localPath).readAsString();
      if (!mounted) return;
      showDialog<void>(
        context: context,
        builder: (ctx) {
          final sp = AppPalette.of(ctx);
          return AlertDialog(
            backgroundColor: sp.card,
            title: Text(att.originalFilename, style: TextStyle(color: sp.textPrimary, fontSize: 16)),
            content: SingleChildScrollView(
              child: SelectableText(
                content,
                style: TextStyle(color: sp.textSecondary, fontSize: 13),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(ctx.tr('close'), style: TextStyle(color: sp.accent)),
              ),
            ],
          );
        },
      );
      return;
    }

    try {
      final launched = await launchUrl(Uri.file(localPath), mode: LaunchMode.externalApplication);
      if (!launched && mounted) {
        _showSnack(context.tr('saved_at_path', {'path': localPath}));
      }
    } catch (_) {
      if (mounted) _showSnack(context.tr('saved_at_path', {'path': localPath}));
    }
  }

  Future<void> _handleRequestAction(String action) async {
    try {
      final updated = await ref.read(messagingInboxProvider.notifier).respondToRequest(_conv.id, action);
      if (!mounted) return;
      setState(() => _conv = updated);
      if (action == 'decline') {
        Navigator.pop(context);
      }
    } catch (e) {
      _showSnack(e.toString().replaceFirst('Exception: ', ''), isError: true);
    }
  }

  Future<void> _handleMenuAction(String action) async {
    final inboxNotifier = ref.read(messagingInboxProvider.notifier);
    final repo = ref.read(messagingRepositoryProvider);
    switch (action) {
      case 'pin':
        await inboxNotifier.togglePin(_conv);
        setState(() => _conv = _conv.copyWith(isPinned: !_conv.isPinned));
        break;
      case 'mute':
        await inboxNotifier.toggleMute(_conv);
        setState(() => _conv = _conv.copyWith(isMuted: !_conv.isMuted));
        break;
      case 'archive':
        await inboxNotifier.toggleArchive(_conv);
        if (mounted) Navigator.pop(context);
        break;
      case 'block':
        final peer = _conv.peer;
        if (peer == null) return;
        if (peer.hasBlocked) {
          await repo.unblockUser(peer.id);
          if (!mounted) return;
          setState(() => _conv = _conv.copyWith(peer: peer.copyWith(hasBlocked: false)));
          _showSnack(context.tr('unblocked_user', {'name': peer.fullName}));
        } else {
          await repo.blockUser(peer.id);
          if (!mounted) return;
          setState(() => _conv = _conv.copyWith(peer: peer.copyWith(hasBlocked: true)));
          _showSnack(context.tr('blocked_user', {'name': peer.fullName}));
        }
        break;
      case 'report':
        if (_conv.peer != null) {
          await _showReportDialog(reportedUserId: _conv.peer!.id);
        }
        break;
      case 'delete':
        await inboxNotifier.deleteConversation(_conv.id);
        if (mounted) Navigator.pop(context);
        break;
    }
  }

  Future<void> _showReportDialog({required int reportedUserId, int? messageId}) async {
    String reason = 'Harassment or inappropriate content';
    final detailsCtrl = TextEditingController();
    final isSubmitted = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final sp = AppPalette.of(ctx);
          return AlertDialog(
            backgroundColor: sp.card,
            title: Text(ctx.tr('report_abuse'), style: TextStyle(color: sp.textPrimary)),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: reason,
                    dropdownColor: sp.cardElevated,
                    style: TextStyle(color: sp.textPrimary, fontSize: 13.5),
                    decoration: InputDecoration(
                      labelText: ctx.tr('reason_label'),
                      labelStyle: TextStyle(color: sp.textMuted),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    items: [
                      DropdownMenuItem(value: 'Harassment or inappropriate content', child: Text(ctx.tr('reason_harassment'))),
                      DropdownMenuItem(value: 'Spam or unsolicited promotion', child: Text(ctx.tr('reason_spam'))),
                      DropdownMenuItem(value: 'Academic dishonesty / cheating', child: Text(ctx.tr('reason_dishonesty'))),
                      DropdownMenuItem(value: 'Impersonation or fake account', child: Text(ctx.tr('reason_impersonation'))),
                    ],
                    onChanged: (v) {
                      if (v != null) setDialogState(() => reason = v);
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: detailsCtrl,
                    maxLines: 3,
                    style: TextStyle(color: sp.textPrimary),
                    decoration: InputDecoration(
                      labelText: ctx.tr('details_optional'),
                      labelStyle: TextStyle(color: sp.textMuted),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(ctx.tr('cancel'), style: TextStyle(color: sp.textMuted)),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.redAccent,
                  foregroundColor: Colors.white,
                ),
                onPressed: () async {
                  try {
                    await ref.read(messagingRepositoryProvider).submitReport(
                          reportedUserId: reportedUserId,
                          conversationId: _conv.id,
                          messageId: messageId,
                          reason: reason,
                          details: detailsCtrl.text,
                        );
                    if (ctx.mounted) Navigator.pop(ctx, true);
                  } catch (_) {
                    if (ctx.mounted) Navigator.pop(ctx, false);
                  }
                },
                child: Text(ctx.tr('submit_report')),
              ),
            ],
          );
        },
      ),
    );
    detailsCtrl.dispose();
    if (isSubmitted == true && mounted) {
      _showSnack(context.tr('report_submitted'));
    }
  }

  Future<void> _showForwardDialog(ChatMessageModel msg) async {
    final allConvs = await ref.read(messagingRepositoryProvider).listConversations(tab: 'all');
    final targets = allConvs.where((c) => c.id != _conv.id).toList();
    if (!mounted) return;
    if (targets.isEmpty) {
      _showSnack(context.tr('no_other_convs_forward'));
      return;
    }

    final selectedIds = <int>{};
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final sp = AppPalette.of(ctx);
          return AlertDialog(
            backgroundColor: sp.card,
            title: Text(ctx.tr('forward_message'), style: TextStyle(color: sp.textPrimary)),
            content: SizedBox(
              width: double.maxFinite,
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: targets.length,
                itemBuilder: (_, idx) {
                  final c = targets[idx];
                  return CheckboxListTile(
                    activeColor: sp.accent,
                    value: selectedIds.contains(c.id),
                    onChanged: (v) {
                      setDialogState(() {
                        if (v == true) {
                          selectedIds.add(c.id);
                        } else {
                          selectedIds.remove(c.id);
                        }
                      });
                    },
                    title: Text(c.displayTitle, style: TextStyle(color: sp.textPrimary, fontSize: 14)),
                    subtitle: Text(ctx.trLabel(c.displayRole), style: TextStyle(color: sp.textMuted, fontSize: 12)),
                  );
                },
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(ctx.tr('cancel'), style: TextStyle(color: sp.textMuted)),
              ),
              ElevatedButton(
                onPressed: selectedIds.isEmpty
                    ? null
                    : () async {
                        Navigator.pop(ctx);
                        await ref
                            .read(chatThreadProvider(_conv.id).notifier)
                            .forwardMessage(msg, selectedIds.toList());
                        if (mounted) _showSnack(context.tr('forwarded_message'));
                      },
                style: ElevatedButton.styleFrom(
                  backgroundColor: sp.electricBlue,
                  foregroundColor: Colors.white,
                ),
                child: Text(ctx.tr('forward_word')),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _startCall({required String mediaMode}) async {
    try {
      final isGroup = _conv.kind == 'group';
      final session = await ref.read(callRepositoryProvider).initiateCall(
            callType: isGroup ? 'group' : 'direct',
            mediaMode: mediaMode,
            conversationId: _conv.id,
            groupId: widget.studyGroupId,
            targetUserId: isGroup ? null : _conv.peer?.id,
          );
      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => VideoCallScreen(session: session)),
      );
    } on CallUnavailableException catch (e) {
      if (!mounted) return;
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Call Infrastructure Unavailable'),
          content: Text(e.message),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK')),
          ],
        ),
      );
    } catch (e) {
      _showSnack(e.toString().replaceFirst('Exception: ', ''), isError: true);
    }
  }

  void _showMessageActions(ChatMessageModel msg, bool isMine) {
    final p = AppPalette.of(context);
    final notifier = ref.read(chatThreadProvider(_conv.id).notifier);
    final me = ref.read(authStateProvider).user;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: p.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        final sp = AppPalette.of(ctx);
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 8),
              ListTile(
                leading: Icon(Icons.reply_rounded, color: sp.accent),
                title: Text(ctx.tr('reply_word'), style: TextStyle(color: sp.textPrimary)),
                onTap: () {
                  Navigator.pop(ctx);
                  notifier.setReplyTo(msg);
                },
              ),
              if (msg.body.isNotEmpty && !msg.isDeleted)
                ListTile(
                  leading: Icon(Icons.copy_rounded, color: sp.textMuted),
                  title: Text(ctx.tr('copy_text'), style: TextStyle(color: sp.textPrimary)),
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: msg.body));
                    Navigator.pop(ctx);
                    _showSnack(context.tr('message_copied'));
                  },
                ),
              if (!msg.isDeleted && msg.id > 0)
                ListTile(
                  leading: Icon(Icons.forward_rounded, color: sp.purple),
                  title: Text(ctx.tr('forward_word'), style: TextStyle(color: sp.textPrimary)),
                  onTap: () {
                    Navigator.pop(ctx);
                    _showForwardDialog(msg);
                  },
                ),
              if (isMine && !msg.isDeleted && msg.id > 0 && msg.body.isNotEmpty)
                ListTile(
                  leading: Icon(Icons.edit_outlined, color: sp.electricBlue),
                  title: Text(ctx.tr('edit_message'), style: TextStyle(color: sp.textPrimary)),
                  onTap: () {
                    Navigator.pop(ctx);
                    _composerCtrl.text = msg.body;
                    notifier.setEditingMessage(msg);
                  },
                ),
              if (isMine && !msg.isDeleted && msg.id > 0)
                ListTile(
                  leading: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent),
                  title: Text(ctx.tr('delete_message'), style: const TextStyle(color: Colors.redAccent)),
                  onTap: () async {
                    Navigator.pop(ctx);
                    await notifier.deleteMessage(msg);
                  },
                ),
              if (msg.id > 0 && !msg.isDeleted)
                ListTile(
                  leading: Icon(Icons.visibility_off_outlined, color: sp.textMuted),
                  title: Text('Delete for me', style: TextStyle(color: sp.textPrimary)),
                  onTap: () async {
                    Navigator.pop(ctx);
                    try {
                      await ref.read(messagingRepositoryProvider).deleteMessageForSelf(msg.id);
                      await notifier.loadInitial();
                    } catch (e) {
                      _showSnack(e.toString().replaceFirst('Exception: ', ''), isError: true);
                    }
                  },
                ),
              if (_conv.kind == 'group' &&
                  msg.id > 0 &&
                  !msg.isDeleted &&
                  (me?.role == 'admin' || me?.role == 'teacher'))
                ListTile(
                  leading: Icon(Icons.push_pin_outlined, color: sp.accent),
                  title: Text('Pin in group', style: TextStyle(color: sp.textPrimary)),
                  onTap: () async {
                    Navigator.pop(ctx);
                    try {
                      await ref
                          .read(messagingRepositoryProvider)
                          .pinConversationMessage(_conv.id, msg.id);
                      _showSnack('Pinned message in group.');
                    } catch (e) {
                      _showSnack(e.toString().replaceFirst('Exception: ', ''), isError: true);
                    }
                  },
                ),
              if (!isMine && msg.id > 0)
                ListTile(
                  leading: const Icon(Icons.flag_outlined, color: Colors.orangeAccent),
                  title: Text(ctx.tr('report_message'), style: const TextStyle(color: Colors.orangeAccent)),
                  onTap: () {
                    Navigator.pop(ctx);
                    _showReportDialog(reportedUserId: msg.senderId, messageId: msg.id);
                  },
                ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  void _showSnack(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? Colors.redAccent : const Color(0xFF0F2147),
      ),
    );
  }

  String _formatPresenceSubtitle(ChatThreadState threadState) {
    if (threadState.typingUserName != null) {
      return context.tr('is_typing', {'name': threadState.typingUserName!});
    }
    if (_conv.kind == 'group') {
      return context.tr('class_group_members', {'count': '${_conv.participantsCount}'});
    }
    final peer = _conv.peer;
    if (peer == null) return '';
    final role = context.trLabel(peer.roleDisplay);
    if (peer.isOnline) return context.tr('role_online', {'role': role});
    if (peer.lastActive != null) {
      return context.tr('role_last_seen', {
        'role': role,
        'time': DateFormat('MMM d, h:mm a').format(peer.lastActive!.toLocal()),
      });
    }
    if (peer.department != null && peer.department!.isNotEmpty) {
      return '$role • ${peer.department}';
    }
    return role;
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final threadState = ref.watch(chatThreadProvider(_conv.id));
    final me = ref.watch(authStateProvider).user;

    if (threadState.messages.length != _lastKnownMsgCount) {
      final grew = threadState.messages.length > _lastKnownMsgCount;
      _lastKnownMsgCount = threadState.messages.length;
      if (grew && (_isNearBottom || _lastKnownMsgCount <= 30)) {
        _scrollToBottom(animated: _lastKnownMsgCount > 30);
      }
    }

    final avatarBg = _conv.peer?.role == 'teacher'
        ? const Color(0xFF7C3AED)
        : const Color(0xFF0891B2);

    return Scaffold(
      backgroundColor: p.bgTop,
      resizeToAvoidBottomInset: true,
      appBar: AppBar(
        backgroundColor: p.isDark ? const Color(0xFF081432) : Colors.white,
        foregroundColor: p.textPrimary,
        elevation: 0,
        titleSpacing: 0,
        title: Row(
          children: [
            Stack(
              children: [
                _conv.kind == 'group'
                    ? const CircleAvatar(
                        radius: 19,
                        backgroundColor: Color(0xFF2563EB),
                        child: Icon(Icons.groups_rounded, color: Colors.white, size: 19),
                      )
                    : SmartUserAvatar(
                        avatarUrl: _conv.peer?.avatarUrl,
                        fullName: _conv.displayTitle,
                        size: 38,
                        backgroundColor: p.isDark ? avatarBg : avatarBg.withValues(alpha: 0.14),
                        textColor: p.isDark ? Colors.white : avatarBg,
                        fontSize: 15,
                      ),
                if (_conv.peer?.isOnline == true)
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: const Color(0xFF22C55E),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: p.isDark ? const Color(0xFF081432) : Colors.white,
                          width: 1.6,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _conv.displayTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: p.textPrimary, fontSize: 15.5, fontWeight: FontWeight.bold),
                  ),
                  Text(
                    _formatPresenceSubtitle(threadState),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: threadState.typingUserName != null || _conv.peer?.isOnline == true
                          ? p.accent
                          : p.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          if (_conv.peer != null && _conv.peer!.role.toLowerCase() == 'teacher')
            IconButton(
              tooltip: 'Teacher Profile',
              icon: Icon(Icons.verified_user_outlined, color: p.accent),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => TeacherPublicProfileScreen(
                      teacherId: _conv.peer!.id,
                      initialName: _conv.peer!.fullName,
                    ),
                  ),
                );
              },
            ),
          if (_conv.kind == 'group' && widget.studyGroupId != null)
            IconButton(
              tooltip: 'Group Info & Settings',
              icon: Icon(Icons.info_outline_rounded, color: p.accent),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => StudyGroupDetailScreen(groupId: widget.studyGroupId!),
                  ),
                );
              },
            ),
          IconButton(
            tooltip: 'Audio Call',
            icon: Icon(Icons.call_rounded, color: p.textPrimary),
            onPressed: () => _startCall(mediaMode: 'audio'),
          ),
          IconButton(
            tooltip: 'Video Call',
            icon: Icon(Icons.videocam_rounded, color: p.accent),
            onPressed: () => _startCall(mediaMode: 'video'),
          ),
          PopupMenuButton<String>(
            color: p.card,
            icon: Icon(Icons.more_vert_rounded, color: p.textPrimary),
            onSelected: _handleMenuAction,
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'pin',
                child: Text(
                  _conv.isPinned ? context.tr('unpin_short') : context.tr('pin_short'),
                  style: TextStyle(color: p.textPrimary),
                ),
              ),
              PopupMenuItem(
                value: 'mute',
                child: Text(
                  _conv.isMuted ? context.tr('unmute') : context.tr('mute'),
                  style: TextStyle(color: p.textPrimary),
                ),
              ),
              PopupMenuItem(
                value: 'archive',
                child: Text(context.tr('archive_short'), style: TextStyle(color: p.textPrimary)),
              ),
              if (_conv.peer != null) ...[
                PopupMenuItem(
                  value: 'block',
                  child: Text(
                    _conv.peer!.hasBlocked ? context.tr('unblock_user') : context.tr('block_user'),
                    style: TextStyle(
                      color: p.isDark ? Colors.orangeAccent : const Color(0xFFD97706),
                    ),
                  ),
                ),
                PopupMenuItem(
                  value: 'report',
                  child: Text(
                    context.tr('report_abuse_lower'),
                    style: TextStyle(
                      color: p.isDark ? Colors.orangeAccent : const Color(0xFFD97706),
                    ),
                  ),
                ),
              ],
              PopupMenuItem(
                value: 'delete',
                child: Text(context.tr('delete_chat'), style: const TextStyle(color: Colors.redAccent)),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          if (_conv.requestStatus == 'pending') _buildIncomingRequestBanner(),
          if (_conv.peerRequestStatus == 'pending' && _conv.requestStatus == 'accepted')
            Container(
              width: double.infinity,
              color: p.isDark ? const Color(0xFF0D1E44) : const Color(0xFFE0F2FE),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              child: Text(
                context.tr('req_sent_waiting'),
                style: TextStyle(color: p.textSecondary, fontSize: 12),
                textAlign: TextAlign.center,
              ),
            ),
          if (threadState.errorMessage != null)
            Container(
              width: double.infinity,
              color: AppColors.error.withValues(alpha: 0.16),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              child: Text(
                threadState.errorMessage!,
                style: TextStyle(
                  color: p.isDark ? const Color(0xFFFCA5A5) : const Color(0xFFB91C1C),
                  fontSize: 12,
                ),
                textAlign: TextAlign.center,
              ),
            ),

          Expanded(
            child: Stack(
              children: [
                if (threadState.isLoading)
                  Center(child: CircularProgressIndicator(color: p.accent))
                else if (threadState.messages.isEmpty)
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        context.tr('say_hello_start'),
                        textAlign: TextAlign.center,
                        style: TextStyle(color: p.textMuted, fontSize: 13.5),
                      ),
                    ),
                  )
                else
                  ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                    itemCount: threadState.messages.length + (threadState.isLoadingOlder ? 1 : 0),
                    itemBuilder: (_, index) {
                      if (threadState.isLoadingOlder && index == 0) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Center(
                            child: SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2, color: p.accent),
                            ),
                          ),
                        );
                      }
                      final msgIdx = threadState.isLoadingOlder ? index - 1 : index;
                      final msg = threadState.messages[msgIdx];
                      final prevMsg = msgIdx > 0 ? threadState.messages[msgIdx - 1] : null;
                      final showDateSep = prevMsg == null || !_isSameDay(prevMsg.createdAt, msg.createdAt);
                      final isMine = me != null && msg.senderId == me.id;

                      return Column(
                        children: [
                          if (showDateSep) _buildDateSeparator(msg.createdAt),
                          _buildMessageBubble(msg, isMine: isMine),
                        ],
                      );
                    },
                  ),
                if (_showScrollToLatest)
                  Positioned(
                    right: 14,
                    bottom: 12,
                    child: FloatingActionButton.small(
                      backgroundColor: const Color(0xFF1D4ED8),
                      foregroundColor: Colors.white,
                      onPressed: () => _scrollToBottom(),
                      child: const Icon(Icons.keyboard_arrow_down_rounded),
                    ),
                  ),
              ],
            ),
          ),

          if (threadState.replyingTo != null) _buildReplyOrEditBanner(threadState.replyingTo!, isEdit: false),
          if (threadState.editingMessage != null) _buildReplyOrEditBanner(threadState.editingMessage!, isEdit: true),
          if (threadState.stagedAttachments.isNotEmpty) _buildStagedAttachmentsStrip(threadState.stagedAttachments),
          _buildComposer(),
          if (_showEmojiPicker) _buildEmojiPickerPanel(),
        ],
      ),
    );
  }

  Widget _buildIncomingRequestBanner() {
    final p = AppPalette.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: p.isDark ? const Color(0xFF0E1D42) : const Color(0xFFEFF6FF),
        border: Border(bottom: BorderSide(color: p.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.tr('msg_req_review_banner'),
            style: TextStyle(color: p.textPrimary, fontSize: 12.5, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              ElevatedButton(
                onPressed: () => _handleRequestAction('accept'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2563EB),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                ),
                child: Text(context.tr('accept_btn')),
              ),
              const SizedBox(width: 8),
              OutlinedButton(
                onPressed: () => _handleRequestAction('decline'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.redAccent,
                  side: const BorderSide(color: Colors.redAccent),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                ),
                child: Text(context.tr('decline_btn')),
              ),
              const SizedBox(width: 8),
              TextButton(
                onPressed: () => _handleMenuAction('block'),
                child: Text(context.tr('block_btn'), style: TextStyle(color: p.textMuted)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  bool _isSameDay(DateTime a, DateTime b) {
    final al = a.toLocal();
    final bl = b.toLocal();
    return al.year == bl.year && al.month == bl.month && al.day == bl.day;
  }

  Widget _buildDateSeparator(DateTime dt) {
    final p = AppPalette.of(context);
    final local = dt.toLocal();
    final now = DateTime.now();
    final yesterday = now.subtract(const Duration(days: 1));
    String label;
    if (_isSameDay(local, now)) {
      label = context.tr('today_word');
    } else if (_isSameDay(local, yesterday)) {
      label = context.tr('yesterday_word');
    } else {
      label = DateFormat('MMM d, yyyy').format(local);
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: p.card,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: p.border),
          ),
          child: Text(
            label,
            style: TextStyle(color: p.textMuted, fontSize: 11, fontWeight: FontWeight.w600),
          ),
        ),
      ),
    );
  }

  Widget _buildMessageBubble(ChatMessageModel msg, {required bool isMine}) {
    final p = AppPalette.of(context);
    final radius = BorderRadius.only(
      topLeft: const Radius.circular(18),
      topRight: const Radius.circular(18),
      bottomLeft: Radius.circular(isMine ? 18 : 4),
      bottomRight: Radius.circular(isMine ? 4 : 18),
    );

    final bodyTextColor = isMine
        ? (msg.isDeleted ? Colors.white70 : Colors.white)
        : (msg.isDeleted ? p.textMuted : p.textPrimary);
    final metaTextColor = isMine ? Colors.white70 : p.textMuted;
    final accentOnBubble = isMine ? const Color(0xFF80D8FF) : p.accent;

    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: GestureDetector(
        onLongPress: () => _showMessageActions(msg, isMine),
        child: Container(
          constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
          decoration: BoxDecoration(
            gradient: isMine
                ? const LinearGradient(
                    colors: [Color(0xFF2563EB), Color(0xFF5B21B6)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  )
                : null,
            color: isMine ? null : p.card,
            borderRadius: radius,
            border: isMine
                ? null
                : Border.all(
                    color: p.isDark ? const Color(0xFF1E3A8A).withValues(alpha: 0.75) : p.border,
                  ),
            boxShadow: isMine || p.isDark
                ? null
                : [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.04),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!isMine && _conv.kind == 'group')
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    '${msg.senderName} (${msg.senderRole})',
                    style: TextStyle(color: p.accent, fontSize: 11.5, fontWeight: FontWeight.bold),
                  ),
                ),
              if (msg.forwardedFromName != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.forward_rounded, size: 12, color: metaTextColor),
                      const SizedBox(width: 4),
                      Text(
                        context.tr('forwarded_from', {'name': msg.forwardedFromName!}),
                        style: TextStyle(color: metaTextColor, fontSize: 10.5, fontStyle: FontStyle.italic),
                      ),
                    ],
                  ),
                ),
              if (msg.replyTo != null)
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 6),
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: isMine ? Colors.black.withValues(alpha: 0.22) : p.inputFill,
                    borderRadius: BorderRadius.circular(10),
                    border: Border(left: BorderSide(color: accentOnBubble, width: 3)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        msg.replyTo!.senderName,
                        style: TextStyle(color: accentOnBubble, fontSize: 11, fontWeight: FontWeight.bold),
                      ),
                      Text(
                        msg.replyTo!.body,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: isMine ? Colors.white.withValues(alpha: 0.85) : p.textSecondary,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
              if (msg.attachments.isNotEmpty && !msg.isDeleted) ...[
                ...msg.attachments.map((att) => _buildAttachmentCard(att, isMine: isMine)),
              ],
              if (msg.body.isNotEmpty)
                Text(
                  msg.body,
                  style: TextStyle(
                    color: bodyTextColor,
                    fontStyle: msg.isDeleted ? FontStyle.italic : FontStyle.normal,
                    fontSize: 14,
                    height: 1.38,
                  ),
                ),
              const SizedBox(height: 5),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (msg.isEdited && !msg.isDeleted)
                    Padding(
                      padding: const EdgeInsets.only(right: 5),
                      child: Text(
                        context.tr('edited_word'),
                        style: TextStyle(color: metaTextColor, fontSize: 10),
                      ),
                    ),
                  Text(
                    DateFormat('h:mm a').format(msg.createdAt.toLocal()),
                    style: TextStyle(color: metaTextColor, fontSize: 10.5),
                  ),
                  if (isMine) ...[
                    const SizedBox(width: 5),
                    if (msg.isLocalPending)
                      const Icon(Icons.schedule_rounded, size: 13, color: Colors.white70)
                    else if (msg.isSendFailed)
                      InkWell(
                        onTap: () => ref.read(chatThreadProvider(_conv.id).notifier).retryFailedMessage(msg),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.error_outline, size: 14, color: Colors.amberAccent),
                            const SizedBox(width: 3),
                            Text(
                              context.tr('retry'),
                              style: const TextStyle(color: Colors.amberAccent, fontSize: 10.5, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      )
                    else
                      Icon(
                        msg.deliveryStatus == 'sent' ? Icons.done_rounded : Icons.done_all_rounded,
                        size: 14,
                        color: msg.deliveryStatus == 'read' ? const Color(0xFF80D8FF) : Colors.white70,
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

  Widget _buildAttachmentCard(ChatAttachmentModel att, {required bool isMine}) {
    final dl = _downloads[att.id];
    final fullUrl = ref.read(messagingRepositoryProvider).resolveProtectedAttachmentUrl(att);

    if (att.isImage) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: GestureDetector(
            onTap: () {
              showDialog<void>(
                context: context,
                builder: (ctx) => Dialog(
                  backgroundColor: Colors.black,
                  insetPadding: const EdgeInsets.all(12),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: InteractiveViewer(
                          child: Image.network(
                            fullUrl,
                            headers: _authHeaders,
                            errorBuilder: (_, __, ___) => const Padding(
                              padding: EdgeInsets.all(32),
                              child: Icon(Icons.broken_image_outlined, color: Colors.white54, size: 48),
                            ),
                          ),
                        ),
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton.icon(
                            onPressed: () {
                              Navigator.pop(ctx);
                              _downloadAttachment(att);
                            },
                            icon: const Icon(Icons.download_rounded, color: Color(0xFF00E5FF)),
                            label: Text(ctx.tr('save'), style: const TextStyle(color: Color(0xFF00E5FF))),
                          ),
                          TextButton(
                            onPressed: () => Navigator.pop(ctx),
                            child: Text(ctx.tr('close'), style: const TextStyle(color: Colors.white)),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
            child: SizedBox(
              width: 220,
              height: 165,
              child: Image.network(
                fullUrl,
                headers: _authHeaders,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  color: Colors.black26,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.image_outlined, color: Colors.white70, size: 32),
                      const SizedBox(height: 6),
                      Text(
                        att.originalFilename,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white70, fontSize: 11),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    final p = AppPalette.of(context);
    final useDarkAttachmentCard = isMine || p.isDark;
    final attTitleColor = useDarkAttachmentCard ? Colors.white : p.textPrimary;
    final attSubColor = useDarkAttachmentCard ? const Color(0xFFCBD5E1) : p.textMuted;
    final attIconColor = useDarkAttachmentCard ? const Color(0xFF00E5FF) : p.accent;

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: isMine
            ? Colors.black.withValues(alpha: 0.25)
            : (p.isDark ? Colors.black.withValues(alpha: 0.28) : p.inputFill),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: useDarkAttachmentCard ? Colors.white12 : p.border,
        ),
      ),
      child: Row(
        children: [
          Icon(Icons.insert_drive_file_rounded, color: attIconColor, size: 24),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  att.originalFilename,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: attTitleColor, fontWeight: FontWeight.w600, fontSize: 12.5),
                ),
                const SizedBox(height: 2),
                Text(
                  dl?.error != null
                      ? dl!.error!
                      : (dl?.isDownloading == true
                          ? context.tr('downloading_pct_msg', {'pct': '${(dl!.progress * 100).round()}'})
                          : (dl?.savedPath != null
                              ? context.tr('saved_size', {'size': att.formattedSize})
                              : att.formattedSize)),
                  style: TextStyle(
                    color: dl?.error != null ? Colors.amberAccent : attSubColor,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          if (dl?.isDownloading == true)
            IconButton(
              icon: Icon(Icons.close_rounded, color: attSubColor, size: 18),
              onPressed: () => _cancelDownload(att.id),
            )
          else if (dl?.savedPath != null)
            IconButton(
              icon: Icon(Icons.open_in_new_rounded, color: attIconColor, size: 19),
              onPressed: () => _openSavedAttachment(att, dl!.savedPath!),
            )
          else
            IconButton(
              icon: Icon(
                dl?.error != null ? Icons.refresh_rounded : Icons.download_rounded,
                color: attIconColor,
                size: 20,
              ),
              onPressed: () => _downloadAttachment(att),
            ),
        ],
      ),
    );
  }

  Widget _buildReplyOrEditBanner(ChatMessageModel msg, {required bool isEdit}) {
    final p = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: p.card,
        border: Border(top: BorderSide(color: p.border)),
      ),
      child: Row(
        children: [
          Icon(
            isEdit ? Icons.edit_outlined : Icons.reply_rounded,
            color: p.accent,
            size: 18,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isEdit ? context.tr('editing_message') : context.tr('replying_to', {'name': msg.senderName}),
                  style: TextStyle(color: p.accent, fontSize: 11.5, fontWeight: FontWeight.bold),
                ),
                Text(
                  msg.body,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: p.textSecondary, fontSize: 12),
                ),
              ],
            ),
          ),
          IconButton(
            icon: Icon(Icons.close, color: p.textMuted, size: 18),
            onPressed: () {
              if (isEdit) {
                _composerCtrl.clear();
                ref.read(chatThreadProvider(_conv.id).notifier).setEditingMessage(null);
              } else {
                ref.read(chatThreadProvider(_conv.id).notifier).setReplyTo(null);
              }
            },
          ),
        ],
      ),
    );
  }

  Widget _buildStagedAttachmentsStrip(List<StagedChatAttachment> staged) {
    final p = AppPalette.of(context);
    final notifier = ref.read(chatThreadProvider(_conv.id).notifier);
    return Container(
      height: 82,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: p.card,
        border: Border(top: BorderSide(color: p.border)),
      ),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: staged.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, idx) {
          final item = staged[idx];
          return Container(
            width: 195,
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: p.cardElevated,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: item.error != null ? Colors.redAccent : p.electricBlue,
              ),
            ),
            child: Row(
              children: [
                if (item.isImage)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.file(
                      File(item.filePath),
                      width: 42,
                      height: 42,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Icon(Icons.image, color: p.accent),
                    ),
                  )
                else
                  Icon(Icons.description_rounded, color: p.accent, size: 28),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.filename,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: p.textPrimary, fontSize: 11.5, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 4),
                      if (item.isUploading)
                        LinearProgressIndicator(
                          value: item.progress,
                          minHeight: 4,
                          color: p.accent,
                          backgroundColor: p.isDark ? Colors.white12 : p.border,
                        )
                      else if (item.error != null)
                        GestureDetector(
                          onTap: () => notifier.retryAttachmentUpload(item.localId),
                          child: Text(
                            context.tr('failed_tap_retry'),
                            style: TextStyle(
                              color: p.isDark ? Colors.amberAccent : const Color(0xFFD97706),
                              fontSize: 10.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        )
                      else
                        Text(
                          context.tr('ready_to_send'),
                          style: TextStyle(
                            color: p.isDark ? const Color(0xFF34D399) : const Color(0xFF059669),
                            fontSize: 10.5,
                          ),
                        ),
                    ],
                  ),
                ),
                IconButton(
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                  icon: Icon(Icons.close_rounded, color: p.textMuted, size: 17),
                  onPressed: () => notifier.cancelOrRemoveAttachment(item.localId),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildComposer() {
    final p = AppPalette.of(context);
    return Container(
      padding: EdgeInsets.fromLTRB(
        8,
        8,
        8,
        _showEmojiPicker ? 8 : MediaQuery.of(context).padding.bottom + 8,
      ),
      decoration: BoxDecoration(
        color: p.card,
        border: Border(top: BorderSide(color: p.border, width: 0.9)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          IconButton(
            tooltip: context.tr('attach_media_tooltip'),
            onPressed: _showAttachmentPickerSheet,
            icon: Icon(Icons.attach_file_rounded, color: p.accent),
          ),
          IconButton(
            tooltip: context.tr('emoji_picker_tooltip'),
            onPressed: () {
              setState(() => _showEmojiPicker = !_showEmojiPicker);
              if (_showEmojiPicker) FocusScope.of(context).unfocus();
            },
            icon: Icon(
              _showEmojiPicker ? Icons.keyboard_rounded : Icons.emoji_emotions_outlined,
              color: p.textMuted,
            ),
          ),
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: p.inputFill,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: p.border),
              ),
              child: TextField(
                controller: _composerCtrl,
                minLines: 1,
                maxLines: 5,
                style: TextStyle(color: p.textPrimary, fontSize: 14.5),
                onTap: () {
                  if (_showEmojiPicker) setState(() => _showEmojiPicker = false);
                },
                onChanged: (txt) => ref.read(chatThreadProvider(_conv.id).notifier).onTypingChanged(txt),
                onSubmitted: (_) => _sendMessage(),
                decoration: InputDecoration(
                  hintText: context.tr('write_message_hint'),
                  hintStyle: TextStyle(color: p.textMuted, fontSize: 14),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(colors: [Color(0xFF6366F1), Color(0xFF00E5FF)]),
            ),
            child: IconButton(
              tooltip: context.tr('send'),
              onPressed: _sendMessage,
              icon: const Icon(Icons.send_rounded, color: Colors.white, size: 20),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmojiPickerPanel() {
    final p = AppPalette.of(context);
    final emojis = _emojiCategories[_emojiTab] ?? const [];
    return Container(
      height: 210 + MediaQuery.of(context).padding.bottom,
      padding: EdgeInsets.fromLTRB(12, 8, 12, MediaQuery.of(context).padding.bottom + 8),
      color: p.isDark ? const Color(0xFF060E22) : p.bgBottom,
      child: Column(
        children: [
          Row(
            children: _emojiCategories.keys.map((cat) {
              final selected = cat == _emojiTab;
              final catLabel = cat == 'Study'
                  ? context.tr('emoji_cat_study')
                  : cat == 'Faces'
                      ? context.tr('emoji_cat_faces')
                      : cat == 'Math'
                          ? context.tr('emoji_cat_math')
                          : cat;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  selected: selected,
                  label: Text(catLabel),
                  selectedColor: p.electricBlue,
                  backgroundColor: p.card,
                  side: BorderSide(color: selected ? p.electricBlue : p.border),
                  labelStyle: TextStyle(
                    color: selected ? Colors.white : p.textMuted,
                    fontSize: 12,
                  ),
                  onSelected: (_) => setState(() => _emojiTab = cat),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: GridView.builder(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 8,
                mainAxisSpacing: 6,
                crossAxisSpacing: 6,
              ),
              itemCount: emojis.length,
              itemBuilder: (_, idx) => GestureDetector(
                onTap: () {
                  final emoji = emojis[idx];
                  _composerCtrl.text = '${_composerCtrl.text}$emoji';
                  _composerCtrl.selection = TextSelection.fromPosition(
                    TextPosition(offset: _composerCtrl.text.length),
                  );
                },
                child: Center(
                  child: Text(emojis[idx], style: const TextStyle(fontSize: 22)),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

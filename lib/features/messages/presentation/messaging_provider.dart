import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/features/auth/presentation/auth_provider.dart';
import 'package:smartlearn_ai/features/messages/data/messaging_models.dart';
import 'package:smartlearn_ai/features/messages/data/messaging_repository.dart';
import 'package:smartlearn_ai/features/messages/data/messaging_ws_service.dart';

final currentlyOpenConversationIdProvider = StateProvider<int?>((ref) => null);
final activeBannerNotificationProvider = StateProvider<InAppNotificationModel?>((ref) => null);

class MessagingInboxState {
  final bool isLoading;
  final bool isRefreshing;
  final bool wsConnected;
  final String activeTab; // all, unread, students, teachers, requests, archived
  final String searchQuery;
  final List<ConversationSummaryModel> conversations;
  final MessagingSummaryModel summary;
  final List<InAppNotificationModel> notifications;
  final String? errorMessage;

  const MessagingInboxState({
    this.isLoading = false,
    this.isRefreshing = false,
    this.wsConnected = false,
    this.activeTab = 'all',
    this.searchQuery = '',
    this.conversations = const [],
    this.summary = const MessagingSummaryModel(),
    this.notifications = const [],
    this.errorMessage,
  });

  MessagingInboxState copyWith({
    bool? isLoading,
    bool? isRefreshing,
    bool? wsConnected,
    String? activeTab,
    String? searchQuery,
    List<ConversationSummaryModel>? conversations,
    MessagingSummaryModel? summary,
    List<InAppNotificationModel>? notifications,
    String? errorMessage,
    bool clearError = false,
  }) {
    return MessagingInboxState(
      isLoading: isLoading ?? this.isLoading,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      wsConnected: wsConnected ?? this.wsConnected,
      activeTab: activeTab ?? this.activeTab,
      searchQuery: searchQuery ?? this.searchQuery,
      conversations: conversations ?? this.conversations,
      summary: summary ?? this.summary,
      notifications: notifications ?? this.notifications,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

final messagingInboxProvider =
    StateNotifierProvider<MessagingInboxNotifier, MessagingInboxState>((ref) {
  final repo = ref.watch(messagingRepositoryProvider);
  final socket = ref.watch(messagingSocketProvider);
  final auth = ref.watch(authStateProvider);
  final notifier = MessagingInboxNotifier(ref, repo, socket);
  if (auth.status == AuthStatus.authenticated && auth.user != null) {
    notifier.initializeRealtime();
  }
  ref.onDispose(notifier.disposeSubscriptions);
  return notifier;
});

class MessagingInboxNotifier extends StateNotifier<MessagingInboxState> {
  final Ref _ref;
  final MessagingRepository _repo;
  final MessagingSocketService _socket;

  StreamSubscription<Map<String, dynamic>>? _wsSub;
  StreamSubscription<bool>? _wsStateSub;
  bool _initialized = false;

  MessagingInboxNotifier(this._ref, this._repo, this._socket)
      : super(const MessagingInboxState());

  Future<void> initializeRealtime() async {
    if (_initialized) return;
    _initialized = true;

    _wsStateSub = _socket.connectionState.listen((connected) {
      if (mounted) {
        state = state.copyWith(wsConnected: connected);
      }
    });
    _wsSub = _socket.events.listen(_handleSocketEvent);

    await Future.wait([
      loadInbox(),
      loadSummary(),
      loadNotifications(),
    ]);
    await _socket.connect();
  }

  void disposeSubscriptions() {
    _wsSub?.cancel();
    _wsStateSub?.cancel();
  }

  void _handleSocketEvent(Map<String, dynamic> event) {
    if (!mounted) return;
    final ev = event['event']?.toString() ?? '';

    if (ev == 'ws.reconnected') {
      loadInbox(silent: true);
      loadSummary();
      loadNotifications();
      return;
    }

    if (ev == 'presence.update') {
      final uid = event['user_id'] as int?;
      final online = event['is_online'] as bool? ?? false;
      final lastActive = event['last_active'] != null
          ? DateTime.tryParse(event['last_active'].toString())
          : null;
      if (uid != null) {
        final updated = state.conversations.map((c) {
          if (c.peer?.id == uid) {
            return c.copyWith(
              peer: c.peer!.copyWith(isOnline: online, lastActive: lastActive),
            );
          }
          return c;
        }).toList();
        state = state.copyWith(conversations: updated);
      }
      return;
    }

    if (ev == 'message.new' && event['message'] is Map) {
      final msg = ChatMessageModel.fromJson(Map<String, dynamic>.from(event['message'] as Map));
      final myId = _ref.read(authStateProvider).user?.id;
      final openConvId = _ref.read(currentlyOpenConversationIdProvider);
      final isIncomingUnread = myId != null && msg.senderId != myId && openConvId != msg.conversationId;

      final idx = state.conversations.indexWhere((c) => c.id == msg.conversationId);
      if (idx >= 0) {
        final existing = state.conversations[idx];
        final nextPreview = msg.body.isNotEmpty
            ? msg.body
            : (msg.attachments.isNotEmpty
                ? (msg.attachments.first.isImage
                    ? 'Photo'
                    : 'File: ${msg.attachments.first.originalFilename}')
                : '');
        final updatedConv = existing.copyWith(
          lastMessageId: msg.id,
          lastMessagePreview: nextPreview,
          lastMessageSenderId: msg.senderId,
          lastMessageDeliveryStatus: msg.deliveryStatus,
          lastMessageAt: msg.createdAt,
          unreadCount: isIncomingUnread ? existing.unreadCount + 1 : existing.unreadCount,
        );
        final list = [...state.conversations];
        list.removeAt(idx);
        // Keep pinned conversations at top
        final insertAt = updatedConv.isPinned
            ? 0
            : list.indexWhere((c) => !c.isPinned).letOr(list.length);
        list.insert(insertAt < 0 ? 0 : insertAt, updatedConv);
        state = state.copyWith(conversations: list);
      } else {
        loadInbox(silent: true);
      }
      loadSummary();
      return;
    }

    if (ev == 'message.edited' && event['message'] is Map) {
      final msg = ChatMessageModel.fromJson(Map<String, dynamic>.from(event['message'] as Map));
      final updated = state.conversations.map((c) {
        if (c.id == msg.conversationId && c.lastMessageId == msg.id) {
          return c.copyWith(lastMessagePreview: msg.body);
        }
        return c;
      }).toList();
      state = state.copyWith(conversations: updated);
      return;
    }

    if (ev == 'message.deleted' && event['conversation_id'] is int) {
      final cid = event['conversation_id'] as int;
      final mid = event['message_id'] as int?;
      final updated = state.conversations.map((c) {
        if (c.id == cid && c.lastMessageId == mid) {
          return c.copyWith(lastMessagePreview: 'This message was deleted');
        }
        return c;
      }).toList();
      state = state.copyWith(conversations: updated);
      return;
    }

    if (ev == 'message.status' && event['conversation_id'] is int) {
      final cid = event['conversation_id'] as int;
      final newStatus = event['status']?.toString() ?? 'read';
      final myId = _ref.read(authStateProvider).user?.id;
      final updated = state.conversations.map((c) {
        if (c.id == cid && c.lastMessageSenderId == myId) {
          return c.copyWith(lastMessageDeliveryStatus: newStatus);
        }
        return c;
      }).toList();
      state = state.copyWith(conversations: updated);
      return;
    }

    if (ev == 'request.updated') {
      loadInbox(silent: true);
      loadSummary();
      return;
    }

    if (ev == 'notification.new' && event['notification'] is Map) {
      final notif = InAppNotificationModel.fromJson(
        Map<String, dynamic>.from(event['notification'] as Map),
      );
      state = state.copyWith(
        notifications: [notif, ...state.notifications],
        summary: MessagingSummaryModel(
          totalUnreadMessages: state.summary.totalUnreadMessages,
          pendingRequestsCount: state.summary.pendingRequestsCount,
          unreadNotificationsCount: state.summary.unreadNotificationsCount + 1,
          pushConfigured: state.summary.pushConfigured,
        ),
      );
      final openConvId = _ref.read(currentlyOpenConversationIdProvider);
      if (notif.conversationId != null && notif.conversationId != openConvId) {
        _ref.read(activeBannerNotificationProvider.notifier).state = notif;
      }
      loadSummary();
      return;
    }

    if (ev == 'call.incoming' && event['call'] is Map) {
      _ref.read(incomingCallPayloadProvider.notifier).state =
          Map<String, dynamic>.from(event['call'] as Map);
    }
  }

  Future<void> setTab(String tab) async {
    if (tab == state.activeTab) return;
    state = state.copyWith(activeTab: tab);
    await loadInbox();
  }

  Future<void> setSearchQuery(String query) async {
    state = state.copyWith(searchQuery: query);
    await loadInbox(silent: true);
  }

  Future<void> loadInbox({bool silent = false}) async {
    if (!silent) {
      state = state.copyWith(isLoading: true, clearError: true);
    } else {
      state = state.copyWith(isRefreshing: true, clearError: true);
    }
    try {
      final list = await _repo.listConversations(
        tab: state.activeTab,
        query: state.searchQuery,
      );
      if (!mounted) return;
      state = state.copyWith(
        isLoading: false,
        isRefreshing: false,
        conversations: list,
      );
    } catch (e) {
      if (!mounted) return;
      state = state.copyWith(
        isLoading: false,
        isRefreshing: false,
        errorMessage: e.toString().replaceFirst('Exception: ', ''),
      );
    }
  }

  Future<void> loadSummary() async {
    try {
      final s = await _repo.getSummary();
      if (mounted) state = state.copyWith(summary: s);
    } catch (_) {}
  }

  Future<void> loadNotifications() async {
    try {
      final items = await _repo.listNotifications();
      if (mounted) state = state.copyWith(notifications: items);
    } catch (_) {}
  }

  Future<void> togglePin(ConversationSummaryModel conv) async {
    final updated = await _repo.updateConversation(conv.id, isPinned: !conv.isPinned);
    _replaceOrReload(updated);
  }

  Future<void> toggleMute(ConversationSummaryModel conv) async {
    final updated = await _repo.updateConversation(conv.id, isMuted: !conv.isMuted);
    _replaceOrReload(updated);
  }

  Future<void> toggleArchive(ConversationSummaryModel conv) async {
    await _repo.updateConversation(conv.id, isArchived: !conv.isArchived);
    await loadInbox(silent: true);
    await loadSummary();
  }

  Future<void> deleteConversation(int convId) async {
    await _repo.deleteConversation(convId);
    state = state.copyWith(
      conversations: state.conversations.where((c) => c.id != convId).toList(),
    );
    await loadSummary();
  }

  Future<ConversationSummaryModel> respondToRequest(int convId, String action) async {
    final updated = await _repo.respondToRequest(convId, action);
    await loadInbox(silent: true);
    await loadSummary();
    return updated;
  }

  Future<void> markConversationLocallyRead(int convId) async {
    final updatedList = state.conversations.map((c) {
      if (c.id == convId && c.unreadCount > 0) {
        return c.copyWith(unreadCount: 0);
      }
      return c;
    }).toList();
    state = state.copyWith(conversations: updatedList);
    await loadSummary();
  }

  Future<void> markNotificationRead(int notificationId) async {
    await _repo.markNotificationRead(notificationId);
    state = state.copyWith(
      notifications: state.notifications
          .map((n) => n.id == notificationId ? n.copyWith(isRead: true) : n)
          .toList(),
    );
    await loadSummary();
  }

  Future<void> markAllNotificationsRead() async {
    await _repo.markAllNotificationsRead();
    state = state.copyWith(
      notifications: state.notifications.map((n) => n.copyWith(isRead: true)).toList(),
    );
    await loadSummary();
  }

  void upsertConversation(ConversationSummaryModel conv) {
    final idx = state.conversations.indexWhere((c) => c.id == conv.id);
    final list = [...state.conversations];
    if (idx >= 0) {
      list[idx] = conv;
    } else {
      list.insert(0, conv);
    }
    state = state.copyWith(conversations: list);
  }

  void _replaceOrReload(ConversationSummaryModel updated) {
    loadInbox(silent: true);
  }
}

extension _IntIndexFallback on int {
  int letOr(int fallback) => this < 0 ? fallback : this;
}

class StagedChatAttachment {
  final String localId;
  final String filePath;
  final String filename;
  final bool isImage;
  final double progress;
  final bool isUploading;
  final String? error;
  final ChatAttachmentModel? uploaded;
  final CancelToken cancelToken;

  const StagedChatAttachment({
    required this.localId,
    required this.filePath,
    required this.filename,
    required this.isImage,
    this.progress = 0.0,
    this.isUploading = true,
    this.error,
    this.uploaded,
    required this.cancelToken,
  });

  StagedChatAttachment copyWith({
    double? progress,
    bool? isUploading,
    String? error,
    bool clearError = false,
    ChatAttachmentModel? uploaded,
    CancelToken? cancelToken,
  }) {
    return StagedChatAttachment(
      localId: localId,
      filePath: filePath,
      filename: filename,
      isImage: isImage,
      progress: progress ?? this.progress,
      isUploading: isUploading ?? this.isUploading,
      error: clearError ? null : (error ?? this.error),
      uploaded: uploaded ?? this.uploaded,
      cancelToken: cancelToken ?? this.cancelToken,
    );
  }
}

class ChatThreadState {
  final bool isLoading;
  final bool isLoadingOlder;
  final bool hasMoreOlder;
  final List<ChatMessageModel> messages;
  final List<StagedChatAttachment> stagedAttachments;
  final ChatMessageModel? replyingTo;
  final ChatMessageModel? editingMessage;
  final String? typingUserName;
  final bool peerIsOnline;
  final DateTime? peerLastActive;
  final String? errorMessage;

  const ChatThreadState({
    this.isLoading = true,
    this.isLoadingOlder = false,
    this.hasMoreOlder = true,
    this.messages = const [],
    this.stagedAttachments = const [],
    this.replyingTo,
    this.editingMessage,
    this.typingUserName,
    this.peerIsOnline = false,
    this.peerLastActive,
    this.errorMessage,
  });

  ChatThreadState copyWith({
    bool? isLoading,
    bool? isLoadingOlder,
    bool? hasMoreOlder,
    List<ChatMessageModel>? messages,
    List<StagedChatAttachment>? stagedAttachments,
    ChatMessageModel? replyingTo,
    bool clearReplyingTo = false,
    ChatMessageModel? editingMessage,
    bool clearEditingMessage = false,
    String? typingUserName,
    bool clearTyping = false,
    bool? peerIsOnline,
    DateTime? peerLastActive,
    String? errorMessage,
    bool clearError = false,
  }) {
    return ChatThreadState(
      isLoading: isLoading ?? this.isLoading,
      isLoadingOlder: isLoadingOlder ?? this.isLoadingOlder,
      hasMoreOlder: hasMoreOlder ?? this.hasMoreOlder,
      messages: messages ?? this.messages,
      stagedAttachments: stagedAttachments ?? this.stagedAttachments,
      replyingTo: clearReplyingTo ? null : (replyingTo ?? this.replyingTo),
      editingMessage: clearEditingMessage ? null : (editingMessage ?? this.editingMessage),
      typingUserName: clearTyping ? null : (typingUserName ?? this.typingUserName),
      peerIsOnline: peerIsOnline ?? this.peerIsOnline,
      peerLastActive: peerLastActive ?? this.peerLastActive,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

final chatThreadProvider = StateNotifierProvider.family
    .autoDispose<ChatThreadNotifier, ChatThreadState, int>((ref, convId) {
  final repo = ref.watch(messagingRepositoryProvider);
  final socket = ref.watch(messagingSocketProvider);
  final notifier = ChatThreadNotifier(ref, repo, socket, convId);
  notifier.loadInitial();
  ref.onDispose(notifier.cleanup);
  return notifier;
});

class ChatThreadNotifier extends StateNotifier<ChatThreadState> {
  final Ref _ref;
  final MessagingRepository _repo;
  final MessagingSocketService _socket;
  final int conversationId;

  StreamSubscription<Map<String, dynamic>>? _wsSub;
  Timer? _typingClearTimer;
  Timer? _typingDebounce;
  bool _sentTypingStart = false;
  int _clientSeq = 0;

  ChatThreadNotifier(this._ref, this._repo, this._socket, this.conversationId)
      : super(const ChatThreadState()) {
    _wsSub = _socket.events.listen(_handleEvent);
  }

  void cleanup() {
    _wsSub?.cancel();
    _typingClearTimer?.cancel();
    _typingDebounce?.cancel();
    if (_sentTypingStart) {
      _socket.sendEvent({'type': 'typing.stop', 'conversation_id': conversationId});
    }
  }

  void _handleEvent(Map<String, dynamic> event) {
    if (!mounted) return;
    final ev = event['event']?.toString() ?? '';

    if (ev == 'ws.reconnected') {
      syncSinceLatest();
      return;
    }

    if (ev == 'typing' && event['conversation_id'] == conversationId) {
      final myId = _ref.read(authStateProvider).user?.id;
      final uid = event['user_id'] as int?;
      if (uid == null || uid == myId) return;
      final isTyping = event['is_typing'] as bool? ?? false;
      _typingClearTimer?.cancel();
      if (isTyping) {
        state = state.copyWith(typingUserName: event['full_name']?.toString() ?? 'Someone');
        _typingClearTimer = Timer(const Duration(seconds: 4), () {
          if (mounted) state = state.copyWith(clearTyping: true);
        });
      } else {
        state = state.copyWith(clearTyping: true);
      }
      return;
    }

    if (ev == 'message.new' && event['conversation_id'] == conversationId && event['message'] is Map) {
      final incoming = ChatMessageModel.fromJson(
        Map<String, dynamic>.from(event['message'] as Map),
      );
      _upsertServerMessage(incoming);
      final myId = _ref.read(authStateProvider).user?.id;
      if (myId != null && incoming.senderId != myId) {
        state = state.copyWith(clearTyping: true);
        markRead(lastMessageId: incoming.id);
      }
      return;
    }

    if (ev == 'message.edited' && event['conversation_id'] == conversationId && event['message'] is Map) {
      final edited = ChatMessageModel.fromJson(Map<String, dynamic>.from(event['message'] as Map));
      state = state.copyWith(
        messages: state.messages.map((m) => m.id == edited.id ? edited : m).toList(),
      );
      return;
    }

    if (ev == 'message.deleted' && event['conversation_id'] == conversationId && event['message'] is Map) {
      final deleted = ChatMessageModel.fromJson(Map<String, dynamic>.from(event['message'] as Map));
      state = state.copyWith(
        messages: state.messages.map((m) => m.id == deleted.id ? deleted : m).toList(),
      );
      return;
    }

    if (ev == 'message.status' && event['conversation_id'] == conversationId) {
      final readUpTo = event['last_read_message_id'] as int? ?? 0;
      final myId = _ref.read(authStateProvider).user?.id;
      state = state.copyWith(
        messages: state.messages.map((m) {
          if (m.senderId == myId && m.id > 0 && m.id <= readUpTo) {
            return m.copyWith(deliveryStatus: 'read');
          }
          return m;
        }).toList(),
      );
    }
  }

  void _upsertServerMessage(ChatMessageModel incoming) {
    final list = [...state.messages];
    final byClientIdx = list.indexWhere((m) => m.clientMsgId == incoming.clientMsgId);
    if (byClientIdx >= 0) {
      list[byClientIdx] = incoming;
    } else {
      final byIdIdx = list.indexWhere((m) => m.id == incoming.id && incoming.id > 0);
      if (byIdIdx >= 0) {
        list[byIdIdx] = incoming;
      } else {
        list.add(incoming);
        list.sort((a, b) {
          if (a.id > 0 && b.id > 0) return a.id.compareTo(b.id);
          return a.createdAt.compareTo(b.createdAt);
        });
      }
    }
    state = state.copyWith(messages: list);
  }

  Future<void> loadInitial() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final rows = await _repo.getMessages(conversationId, limit: 30);
      if (!mounted) return;
      state = state.copyWith(
        isLoading: false,
        messages: rows,
        hasMoreOlder: rows.length >= 30,
      );
      if (rows.isNotEmpty) {
        await markRead(lastMessageId: rows.last.id);
      } else {
        await markRead();
      }
    } catch (e) {
      if (!mounted) return;
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.toString().replaceFirst('Exception: ', ''),
      );
    }
  }

  Future<void> loadOlder() async {
    if (state.isLoadingOlder || !state.hasMoreOlder || state.messages.isEmpty) return;
    final firstReal = state.messages.where((m) => m.id > 0).firstOrNull;
    if (firstReal == null) return;
    state = state.copyWith(isLoadingOlder: true);
    try {
      final older = await _repo.getMessages(
        conversationId,
        beforeId: firstReal.id,
        limit: 30,
      );
      if (!mounted) return;
      state = state.copyWith(
        isLoadingOlder: false,
        hasMoreOlder: older.length >= 30,
        messages: [...older, ...state.messages],
      );
    } catch (_) {
      if (mounted) state = state.copyWith(isLoadingOlder: false);
    }
  }

  Future<void> syncSinceLatest() async {
    final lastReal = state.messages.where((m) => m.id > 0).lastOrNull;
    if (lastReal == null) {
      await loadInitial();
      return;
    }
    try {
      final missed = await _repo.getMessages(conversationId, afterId: lastReal.id, limit: 50);
      if (!mounted || missed.isEmpty) return;
      for (final m in missed) {
        _upsertServerMessage(m);
      }
      await markRead(lastMessageId: missed.last.id);
    } catch (_) {}
  }

  Future<void> markRead({int? lastMessageId}) async {
    await _repo.markConversationRead(conversationId, lastReadMessageId: lastMessageId);
    _ref.read(messagingInboxProvider.notifier).markConversationLocallyRead(conversationId);
  }

  void onTypingChanged(String text) {
    final hasText = text.trim().isNotEmpty;
    if (hasText && !_sentTypingStart) {
      _sentTypingStart = true;
      _socket.sendEvent({'type': 'typing.start', 'conversation_id': conversationId});
    }
    _typingDebounce?.cancel();
    _typingDebounce = Timer(const Duration(seconds: 2), () {
      if (_sentTypingStart) {
        _sentTypingStart = false;
        _socket.sendEvent({'type': 'typing.stop', 'conversation_id': conversationId});
      }
    });
  }

  void setReplyTo(ChatMessageModel? msg) {
    state = state.copyWith(
      replyingTo: msg,
      clearReplyingTo: msg == null,
      clearEditingMessage: true,
    );
  }

  void setEditingMessage(ChatMessageModel? msg) {
    state = state.copyWith(
      editingMessage: msg,
      clearEditingMessage: msg == null,
      clearReplyingTo: true,
    );
  }

  Future<void> stageFile({
    required String filePath,
    required String filename,
    required bool isImage,
  }) async {
    final localId = 'att-${DateTime.now().microsecondsSinceEpoch}-${_clientSeq++}';
    final cancelToken = CancelToken();
    final item = StagedChatAttachment(
      localId: localId,
      filePath: filePath,
      filename: filename,
      isImage: isImage,
      progress: 0.05,
      isUploading: true,
      cancelToken: cancelToken,
    );
    state = state.copyWith(stagedAttachments: [...state.stagedAttachments, item]);
    await _performUpload(item);
  }

  Future<void> _performUpload(StagedChatAttachment item) async {
    try {
      final uploaded = await _repo.uploadAttachment(
        filePath: item.filePath,
        filename: item.filename,
        conversationId: conversationId,
        cancelToken: item.cancelToken,
        onProgress: (sent, total) {
          if (!mounted || total <= 0) return;
          final pct = (sent / total).clamp(0.0, 1.0);
          _updateStaged(item.localId, (cur) => cur.copyWith(progress: pct));
        },
      );
      if (!mounted) return;
      _updateStaged(
        item.localId,
        (cur) => cur.copyWith(isUploading: false, progress: 1.0, uploaded: uploaded, clearError: true),
      );
    } catch (e) {
      if (!mounted) return;
      _updateStaged(
        item.localId,
        (cur) => cur.copyWith(
          isUploading: false,
          error: e.toString().replaceFirst('Exception: ', ''),
        ),
      );
    }
  }

  Future<void> retryAttachmentUpload(String localId) async {
    final idx = state.stagedAttachments.indexWhere((a) => a.localId == localId);
    if (idx < 0) return;
    final current = state.stagedAttachments[idx];
    final fresh = current.copyWith(
      isUploading: true,
      progress: 0.05,
      clearError: true,
      cancelToken: CancelToken(),
    );
    _updateStaged(localId, (_) => fresh);
    await _performUpload(fresh);
  }

  void cancelOrRemoveAttachment(String localId) {
    final idx = state.stagedAttachments.indexWhere((a) => a.localId == localId);
    if (idx >= 0) {
      final item = state.stagedAttachments[idx];
      if (item.isUploading && !item.cancelToken.isCancelled) {
        item.cancelToken.cancel();
      }
      state = state.copyWith(
        stagedAttachments: state.stagedAttachments.where((a) => a.localId != localId).toList(),
      );
    }
  }

  void _updateStaged(
    String localId,
    StagedChatAttachment Function(StagedChatAttachment) transform,
  ) {
    state = state.copyWith(
      stagedAttachments: state.stagedAttachments
          .map((a) => a.localId == localId ? transform(a) : a)
          .toList(),
    );
  }

  Future<void> sendMessage(String rawText) async {
    final editing = state.editingMessage;
    if (editing != null) {
      final trimmed = rawText.trim();
      if (trimmed.isEmpty) return;
      try {
        final updated = await _repo.editMessage(editing.id, trimmed);
        state = state.copyWith(
          clearEditingMessage: true,
          messages: state.messages.map((m) => m.id == updated.id ? updated : m).toList(),
        );
      } catch (e) {
        state = state.copyWith(errorMessage: e.toString().replaceFirst('Exception: ', ''));
      }
      return;
    }

    final text = rawText.trim();
    final uploadedAtts = state.stagedAttachments
        .where((a) => a.uploaded != null)
        .map((a) => a.uploaded!)
        .toList();

    if (text.isEmpty && uploadedAtts.isEmpty) return;
    if (state.stagedAttachments.any((a) => a.isUploading)) {
      state = state.copyWith(errorMessage: 'Wait for attachment upload to finish.');
      return;
    }

    if (_sentTypingStart) {
      _sentTypingStart = false;
      _socket.sendEvent({'type': 'typing.stop', 'conversation_id': conversationId});
    }

    final me = _ref.read(authStateProvider).user;
    final clientMsgId = 'msg-${DateTime.now().microsecondsSinceEpoch}-${_clientSeq++}';
    final msgType = uploadedAtts.isEmpty
        ? 'text'
        : (uploadedAtts.every((a) => a.isImage) ? 'image' : 'file');

    final reply = state.replyingTo;
    final optimistic = ChatMessageModel(
      id: -(_clientSeq + 1),
      conversationId: conversationId,
      senderId: me?.id ?? 0,
      senderName: me?.fullName ?? 'You',
      senderRole: me?.role ?? 'student',
      senderAvatarUrl: me?.avatarUrl,
      clientMsgId: clientMsgId,
      messageType: msgType,
      body: text,
      replyTo: reply == null
          ? null
          : ChatReplySnippet(
              id: reply.id,
              senderId: reply.senderId,
              senderName: reply.senderName,
              body: reply.body,
              isDeleted: reply.isDeleted,
            ),
      attachments: uploadedAtts,
      createdAt: DateTime.now(),
      isLocalPending: true,
    );

    state = state.copyWith(
      messages: [...state.messages, optimistic],
      stagedAttachments: const [],
      clearReplyingTo: true,
      clearError: true,
    );

    await _sendViaRest(
      clientMsgId: clientMsgId,
      messageType: msgType,
      body: text,
      attachmentIds: uploadedAtts.map((a) => a.id).toList(),
      replyToMessageId: reply?.id,
    );
  }

  Future<void> _sendViaRest({
    required String clientMsgId,
    required String messageType,
    required String body,
    required List<int> attachmentIds,
    int? replyToMessageId,
  }) async {
    try {
      final serverMsg = await _repo.sendMessageRest(
        convId: conversationId,
        clientMsgId: clientMsgId,
        messageType: messageType,
        body: body,
        attachmentIds: attachmentIds,
        replyToMessageId: replyToMessageId,
      );
      if (!mounted) return;
      _upsertServerMessage(serverMsg);
      _ref.read(messagingInboxProvider.notifier).loadInbox(silent: true);
    } catch (e) {
      if (!mounted) return;
      state = state.copyWith(
        errorMessage: e.toString().replaceFirst('Exception: ', ''),
        messages: state.messages.map((m) {
          if (m.clientMsgId == clientMsgId) {
            return m.copyWith(isLocalPending: false, isSendFailed: true);
          }
          return m;
        }).toList(),
      );
    }
  }

  Future<void> retryFailedMessage(ChatMessageModel failedMsg) async {
    state = state.copyWith(
      clearError: true,
      messages: state.messages.map((m) {
        if (m.clientMsgId == failedMsg.clientMsgId) {
          return m.copyWith(isLocalPending: true, isSendFailed: false);
        }
        return m;
      }).toList(),
    );
    await _sendViaRest(
      clientMsgId: failedMsg.clientMsgId,
      messageType: failedMsg.messageType,
      body: failedMsg.body,
      attachmentIds: failedMsg.attachments.map((a) => a.id).toList(),
      replyToMessageId: failedMsg.replyTo?.id,
    );
  }

  Future<void> deleteMessage(ChatMessageModel msg) async {
    try {
      final deleted = await _repo.deleteMessage(msg.id);
      if (!mounted) return;
      state = state.copyWith(
        messages: state.messages.map((m) => m.id == deleted.id ? deleted : m).toList(),
      );
      _ref.read(messagingInboxProvider.notifier).loadInbox(silent: true);
    } catch (e) {
      if (mounted) {
        state = state.copyWith(errorMessage: e.toString().replaceFirst('Exception: ', ''));
      }
    }
  }

  Future<void> forwardMessage(ChatMessageModel msg, List<int> targetConvIds) async {
    await _repo.forwardMessage(msg.id, targetConvIds);
    _ref.read(messagingInboxProvider.notifier).loadInbox(silent: true);
  }
}

final incomingCallPayloadProvider = StateProvider<Map<String, dynamic>?>((ref) => null);

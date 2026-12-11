class ChatUserSummary {
  final int id;
  final String fullName;
  final String? username;
  final String role;
  final String? institution;
  final String? department;
  final String? qualification;
  final String? educationLevel;
  final String? avatarUrl;
  final bool isOnline;
  final DateTime? lastActive;
  final bool hasBlocked;
  final bool blockedBy;

  const ChatUserSummary({
    required this.id,
    required this.fullName,
    this.username,
    required this.role,
    this.institution,
    this.department,
    this.qualification,
    this.educationLevel,
    this.avatarUrl,
    this.isOnline = false,
    this.lastActive,
    this.hasBlocked = false,
    this.blockedBy = false,
  });

  ChatUserSummary copyWith({
    bool? isOnline,
    DateTime? lastActive,
    bool? hasBlocked,
    bool? blockedBy,
    String? username,
  }) {
    return ChatUserSummary(
      id: id,
      fullName: fullName,
      username: username ?? this.username,
      role: role,
      institution: institution,
      department: department,
      qualification: qualification,
      educationLevel: educationLevel,
      avatarUrl: avatarUrl,
      isOnline: isOnline ?? this.isOnline,
      lastActive: lastActive ?? this.lastActive,
      hasBlocked: hasBlocked ?? this.hasBlocked,
      blockedBy: blockedBy ?? this.blockedBy,
    );
  }

  factory ChatUserSummary.fromJson(Map<String, dynamic> json) {
    return ChatUserSummary(
      id: json['id'] as int,
      fullName: json['full_name']?.toString() ?? 'User',
      username: json['username']?.toString(),
      role: json['role']?.toString() ?? 'student',
      institution: json['institution']?.toString(),
      department: json['department']?.toString(),
      qualification: json['qualification']?.toString(),
      educationLevel: json['education_level']?.toString(),
      avatarUrl: json['avatar_url']?.toString(),
      isOnline: json['is_online'] as bool? ?? false,
      lastActive: json['last_active'] != null
          ? DateTime.tryParse(json['last_active'].toString())
          : null,
      hasBlocked: json['has_blocked'] as bool? ?? false,
      blockedBy: json['blocked_by'] as bool? ?? false,
    );
  }

  String get roleDisplay => role.toLowerCase() == 'teacher'
      ? 'Teacher'
      : (role.toLowerCase() == 'admin' ? 'Admin' : 'Student');
}

class MessagingPrivacySettings {
  final bool allowEmailDiscovery;
  final bool allowPhoneDiscovery;
  final bool allowMessageRequests;
  final bool showOnlineStatus;
  final bool notifyMessages;
  final bool pushConfigured;

  const MessagingPrivacySettings({
    this.allowEmailDiscovery = false,
    this.allowPhoneDiscovery = false,
    this.allowMessageRequests = true,
    this.showOnlineStatus = true,
    this.notifyMessages = true,
    this.pushConfigured = false,
  });

  MessagingPrivacySettings copyWith({
    bool? allowEmailDiscovery,
    bool? allowPhoneDiscovery,
    bool? allowMessageRequests,
    bool? showOnlineStatus,
    bool? notifyMessages,
    bool? pushConfigured,
  }) {
    return MessagingPrivacySettings(
      allowEmailDiscovery: allowEmailDiscovery ?? this.allowEmailDiscovery,
      allowPhoneDiscovery: allowPhoneDiscovery ?? this.allowPhoneDiscovery,
      allowMessageRequests: allowMessageRequests ?? this.allowMessageRequests,
      showOnlineStatus: showOnlineStatus ?? this.showOnlineStatus,
      notifyMessages: notifyMessages ?? this.notifyMessages,
      pushConfigured: pushConfigured ?? this.pushConfigured,
    );
  }

  factory MessagingPrivacySettings.fromJson(Map<String, dynamic> json) {
    return MessagingPrivacySettings(
      allowEmailDiscovery: json['allow_email_discovery'] as bool? ?? false,
      allowPhoneDiscovery: json['allow_phone_discovery'] as bool? ?? false,
      allowMessageRequests: json['allow_message_requests'] as bool? ?? true,
      showOnlineStatus: json['show_online_status'] as bool? ?? true,
      notifyMessages: json['notify_messages'] as bool? ?? true,
      pushConfigured: json['push_configured'] as bool? ?? false,
    );
  }
}

class ChatAttachmentModel {
  final int id;
  final String originalFilename;
  final String mimeType;
  final int fileSize;
  final String attachmentType;
  final String downloadUrl;
  final DateTime? createdAt;

  const ChatAttachmentModel({
    required this.id,
    required this.originalFilename,
    required this.mimeType,
    required this.fileSize,
    required this.attachmentType,
    required this.downloadUrl,
    this.createdAt,
  });

  factory ChatAttachmentModel.fromJson(Map<String, dynamic> json) {
    return ChatAttachmentModel(
      id: json['id'] as int,
      originalFilename: json['original_filename']?.toString() ?? 'file',
      mimeType: json['mime_type']?.toString() ?? 'application/octet-stream',
      fileSize: json['file_size'] as int? ?? 0,
      attachmentType: json['attachment_type']?.toString() ?? 'document',
      downloadUrl: json['download_url']?.toString() ?? '',
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
    );
  }

  bool get isImage => attachmentType == 'image';

  String get formattedSize {
    if (fileSize < 1024) return '$fileSize B';
    if (fileSize < 1024 * 1024) return '${(fileSize / 1024).toStringAsFixed(1)} KB';
    return '${(fileSize / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}

class ChatReplySnippet {
  final int id;
  final int senderId;
  final String senderName;
  final String body;
  final bool isDeleted;

  const ChatReplySnippet({
    required this.id,
    required this.senderId,
    required this.senderName,
    required this.body,
    this.isDeleted = false,
  });

  factory ChatReplySnippet.fromJson(Map<String, dynamic> json) {
    return ChatReplySnippet(
      id: json['id'] as int,
      senderId: json['sender_id'] as int,
      senderName: json['sender_name']?.toString() ?? 'User',
      body: json['body']?.toString() ?? '',
      isDeleted: json['is_deleted'] as bool? ?? false,
    );
  }
}

class ChatMessageModel {
  final int id;
  final int conversationId;
  final int senderId;
  final String senderName;
  final String senderRole;
  final String? senderAvatarUrl;
  final String clientMsgId;
  final String messageType;
  final String body;
  final ChatReplySnippet? replyTo;
  final String? forwardedFromName;
  final bool isEdited;
  final DateTime? editedAt;
  final bool isDeleted;
  final String deliveryStatus;
  final List<ChatAttachmentModel> attachments;
  final DateTime createdAt;
  final bool isLocalPending;
  final bool isSendFailed;

  const ChatMessageModel({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.senderName,
    required this.senderRole,
    this.senderAvatarUrl,
    required this.clientMsgId,
    required this.messageType,
    required this.body,
    this.replyTo,
    this.forwardedFromName,
    this.isEdited = false,
    this.editedAt,
    this.isDeleted = false,
    this.deliveryStatus = 'sent',
    this.attachments = const [],
    required this.createdAt,
    this.isLocalPending = false,
    this.isSendFailed = false,
  });

  ChatMessageModel copyWith({
    int? id,
    String? body,
    bool? isEdited,
    DateTime? editedAt,
    bool? isDeleted,
    String? deliveryStatus,
    List<ChatAttachmentModel>? attachments,
    bool? isLocalPending,
    bool? isSendFailed,
  }) {
    return ChatMessageModel(
      id: id ?? this.id,
      conversationId: conversationId,
      senderId: senderId,
      senderName: senderName,
      senderRole: senderRole,
      senderAvatarUrl: senderAvatarUrl,
      clientMsgId: clientMsgId,
      messageType: messageType,
      body: body ?? this.body,
      replyTo: replyTo,
      forwardedFromName: forwardedFromName,
      isEdited: isEdited ?? this.isEdited,
      editedAt: editedAt ?? this.editedAt,
      isDeleted: isDeleted ?? this.isDeleted,
      deliveryStatus: deliveryStatus ?? this.deliveryStatus,
      attachments: attachments ?? this.attachments,
      createdAt: createdAt,
      isLocalPending: isLocalPending ?? this.isLocalPending,
      isSendFailed: isSendFailed ?? this.isSendFailed,
    );
  }

  factory ChatMessageModel.fromJson(Map<String, dynamic> json) {
    final rawAtts = json['attachments'] as List<dynamic>? ?? const [];
    return ChatMessageModel(
      id: json['id'] as int,
      conversationId: json['conversation_id'] as int,
      senderId: json['sender_id'] as int,
      senderName: json['sender_name']?.toString() ?? 'User',
      senderRole: json['sender_role']?.toString() ?? 'student',
      senderAvatarUrl: json['sender_avatar_url']?.toString(),
      clientMsgId: json['client_msg_id']?.toString() ?? '',
      messageType: json['message_type']?.toString() ?? 'text',
      body: json['body']?.toString() ?? '',
      replyTo: json['reply_to'] is Map
          ? ChatReplySnippet.fromJson(Map<String, dynamic>.from(json['reply_to'] as Map))
          : null,
      forwardedFromName: json['forwarded_from_name']?.toString(),
      isEdited: json['is_edited'] as bool? ?? false,
      editedAt: json['edited_at'] != null
          ? DateTime.tryParse(json['edited_at'].toString())
          : null,
      isDeleted: json['is_deleted'] as bool? ?? false,
      deliveryStatus: json['delivery_status']?.toString() ?? 'sent',
      attachments: rawAtts
          .map((e) => ChatAttachmentModel.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? '') ?? DateTime.now(),
    );
  }
}

class ConversationSummaryModel {
  final int id;
  final String kind;
  final String? title;
  final String? description;
  final int? courseId;
  final ChatUserSummary? peer;
  final int participantsCount;
  final String requestStatus;
  final String peerRequestStatus;
  final bool isPinned;
  final bool isMuted;
  final bool isArchived;
  final int unreadCount;
  final int? lastMessageId;
  final String? lastMessagePreview;
  final int? lastMessageSenderId;
  final String? lastMessageDeliveryStatus;
  final DateTime? lastMessageAt;
  final DateTime? updatedAt;

  const ConversationSummaryModel({
    required this.id,
    required this.kind,
    this.title,
    this.description,
    this.courseId,
    this.peer,
    this.participantsCount = 2,
    this.requestStatus = 'accepted',
    this.peerRequestStatus = 'accepted',
    this.isPinned = false,
    this.isMuted = false,
    this.isArchived = false,
    this.unreadCount = 0,
    this.lastMessageId,
    this.lastMessagePreview,
    this.lastMessageSenderId,
    this.lastMessageDeliveryStatus,
    this.lastMessageAt,
    this.updatedAt,
  });

  String get displayTitle {
    if (kind == 'group') return title?.isNotEmpty == true ? title! : 'Class Group';
    return peer?.fullName ?? title ?? 'Conversation';
  }

  String get displayRole {
    if (kind == 'group') return 'Class Group ($participantsCount)';
    return peer?.roleDisplay ?? 'Student';
  }

  ConversationSummaryModel copyWith({
    ChatUserSummary? peer,
    String? requestStatus,
    String? peerRequestStatus,
    bool? isPinned,
    bool? isMuted,
    bool? isArchived,
    int? unreadCount,
    int? lastMessageId,
    String? lastMessagePreview,
    int? lastMessageSenderId,
    String? lastMessageDeliveryStatus,
    DateTime? lastMessageAt,
  }) {
    return ConversationSummaryModel(
      id: id,
      kind: kind,
      title: title,
      description: description,
      courseId: courseId,
      peer: peer ?? this.peer,
      participantsCount: participantsCount,
      requestStatus: requestStatus ?? this.requestStatus,
      peerRequestStatus: peerRequestStatus ?? this.peerRequestStatus,
      isPinned: isPinned ?? this.isPinned,
      isMuted: isMuted ?? this.isMuted,
      isArchived: isArchived ?? this.isArchived,
      unreadCount: unreadCount ?? this.unreadCount,
      lastMessageId: lastMessageId ?? this.lastMessageId,
      lastMessagePreview: lastMessagePreview ?? this.lastMessagePreview,
      lastMessageSenderId: lastMessageSenderId ?? this.lastMessageSenderId,
      lastMessageDeliveryStatus: lastMessageDeliveryStatus ?? this.lastMessageDeliveryStatus,
      lastMessageAt: lastMessageAt ?? this.lastMessageAt,
      updatedAt: updatedAt,
    );
  }

  factory ConversationSummaryModel.fromJson(Map<String, dynamic> json) {
    return ConversationSummaryModel(
      id: json['id'] as int,
      kind: json['kind']?.toString() ?? 'direct',
      title: json['title']?.toString(),
      description: json['description']?.toString(),
      courseId: json['course_id'] as int?,
      peer: json['peer'] is Map
          ? ChatUserSummary.fromJson(Map<String, dynamic>.from(json['peer'] as Map))
          : null,
      participantsCount: json['participants_count'] as int? ?? 2,
      requestStatus: json['request_status']?.toString() ?? 'accepted',
      peerRequestStatus: json['peer_request_status']?.toString() ?? 'accepted',
      isPinned: json['is_pinned'] as bool? ?? false,
      isMuted: json['is_muted'] as bool? ?? false,
      isArchived: json['is_archived'] as bool? ?? false,
      unreadCount: json['unread_count'] as int? ?? 0,
      lastMessageId: json['last_message_id'] as int?,
      lastMessagePreview: json['last_message_preview']?.toString(),
      lastMessageSenderId: json['last_message_sender_id'] as int?,
      lastMessageDeliveryStatus: json['last_message_delivery_status']?.toString(),
      lastMessageAt: json['last_message_at'] != null
          ? DateTime.tryParse(json['last_message_at'].toString())
          : null,
      updatedAt: json['updated_at'] != null
          ? DateTime.tryParse(json['updated_at'].toString())
          : null,
    );
  }
}

class InAppNotificationModel {
  final int id;
  final String kind;
  final String title;
  final String body;
  final int? conversationId;
  final int? senderId;
  final bool isRead;
  final DateTime createdAt;

  const InAppNotificationModel({
    required this.id,
    required this.kind,
    required this.title,
    required this.body,
    this.conversationId,
    this.senderId,
    this.isRead = false,
    required this.createdAt,
  });

  InAppNotificationModel copyWith({bool? isRead}) {
    return InAppNotificationModel(
      id: id,
      kind: kind,
      title: title,
      body: body,
      conversationId: conversationId,
      senderId: senderId,
      isRead: isRead ?? this.isRead,
      createdAt: createdAt,
    );
  }

  factory InAppNotificationModel.fromJson(Map<String, dynamic> json) {
    return InAppNotificationModel(
      id: json['id'] as int,
      kind: json['kind']?.toString() ?? 'message',
      title: json['title']?.toString() ?? 'Notification',
      body: json['body']?.toString() ?? '',
      conversationId: json['conversation_id'] as int?,
      senderId: json['sender_id'] as int?,
      isRead: json['is_read'] as bool? ?? false,
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? '') ?? DateTime.now(),
    );
  }
}

class MessagingSummaryModel {
  final int totalUnreadMessages;
  final int pendingRequestsCount;
  final int unreadNotificationsCount;
  final bool pushConfigured;

  const MessagingSummaryModel({
    this.totalUnreadMessages = 0,
    this.pendingRequestsCount = 0,
    this.unreadNotificationsCount = 0,
    this.pushConfigured = false,
  });

  int get totalBadgeCount => totalUnreadMessages + pendingRequestsCount;

  factory MessagingSummaryModel.fromJson(Map<String, dynamic> json) {
    return MessagingSummaryModel(
      totalUnreadMessages: json['total_unread_messages'] as int? ?? 0,
      pendingRequestsCount: json['pending_requests_count'] as int? ?? 0,
      unreadNotificationsCount: json['unread_notifications_count'] as int? ?? 0,
      pushConfigured: json['push_configured'] as bool? ?? false,
    );
  }
}

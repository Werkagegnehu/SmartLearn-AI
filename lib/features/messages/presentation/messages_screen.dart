import 'package:flutter/material.dart';
import 'package:smartlearn_ai/features/groups/presentation/study_groups_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:smartlearn_ai/core/constants/app_colors.dart';
import 'package:smartlearn_ai/core/localization/app_localizations.dart';
import 'package:smartlearn_ai/core/theme/app_palette.dart';
import 'package:smartlearn_ai/core/widgets/user_avatar.dart';
import 'package:smartlearn_ai/features/auth/presentation/auth_provider.dart';
import 'package:smartlearn_ai/features/messages/data/messaging_models.dart';
import 'package:smartlearn_ai/features/messages/presentation/chat_screen.dart';
import 'package:smartlearn_ai/features/messages/presentation/find_connect_screen.dart';
import 'package:smartlearn_ai/features/messages/presentation/messaging_provider.dart';
import 'package:smartlearn_ai/features/messages/presentation/notifications_privacy_sheets.dart';

class MessagesScreen extends ConsumerStatefulWidget {
  const MessagesScreen({super.key});

  @override
  ConsumerState<MessagesScreen> createState() => _MessagesScreenState();
}

class _MessagesScreenState extends ConsumerState<MessagesScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  bool _showSearch = false;

  static const List<({String id, String key})> _tabs = [
    (id: 'all', key: 'all_tab'),
    (id: 'unread', key: 'unread_tab'),
    (id: 'students', key: 'students_tab'),
    (id: 'teachers', key: 'teachers_tab'),
  ];

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _openConversationById(int conversationId) async {
    final notifier = ref.read(messagingInboxProvider.notifier);
    await notifier.loadInbox(silent: true);
    if (!mounted) return;
    final state = ref.read(messagingInboxProvider);
    final match = state.conversations.where((c) => c.id == conversationId).firstOrNull;
    if (match != null) {
      await _openChat(match);
      return;
    }
    // Check pending requests tab if it came from a message request notification
    final repoList = await ref
        .read(messagingInboxProvider.notifier)
        .setTab('requests')
        .then((_) => ref.read(messagingInboxProvider).conversations);
    if (!mounted) return;
    final reqMatch = repoList.where((c) => c.id == conversationId).firstOrNull;
    if (reqMatch != null) {
      await _openChat(reqMatch);
    }
  }

  Future<void> _openChat(ConversationSummaryModel conv) async {
    ref.read(messagingInboxProvider.notifier).upsertConversation(conv);
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ChatScreen(conversation: conv)),
    );
    if (mounted) {
      ref.read(messagingInboxProvider.notifier).loadInbox(silent: true);
      ref.read(messagingInboxProvider.notifier).loadSummary();
    }
  }

  void _openFindConnect() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => FindConnectScreen(
          onConversationStarted: (conv) => _openChat(conv),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final inbox = ref.watch(messagingInboxProvider);
    final me = ref.watch(authStateProvider).user;

    return Scaffold(
      backgroundColor: p.bgTop,
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: p.isDark
                ? const [Color(0xFF081432), Color(0xFF040814)]
                : const [Color(0xFFF6F8FC), Color(0xFFEEF2F8)],
          ),
        ),
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              _buildHeader(inbox),
              if (_showSearch) _buildSingleSearchBar(),
              _buildTabsRow(inbox),
              if (inbox.summary.pendingRequestsCount > 0 && inbox.activeTab != 'requests')
                _buildRequestsBanner(inbox.summary.pendingRequestsCount),
              if (inbox.errorMessage != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: AppColors.error.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.error.withValues(alpha: 0.45)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.wifi_off_rounded, color: Colors.redAccent, size: 16),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            inbox.errorMessage!,
                            style: TextStyle(
                              color: p.isDark ? Colors.white : const Color(0xFF991B1B),
                              fontSize: 12,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () => ref.read(messagingInboxProvider.notifier).loadInbox(),
                          child: Text(context.tr('retry'), style: TextStyle(color: p.accent)),
                        ),
                      ],
                    ),
                  ),
                ),
              Expanded(
                child: RefreshIndicator(
                  color: p.accent,
                  backgroundColor: p.card,
                  onRefresh: () async {
                    await ref.read(messagingInboxProvider.notifier).loadInbox();
                    await ref.read(messagingInboxProvider.notifier).loadSummary();
                  },
                  child: inbox.isLoading && inbox.conversations.isEmpty
                      ? Center(child: CircularProgressIndicator(color: p.accent))
                      : inbox.conversations.isEmpty
                          ? _buildEmptyState(inbox.activeTab)
                          : ListView.separated(
                              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                              itemCount: inbox.conversations.length,
                              separatorBuilder: (_, __) => const SizedBox(height: 10),
                              itemBuilder: (_, idx) => _buildConversationCard(
                                inbox.conversations[idx],
                                currentUserId: me?.id,
                              ),
                            ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(MessagingInboxState inbox) {
    final p = AppPalette.of(context);
    final unreadNotifs = inbox.summary.unreadNotificationsCount;
    final compactIconStyle = IconButton.styleFrom(
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      minimumSize: const Size(36, 40),
      padding: const EdgeInsets.all(6),
    );

    return Padding(
      key: const Key('messages_header'),
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFF2563EB), Color(0xFF00E5FF)]),
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: p.accent.withValues(alpha: p.isDark ? 0.25 : 0.16),
                  blurRadius: 10,
                ),
              ],
            ),
            child: const Icon(Icons.forum_rounded, color: Colors.white, size: 19),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  context.tr('messages'),
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(
                    color: p.textPrimary,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 4),
          IconButton(
            style: compactIconStyle,
            tooltip: context.tr('search_messages'),
            onPressed: () {
              setState(() {
                _showSearch = !_showSearch;
                if (!_showSearch && _searchCtrl.text.isNotEmpty) {
                  _searchCtrl.clear();
                  ref.read(messagingInboxProvider.notifier).setSearchQuery('');
                }
              });
            },
            icon: Icon(
              _showSearch ? Icons.close_rounded : Icons.search_rounded,
              color: p.textPrimary,
              size: 21,
            ),
          ),
          IconButton(
            style: compactIconStyle,
            tooltip: 'Private Study Groups',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const StudyGroupsScreen()),
              );
            },
            icon: Icon(Icons.groups_rounded, color: p.accent, size: 21),
          ),
          IconButton(
            style: compactIconStyle,
            tooltip: context.tr('new_conversation'),
            onPressed: _openFindConnect,
            icon: Icon(Icons.edit_square, color: p.accent, size: 21),
          ),
          Stack(
            clipBehavior: Clip.none,
            children: [
              IconButton(
                style: compactIconStyle,
                tooltip: context.tr('notifications'),
                onPressed: () => showNotificationsCenterSheet(
                  context,
                  ref,
                  onOpenConversation: _openConversationById,
                ),
                icon: Icon(Icons.notifications_none_rounded, color: p.textPrimary, size: 21),
              ),
              if (unreadNotifs > 0)
                Positioned(
                  right: 3,
                  top: 3,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                    decoration: BoxDecoration(
                      color: const Color(0xFF8B5CF6),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      unreadNotifs > 99 ? '99+' : '$unreadNotifs',
                      style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
            ],
          ),
          IconButton(
            style: compactIconStyle,
            tooltip: context.tr('privacy_safety'),
            onPressed: () => showMessagingPrivacySheet(context, ref),
            icon: Icon(Icons.tune_rounded, color: p.textMuted, size: 20),
          ),
        ],
      ),
    );
  }

  Widget _buildSingleSearchBar() {
    final p = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: TextField(
        controller: _searchCtrl,
        onChanged: (v) => ref.read(messagingInboxProvider.notifier).setSearchQuery(v),
        style: TextStyle(color: p.textPrimary, fontSize: 14),
        decoration: InputDecoration(
          hintText: context.tr('search_conversations_hint'),
          hintStyle: TextStyle(color: p.textMuted, fontSize: 13.5),
          prefixIcon: Icon(Icons.search_rounded, color: p.accent, size: 20),
          suffixIcon: _searchCtrl.text.isNotEmpty
              ? IconButton(
                  icon: Icon(Icons.clear_rounded, color: p.textMuted, size: 18),
                  onPressed: () {
                    _searchCtrl.clear();
                    ref.read(messagingInboxProvider.notifier).setSearchQuery('');
                  },
                )
              : null,
          filled: true,
          fillColor: p.card,
          contentPadding: const EdgeInsets.symmetric(vertical: 11),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide(color: p.border),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide(color: p.border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide(color: p.accent, width: 1.4),
          ),
        ),
      ),
    );
  }

  Widget _buildTabsRow(MessagingInboxState inbox) {
    final p = AppPalette.of(context);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 10),
      child: Row(
        children: [
          ..._tabs.map((t) {
            final selected = inbox.activeTab == t.id;
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: GestureDetector(
                onTap: () => ref.read(messagingInboxProvider.notifier).setTab(t.id),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
                  decoration: BoxDecoration(
                    gradient: selected
                        ? const LinearGradient(colors: [Color(0xFF2563EB), Color(0xFF7C3AED)])
                        : null,
                    color: selected ? null : p.card,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: selected ? p.accent : p.border,
                    ),
                  ),
                  child: Text(
                    context.tr(t.key),
                    style: TextStyle(
                      color: selected ? Colors.white : p.textMuted,
                      fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                      fontSize: 13,
                    ),
                  ),
                ),
              ),
            );
          }),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: GestureDetector(
              onTap: () => ref.read(messagingInboxProvider.notifier).setTab('requests'),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
                decoration: BoxDecoration(
                  color: inbox.activeTab == 'requests' ? p.electricBlue : p.card,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: inbox.activeTab == 'requests' ? p.accent : p.border,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      context.tr('requests_tab'),
                      style: TextStyle(
                        color: inbox.activeTab == 'requests' ? Colors.white : p.textMuted,
                        fontWeight: inbox.activeTab == 'requests' ? FontWeight.bold : FontWeight.w500,
                        fontSize: 13,
                      ),
                    ),
                    if (inbox.summary.pendingRequestsCount > 0) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                        decoration: BoxDecoration(
                          color: p.accent,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '${inbox.summary.pendingRequestsCount}',
                          style: TextStyle(
                            color: p.isDark ? const Color(0xFF040814) : Colors.white,
                            fontSize: 10.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          GestureDetector(
            onTap: () => ref.read(messagingInboxProvider.notifier).setTab('archived'),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
              decoration: BoxDecoration(
                color: inbox.activeTab == 'archived' ? p.cardElevated : p.card,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: inbox.activeTab == 'archived' ? p.accent : p.border,
                ),
              ),
              child: Text(
                context.tr('archived_tab'),
                style: TextStyle(
                  color: inbox.activeTab == 'archived' ? p.textPrimary : p.textMuted,
                  fontWeight: inbox.activeTab == 'archived' ? FontWeight.bold : FontWeight.w500,
                  fontSize: 13,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRequestsBanner(int count) {
    final p = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => ref.read(messagingInboxProvider.notifier).setTab('requests'),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: p.isDark ? const Color(0xFF0E1E44) : const Color(0xFFE0F2FE),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: p.accent.withValues(alpha: 0.45)),
          ),
          child: Row(
            children: [
              Icon(Icons.mark_email_unread_outlined, color: p.accent, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  count == 1
                      ? context.tr('pending_msg_requests_one')
                      : context.tr('pending_msg_requests_many', {'count': '$count'}),
                  style: TextStyle(color: p.textPrimary, fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: p.accent),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(String activeTab) {
    final p = AppPalette.of(context);
    final tabLabel = switch (activeTab) {
      'unread' => context.tr('unread_tab'),
      'students' => context.tr('students_tab'),
      'teachers' => context.tr('teachers_tab'),
      'requests' => context.tr('requests_tab'),
      'archived' => context.tr('archived_tab'),
      _ => context.tr('all_tab'),
    };
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        const SizedBox(height: 64),
        Center(
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 28),
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: p.isDark ? const Color(0xFF0B1633).withValues(alpha: 0.85) : p.card,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: p.border),
              boxShadow: p.isDark
                  ? null
                  : [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.04),
                        blurRadius: 14,
                        offset: const Offset(0, 4),
                      ),
                    ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 68,
                  height: 68,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(
                      colors: [Color(0xFF2563EB), Color(0xFF7C3AED)],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: p.accent.withValues(alpha: 0.25),
                        blurRadius: 18,
                      ),
                    ],
                  ),
                  child: const Icon(Icons.forum_outlined, color: Colors.white, size: 32),
                ),
                const SizedBox(height: 18),
                Text(
                  activeTab == 'all'
                      ? context.tr('start_conv_empty')
                      : context.tr('no_conv_in_tab', {'tab': tabLabel}),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: p.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  context.tr('search_qr_invite_desc'),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: p.textMuted, fontSize: 12.5, height: 1.4),
                ),
                const SizedBox(height: 20),
                ElevatedButton.icon(
                  onPressed: _openFindConnect,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2563EB),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  icon: const Icon(Icons.person_search_rounded, size: 19),
                  label: Text(context.tr('find_and_connect'), style: const TextStyle(fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildConversationCard(ConversationSummaryModel conv, {required int? currentUserId}) {
    final p = AppPalette.of(context);
    final isTeacher = conv.peer?.role == 'teacher';
    final isGroup = conv.kind == 'group';
    final roleBg = isGroup
        ? const Color(0xFF2563EB)
        : (isTeacher ? const Color(0xFF7C3AED) : const Color(0xFF0891B2));
    final initial = conv.displayTitle.isNotEmpty ? conv.displayTitle[0].toUpperCase() : 'S';

    String timestampText = '';
    final ts = conv.lastMessageAt ?? conv.updatedAt;
    if (ts != null) {
      final local = ts.toLocal();
      final now = DateTime.now();
      if (local.year == now.year && local.month == now.month && local.day == now.day) {
        timestampText = DateFormat('h:mm a').format(local);
      } else {
        timestampText = DateFormat('MMM d').format(local);
      }
    }

    final showOutgoingReceipt =
        currentUserId != null && conv.lastMessageSenderId == currentUserId && conv.lastMessageId != null;

    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () => _openChat(conv),
      onLongPress: () => _showConversationActions(conv),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: conv.isPinned
              ? (p.isDark ? const Color(0xFF0F1E42) : const Color(0xFFF0F7FF))
              : p.card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: conv.unreadCount > 0
                ? p.accent.withValues(alpha: 0.5)
                : (conv.isPinned
                    ? p.electricBlue.withValues(alpha: 0.4)
                    : p.border),
          ),
        ),
        child: Row(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                isGroup
                    ? CircleAvatar(
                        radius: 25,
                        backgroundColor: roleBg.withValues(alpha: p.isDark ? 0.28 : 0.14),
                        child: Icon(Icons.groups_rounded, color: p.accent, size: 24),
                      )
                    : SmartUserAvatar(
                        avatarUrl: conv.peer?.avatarUrl,
                        fullName: conv.displayTitle.isNotEmpty ? conv.displayTitle : initial,
                        size: 50,
                        backgroundColor: roleBg.withValues(alpha: p.isDark ? 0.28 : 0.14),
                        textColor: p.isDark ? Colors.white : roleBg,
                        fontSize: 18,
                      ),
                if (conv.peer?.isOnline == true)
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: Container(
                      width: 13,
                      height: 13,
                      decoration: BoxDecoration(
                        color: const Color(0xFF22C55E),
                        shape: BoxShape.circle,
                        border: Border.all(color: p.card, width: 2),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          conv.displayTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: p.textPrimary,
                            fontWeight: FontWeight.w700,
                            fontSize: 14.5,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: roleBg.withValues(alpha: p.isDark ? 0.22 : 0.12),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: roleBg.withValues(alpha: 0.45)),
                        ),
                        child: Text(
                          context.trLabel(conv.displayRole),
                          style: TextStyle(
                            color: p.isDark ? Colors.white : roleBg,
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      if (showOutgoingReceipt) ...[
                        Icon(
                          conv.lastMessageDeliveryStatus == 'sent'
                              ? Icons.done_rounded
                              : Icons.done_all_rounded,
                          size: 15,
                          color: conv.lastMessageDeliveryStatus == 'read'
                              ? p.accent
                              : p.textMuted,
                        ),
                        const SizedBox(width: 4),
                      ],
                      Expanded(
                        child: Text(
                          conv.requestStatus == 'pending'
                              ? context.tr('pending_message_request')
                              : (conv.peerRequestStatus == 'pending'
                                  ? context.tr('request_sent_preview', {
                                      'preview': conv.lastMessagePreview ?? context.tr('tap_to_chat'),
                                    })
                                  : (conv.lastMessagePreview?.isNotEmpty == true
                                      ? conv.lastMessagePreview!
                                      : context.tr('no_messages_yet'))),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: conv.unreadCount > 0 ? p.textPrimary : p.textMuted,
                            fontSize: 12.5,
                            fontWeight: conv.unreadCount > 0 ? FontWeight.w600 : FontWeight.normal,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  timestampText,
                  style: TextStyle(
                    color: conv.unreadCount > 0 ? p.accent : p.textMuted,
                    fontSize: 11,
                    fontWeight: conv.unreadCount > 0 ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (conv.isPinned)
                      Padding(
                        padding: const EdgeInsets.only(right: 4),
                        child: Icon(Icons.push_pin_rounded, size: 13, color: p.accent),
                      ),
                    if (conv.isMuted)
                      Padding(
                        padding: const EdgeInsets.only(right: 4),
                        child: Icon(Icons.volume_off_rounded, size: 13, color: p.textMuted),
                      ),
                    if (conv.unreadCount > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFF00E5FF), Color(0xFF2563EB)],
                          ),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '${conv.unreadCount}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      )
                    else
                      InkWell(
                        onTap: () => _showConversationActions(conv),
                        child: Icon(Icons.more_horiz_rounded, color: p.textMuted, size: 18),
                      ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showConversationActions(ConversationSummaryModel conv) {
    final p = AppPalette.of(context);
    final notifier = ref.read(messagingInboxProvider.notifier);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: p.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            ListTile(
              leading: Icon(
                conv.isPinned ? Icons.push_pin_outlined : Icons.push_pin_rounded,
                color: p.accent,
              ),
              title: Text(
                conv.isPinned ? ctx.tr('unpin_conversation') : ctx.tr('pin_conversation'),
                style: TextStyle(color: p.textPrimary),
              ),
              onTap: () async {
                Navigator.pop(ctx);
                await notifier.togglePin(conv);
              },
            ),
            ListTile(
              leading: Icon(
                conv.isMuted ? Icons.notifications_active_outlined : Icons.volume_off_rounded,
                color: p.purple,
              ),
              title: Text(
                conv.isMuted ? ctx.tr('unmute_notifications') : ctx.tr('mute_notifications'),
                style: TextStyle(color: p.textPrimary),
              ),
              onTap: () async {
                Navigator.pop(ctx);
                await notifier.toggleMute(conv);
              },
            ),
            ListTile(
              leading: Icon(
                conv.isArchived ? Icons.unarchive_outlined : Icons.archive_outlined,
                color: p.electricBlue,
              ),
              title: Text(
                conv.isArchived ? ctx.tr('unarchive_conversation') : ctx.tr('archive_conversation'),
                style: TextStyle(color: p.textPrimary),
              ),
              onTap: () async {
                Navigator.pop(ctx);
                await notifier.toggleArchive(conv);
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent),
              title: Text(ctx.tr('delete_conversation'), style: const TextStyle(color: Colors.redAccent)),
              onTap: () async {
                Navigator.pop(ctx);
                await notifier.deleteConversation(conv.id);
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

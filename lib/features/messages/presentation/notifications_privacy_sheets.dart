import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:smartlearn_ai/core/localization/app_localizations.dart';
import 'package:smartlearn_ai/core/theme/app_palette.dart';
import 'package:smartlearn_ai/features/messages/data/messaging_models.dart';
import 'package:smartlearn_ai/features/messages/data/messaging_repository.dart';
import 'package:smartlearn_ai/features/messages/presentation/messaging_provider.dart';

Future<void> showNotificationsCenterSheet(
  BuildContext context,
  WidgetRef ref, {
  required Future<void> Function(int conversationId) onOpenConversation,
}) {
  ref.read(messagingInboxProvider.notifier).loadNotifications();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _NotificationsCenterSheet(onOpenConversation: onOpenConversation),
  );
}

class _NotificationsCenterSheet extends ConsumerWidget {
  final Future<void> Function(int conversationId) onOpenConversation;

  const _NotificationsCenterSheet({required this.onOpenConversation});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = AppPalette.of(context);
    final inboxState = ref.watch(messagingInboxProvider);
    final notifications = inboxState.notifications;
    final pushConfigured = inboxState.summary.pushConfigured;

    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.78),
      padding: EdgeInsets.fromLTRB(18, 14, 18, MediaQuery.of(context).padding.bottom + 16),
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        border: Border(top: BorderSide(color: p.accent, width: 1.2)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 42,
            height: 4,
            decoration: BoxDecoration(
              color: p.isDark ? Colors.white24 : const Color(0xFFCBD5E1),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Icon(Icons.notifications_active_outlined, color: p.accent),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  context.tr('notifications_center'),
                  style: TextStyle(color: p.textPrimary, fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ),
              if (notifications.any((n) => !n.isRead))
                TextButton(
                  onPressed: () => ref.read(messagingInboxProvider.notifier).markAllNotificationsRead(),
                  child: Text(
                    context.tr('mark_all_read'),
                    style: TextStyle(color: p.accent, fontSize: 12.5),
                  ),
                ),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: Icon(Icons.close, color: p.textMuted),
              ),
            ],
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: p.inputFill,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: (pushConfigured
                        ? (p.isDark ? Colors.greenAccent : const Color(0xFF059669))
                        : p.border)
                    .withValues(alpha: 0.55),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  pushConfigured ? Icons.cloud_done_outlined : Icons.bolt_rounded,
                  color: pushConfigured
                      ? (p.isDark ? Colors.greenAccent : const Color(0xFF059669))
                      : p.accent,
                  size: 16,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    pushConfigured
                        ? context.tr('fcm_live_active')
                        : context.tr('ws_live_active'),
                    style: TextStyle(color: p.textSecondary, fontSize: 11.5),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Flexible(
            child: notifications.isEmpty
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 36),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.notifications_none_rounded, size: 42, color: p.textMuted),
                        const SizedBox(height: 10),
                        Text(
                          context.tr('no_msg_notifications'),
                          style: TextStyle(color: p.textMuted, fontSize: 13.5),
                        ),
                      ],
                    ),
                  )
                : ListView.separated(
                    shrinkWrap: true,
                    itemCount: notifications.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (_, idx) {
                      final n = notifications[idx];
                      return InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () async {
                          await ref.read(messagingInboxProvider.notifier).markNotificationRead(n.id);
                          if (context.mounted) Navigator.pop(context);
                          if (n.conversationId != null) {
                            await onOpenConversation(n.conversationId!);
                          }
                        },
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: n.isRead
                                ? p.inputFill
                                : (p.isDark ? const Color(0xFF13244D) : const Color(0xFFE0F2FE)),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: n.isRead ? p.border : p.accent.withValues(alpha: 0.45),
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              CircleAvatar(
                                radius: 18,
                                backgroundColor: p.electricBlue.withValues(alpha: 0.16),
                                child: Icon(
                                  n.kind == 'message_request'
                                      ? Icons.person_add_alt_1_rounded
                                      : Icons.mark_chat_unread_rounded,
                                  color: p.accent,
                                  size: 18,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      n.title,
                                      style: TextStyle(
                                        color: p.textPrimary,
                                        fontWeight: n.isRead ? FontWeight.w500 : FontWeight.bold,
                                        fontSize: 13.5,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      n.body,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(color: p.textSecondary, fontSize: 12.5),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      DateFormat('MMM d, h:mm a').format(n.createdAt.toLocal()),
                                      style: TextStyle(color: p.textMuted, fontSize: 11),
                                    ),
                                  ],
                                ),
                              ),
                              if (!n.isRead)
                                Container(
                                  width: 8,
                                  height: 8,
                                  margin: const EdgeInsets.only(top: 6),
                                  decoration: BoxDecoration(
                                    color: p.accent,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

Future<void> showMessagingPrivacySheet(BuildContext context, WidgetRef ref) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const _MessagingPrivacySheet(),
  );
}

class _MessagingPrivacySheet extends ConsumerStatefulWidget {
  const _MessagingPrivacySheet();

  @override
  ConsumerState<_MessagingPrivacySheet> createState() => _MessagingPrivacySheetState();
}

class _MessagingPrivacySheetState extends ConsumerState<_MessagingPrivacySheet> {
  bool _loading = true;
  MessagingPrivacySettings _settings = const MessagingPrivacySettings();
  List<ChatUserSummary> _blocked = const [];
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final repo = ref.read(messagingRepositoryProvider);
      final results = await Future.wait([
        repo.getPrivacySettings(),
        repo.listBlockedUsers(),
      ]);
      if (!mounted) return;
      setState(() {
        _settings = results[0] as MessagingPrivacySettings;
        _blocked = results[1] as List<ChatUserSummary>;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _updateToggle({
    bool? allowEmailDiscovery,
    bool? allowPhoneDiscovery,
    bool? allowMessageRequests,
    bool? showOnlineStatus,
    bool? notifyMessages,
  }) async {
    final prev = _settings;
    setState(() {
      _settings = _settings.copyWith(
        allowEmailDiscovery: allowEmailDiscovery,
        allowPhoneDiscovery: allowPhoneDiscovery,
        allowMessageRequests: allowMessageRequests,
        showOnlineStatus: showOnlineStatus,
        notifyMessages: notifyMessages,
      );
    });
    try {
      final updated = await ref.read(messagingRepositoryProvider).updatePrivacySettings(
            allowEmailDiscovery: allowEmailDiscovery,
            allowPhoneDiscovery: allowPhoneDiscovery,
            allowMessageRequests: allowMessageRequests,
            showOnlineStatus: showOnlineStatus,
            notifyMessages: notifyMessages,
          );
      if (mounted) setState(() => _settings = updated);
    } catch (e) {
      if (mounted) {
        setState(() {
          _settings = prev;
          _error = e.toString().replaceFirst('Exception: ', '');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.85),
      padding: EdgeInsets.fromLTRB(18, 14, 18, MediaQuery.of(context).padding.bottom + 16),
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        border: Border(top: BorderSide(color: p.purple, width: 1.2)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(Icons.shield_outlined, color: p.accent),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  context.tr('connect_privacy_safety'),
                  style: TextStyle(color: p.textPrimary, fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: Icon(Icons.close, color: p.textMuted),
              ),
            ],
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(_error!, style: const TextStyle(color: Colors.redAccent, fontSize: 12.5)),
            ),
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 36),
              child: CircularProgressIndicator(),
            )
          else
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildSwitch(
                      context: context,
                      title: context.tr('allow_email_lookup'),
                      subtitle: context.tr('allow_email_lookup_sub'),
                      value: _settings.allowEmailDiscovery,
                      onChanged: (v) => _updateToggle(allowEmailDiscovery: v),
                    ),
                    _buildSwitch(
                      context: context,
                      title: context.tr('allow_phone_lookup'),
                      subtitle: context.tr('allow_phone_lookup_sub'),
                      value: _settings.allowPhoneDiscovery,
                      onChanged: (v) => _updateToggle(allowPhoneDiscovery: v),
                    ),
                    _buildSwitch(
                      context: context,
                      title: context.tr('accept_msg_requests'),
                      subtitle: context.tr('accept_msg_requests_sub'),
                      value: _settings.allowMessageRequests,
                      onChanged: (v) => _updateToggle(allowMessageRequests: v),
                    ),
                    _buildSwitch(
                      context: context,
                      title: context.tr('show_online_last_seen'),
                      subtitle: context.tr('show_online_last_seen_sub'),
                      value: _settings.showOnlineStatus,
                      onChanged: (v) => _updateToggle(showOnlineStatus: v),
                    ),
                    _buildSwitch(
                      context: context,
                      title: context.tr('msg_notifications_pref'),
                      subtitle: context.tr('msg_notifications_pref_sub'),
                      value: _settings.notifyMessages,
                      onChanged: (v) => _updateToggle(notifyMessages: v),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      context.tr('blocked_users'),
                      style: TextStyle(
                        color: p.textPrimary,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (_blocked.isEmpty)
                      Text(
                        context.tr('no_blocked_users'),
                        style: TextStyle(color: p.textMuted, fontSize: 12.5),
                      )
                    else
                      ..._blocked.map(
                        (u) => ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: CircleAvatar(
                            backgroundColor: p.cardElevated,
                            child: Text(
                              u.fullName.isNotEmpty ? u.fullName[0].toUpperCase() : 'U',
                              style: TextStyle(color: p.textPrimary),
                            ),
                          ),
                          title: Text(u.fullName, style: TextStyle(color: p.textPrimary, fontSize: 13.5)),
                          subtitle: Text(context.trLabel(u.roleDisplay), style: TextStyle(color: p.textMuted, fontSize: 12)),
                          trailing: TextButton(
                            onPressed: () async {
                              await ref.read(messagingRepositoryProvider).unblockUser(u.id);
                              await _load();
                            },
                            child: Text(context.tr('unblock'), style: TextStyle(color: p.accent)),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSwitch({
    required BuildContext context,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    final p = AppPalette.of(context);
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      activeThumbColor: p.accent,
      title: Text(title, style: TextStyle(color: p.textPrimary, fontSize: 14, fontWeight: FontWeight.w600)),
      subtitle: Text(subtitle, style: TextStyle(color: p.textMuted, fontSize: 12)),
      value: value,
      onChanged: onChanged,
    );
  }
}

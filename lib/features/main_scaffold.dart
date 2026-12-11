import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/core/localization/app_localizations.dart';
import 'package:smartlearn_ai/features/ai_tutor/ai_tutor_screen.dart';
import 'package:smartlearn_ai/features/auth/presentation/auth_provider.dart';
import 'package:smartlearn_ai/features/calls/data/call_repository.dart';
import 'package:smartlearn_ai/features/calls/presentation/incoming_call_screen.dart';
import 'package:smartlearn_ai/features/dashboard/dashboard_screen.dart';
import 'package:smartlearn_ai/features/messages/presentation/chat_screen.dart';
import 'package:smartlearn_ai/features/messages/presentation/messages_screen.dart';
import 'package:smartlearn_ai/features/messages/presentation/messaging_provider.dart';
import 'package:smartlearn_ai/features/profile/profile_screen.dart';
import 'package:smartlearn_ai/features/quizzes/presentation/quizzes_hub_screen.dart';

/// SMARTLEARN AI — MAIN APPLICATION SCAFFOLD
/// - Home, AI Tutor, Messages, Quizzes, Profile adaptive bottom navigation
/// - Real-time WebSocket message banners and incoming WebRTC call listener
class MainScaffold extends ConsumerStatefulWidget {
  const MainScaffold({super.key});

  @override
  ConsumerState<MainScaffold> createState() => _MainScaffoldState();
}

class _MainScaffoldState extends ConsumerState<MainScaffold> {
  int _currentIndex = 0;
  Timer? _bannerDismissTimer;
  final Set<int> _shownIncomingCallIds = {};

  final List<Widget> _screens = const [
    DashboardScreen(),
    AiTutorScreen(),
    MessagesScreen(),
    QuizzesHubScreen(),
    ProfileScreen(),
  ];

  @override
  void dispose() {
    _bannerDismissTimer?.cancel();
    super.dispose();
  }

  void _onTabSelected(int index) {
    if (index != _currentIndex) {
      setState(() {
        _currentIndex = index;
      });
    }
  }

  void _presentIncomingCall(CallSessionModel session) {
    if (!mounted || session.id <= 0) return;
    final myId = ref.read(authStateProvider).user?.id;
    if (session.initiatedById == myId || session.status != 'ringing') return;
    if (!_shownIncomingCallIds.add(session.id)) return;
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => IncomingCallScreen(session: session)),
    );
  }

  Future<void> _syncInitialIncomingCalls() async {
    final myId = ref.read(authStateProvider).user?.id;
    if (myId == null) return;
    try {
      final calls = await ref.read(callRepositoryProvider).listActiveCalls();
      for (final c in calls) {
        if (c.status == 'ringing' && c.initiatedById != myId) {
          _presentIncomingCall(c);
          break;
        }
      }
    } catch (_) {}
  }

  Future<void> _openConversationFromNotification(int convId) async {
    ref.read(activeBannerNotificationProvider.notifier).state = null;
    setState(() => _currentIndex = 2);
    final inboxNotifier = ref.read(messagingInboxProvider.notifier);
    await inboxNotifier.loadInbox(silent: true);
    if (!mounted) return;
    final list = ref.read(messagingInboxProvider).conversations;
    final conv = list.where((c) => c.id == convId).firstOrNull;
    if (conv != null && mounted) {
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => ChatScreen(conversation: conv)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final unreadMessages = ref.watch(
      messagingInboxProvider.select((s) => s.summary.totalBadgeCount),
    );
    final bannerNotif = ref.watch(activeBannerNotificationProvider);

    ref.listen(activeBannerNotificationProvider, (prev, next) {
      if (next != null) {
        _bannerDismissTimer?.cancel();
        _bannerDismissTimer = Timer(const Duration(seconds: 5), () {
          if (mounted) {
            ref.read(activeBannerNotificationProvider.notifier).state = null;
          }
        });
      }
    });

    ref.listen<bool>(
      messagingInboxProvider.select((s) => s.wsConnected),
      (prev, connected) {
        if (connected && prev != true) {
          _syncInitialIncomingCalls();
        }
      },
    );

    ref.listen<Map<String, dynamic>?>(incomingCallPayloadProvider, (prev, next) {
      if (next == null || !mounted) return;
      final session = CallSessionModel.fromJson(next);
      ref.read(incomingCallPayloadProvider.notifier).state = null;
      _presentIncomingCall(session);
    });

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scaffoldBg = isDark ? const Color(0xFF040814) : const Color(0xFFF6F8FC);
    final bannerBg = isDark ? const Color(0xFF0D1D42) : Colors.white;
    final bannerBorder = isDark ? const Color(0xFF00E5FF) : const Color(0xFF2563EB);
    final bannerTitleColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final bannerBodyColor = isDark ? const Color(0xFFCBD5E1) : const Color(0xFF475569);

    return Scaffold(
      backgroundColor: scaffoldBg,
      body: Stack(
        children: [
          IndexedStack(
            index: _currentIndex,
            children: _screens,
          ),
          if (bannerNotif != null)
            Positioned(
              top: MediaQuery.of(context).padding.top + 8,
              left: 14,
              right: 14,
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () {
                    if (bannerNotif.conversationId != null) {
                      _openConversationFromNotification(bannerNotif.conversationId!);
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                    decoration: BoxDecoration(
                      color: bannerBg,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: bannerBorder, width: 1.2),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.14),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        const CircleAvatar(
                          radius: 17,
                          backgroundColor: Color(0xFF2563EB),
                          child: Icon(Icons.mark_chat_unread_rounded, color: Colors.white, size: 18),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                bannerNotif.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: bannerTitleColor,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                              Text(
                                bannerNotif.body,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: bannerBodyColor, fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: Icon(Icons.close, color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B), size: 18),
                          onPressed: () {
                            ref.read(activeBannerNotificationProvider.notifier).state = null;
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      bottomNavigationBar: _buildFuturisticBottomNavBar(unreadMessages, isDark),
    );
  }

  Widget _buildFuturisticBottomNavBar(int unreadMessages, bool isDark) {
    final barBg = isDark
        ? const Color(0xFF060E22).withValues(alpha: 0.96)
        : Colors.white.withValues(alpha: 0.98);
    final accentShadow = isDark
        ? const Color(0xFF00E5FF).withValues(alpha: 0.22)
        : const Color(0xFF2563EB).withValues(alpha: 0.12);

    final mediaPaddingBottom = MediaQuery.of(context).padding.bottom;
    return Container(
      key: const Key('student_bottom_nav'),
      constraints: BoxConstraints(minHeight: 74 + mediaPaddingBottom),
      padding: EdgeInsets.only(bottom: mediaPaddingBottom),
      decoration: BoxDecoration(
        color: barBg,
        border: isDark
            ? null
            : const Border(top: BorderSide(color: Color(0xFFE2E8F0), width: 1)),
        boxShadow: [
          BoxShadow(
            color: accentShadow,
            blurRadius: 18,
            offset: const Offset(0, -3),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.6 : 0.06),
            blurRadius: 20,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          // Top Electric-Blue Wave Line
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 2,
            child: CustomPaint(
              painter: _BottomNavTopWavePainter(isDark: isDark),
            ),
          ),

          // 5 Navigation Items (Home, AI Tutor, Messages, Quizzes, Profile)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // 1. Home
                Expanded(
                  child: _buildNavItem(
                    index: 0,
                    label: context.tr('nav_home'),
                    icon: Icons.home_rounded,
                    isActive: _currentIndex == 0,
                    isDark: isDark,
                  ),
                ),

                // 2. AI Tutor
                Expanded(
                  child: _buildNavItem(
                    index: 1,
                    label: context.tr('nav_ai_tutor'),
                    icon: Icons.smart_toy_rounded,
                    isActive: _currentIndex == 1,
                    isDark: isDark,
                  ),
                ),

                // 3. Messages
                Expanded(
                  child: _buildNavItem(
                    index: 2,
                    label: context.tr('nav_messages'),
                    icon: Icons.chat_bubble_rounded,
                    isActive: _currentIndex == 2,
                    isDark: isDark,
                    badgeCount: unreadMessages,
                  ),
                ),

                // 4. Quizzes
                Expanded(
                  child: _buildNavItem(
                    index: 3,
                    label: 'Quizzes',
                    icon: Icons.quiz_rounded,
                    isActive: _currentIndex == 3,
                    isDark: isDark,
                  ),
                ),

                // 5. Profile
                Expanded(
                  child: _buildNavItem(
                    index: 4,
                    label: context.tr('nav_profile'),
                    icon: Icons.person_rounded,
                    isActive: _currentIndex == 4,
                    isDark: isDark,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNavItem({
    required int index,
    required String label,
    required IconData icon,
    required bool isActive,
    required bool isDark,
    int badgeCount = 0,
  }) {
    final inactiveIconColor = isDark ? const Color(0xFFB0BEC5) : const Color(0xFF64748B);
    final activeLabelColor = isDark ? Colors.white : const Color(0xFF1D4ED8);
    final inactiveLabelColor = isDark ? const Color(0xFF90A4AE) : const Color(0xFF64748B);

    final iconWidget = Stack(
      clipBehavior: Clip.none,
      children: [
        Icon(
          icon,
          color: isActive ? Colors.white : inactiveIconColor,
          size: 22,
        ),
        if (badgeCount > 0)
          Positioned(
            right: -9,
            top: -6,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF00E5FF) : const Color(0xFF2563EB),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: isDark ? const Color(0xFF060E22) : Colors.white,
                  width: 1.2,
                ),
              ),
              child: Text(
                badgeCount > 99 ? '99+' : '$badgeCount',
                style: TextStyle(
                  color: isDark ? const Color(0xFF040814) : Colors.white,
                  fontSize: 9.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
      ],
    );

    return GestureDetector(
      key: Key('student_nav_item_$index'),
      behavior: HitTestBehavior.opaque,
      onTap: () => _onTabSelected(index),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (isActive)
            // Active highlighted glowing pill
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: isDark
                      ? const [Color(0xFF0052D4), Color(0xFF0072FF)]
                      : const [Color(0xFF2563EB), Color(0xFF4F46E5)],
                ),
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: (isDark ? const Color(0xFF00E5FF) : const Color(0xFF2563EB))
                        .withValues(alpha: isDark ? 0.5 : 0.28),
                    blurRadius: 12,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: iconWidget,
            )
          else
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: iconWidget,
            ),
          const SizedBox(height: 3),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: isActive ? activeLabelColor : inactiveLabelColor,
              fontSize: 10.5,
              fontWeight: isActive ? FontWeight.bold : FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

// ==========================================
// TOP ELECTRIC BLUE WAVE LINE PAINTER
// ==========================================
class _BottomNavTopWavePainter extends CustomPainter {
  final bool isDark;
  const _BottomNavTopWavePainter({this.isDark = true});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final edgeColor = isDark ? const Color(0xFF00E5FF) : const Color(0xFF2563EB);
    final midColor = isDark ? const Color(0xFFFFB800) : const Color(0xFF4F46E5);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..shader = LinearGradient(
        colors: [
          edgeColor.withValues(alpha: 0.18),
          edgeColor,
          midColor,
          edgeColor,
          edgeColor.withValues(alpha: 0.18),
        ],
        stops: const [0.0, 0.35, 0.5, 0.65, 1.0],
      ).createShader(rect);

    final path = Path();
    path.moveTo(0, size.height * 0.5);
    path.lineTo(size.width, size.height * 0.5);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _BottomNavTopWavePainter oldDelegate) =>
      oldDelegate.isDark != isDark;
}

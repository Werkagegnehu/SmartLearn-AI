import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:smartlearn_ai/features/auth/presentation/auth_provider.dart';
import 'package:smartlearn_ai/features/calls/data/call_repository.dart';
import 'package:smartlearn_ai/features/calls/services/webrtc_call_manager.dart';
import 'package:smartlearn_ai/features/messages/data/messaging_ws_service.dart';

class VideoCallScreen extends ConsumerStatefulWidget {
  final CallSessionModel session;
  final bool isIncomingCallerAccepted;

  const VideoCallScreen({
    super.key,
    required this.session,
    this.isIncomingCallerAccepted = false,
  });

  @override
  ConsumerState<VideoCallScreen> createState() => _VideoCallScreenState();
}

class _VideoCallScreenState extends ConsumerState<VideoCallScreen> {
  WebRtcCallManager? _manager;
  Timer? _durationTimer;
  int _elapsedSeconds = 0;
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    _startManager();
  }

  Future<void> _startManager() async {
    final userId = ref.read(authStateProvider).user?.id ?? 0;
    final mgr = WebRtcCallManager(
      callRepo: ref.read(callRepositoryProvider),
      ws: ref.read(messagingSocketProvider),
      currentUserId: userId,
      session: widget.session,
      isIncomingCallerAccepted: widget.isIncomingCallerAccepted,
    );
    mgr.addListener(_onManagerChanged);
    setState(() => _manager = mgr);
    await mgr.initialize();
    if (!mounted) return;
    _durationTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _manager == null) return;
      if (_manager!.phase == CallUiPhase.active) {
        setState(() => _elapsedSeconds += 1);
      }
    });
  }

  void _onManagerChanged() {
    if (!mounted) return;
    setState(() {});
    if (_manager?.phase == CallUiPhase.ended && !_closing) {
      _closing = true;
      Future.delayed(const Duration(milliseconds: 500), () {
        if (mounted) Navigator.of(context).pop();
      });
    }
  }

  String _remotePeerTitle(WebRtcCallManager mgr) {
    final myId = mgr.currentUserId;
    if (mgr.session.callType == 'direct') {
      final peer = mgr.session.participants.where((p) => p.userId != myId).firstOrNull;
      if (peer != null && peer.fullName.trim().isNotEmpty) {
        return peer.fullName;
      }
    }
    return mgr.session.initiatorName ?? 'SmartLearn Call';
  }

  @override
  void dispose() {
    _durationTimer?.cancel();
    _manager?.removeListener(_onManagerChanged);
    _manager?.dispose();
    super.dispose();
  }

  String _formatElapsed(int seconds) {
    final m = (seconds ~/ 60).toString().padLeft(2, '0');
    final s = (seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  void _showParticipantsSheet(WebRtcCallManager mgr) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF0F172A),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Participants (${mgr.session.participants.length})',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              if (mgr.session.participants.isEmpty)
                const Text(
                  'Waiting for participants to join...',
                  style: TextStyle(color: Colors.white70),
                )
              else
                ...mgr.session.participants.map(
                  (pt) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: CircleAvatar(
                      backgroundColor: const Color(0xFF1D4ED8),
                      child: Text(
                        pt.fullName.isNotEmpty ? pt.fullName[0].toUpperCase() : '?',
                        style: const TextStyle(color: Colors.white),
                      ),
                    ),
                    title: Text(pt.fullName, style: const TextStyle(color: Colors.white)),
                    subtitle: Text(
                      '${pt.role} • ${pt.state ?? 'active'}',
                      style: const TextStyle(color: Colors.white60, fontSize: 12),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mgr = _manager;
    if (mgr == null) {
      return const Scaffold(
        backgroundColor: Color(0xFF060E22),
        body: Center(child: CircularProgressIndicator(color: Color(0xFF00E5FF))),
      );
    }

    if (mgr.phase == CallUiPhase.unavailable) {
      return Scaffold(
        backgroundColor: const Color(0xFF060E22),
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          foregroundColor: Colors.white,
          title: const Text('Video Call Unavailable'),
        ),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.videocam_off_rounded, size: 60, color: Colors.orangeAccent),
                  const SizedBox(height: 16),
                  const Text(
                    'Unable to Connect Call',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    mgr.errorText ??
                        'Video call infrastructure is not configured or media permissions were denied.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white70, height: 1.5),
                  ),
                  const SizedBox(height: 24),
                  Wrap(
                    spacing: 12,
                    runSpacing: 10,
                    alignment: WrapAlignment.center,
                    children: [
                      OutlinedButton(
                        onPressed: () => openAppSettings(),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          minimumSize: const Size(0, 44),
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        ),
                        child: const Text('App Permissions'),
                      ),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          minimumSize: const Size(0, 44),
                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                        ),
                        onPressed: () async {
                          await mgr.leaveOrEndCall();
                          if (context.mounted) Navigator.of(context).pop();
                        },
                        child: const Text('Close'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final remoteList = mgr.remoteRenderers.entries.toList();
    final isVideo = mgr.session.mediaMode == 'video';

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        await mgr.leaveOrEndCall();
      },
      child: Scaffold(
      backgroundColor: const Color(0xFF050B18),
      body: SafeArea(
        child: Stack(
          children: [
            // Main remote stage
            Positioned.fill(
              child: remoteList.isEmpty || !isVideo
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 104,
                              height: 104,
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: LinearGradient(
                                  colors: [Color(0xFF2563EB), Color(0xFF00E5FF)],
                                ),
                              ),
                              child: Icon(
                                isVideo ? Icons.videocam_rounded : Icons.headset_mic_rounded,
                                size: 46,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              _remotePeerTitle(mgr),
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              mgr.statusText ?? 'Connecting...',
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Colors.white70),
                            ),
                          ],
                        ),
                      ),
                    )
                  : remoteList.length == 1
                      ? RTCVideoView(
                          remoteList.first.value,
                          objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                        )
                      : GridView.builder(
                          padding: const EdgeInsets.fromLTRB(8, 72, 8, 110),
                          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            mainAxisSpacing: 8,
                            crossAxisSpacing: 8,
                          ),
                          itemCount: remoteList.length,
                          itemBuilder: (_, i) => ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: RTCVideoView(
                              remoteList[i].value,
                              objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                            ),
                          ),
                        ),
            ),

            // Top status bar
            Positioned(
              top: 12,
              left: 16,
              right: 16,
              child: Row(
                children: [
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: mgr.phase == CallUiPhase.active
                                  ? const Color(0xFF10B981)
                                  : Colors.orangeAccent,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              mgr.phase == CallUiPhase.active
                                  ? '${_formatElapsed(_elapsedSeconds)} • ${mgr.session.roomCode}'
                                  : '${mgr.statusText ?? 'Calling'} • ${mgr.session.roomCode}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Colors.white, fontSize: 12.5),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    onPressed: () async {
                      await mgr.refreshSession();
                      if (mounted) _showParticipantsSheet(mgr);
                    },
                    icon: const Icon(Icons.group_rounded, color: Colors.white),
                    style: IconButton.styleFrom(backgroundColor: Colors.black45),
                    tooltip: 'Participants',
                  ),
                ],
              ),
            ),

            // Local picture-in-picture
            if (isVideo && mgr.cameraEnabled)
              Positioned(
                right: 16,
                bottom: 112,
                width: 112,
                height: 156,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.white24),
                      color: Colors.black,
                    ),
                    child: RTCVideoView(
                      mgr.localRenderer,
                      mirror: true,
                      objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                    ),
                  ),
                ),
              ),

            // Bottom call controls
            Positioned(
              left: 12,
              right: 12,
              bottom: 20,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFF0F172A).withValues(alpha: 0.92),
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(color: Colors.white12),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _ctrlBtn(
                        icon: mgr.micMuted ? Icons.mic_off_rounded : Icons.mic_rounded,
                        active: !mgr.micMuted,
                        label: mgr.micMuted ? 'Unmute' : 'Mute',
                        onTap: mgr.toggleMute,
                      ),
                    ),
                    Expanded(
                      child: _ctrlBtn(
                        icon: mgr.speakerOn ? Icons.volume_up_rounded : Icons.hearing_rounded,
                        active: mgr.speakerOn,
                        label: mgr.speakerOn ? 'Speaker' : 'Earpiece',
                        onTap: mgr.toggleSpeakerphone,
                      ),
                    ),
                    if (isVideo)
                      Expanded(
                        child: _ctrlBtn(
                          icon: mgr.cameraEnabled
                              ? Icons.videocam_rounded
                              : Icons.videocam_off_rounded,
                          active: mgr.cameraEnabled,
                          label: mgr.cameraEnabled ? 'Cam Off' : 'Cam On',
                          onTap: mgr.toggleCamera,
                        ),
                      ),
                    if (isVideo)
                      Expanded(
                        child: _ctrlBtn(
                          icon: Icons.cameraswitch_rounded,
                          active: true,
                          label: 'Flip',
                          onTap: mgr.switchCamera,
                        ),
                      ),
                    Expanded(
                      child: _ctrlBtn(
                        icon: Icons.call_end_rounded,
                        active: false,
                        danger: true,
                        label: 'Leave',
                        onTap: () => mgr.leaveOrEndCall(),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      ),
    );
  }

  Widget _ctrlBtn({
    required IconData icon,
    required bool active,
    bool danger = false,
    required String label,
    required VoidCallback onTap,
  }) {
    final bg = danger
        ? Colors.redAccent
        : (active ? Colors.white.withValues(alpha: 0.14) : Colors.orange.withValues(alpha: 0.25));
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
              child: Icon(icon, color: Colors.white, size: 21),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white70, fontSize: 10.5),
            ),
          ],
        ),
      ),
    );
  }
}

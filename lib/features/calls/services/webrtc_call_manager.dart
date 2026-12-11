import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:smartlearn_ai/features/calls/data/call_repository.dart';
import 'package:smartlearn_ai/features/messages/data/messaging_ws_service.dart';

enum CallUiPhase {
  idle,
  connecting,
  ringing,
  active,
  reconnecting,
  unavailable,
  ended,
}

class WebRtcCallManager extends ChangeNotifier {
  final CallRepository _callRepo;
  final MessagingSocketService _ws;
  final int currentUserId;

  CallSessionModel _session;
  final bool isIncomingCallerAccepted;

  final RTCVideoRenderer localRenderer = RTCVideoRenderer();
  final Map<int, RTCVideoRenderer> remoteRenderers = {};
  final Map<int, RTCPeerConnection> _peerConnections = {};
  final Map<int, List<RTCIceCandidate>> _pendingIce = {};
  final Set<int> _offerSentTo = {};
  final Set<int> _seenSignalSeqs = {};
  final List<Map<String, dynamic>> _earlyEvents = [];

  MediaStream? _localStream;
  StreamSubscription<Map<String, dynamic>>? _wsSub;
  StreamSubscription<bool>? _wsConnSub;
  Timer? _syncTimer;
  Timer? _readyRetryTimer;

  CallUiPhase phase = CallUiPhase.connecting;
  bool micMuted = false;
  bool cameraEnabled = true;
  bool speakerOn = true;
  String? statusText;
  String? errorText;
  bool _disposed = false;
  bool _renderersInitialized = false;
  bool _mediaReady = false;
  int _lastSignalSeq = 0;

  WebRtcCallManager({
    required CallRepository callRepo,
    required MessagingSocketService ws,
    required this.currentUserId,
    required CallSessionModel session,
    this.isIncomingCallerAccepted = false,
  })  : _callRepo = callRepo,
        _ws = ws,
        _session = session,
        cameraEnabled = session.mediaMode == 'video',
        speakerOn = session.mediaMode == 'video';

  CallSessionModel get session => _session;

  Future<void> initialize() async {
    try {
      if (_session.iceServers.isEmpty && _session.livekitUrl == null) {
        phase = CallUiPhase.unavailable;
        errorText = 'Video call infrastructure (TURN/STUN or LiveKit) is not configured on the server.';
        _notify();
        return;
      }

      phase = isIncomingCallerAccepted ? CallUiPhase.connecting : CallUiPhase.ringing;
      statusText = isIncomingCallerAccepted ? 'Connecting media...' : 'Ringing...';
      _notify();

      // Attach WS listeners immediately BEFORE awaiting permissions or camera so no early call event is lost.
      _wsSub = _ws.events.listen(_onRawWsEvent);
      _wsConnSub = _ws.connectionState.listen((connected) {
        if (!connected && phase == CallUiPhase.active) {
          phase = CallUiPhase.reconnecting;
          statusText = 'Reconnecting signaling...';
          _notify();
        } else if (connected && phase == CallUiPhase.reconnecting) {
          phase = CallUiPhase.active;
          statusText = 'Connected';
          _notify();
          unawaited(_syncSessionAndSignals());
        }
      });

      final permOk = await _ensureMediaPermissions();
      if (!permOk) {
        phase = CallUiPhase.unavailable;
        errorText = _session.mediaMode == 'video'
            ? 'Camera and microphone permissions are required for video calls.'
            : 'Microphone permission is required for voice calls.';
        _notify();
        return;
      }

      await localRenderer.initialize();
      _renderersInitialized = true;

      unawaited(_ws.connect());

      _localStream = await _acquireLocalMediaStream();
      localRenderer.srcObject = _localStream;
      _mediaReady = true;
      _notify();

      if (!kIsWeb) {
        try {
          await Helper.setSpeakerphoneOn(speakerOn);
        } catch (_) {}
      }

      if (_earlyEvents.isNotEmpty) {
        final pending = List<Map<String, dynamic>>.from(_earlyEvents);
        _earlyEvents.clear();
        for (final ev in pending) {
          await _handleWsEvent(ev);
        }
      }

      _startSyncLoop();

      if (isIncomingCallerAccepted) {
        await _announceReadyToPeers();
        _readyRetryTimer?.cancel();
        _readyRetryTimer = Timer(const Duration(seconds: 2), () {
          if (!_disposed && phase == CallUiPhase.connecting && _peerConnections.isEmpty) {
            unawaited(_announceReadyToPeers());
          }
        });
      } else {
        // Replay any signals already buffered if a participant accepted while caller granted permissions.
        await _syncSessionAndSignals();
      }
    } catch (e) {
      phase = CallUiPhase.unavailable;
      errorText = 'Could not initialize WebRTC media: $e';
      _notify();
    }
  }

  Future<MediaStream> _acquireLocalMediaStream() async {
    if (_session.mediaMode != 'video') {
      return navigator.mediaDevices.getUserMedia({'audio': true, 'video': false});
    }
    try {
      return await navigator.mediaDevices.getUserMedia({
        'audio': true,
        'video': {
          'facingMode': 'user',
          'width': {'ideal': 1280},
          'height': {'ideal': 720},
        },
      });
    } catch (_) {
      try {
        return await navigator.mediaDevices.getUserMedia({
          'audio': true,
          'video': {'facingMode': 'user'},
        });
      } catch (_) {
        return navigator.mediaDevices.getUserMedia({
          'audio': true,
          'video': true,
        });
      }
    }
  }

  Future<bool> _ensureMediaPermissions() async {
    if (kIsWeb) return true;
    final micStatus = await Permission.microphone.request();
    if (!micStatus.isGranted) return false;
    if (_session.mediaMode == 'video') {
      final camStatus = await Permission.camera.request();
      if (!camStatus.isGranted) return false;
    }
    return true;
  }

  void _startSyncLoop() {
    _syncTimer?.cancel();
    _syncTimer = Timer.periodic(const Duration(milliseconds: 1500), (_) {
      if (_disposed || phase == CallUiPhase.ended || phase == CallUiPhase.unavailable) {
        _syncTimer?.cancel();
        return;
      }
      if (phase == CallUiPhase.ringing || phase == CallUiPhase.connecting || !_ws.isConnected) {
        unawaited(_syncSessionAndSignals());
      }
    });
  }

  Future<void> _syncSessionAndSignals() async {
    if (_disposed || phase == CallUiPhase.ended || phase == CallUiPhase.unavailable) return;
    try {
      final latest = await _callRepo.getCall(_session.id);
      if (_disposed) return;
      _session = latest;
      if (latest.status == 'declined' || latest.status == 'ended' || latest.status == 'missed') {
        statusText = latest.status == 'declined' ? 'Call declined' : 'Call ended';
        phase = CallUiPhase.ended;
        _notify();
        return;
      }
      if (latest.status == 'active' && phase == CallUiPhase.ringing) {
        phase = CallUiPhase.connecting;
        statusText = 'Call accepted, connecting media...';
        _notify();
      }
      final buffered = await _callRepo.getSignals(_session.id, sinceSeq: _lastSignalSeq);
      for (final sig in buffered) {
        await _handleWsEvent({'event': 'call.signal', ...sig});
      }
    } catch (_) {}
  }

  Future<void> _announceReadyToPeers() async {
    final targets = <int>{};
    if (_session.initiatedById != currentUserId && _session.initiatedById > 0) {
      targets.add(_session.initiatedById);
    }
    for (final p in _session.participants) {
      if (p.userId != currentUserId && p.userId > 0 && p.state == 'joined') {
        targets.add(p.userId);
      }
    }
    for (final peerId in targets) {
      await _callRepo.sendSignal(
        _session.id,
        targetUserId: peerId,
        signalType: 'ready',
        payload: {'media_mode': _session.mediaMode},
      );
    }
  }

  List<Map<String, dynamic>> get _rtcIceServers =>
      _session.iceServers.map((s) => s.toRtcMap()).toList();

  Future<RTCPeerConnection> _getOrCreatePeer(int peerUserId) async {
    final existing = _peerConnections[peerUserId];
    if (existing != null) return existing;

    final config = <String, dynamic>{
      'iceServers': _rtcIceServers,
      'sdpSemantics': 'unified-plan',
    };
    final pc = await createPeerConnection(config);
    _peerConnections[peerUserId] = pc;

    final remoteRenderer = RTCVideoRenderer();
    await remoteRenderer.initialize();
    remoteRenderers[peerUserId] = remoteRenderer;

    final local = _localStream;
    if (local != null) {
      for (final track in local.getTracks()) {
        await pc.addTrack(track, local);
      }
    }

    pc.onTrack = (RTCTrackEvent event) {
      if (event.streams.isNotEmpty) {
        remoteRenderers[peerUserId]?.srcObject = event.streams.first;
      } else {
        // Fallback when stream isn't bundled on track event
        createLocalMediaStream('remote_$peerUserId').then((ms) async {
          await ms.addTrack(event.track);
          remoteRenderers[peerUserId]?.srcObject = ms;
          _notify();
        });
      }
      phase = CallUiPhase.active;
      statusText = 'Connected';
      _notify();
    };

    pc.onIceCandidate = (RTCIceCandidate candidate) {
      if (candidate.candidate == null || _disposed) return;
      unawaited(
        _callRepo.sendSignal(
          _session.id,
          targetUserId: peerUserId,
          signalType: 'ice',
          payload: {
            'candidate': candidate.candidate,
            'sdpMid': candidate.sdpMid,
            'sdpMLineIndex': candidate.sdpMLineIndex,
          },
        ),
      );
    };

    pc.onConnectionState = (RTCPeerConnectionState state) {
      if (state == RTCPeerConnectionState.RTCPeerConnectionStateConnected) {
        phase = CallUiPhase.active;
        statusText = 'Connected';
        _notify();
      } else if (state == RTCPeerConnectionState.RTCPeerConnectionStateDisconnected) {
        phase = CallUiPhase.reconnecting;
        statusText = 'Connection interrupted, reconnecting...';
        _notify();
      } else if (state == RTCPeerConnectionState.RTCPeerConnectionStateFailed) {
        phase = CallUiPhase.reconnecting;
        statusText = 'Media connection failed (check network / TURN server)';
        _notify();
      }
    };

    pc.onIceConnectionState = (RTCIceConnectionState state) {
      if (state == RTCIceConnectionState.RTCIceConnectionStateConnected ||
          state == RTCIceConnectionState.RTCIceConnectionStateCompleted) {
        phase = CallUiPhase.active;
        statusText = 'Connected';
        _notify();
      } else if (state == RTCIceConnectionState.RTCIceConnectionStateDisconnected) {
        phase = CallUiPhase.reconnecting;
        statusText = 'Connection interrupted, reconnecting...';
        _notify();
      } else if (state == RTCIceConnectionState.RTCIceConnectionStateFailed) {
        phase = CallUiPhase.reconnecting;
        statusText = 'Media connection failed (check network / TURN server)';
        _notify();
      }
    };

    return pc;
  }

  Future<void> _sendOfferToPeer(int peerUserId) async {
    if (peerUserId == currentUserId || _offerSentTo.contains(peerUserId) || _disposed) return;
    _offerSentTo.add(peerUserId);
    final pc = await _getOrCreatePeer(peerUserId);
    final offer = await pc.createOffer();
    await pc.setLocalDescription(offer);
    await _callRepo.sendSignal(
      _session.id,
      targetUserId: peerUserId,
      signalType: 'offer',
      payload: {'sdp': offer.sdp, 'type': offer.type},
    );
  }

  void _onRawWsEvent(Map<String, dynamic> event) {
    if (_disposed) return;
    final ev = event['event']?.toString();
    if (ev == null) return;
    final eventCallId = (event['call_id'] as num?)?.toInt();
    final callMap = event['call'] is Map ? Map<String, dynamic>.from(event['call'] as Map) : null;
    final effectiveCallId = eventCallId ?? (callMap?['id'] as num?)?.toInt();
    if (effectiveCallId != _session.id) return;

    if (!_mediaReady && (ev == 'call.accepted' || ev == 'call.signal')) {
      _earlyEvents.add(event);
      return;
    }
    unawaited(_handleWsEvent(event));
  }

  Future<void> _handleWsEvent(Map<String, dynamic> event) async {
    if (_disposed) return;
    final ev = event['event']?.toString();
    if (ev == null) return;
    final eventCallId = (event['call_id'] as num?)?.toInt();
    final callMap = event['call'] is Map ? Map<String, dynamic>.from(event['call'] as Map) : null;
    final effectiveCallId = eventCallId ?? (callMap?['id'] as num?)?.toInt();
    if (effectiveCallId != _session.id) return;

    if (callMap != null) {
      _session = CallSessionModel.fromJson(callMap);
      _notify();
    }

    if (ev == 'call.accepted') {
      if (phase == CallUiPhase.ringing) {
        phase = CallUiPhase.connecting;
        statusText = 'Call accepted, connecting media...';
        _notify();
      }
      // Pull any signals that might already be buffered while keeping offer creation on 'ready' to avoid glare.
      final byUserId = ((event['by_user_id'] ?? event['user_id']) as num?)?.toInt();
      if (byUserId != null && byUserId != currentUserId && _session.initiatedById == currentUserId) {
        Future.delayed(const Duration(seconds: 3), () {
          if (!_disposed &&
              !_offerSentTo.contains(byUserId) &&
              phase == CallUiPhase.connecting &&
              (_peerConnections[byUserId]?.signalingState == null ||
                  _peerConnections[byUserId]?.signalingState == RTCSignalingState.RTCSignalingStateStable)) {
            unawaited(_sendOfferToPeer(byUserId));
          }
        });
      }
      return;
    }

    if (ev == 'call.declined') {
      statusText = 'Call declined';
      phase = CallUiPhase.ended;
      _notify();
      return;
    }

    if (ev == 'call.ended') {
      statusText = 'Call ended';
      phase = CallUiPhase.ended;
      _notify();
      return;
    }

    if (ev == 'call.signal') {
      final seq = (event['seq'] as num?)?.toInt();
      if (seq != null) {
        if (!_seenSignalSeqs.add(seq)) return;
        if (seq > _lastSignalSeq) _lastSignalSeq = seq;
      }

      final fromUserId = (event['from_user_id'] as num?)?.toInt();
      final sigType = event['signal_type']?.toString();
      final payload = event['payload'] is Map
          ? Map<String, dynamic>.from(event['payload'] as Map)
          : <String, dynamic>{};
      if (fromUserId == null || fromUserId == currentUserId || sigType == null) return;

      if (sigType == 'ready') {
        phase = CallUiPhase.connecting;
        statusText = 'Peer ready, establishing media...';
        _notify();
        await _sendOfferToPeer(fromUserId);
        return;
      }

      if (sigType == 'media_state') {
        await refreshSession();
        return;
      }

      final pc = await _getOrCreatePeer(fromUserId);
      if (sigType == 'offer') {
        final sdp = payload['sdp']?.toString();
        final type = payload['type']?.toString() ?? 'offer';
        if (sdp == null) return;

        // Polite glare resolution: rollback local offer if peer also offered simultaneously.
        if (pc.signalingState == RTCSignalingState.RTCSignalingStateHaveLocalOffer) {
          final polite = currentUserId < fromUserId;
          if (!polite) return;
          await pc.setLocalDescription(RTCSessionDescription('', 'rollback'));
        }
        await pc.setRemoteDescription(RTCSessionDescription(sdp, type));
        await _drainPendingIce(fromUserId, pc);
        final answer = await pc.createAnswer();
        await pc.setLocalDescription(answer);
        await _callRepo.sendSignal(
          _session.id,
          targetUserId: fromUserId,
          signalType: 'answer',
          payload: {'sdp': answer.sdp, 'type': answer.type},
        );
      } else if (sigType == 'answer') {
        final sdp = payload['sdp']?.toString();
        final type = payload['type']?.toString() ?? 'answer';
        if (sdp == null) return;
        await pc.setRemoteDescription(RTCSessionDescription(sdp, type));
        await _drainPendingIce(fromUserId, pc);
        phase = CallUiPhase.active;
        statusText = 'Connected';
        _notify();
      } else if (sigType == 'ice') {
        final cand = payload['candidate']?.toString();
        final sdpMid = payload['sdpMid']?.toString();
        final idx = (payload['sdpMLineIndex'] as num?)?.toInt();
        if (cand == null) return;
        final ice = RTCIceCandidate(cand, sdpMid, idx);
        final remoteDesc = await pc.getRemoteDescription();
        if (remoteDesc == null) {
          _pendingIce.putIfAbsent(fromUserId, () => []).add(ice);
        } else {
          await pc.addCandidate(ice);
        }
      }
    }
  }

  Future<void> _drainPendingIce(int peerId, RTCPeerConnection pc) async {
    final queued = _pendingIce.remove(peerId);
    if (queued == null) return;
    for (final ice in queued) {
      await pc.addCandidate(ice);
    }
  }

  void toggleMute() {
    micMuted = !micMuted;
    final stream = _localStream;
    if (stream != null) {
      for (final track in stream.getAudioTracks()) {
        track.enabled = !micMuted;
      }
    }
    unawaited(
      _callRepo.sendSignal(
        _session.id,
        signalType: 'media_state',
        payload: {'muted': micMuted, 'camera_on': cameraEnabled},
      ),
    );
    _notify();
  }

  void toggleCamera() {
    if (_session.mediaMode != 'video') return;
    cameraEnabled = !cameraEnabled;
    final stream = _localStream;
    if (stream != null) {
      for (final track in stream.getVideoTracks()) {
        track.enabled = cameraEnabled;
      }
    }
    unawaited(
      _callRepo.sendSignal(
        _session.id,
        signalType: 'media_state',
        payload: {'muted': micMuted, 'camera_on': cameraEnabled},
      ),
    );
    _notify();
  }

  Future<void> toggleSpeakerphone() async {
    speakerOn = !speakerOn;
    if (!kIsWeb) {
      try {
        await Helper.setSpeakerphoneOn(speakerOn);
      } catch (_) {}
    }
    _notify();
  }

  Future<void> switchCamera() async {
    final stream = _localStream;
    if (stream == null) return;
    final videoTracks = stream.getVideoTracks();
    if (videoTracks.isEmpty) return;
    await Helper.switchCamera(videoTracks.first);
  }

  Future<void> refreshSession() async {
    try {
      _session = await _callRepo.getCall(_session.id);
      _notify();
    } catch (_) {}
  }

  Future<void> leaveOrEndCall() async {
    if (phase == CallUiPhase.ended) return;
    phase = CallUiPhase.ended;
    _notify();
    await _callRepo.endCall(_session.id);
    await _cleanupMedia();
  }

  Future<void> _cleanupMedia() async {
    _syncTimer?.cancel();
    _readyRetryTimer?.cancel();
    _syncTimer = null;
    _readyRetryTimer = null;
    await _wsSub?.cancel();
    await _wsConnSub?.cancel();
    _wsSub = null;
    _wsConnSub = null;

    for (final pc in _peerConnections.values) {
      try {
        await pc.close();
      } catch (_) {}
    }
    _peerConnections.clear();

    for (final r in remoteRenderers.values) {
      try {
        r.srcObject = null;
        await r.dispose();
      } catch (_) {}
    }
    remoteRenderers.clear();

    final local = _localStream;
    _localStream = null;
    if (local != null) {
      for (final track in local.getTracks()) {
        try {
          await track.stop();
        } catch (_) {}
      }
      try {
        await local.dispose();
      } catch (_) {}
    }

    if (_renderersInitialized) {
      _renderersInitialized = false;
      try {
        localRenderer.srcObject = null;
        await localRenderer.dispose();
      } catch (_) {}
    }
  }

  void _notify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_cleanupMedia());
    super.dispose();
  }
}

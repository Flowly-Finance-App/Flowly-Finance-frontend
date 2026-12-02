import 'dart:async';
import 'package:flowly_finance_app/core/network/dio/api_client_provider.dart';
import 'package:flowly_finance_app/core/storage/secure_session_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/widgets/app_button.dart';


class VideoKycCallScreen extends ConsumerStatefulWidget {
  final String sessionId;
  final List<Map<String, dynamic>> iceServers;

  const VideoKycCallScreen({
    super.key,
    required this.sessionId,
    required this.iceServers,
  });

  @override
  ConsumerState<VideoKycCallScreen> createState() => _VideoKycCallScreenState();
}

class _VideoKycCallScreenState extends ConsumerState<VideoKycCallScreen> {
  static const bool _customerCreatesOffer = false;

  final RTCVideoRenderer _localRenderer = RTCVideoRenderer();
  final RTCVideoRenderer _remoteRenderer = RTCVideoRenderer();

  io.Socket? _socket;
  RTCPeerConnection? _pc;
  MediaStream? _localStream;

  final List<RTCIceCandidate> _pendingCandidates = [];
  bool _remoteDescriptionSet = false;

  Future<void> _queue = Future<void>.value();

  String _status = 'Connecting...';
  bool _peerConnected = false;
  bool _micOn = true;
  bool _camOn = true;
  bool _recording = false;
  Map<String, dynamic>? _challenge;

  bool _isRendererInitialized = false;
  bool _hasError = false;
  String? _errorMessage;
  bool _permanentlyDenied = false;
  bool _permissionError = false;

  bool _leaving = false;
  bool _cleaned = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  /// Asks the OS for camera + microphone access.
  /// Returns true only when BOTH are granted.
  Future<bool> _requestMediaPermissions() async {
    final statuses = await [Permission.camera, Permission.microphone].request();

    final cam = statuses[Permission.camera];
    final mic = statuses[Permission.microphone];
    final granted = (cam?.isGranted ?? false) && (mic?.isGranted ?? false);

    if (!granted) {
      _permanentlyDenied = (cam?.isPermanentlyDenied ?? false) ||
          (mic?.isPermanentlyDenied ?? false) ||
          (cam?.isRestricted ?? false) ||
          (mic?.isRestricted ?? false);
    }
    return granted;
  }

  Future<void> _retryAfterPermission() async {
    setState(() {
      _hasError = false;
      _errorMessage = null;
      _permanentlyDenied = false;
      _permissionError = false;
    });
    await _start();
  }

  Future<void> _start() async {
    try {
      final allowed = await _requestMediaPermissions();
      if (!allowed) {
        _permissionError = true;
        _fail(_permanentlyDenied
            ? 'Camera and microphone access is turned off for this app. '
                'Open Settings and allow Camera and Microphone to join the Video KYC call.'
            : 'Camera and microphone access is required to join the Video KYC call. '
                'Please allow both permissions and try again.');
        return;
      }

      await _localRenderer.initialize();
      await _remoteRenderer.initialize();
      if (mounted) setState(() => _isRendererInitialized = true);

      _localStream = await navigator.mediaDevices.getUserMedia({
        'audio': true,
        'video': {
          'facingMode': 'user',
          'width': {'ideal': 640},
          'height': {'ideal': 480},
        },
      });
      _localRenderer.srcObject = _localStream;

      await _createPeer();
      await _connectSocket();

      if (mounted) setState(() {});
    } catch (e) {
      _fail('Could not start the camera or microphone. '
          'Please grant camera and microphone permissions to join the Video KYC call.');
    }
  }

  Future<void> _createPeer() async {
    await _closePeer();

    final pc = await createPeerConnection({
      'iceServers': widget.iceServers,
      'sdpSemantics': 'unified-plan',
    });
    _pc = pc;
    _remoteDescriptionSet = false;
    _pendingCandidates.clear();

    final stream = _localStream;
    if (stream != null) {
      for (final track in stream.getTracks()) {
        await pc.addTrack(track, stream);
      }
    }

    pc.onIceCandidate = (candidate) {
      if (candidate.candidate != null) {
        _sendSignal('candidate', candidate.toMap());
      }
    };

    pc.onTrack = (event) {
      if (event.streams.isNotEmpty) {
        _remoteRenderer.srcObject = event.streams.first;
        if (mounted) {
          setState(() {
            _peerConnected = true;
            _status = 'Connected';
          });
        }
      }
    };

    pc.onConnectionState = (state) {
      if (!mounted || _leaving) return;
      if (state == RTCPeerConnectionState.RTCPeerConnectionStateFailed) {
        setState(() {
          _peerConnected = false;
          _status = 'Connection lost. Waiting for the officer...';
        });
      }
    };
  }

  Future<void> _closePeer() async {
    final pc = _pc;
    _pc = null;
    if (pc != null) {
      try {
        await pc.close();
      } catch (_) {}
    }
  }

  Future<void> _connectSocket() async {
    final token = await ref.read(secureSessionStorageProvider).readToken();
    final apiBase = ref.read(dioProvider).options.baseUrl;
    final serverRoot = apiBase.replaceFirst(RegExp(r'/api/?$'), '');

    final socket = io.io(
      serverRoot,
      io.OptionBuilder()
          .setTransports(['websocket'])
          .setAuth({'token': token})
          .setExtraHeaders({'Authorization': 'Bearer $token'})
          .disableAutoConnect()
          .enableReconnection()
          .build(),
    );
    _socket = socket;

    socket.onConnect((_) => _joinRoom());

    socket.onConnectError((_) {
      _setStatus('Cannot reach the server. Retrying...');
    });

    socket.onDisconnect((_) {
      if (!_leaving) _setStatus('Disconnected. Reconnecting...');
    });

    socket.on('peer-joined', (_) {
      _enqueue(() async {
        _setStatus('Officer joined. Connecting...');
        await _createPeer();
        if (_customerCreatesOffer) await _makeOffer();
      });
    });

    socket.on('peer-left', (_) {
      _enqueue(() async {
        await _createPeer();
        _remoteRenderer.srcObject = null;
        if (mounted) {
          setState(() {
            _peerConnected = false;
            _recording = false;
            _challenge = null;
            _status = 'The officer left the call. Waiting for them to return...';
          });
        }
      });
    });

    socket.on('signal', (data) => _enqueue(() => _onSignal(data)));

    socket.on('liveness-challenge', (data) {
      if (data is Map && mounted) {
        setState(() => _challenge = Map<String, dynamic>.from(data));
      }
    });

    socket.on('recording-state', (data) {
      if (data is Map && mounted) {
        setState(() => _recording = data['recording'] == true);
      }
    });

    socket.on('replaced', (_) {
      _fail('This call was opened on another device, so it was closed here.');
    });

    socket.connect();
  }

  void _joinRoom() {
    _socket?.emitWithAck(
      'join-room',
      {'sessionId': widget.sessionId},
      ack: (data) {
        if (!mounted) return;
        if (data is Map && data['ok'] == true) {
          final peerPresent = data['peerPresent'] == true;
          _setStatus(peerPresent
              ? 'The officer is in the call. Connecting...'
              : 'Waiting for the officer to join...');
          if (peerPresent && _customerCreatesOffer) {
            _enqueue(_makeOffer);
          }
        } else {
          final message = data is Map ? data['message']?.toString() : null;
          _fail(message ??
              'Could not join the Video KYC call. The call window may not be open yet or consent was not recorded.');
        }
      },
    );
  }


  void _enqueue(Future<void> Function() job) {
    _queue = _queue.then((_) async {
      try {
        await job();
      } catch (_) {
      }
    });
  }

  void _sendSignal(String type, dynamic data) {
    _socket?.emit('signal', {'type': type, 'data': data});
  }

  Future<void> _makeOffer() async {
    final pc = _pc;
    if (pc == null) return;
    final offer = await pc.createOffer({
      'offerToReceiveAudio': true,
      'offerToReceiveVideo': true,
    });
    await pc.setLocalDescription(offer);
    _sendSignal('offer', {'type': offer.type, 'sdp': offer.sdp});
  }

  Future<void> _onSignal(dynamic raw) async {
    if (raw is! Map) return;
    final pc = _pc;
    final type = raw['type'];
    final data = raw['data'];
    if (pc == null || data is! Map) return;

    final map = Map<String, dynamic>.from(data);

    if (type == 'offer') {
      await pc.setRemoteDescription(
        RTCSessionDescription(map['sdp'] as String?, 'offer'),
      );
      _remoteDescriptionSet = true;
      await _flushCandidates(pc);

      final answer = await pc.createAnswer();
      await pc.setLocalDescription(answer);
      _sendSignal('answer', {'type': answer.type, 'sdp': answer.sdp});
    } else if (type == 'answer') {
      await pc.setRemoteDescription(
        RTCSessionDescription(map['sdp'] as String?, 'answer'),
      );
      _remoteDescriptionSet = true;
      await _flushCandidates(pc);
    } else if (type == 'candidate') {
      final candidate = RTCIceCandidate(
        map['candidate'] as String?,
        map['sdpMid'] as String?,
        (map['sdpMLineIndex'] as num?)?.toInt(),
      );
      if (_remoteDescriptionSet) {
        await pc.addCandidate(candidate);
      } else {
        _pendingCandidates.add(candidate);
      }
    }
  }

  Future<void> _flushCandidates(RTCPeerConnection pc) async {
    final items = List<RTCIceCandidate>.from(_pendingCandidates);
    _pendingCandidates.clear();
    for (final c in items) {
      await pc.addCandidate(c);
    }
  }


  void _setStatus(String text) {
    if (mounted && !_leaving) setState(() => _status = text);
  }

  void _toggleMic() {
    _micOn = !_micOn;
    for (final t in _localStream?.getAudioTracks() ?? <MediaStreamTrack>[]) {
      t.enabled = _micOn;
    }
    setState(() {});
  }

  void _toggleCamera() {
    _camOn = !_camOn;
    for (final t in _localStream?.getVideoTracks() ?? <MediaStreamTrack>[]) {
      t.enabled = _camOn;
    }
    setState(() {});
  }

  Future<void> _switchCamera() async {
    final tracks = _localStream?.getVideoTracks() ?? <MediaStreamTrack>[];
    if (tracks.isNotEmpty) {
      await Helper.switchCamera(tracks.first);
    }
  }

  void _challengeDone() {
    final id = _challenge?['id'];
    _socket?.emit('challenge-done', {'id': id});
    setState(() => _challenge = null);
  }

  Future<void> _confirmLeave() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Leave the call?'),
        content: const Text(
          'Your video KYC may not be completed if you leave now. '
          'You can rejoin while the call window is still open.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Stay'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Leave'),
          ),
        ],
      ),
    );

    if (leave == true) _leave();
  }

  void _leave() {
    if (_leaving) return;
    _leaving = true;
    _cleanup();
    if (mounted) Navigator.of(context).pop();
  }

  void _fail(String message) {
    if (!mounted) return;
    setState(() {
      _hasError = true;
      _errorMessage = message;
    });
  }

  void _cleanup() {
    if (_cleaned) return;
    _cleaned = true;

    _socket?.dispose();
    _socket = null;

    for (final t in _localStream?.getTracks() ?? <MediaStreamTrack>[]) {
      t.stop();
    }
    _localStream?.dispose();
    _localStream = null;

    _closePeer();
    _localRenderer.dispose();
    _remoteRenderer.dispose();
  }

  @override
  void dispose() {
    _leaving = true;
    _cleanup();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_hasError) {
      return Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white),
            onPressed: _leave,
          ),
          title: const Text('Video KYC Call', style: TextStyle(color: Colors.white, fontSize: 16)),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.videocam_off_rounded, color: Colors.amberAccent, size: 64),
                const SizedBox(height: 16),
                Text(
                  'Cannot Join Video Call',
                  style: AppTextStyles.heading.copyWith(color: Colors.white),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                Text(
                  _errorMessage ?? 'Unable to establish video connection.',
                  style: AppTextStyles.bodySecondary.copyWith(color: Colors.white70),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                if (_permissionError && _permanentlyDenied) ...[
                  AppButton(
                    label: 'Open Settings',
                    onPressed: () async {
                      await openAppSettings();
                    },
                  ),
                  const SizedBox(height: 12),
                  TextButton(
                    onPressed: _retryAfterPermission,
                    child: const Text("I've enabled it — Try Again",
                        style: TextStyle(color: Colors.white70)),
                  ),
                ] else if (_permissionError)
                  AppButton(
                    label: 'Allow & Try Again',
                    onPressed: _retryAfterPermission,
                  ),
                if (_permissionError) const SizedBox(height: 12),
                _permissionError
                    ? TextButton(
                        onPressed: _leave,
                        child: const Text('Return to Video KYC',
                            style: TextStyle(color: Colors.white70)),
                      )
                    : AppButton(
                        label: 'Return to Video KYC',
                        onPressed: _leave,
                      ),
              ],
            ),
          ),
        ),
      );
    }

    if (!_isRendererInitialized) {
      return Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white),
            onPressed: _leave,
          ),
          title: const Text('Connecting Call...', style: TextStyle(color: Colors.white, fontSize: 16)),
        ),
        body: const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(color: Colors.white70),
              SizedBox(height: 16),
              Text('Connecting video and audio devices...', style: TextStyle(color: Colors.white70)),
            ],
          ),
        ),
      );
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: Stack(
            children: [
              Positioned.fill(
                child: (_isRendererInitialized && _peerConnected)
                    ? RTCVideoView(
                        _remoteRenderer,
                        objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                      )
                    : _buildWaiting(),
              ),
              Positioned(
                top: 12,
                right: 12,
                width: 110,
                height: 150,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                  child: Container(
                    color: Colors.black54,
                    child: (_isRendererInitialized && _camOn && _localStream != null)
                        ? RTCVideoView(
                            _localRenderer,
                            mirror: true,
                            objectFit:
                                RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                          )
                        : const Center(
                            child: Icon(Icons.videocam_off, color: Colors.white70),
                          ),
                  ),
                ),
              ),
              Positioned(
                top: 12,
                left: 8,
                right: 134,
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 20),
                      onPressed: _confirmLeave,
                      tooltip: 'Leave Call',
                    ),
                    Expanded(
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _chip(_status, Colors.black54),
                          if (_recording) _chip('● REC', Colors.red),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (_challenge != null)
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: 120,
                  child: _buildChallenge(),
                ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 24,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _control(
                      icon: _micOn ? Icons.mic : Icons.mic_off,
                      onTap: _toggleMic,
                      active: _micOn,
                    ),
                    const SizedBox(width: AppSpacing.md),
                    _control(
                      icon: _camOn ? Icons.videocam : Icons.videocam_off,
                      onTap: _toggleCamera,
                      active: _camOn,
                    ),
                    const SizedBox(width: AppSpacing.md),
                    _control(
                      icon: Icons.cameraswitch_outlined,
                      onTap: _switchCamera,
                      active: true,
                    ),
                    const SizedBox(width: AppSpacing.md),
                    _control(
                      icon: Icons.call_end,
                      onTap: _confirmLeave,
                      active: true,
                      color: Colors.red,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildWaiting() {
    return Container(
      color: const Color(0xFF111111),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(
            width: 36,
            height: 36,
            child: CircularProgressIndicator(strokeWidth: 3, color: Colors.white70),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            _status,
            textAlign: TextAlign.center,
            style: AppTextStyles.body.copyWith(color: Colors.white),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Please stay on this screen.',
            style: AppTextStyles.caption.copyWith(color: Colors.white54),
          ),
        ],
      ),
    );
  }

  Widget _buildChallenge() {
    final text = (_challenge?['text'] ?? 'Follow the officer\'s instruction').toString();
    final code = _challenge?['code']?.toString();

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: AppColors.primary, width: 1.5),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Officer request',
            style: AppTextStyles.caption.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          Text(text, style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w600)),
          if (code != null && code.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              code,
              style: AppTextStyles.heading.copyWith(letterSpacing: 4),
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          Align(
            alignment: Alignment.centerRight,
            child: ElevatedButton(
              onPressed: _challengeDone,
              child: const Text('Done'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _chip(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        text,
        style: AppTextStyles.caption.copyWith(color: Colors.white),
      ),
    );
  }

  Widget _control({
    required IconData icon,
    required VoidCallback onTap,
    required bool active,
    Color? color,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 56,
        height: 56,
        decoration: BoxDecoration(
          color: color ?? (active ? Colors.white24 : Colors.white),
          shape: BoxShape.circle,
        ),
        child: Icon(
          icon,
          color: color != null || active ? Colors.white : Colors.black,
        ),
      ),
    );
  }
}
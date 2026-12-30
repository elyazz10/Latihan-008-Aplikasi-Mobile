import 'dart:async';

import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:pertemuan_8/api/agora_config.dart';
import 'package:pertemuan_8/api/api_service.dart';
import 'package:pertemuan_8/models/call.dart';
import 'package:pertemuan_8/notification_service.dart';
import 'package:pertemuan_8/widgets/chat_widgets.dart';

/// [UAS - feature(video-call)] Layar Voice & Video Call langsung di dalam aplikasi.
///
/// Arsitektur:
///   1. Signaling & status panggilan: REST API Flask + MySQL + push FCM.
///   2. Streaming audio & video real-time: Agora RTC Engine (channel_name unik).
class CallScreen extends StatefulWidget {
  final CallSession call;
  final bool isCaller;
  final String peerName;
  final int avatarSeed;

  const CallScreen({
    super.key,
    required this.call,
    required this.isCaller,
    required this.peerName,
    this.avatarSeed = 0,
  });

  /// ID panggilan yang sedang aktif di layar (mencegah layar panggilan dobel).
  static int? activeCallId;

  @override
  State<CallScreen> createState() => _CallScreenState();
}

class _CallScreenState extends State<CallScreen> {
  RtcEngine? _engine;
  int? _remoteUid;
  bool _remoteCameraOff = false;
  bool _muted = false;
  bool _cameraOff = false;
  bool _speakerOn = true;
  bool _closing = false;
  String _statusLabel = 'Menghubungkan...';
  int _elapsedSec = 0;

  Timer? _durationTimer;
  Timer? _statusPollTimer;
  StreamSubscription? _pushSub;

  bool get _isVideo => widget.call.isVideo;

  @override
  void initState() {
    super.initState();
    CallScreen.activeCallId = widget.call.id;
    _speakerOn = _isVideo;
    _statusLabel = widget.isCaller ? 'Memanggil...' : 'Menghubungkan...';

    _pushSub = NotificationService.onForegroundMessage.listen((message) {
      final data = message.data;
      if (data['type'] == 'call_status' && data['call_id'] == '${widget.call.id}') {
        _handleRemoteStatus(data['status']?.toString() ?? '');
      }
    });

    // Cadangan polling status panggilan tiap 4 detik (jaga-jaga jika push telat)
    _statusPollTimer = Timer.periodic(const Duration(seconds: 4), (_) => _pollCallStatus());
    _initAgora();
  }

  @override
  void dispose() {
    if (CallScreen.activeCallId == widget.call.id) CallScreen.activeCallId = null;
    _durationTimer?.cancel();
    _statusPollTimer?.cancel();
    _pushSub?.cancel();
    _disposeAgora();
    super.dispose();
  }

  Future<void> _disposeAgora() async {
    final engine = _engine;
    _engine = null;
    if (engine != null) {
      try {
        await engine.leaveChannel();
        await engine.release();
      } catch (e) {
        debugPrint('[CALL] Error saat menutup Agora: $e');
      }
    }
  }

  Future<void> _initAgora() async {
    // 1. Minta izin mikrofon (dan kamera jika video call)
    final perms = <Permission>[
      Permission.microphone,
      if (_isVideo) Permission.camera,
    ];
    final results = await perms.request();
    final denied = results.values.any((s) => !s.isGranted);
    if (denied) {
      if (!mounted) return;
      _finishWithNotice(
        _isVideo
            ? 'Izin kamera & mikrofon dibutuhkan untuk Video Call'
            : 'Izin mikrofon dibutuhkan untuk Voice Call',
      );
      return;
    }

    try {
      final engine = createAgoraRtcEngine();
      await engine.initialize(const RtcEngineContext(
        appId: AgoraConfig.appId,
        channelProfile: ChannelProfileType.channelProfileCommunication,
      ));

      engine.registerEventHandler(RtcEngineEventHandler(
        onJoinChannelSuccess: (RtcConnection connection, int elapsed) {
          if (!mounted) return;
          setState(() {
            if (_remoteUid == null) {
              _statusLabel = widget.isCaller ? 'Berdering...' : 'Menunggu lawan...';
            }
          });
        },
        onUserJoined: (RtcConnection connection, int remoteUid, int elapsed) {
          if (!mounted) return;
          setState(() {
            _remoteUid = remoteUid;
            _remoteCameraOff = false;
            _statusLabel = 'Terhubung';
          });
          _startDurationTimer();
        },
        onUserMuteVideo: (RtcConnection connection, int remoteUid, bool muted) {
          if (!mounted) return;
          if (_remoteUid == remoteUid) {
            setState(() => _remoteCameraOff = muted);
          }
        },
        onRemoteVideoStateChanged: (
          RtcConnection connection,
          int remoteUid,
          RemoteVideoState state,
          RemoteVideoStateReason reason,
          int elapsed,
        ) {
          if (!mounted || _remoteUid != remoteUid) return;
          if (state == RemoteVideoState.remoteVideoStateStopped) {
            setState(() => _remoteCameraOff = true);
          } else if (state == RemoteVideoState.remoteVideoStateDecoding ||
              state == RemoteVideoState.remoteVideoStateStarting) {
            setState(() => _remoteCameraOff = false);
          }
        },
        onUserOffline: (RtcConnection connection, int remoteUid, UserOfflineReasonType reason) {
          if (!mounted) return;
          if (_remoteUid == remoteUid) {
            _finishWithNotice('Panggilan berakhir');
          }
        },
        onError: (ErrorCodeType err, String msg) {
          debugPrint('[CALL] Agora error $err: $msg');
          if (!mounted) return;
          if (err == ErrorCodeType.errInvalidToken ||
              err == ErrorCodeType.errTokenExpired ||
              err == ErrorCodeType.errInvalidAppId) {
            setState(() => _statusLabel = 'Agora butuh Testing Mode / Token ($err)');
          } else {
            setState(() => _statusLabel = 'Error Agora: ${err.name}');
          }
        },
        onConnectionStateChanged: (
          RtcConnection connection,
          ConnectionStateType state,
          ConnectionChangedReasonType reason,
        ) {
          debugPrint('[CALL] Agora state: $state reason: $reason');
          if (!mounted) return;
          if (reason == ConnectionChangedReasonType.connectionChangedInvalidToken ||
              reason == ConnectionChangedReasonType.connectionChangedTokenExpired ||
              reason == ConnectionChangedReasonType.connectionChangedRejectedByServer) {
            setState(() => _statusLabel = 'Agora ditolak: ubah ke Testing Mode / pakai Token');
          }
        },
      ));

      await engine.setClientRole(role: ClientRoleType.clientRoleBroadcaster);
      if (_isVideo) {
        await engine.enableVideo();
        await engine.startPreview();
      } else {
        await engine.enableAudio();
      }
      try {
        await engine.setDefaultAudioRouteToSpeakerphone(_speakerOn);
      } catch (e) {
        debugPrint('[CALL] setDefaultAudioRouteToSpeakerphone diabaikan: $e');
      }

      if (mounted) {
        setState(() => _engine = engine);
      }

      await engine.joinChannel(
        token: widget.call.agoraToken,
        channelId: widget.call.channelName,
        uid: 0,
        options: ChannelMediaOptions(
          clientRoleType: ClientRoleType.clientRoleBroadcaster,
          publishCameraTrack: _isVideo,
          publishMicrophoneTrack: true,
          autoSubscribeAudio: true,
          autoSubscribeVideo: _isVideo,
        ),
      );

      if (!mounted) {
        await engine.leaveChannel();
        await engine.release();
      }
    } catch (e) {
      debugPrint('[CALL] Gagal inisialisasi Agora: $e');
      if (mounted) _finishWithNotice('Gagal menyambungkan panggilan');
    }
  }

  void _startDurationTimer() {
    if (_durationTimer != null) return;
    _durationTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _elapsedSec++);
    });
  }

  Future<void> _pollCallStatus() async {
    if (_closing || !mounted) return;
    try {
      final latest = await ApiService.getCall(widget.call.id);
      if (!mounted) return;
      if (latest.isFinished) {
        _handleRemoteStatus(latest.status);
      } else if (latest.status == 'accepted' && _remoteUid == null) {
        setState(() => _statusLabel = 'Menyambungkan media...');
      }
    } on ApiException catch (e) {
      debugPrint('[CALL] Poll status error: $e');
    }
  }

  void _handleRemoteStatus(String status) {
    if (_closing) return;
    if (status == 'rejected') {
      _finishWithNotice('Panggilan ditolak');
    } else if (status == 'missed') {
      _finishWithNotice('Panggilan tidak terjawab');
    } else if (status == 'ended') {
      _finishWithNotice('Panggilan berakhir');
    }
  }

  Future<void> _hangUp() async {
    if (_closing) return;
    _closing = true;
    _durationTimer?.cancel();
    _statusPollTimer?.cancel();
    // Beri tahu server (dengan batas 3 detik agar tombol Tutup tidak pernah macet)
    try {
      await ApiService.endCall(widget.call.id).timeout(const Duration(seconds: 3));
    } catch (e) {
      debugPrint('[CALL] Gagal mengakhiri panggilan di server: $e');
    }
    try {
      await _disposeAgora().timeout(const Duration(seconds: 2));
    } catch (_) {}
    if (mounted) Navigator.pop(context);
  }

  Future<void> _finishWithNotice(String text) async {
    if (_closing) return;
    _closing = true;
    _durationTimer?.cancel();
    _statusPollTimer?.cancel();
    if (mounted) setState(() => _statusLabel = text);
    try {
      await _disposeAgora().timeout(const Duration(seconds: 2));
    } catch (_) {}
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    Navigator.pop(context);
  }

  Future<void> _toggleMute() async {
    final next = !_muted;
    await _engine?.muteLocalAudioStream(next);
    if (mounted) setState(() => _muted = next);
  }

  Future<void> _toggleCamera() async {
    if (!_isVideo || _engine == null) return;
    final next = !_cameraOff;
    if (mounted) setState(() => _cameraOff = next);
    try {
      if (next) {
        await _engine!.muteLocalVideoStream(true);
        await _engine!.enableLocalVideo(false);
        await _engine!.stopPreview();
      } else {
        await _engine!.enableLocalVideo(true);
        await _engine!.startPreview();
        await _engine!.muteLocalVideoStream(false);
      }
    } catch (e) {
      debugPrint('[CALL] Gagal ubah kamera: $e');
    }
  }

  Future<void> _switchCamera() async {
    if (!_isVideo) return;
    await _engine?.switchCamera();
  }

  Future<void> _toggleSpeaker() async {
    final next = !_speakerOn;
    try {
      await _engine?.setEnableSpeakerphone(next);
      if (mounted) setState(() => _speakerOn = next);
    } catch (e) {
      debugPrint('[CALL] Gagal ubah speaker: $e');
    }
  }

  String get _timerText {
    final m = (_elapsedSec ~/ 60).toString().padLeft(2, '0');
    final s = (_elapsedSec % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _hangUp();
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF0B141A),
        body: Stack(
          children: [
            // 1. Tampilan utama (video lawan atau layar voice call)
            Positioned.fill(child: _buildMainView()),

            // 2. Preview kamera kita (kotak kecil di pojok kanan atas saat video call)
            if (_isVideo && _engine != null && !_cameraOff)
              Positioned(
                top: MediaQuery.of(context).padding.top + 76,
                right: 16,
                width: 112,
                height: 158,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.white38, width: 1.5),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: AgoraVideoView(
                      controller: VideoViewController(
                        rtcEngine: _engine!,
                        canvas: const VideoCanvas(uid: 0),
                      ),
                    ),
                  ),
                ),
              ),

            // 3. Header atas: nama lawan + status / durasi
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Container(
                padding: EdgeInsets.fromLTRB(
                  16,
                  MediaQuery.of(context).padding.top + 14,
                  16,
                  20,
                ),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.black87, Colors.transparent],
                  ),
                ),
                child: Column(
                  children: [
                    Text(
                      widget.peerName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _remoteUid != null ? _timerText : _statusLabel,
                      style: const TextStyle(color: Colors.white70, fontSize: 14),
                    ),
                  ],
                ),
              ),
            ),

            // 4. Tombol kontrol bawah
            Positioned(
              left: 20,
              right: 20,
              bottom: MediaQuery.of(context).padding.bottom + 24,
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(36),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    if (_isVideo) ...[
                      _controlBtn(
                        icon: Icons.cameraswitch,
                        label: 'Putar',
                        onTap: _switchCamera,
                      ),
                      _controlBtn(
                        icon: _cameraOff ? Icons.videocam_off : Icons.videocam,
                        label: _cameraOff ? 'Kamera Off' : 'Kamera',
                        active: _cameraOff,
                        onTap: _toggleCamera,
                      ),
                    ] else ...[
                      _controlBtn(
                        icon: _speakerOn ? Icons.volume_up : Icons.volume_off,
                        label: 'Speaker',
                        active: _speakerOn,
                        onTap: _toggleSpeaker,
                      ),
                    ],
                    _controlBtn(
                      icon: _muted ? Icons.mic_off : Icons.mic,
                      label: _muted ? 'Bisukan' : 'Mic',
                      active: _muted,
                      onTap: _toggleMute,
                    ),
                    _controlBtn(
                      icon: Icons.call_end,
                      label: 'Tutup',
                      backgroundColor: Colors.red,
                      onTap: _hangUp,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMainView() {
    if (_isVideo && _engine != null && _remoteUid != null && !_remoteCameraOff) {
      return AgoraVideoView(
        controller: VideoViewController.remote(
          rtcEngine: _engine!,
          canvas: VideoCanvas(uid: _remoteUid),
          connection: RtcConnection(channelId: widget.call.channelName),
        ),
      );
    }

    // Sebelum lawan gabung, saat Voice Call, atau saat lawan mematikan kamera
    final subtitle = !_isVideo
        ? 'Panggilan Suara'
        : (_remoteUid != null && _remoteCameraOff
            ? 'Kamera lawan dimatikan'
            : 'Panggilan Video');
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF004D40), Color(0xFF0B141A)],
        ),
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white24, width: 3),
              ),
              child: ChatAvatar(
                name: widget.peerName,
                seed: widget.avatarSeed,
                radius: 56,
              ),
            ),
            const SizedBox(height: 20),
            Icon(
              !_isVideo
                  ? Icons.call
                  : (_remoteCameraOff ? Icons.videocam_off : Icons.videocam),
              color: Colors.white54,
              size: 28,
            ),
            const SizedBox(height: 8),
            Text(
              subtitle,
              style: const TextStyle(color: Colors.white60, fontSize: 15),
            ),
          ],
        ),
      ),
    );
  }

  Widget _controlBtn({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool active = false,
    Color? backgroundColor,
  }) {
    final bg = backgroundColor ?? (active ? Colors.white : Colors.white24);
    final fg = backgroundColor != null
        ? Colors.white
        : (active ? Colors.black87 : Colors.white);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
            child: Icon(icon, color: fg, size: 24),
          ),
        ),
        const SizedBox(height: 4),
        Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11)),
      ],
    );
  }
}

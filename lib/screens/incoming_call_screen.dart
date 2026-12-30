import 'dart:async';

import 'package:flutter/material.dart';
import 'package:pertemuan_8/api/api_service.dart';
import 'package:pertemuan_8/models/call.dart';
import 'package:pertemuan_8/notification_service.dart';
import 'package:pertemuan_8/screens/call_screen.dart';
import 'package:pertemuan_8/widgets/chat_widgets.dart';

/// [UAS - feature(video-call)] Layar Panggilan Masuk (Terima / Tolak).
///
/// Muncul otomatis saat menerima push FCM (type: "call_incoming")
/// atau lewat pengecekan cadangan GET /api/me/calls/incoming.
class IncomingCallScreen extends StatefulWidget {
  final CallSession call;

  const IncomingCallScreen({super.key, required this.call});

  /// ID panggilan masuk yang sedang ditampilkan (mencegah layar dobel).
  static int? activeIncomingCallId;

  @override
  State<IncomingCallScreen> createState() => _IncomingCallScreenState();
}

class _IncomingCallScreenState extends State<IncomingCallScreen> {
  bool _busy = false;
  Timer? _pollTimer;
  StreamSubscription? _pushSub;

  @override
  void initState() {
    super.initState();
    IncomingCallScreen.activeIncomingCallId = widget.call.id;

    _pushSub = NotificationService.onForegroundMessage.listen((message) {
      final data = message.data;
      if (data['type'] == 'call_status' && data['call_id'] == '${widget.call.id}') {
        final st = data['status']?.toString() ?? '';
        if (st == 'missed' || st == 'ended' || st == 'rejected') {
          _closeIfStillOpen();
        }
      }
    });

    // Cek tiap 2 detik apakah penelepon membatalkan panggilan
    _pollTimer = Timer.periodic(const Duration(seconds: 2), (_) => _checkStatus());
    _checkStatus();
  }

  @override
  void dispose() {
    if (IncomingCallScreen.activeIncomingCallId == widget.call.id) {
      IncomingCallScreen.activeIncomingCallId = null;
    }
    _pollTimer?.cancel();
    _pushSub?.cancel();
    super.dispose();
  }

  Future<void> _checkStatus() async {
    if (_busy || !mounted) return;
    try {
      final latest = await ApiService.getCall(widget.call.id);
      if (latest.isFinished && mounted) {
        _closeIfStillOpen();
      }
    } on ApiException catch (e) {
      debugPrint('[CALL] Cek status panggilan masuk error: $e');
    }
  }

  void _closeIfStillOpen() {
    if (!_busy && mounted) {
      _busy = true;
      Navigator.pop(context);
    }
  }

  Future<void> _accept() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final answered = await ApiService.answerCall(widget.call.id);
      if (!mounted) return;
      if (answered.isFinished) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Panggilan sudah berakhir')),
        );
        Navigator.pop(context);
        return;
      }
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => CallScreen(
            call: answered,
            isCaller: false,
            peerName: answered.callerName,
            avatarSeed: answered.callerId,
          ),
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _reject() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await ApiService.rejectCall(widget.call.id).timeout(const Duration(seconds: 3));
    } catch (e) {
      debugPrint('[CALL] Gagal menolak panggilan: $e');
    } finally {
      if (mounted) Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isVideo = widget.call.isVideo;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _reject();
      },
      child: Scaffold(
        body: Container(
          width: double.infinity,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF00695C), Color(0xFF0B141A)],
            ),
          ),
          child: SafeArea(
            child: Column(
              children: [
                const SizedBox(height: 48),
                Icon(
                  isVideo ? Icons.videocam : Icons.call,
                  color: Colors.white70,
                  size: 32,
                ),
                const SizedBox(height: 8),
                Text(
                  isVideo ? 'Panggilan Video Masuk' : 'Panggilan Suara Masuk',
                  style: const TextStyle(color: Colors.white70, fontSize: 16),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white30, width: 3),
                  ),
                  child: ChatAvatar(
                    name: widget.call.callerName,
                    seed: widget.call.callerId,
                    radius: 62,
                  ),
                ),
                const SizedBox(height: 24),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Text(
                    widget.call.callerName,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Sedang memanggil...',
                  style: TextStyle(color: Colors.white60, fontSize: 15),
                ),
                const Spacer(flex: 2),
                if (_busy)
                  const CircularProgressIndicator(color: Colors.white)
                else
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 48),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _actionBtn(
                          icon: Icons.call_end,
                          label: 'Tolak',
                          color: Colors.red,
                          onTap: _reject,
                        ),
                        _actionBtn(
                          icon: isVideo ? Icons.videocam : Icons.call,
                          label: 'Terima',
                          color: ChatColors.accent,
                          onTap: _accept,
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 48),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _actionBtn({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: Container(
            width: 68,
            height: 68,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: color.withValues(alpha: 0.4),
                  blurRadius: 12,
                  spreadRadius: 2,
                ),
              ],
            ),
            child: Icon(icon, color: Colors.white, size: 32),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          label,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 15,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

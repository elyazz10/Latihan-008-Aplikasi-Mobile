/// [UAS - feature(video-call)] Model sesi panggilan Voice / Video Call.
///
/// Data berasal dari endpoint /api/me/chats/{id}/call dan /api/me/calls/{id}
/// atau dari payload notifikasi FCM (type: "call_incoming").
class CallSession {
  final int id;
  final int conversationId;
  final int callerId;
  final int calleeId;
  final String callerName;
  final String calleeName;
  final String callType; // "voice" atau "video"
  final String channelName;
  final String status; // ringing, accepted, rejected, ended, missed
  final int durationSec;
  final String agoraToken; // token RTC yang dibuat dinamis oleh backend Flask

  const CallSession({
    required this.id,
    required this.conversationId,
    required this.callerId,
    required this.calleeId,
    required this.callerName,
    required this.calleeName,
    required this.callType,
    required this.channelName,
    required this.status,
    this.durationSec = 0,
    this.agoraToken = '',
  });

  bool get isVideo => callType == 'video';

  bool get isFinished =>
      status == 'rejected' || status == 'ended' || status == 'missed';

  factory CallSession.fromJson(Map<String, dynamic> json) => CallSession(
        id: json['id'] as int,
        conversationId: json['conversation_id'] as int,
        callerId: json['caller_id'] as int,
        calleeId: json['callee_id'] as int,
        callerName: (json['caller_name'] as String?) ?? 'Pengguna',
        calleeName: (json['callee_name'] as String?) ?? 'Pengguna',
        callType: (json['call_type'] as String?) ?? 'video',
        channelName: json['channel_name'] as String,
        status: (json['status'] as String?) ?? 'ringing',
        durationSec: (json['duration_sec'] as int?) ?? 0,
        agoraToken: (json['agora_token'] as String?) ?? '',
      );

  /// Membuat objek CallSession dari payload data FCM (semua nilai berupa String).
  factory CallSession.fromPushData(Map<String, dynamic> data) => CallSession(
        id: int.parse('${data['call_id']}'),
        conversationId: int.tryParse('${data['chat_id']}') ?? 0,
        callerId: int.tryParse('${data['caller_id']}') ?? 0,
        calleeId: 0,
        callerName: '${data['caller_name'] ?? 'Seseorang'}',
        calleeName: '',
        callType: '${data['call_type'] ?? 'video'}',
        channelName: '${data['channel_name']}',
        status: 'ringing',
      );
}

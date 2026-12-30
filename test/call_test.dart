// [UAS - feature(video-call)] Unit test model CallSession.
import 'package:flutter_test/flutter_test.dart';
import 'package:pertemuan_8/models/call.dart';

void main() {
  group('CallSession', () {
    test('fromJson membaca seluruh field panggilan video', () {
      final c = CallSession.fromJson({
        'id': 7,
        'conversation_id': 3,
        'caller_id': 1,
        'callee_id': 2,
        'caller_name': 'Ahmad Ilyas',
        'callee_name': 'Sari Dewi',
        'call_type': 'video',
        'channel_name': 'chat_3_1798470000',
        'status': 'ringing',
        'duration_sec': 0,
      });
      expect(c.id, 7);
      expect(c.isVideo, isTrue);
      expect(c.isFinished, isFalse);
      expect(c.callerName, 'Ahmad Ilyas');
      expect(c.channelName, 'chat_3_1798470000');
    });

    test('fromPushData membaca payload FCM panggilan suara', () {
      final c = CallSession.fromPushData({
        'type': 'call_incoming',
        'call_id': '9',
        'chat_id': '4',
        'caller_id': '5',
        'caller_name': 'Budi',
        'call_type': 'voice',
        'channel_name': 'chat_4_1798470100',
      });
      expect(c.id, 9);
      expect(c.conversationId, 4);
      expect(c.isVideo, isFalse);
      expect(c.callerName, 'Budi');
      expect(c.status, 'ringing');
    });

    test('isFinished true untuk rejected, ended, missed', () {
      CallSession make(String status) => CallSession(
            id: 1,
            conversationId: 1,
            callerId: 1,
            calleeId: 2,
            callerName: 'A',
            calleeName: 'B',
            callType: 'video',
            channelName: 'ch',
            status: status,
          );
      expect(make('ringing').isFinished, isFalse);
      expect(make('accepted').isFinished, isFalse);
      expect(make('rejected').isFinished, isTrue);
      expect(make('ended').isFinished, isTrue);
      expect(make('missed').isFinished, isTrue);
    });
  });
}

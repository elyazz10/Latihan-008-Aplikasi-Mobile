
import 'dart:async';
import 'dart:convert';
 
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:pertemuan_8/api/api_config.dart';
import 'package:pertemuan_8/models/app_notification.dart';
import 'package:pertemuan_8/models/call.dart';
import 'package:pertemuan_8/models/chat.dart';
import 'package:pertemuan_8/models/run.dart';
import 'package:pertemuan_8/models/user_profile.dart';


/// Error dari API, berisi pesan yang siap ditampilkan ke user.
class ApiException implements Exception {
  final String message;
  final int? statusCode;
 
  /// Error per field dari server (status 422), contoh: {"nim": "NIM sudah terdaftar"}
  final Map<String, String> fieldErrors;
 
  ApiException(this.message, {this.statusCode, this.fieldErrors = const {}});
 
  @override
  String toString() => message;
}
 
/// Semua komunikasi aplikasi dengan backend ada di sini.
/// Halaman (screen) TIDAK memanggil http langsung, cukup memanggil ApiService.
class ApiService {
  ApiService._();

  /// Client HTTP tetap agar koneksi TCP/TLS dipakai ulang (hemat handshake & lebih cepat).
  static http.Client _client = http.Client();

  static void _resetClient() {
    _client.close();
    _client = http.Client();
  }
 
  // ================================================================
  //  BAGIAN 1 — "Mesin" request: header, kirim, baca JSON, cek error
  // ================================================================
 
  /// Header untuk setiap request.
  /// Firebase ID token dikirim sebagai Bearer token → backend tahu siapa kita.
  static Future<Map<String, String>> _headers() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw ApiException('Anda belum login', statusCode: 401);
    }
    // getIdToken() otomatis memperbarui token jika sudah kedaluwarsa (berlaku 1 jam)
    final idToken = await user.getIdToken();
    return {
      'Authorization': 'Bearer $idToken',
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      'ngrok-skip-browser-warning': 'true',
    };
  }
 
  /// Kirim request lalu kembalikan JSON respons (Map).
  /// Melempar [ApiException] jika gagal.
  static Future<Map<String, dynamic>> _send(
    String method,
    String path, {
    Map<String, dynamic>? body,
  }) async {
    final url = Uri.parse('${ApiConfig.baseUrl}$path');
    final headers = await _headers();
    final encoded = body == null ? null : jsonEncode(body);
 
    late http.Response response;
    for (var attempt = 0; attempt < 3; attempt++) {
      try {
        final Future<http.Response> request = switch (method) {
          'GET' => _client.get(url, headers: headers),
          'POST' => _client.post(url, headers: headers, body: encoded),
          'PUT' => _client.put(url, headers: headers, body: encoded),
          'PATCH' => _client.patch(url, headers: headers, body: encoded),
          'DELETE' => _client.delete(url, headers: headers, body: encoded),
          _ => throw ArgumentError('Method tidak dikenal: $method'),
        };
        response = await request.timeout(ApiConfig.timeout);
        break;
      } on TimeoutException {
        if (attempt < 2) {
          _resetClient();
          await Future.delayed(const Duration(milliseconds: 400));
          continue;
        }
        throw ApiException('Server tidak merespons. Coba lagi nanti.');
      } on http.ClientException catch (e) {
        if (attempt < 2) {
          _resetClient();
          await Future.delayed(const Duration(milliseconds: 400));
          continue;
        }
        // Server mati, IP salah, beda jaringan WiFi, dsb.
        throw ApiException(
          'Tidak bisa terhubung ke server (${ApiConfig.baseUrl}).\n${e.message}',
        );
      } on Exception catch (e) {
        // HandshakeException / SocketException sesaat (sering terjadi di tunnel ngrok)
        if (attempt < 2) {
          _resetClient();
          await Future.delayed(const Duration(milliseconds: 400));
          continue;
        }
        throw ApiException('Koneksi ke server terputus. Coba lagi.\n$e');
      }
    }
 
    debugPrint('[API] $method $path → ${response.statusCode}');
 
    Map<String, dynamic> json;
    try {
      json = jsonDecode(response.body) as Map<String, dynamic>;
    } on FormatException {
      throw ApiException(
        'Respons server bukan JSON (status ${response.statusCode})',
        statusCode: response.statusCode,
      );
    }
 
    if (json['success'] != true) {
      final errors = (json['errors'] as Map?)?.map(
            (key, value) => MapEntry(key.toString(), value.toString()),
          ) ??
          {};
      throw ApiException(
        json['message']?.toString() ?? 'Terjadi kesalahan',
        statusCode: response.statusCode,
        fieldErrors: errors,
      );
    }
    return json;
  }
 
  // ================================================================
  //  BAGIAN 2 — Endpoint: satu fungsi untuk satu endpoint
  // ================================================================
 
  /// POST /api/me/login — catat login & ambil profil dari MySQL.
  static Future<UserProfile> login() async {
    final json = await _send('POST', '/me/login');
    return UserProfile.fromJson(json['data'] as Map<String, dynamic>);
  }
 
  /// GET /api/me — profil user yang sedang login.
  static Future<UserProfile> getProfile() async {
    final json = await _send('GET', '/me');
    return UserProfile.fromJson(json['data'] as Map<String, dynamic>);
  }
 
  /// PUT /api/me — ubah profil.
  static Future<UserProfile> updateProfile({
    required String name,
    required String nim,
    required String prodi,
    int? angkatan,
    String? phone,
  }) async {
    final json = await _send('PUT', '/me', body: {
      'name': name,
      'nim': nim,
      'prodi': prodi,
      'angkatan': angkatan,
      'phone': phone,
    });
    return UserProfile.fromJson(json['data'] as Map<String, dynamic>);
  }
 
  /// POST /api/me/devices — daftarkan FCM token HP ini.
  static Future<void> registerDevice(String fcmToken) async {
    await _send('POST', '/me/devices', body: {
      'fcm_token': fcmToken,
      'platform': defaultTargetPlatform.name, // "android" / "iOS"
    });
  }
 
  /// DELETE /api/me/devices/{token} — dipanggil saat logout.
  static Future<void> unregisterDevice(String fcmToken) async {
    await _send('DELETE', '/me/devices/${Uri.encodeComponent(fcmToken)}');
  }
 
  /// GET /api/me/notifications — kotak masuk.
  static Future<NotificationPage> getNotifications({bool unreadOnly = false}) async {
    final query = unreadOnly ? '?unread=1' : '';
    final json = await _send('GET', '/me/notifications$query');
    final list = (json['data'] as List)
        .map((item) => AppNotification.fromJson(item as Map<String, dynamic>))
        .toList();
    return NotificationPage(items: list, unreadCount: json['unread_count'] as int);
  }
 
  /// PATCH /api/me/notifications/{id}/read
  static Future<void> markAsRead(int notificationId) async {
    await _send('PATCH', '/me/notifications/$notificationId/read');
  }
 
  /// PATCH /api/me/notifications/read-all
  static Future<void> markAllAsRead() async {
    await _send('PATCH', '/me/notifications/read-all');
  }

  // ================================================================
  //  BAGIAN 3 — [Materi 10] Chat
  // ================================================================

  /// GET /api/me/contacts?search= — user yang bisa diajak chat.
  static Future<List<ChatUser>> getContacts({String search = ''}) async {
    final query = search.isEmpty ? '' : '?search=${Uri.encodeQueryComponent(search)}';
    final json = await _send('GET', '/me/contacts$query');
    return (json['data'] as List)
        .map((item) => ChatUser.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  /// GET /api/me/chats — daftar percakapan + total belum dibaca.
  static Future<ChatList> getChats() async {
    final json = await _send('GET', '/me/chats');
    final items = (json['data'] as List)
        .map((item) => Conversation.fromJson(item as Map<String, dynamic>))
        .toList();
    return ChatList(items: items, totalUnread: json['total_unread'] as int? ?? 0);
  }

  /// POST /api/me/chats — buka chat dengan user lain (dibuat jika belum ada).
  static Future<Conversation> openChat(int userId) async {
    final json = await _send('POST', '/me/chats', body: {'user_id': userId});
    return Conversation.fromJson(json['data'] as Map<String, dynamic>);
  }

  /// GET /api/me/chats/{id}/messages
  ///   afterId  → hanya pesan BARU setelah id ini (polling)
  ///   beforeId → pesan LAMA sebelum id ini (scroll ke atas)
  static Future<MessagePage> getMessages(int chatId, {int? afterId, int? beforeId}) async {
    final params = <String>[
      if (afterId != null) 'after_id=$afterId',
      if (beforeId != null) 'before_id=$beforeId',
    ];
    final query = params.isEmpty ? '' : '?${params.join('&')}';
    final json = await _send('GET', '/me/chats/$chatId/messages$query');
    return MessagePage(
      messages: (json['data'] as List)
          .map((item) => ChatMessage.fromJson(item as Map<String, dynamic>))
          .toList(),
      deliveredUpTo: json['delivered_up_to'] as int? ?? 0,
      readUpTo: json['read_up_to'] as int? ?? 0,
      hasMore: json['has_more'] as bool? ?? false,
      peer: json['peer'] == null
          ? null
          : ChatUser.fromJson(json['peer'] as Map<String, dynamic>),
    );
  }

  /// POST /api/me/chats/{id}/messages — kirim pesan.
  /// clientId yang sama boleh dikirim ulang: server tidak akan membuat pesan dobel.
  static Future<ChatMessage> sendMessage(int chatId, String body, String clientId) async {
    final json = await _send('POST', '/me/chats/$chatId/messages',
        body: {'body': body, 'client_id': clientId});
    return ChatMessage.fromJson(json['data'] as Map<String, dynamic>);
  }

  /// PATCH /api/me/chats/{id}/read — semua pesan di chat ini sudah dibaca.
  static Future<void> markChatRead(int chatId) async {
    await _send('PATCH', '/me/chats/$chatId/read');
  }

  // ================================================================
  //  BAGIAN 4 — [Materi 12] Pelacak lari
  // ================================================================

  /// POST /api/me/runs — simpan satu lari (ringkasan + semua titik GPS).
  /// clientId yang sama boleh dikirim ulang: server tidak membuat data dobel.
  static Future<RunSummary> saveRun(NewRun run) async {
    final json = await _send('POST', '/me/runs', body: run.toJson());
    return RunSummary.fromJson(json['data'] as Map<String, dynamic>);
  }

  /// GET /api/me/runs — riwayat lari saya + total.
  ///   beforeId → halaman berikutnya (lari yang lebih lama)
  static Future<RunHistoryPage> getRuns({int? beforeId, int limit = 20}) async {
    final query = '?limit=$limit${beforeId != null ? '&before_id=$beforeId' : ''}';
    final json = await _send('GET', '/me/runs$query');
    return RunHistoryPage(
      items: (json['data'] as List)
          .map((item) => RunSummary.fromJson(item as Map<String, dynamic>))
          .toList(),
      hasMore: json['has_more'] as bool? ?? false,
      totals: RunTotals.fromJson(json['summary'] as Map<String, dynamic>?),
    );
  }

  /// GET /api/me/runs/{id} — detail + jalur lengkap.
  static Future<RunDetail> getRun(int runId) async {
    final json = await _send('GET', '/me/runs/$runId');
    return RunDetail.fromJson(json['data'] as Map<String, dynamic>);
  }

  /// DELETE /api/me/runs/{id}
  static Future<void> deleteRun(int runId) async {
    await _send('DELETE', '/me/runs/$runId');
  }

  // ================================================================
  //  BAGIAN 5 — [UAS - feature(video-call)] Voice & Video Call In-App
  // ================================================================

  /// POST /api/me/chats/{id}/call — mulai panggilan voice / video + push FCM ke lawan.
  static Future<CallSession> startCall(int chatId, {String callType = 'video'}) async {
    final json = await _send('POST', '/me/chats/$chatId/call', body: {
      'call_type': callType,
    });
    return CallSession.fromJson(json['data'] as Map<String, dynamic>);
  }

  /// GET /api/me/calls/incoming — cek panggilan masuk (cadangan jika push FCM telat).
  static Future<CallSession?> getIncomingCall() async {
    final json = await _send('GET', '/me/calls/incoming');
    final data = json['data'];
    if (data == null) return null;
    return CallSession.fromJson(data as Map<String, dynamic>);
  }

  /// GET /api/me/calls/{id} — ambil status terbaru panggilan.
  static Future<CallSession> getCall(int callId) async {
    final json = await _send('GET', '/me/calls/$callId');
    return CallSession.fromJson(json['data'] as Map<String, dynamic>);
  }

  /// PATCH /api/me/calls/{id}/answer — terima panggilan masuk.
  static Future<CallSession> answerCall(int callId) async {
    final json = await _send('PATCH', '/me/calls/$callId/answer');
    return CallSession.fromJson(json['data'] as Map<String, dynamic>);
  }

  /// PATCH /api/me/calls/{id}/reject — tolak panggilan masuk.
  static Future<CallSession> rejectCall(int callId) async {
    final json = await _send('PATCH', '/me/calls/$callId/reject');
    return CallSession.fromJson(json['data'] as Map<String, dynamic>);
  }

  /// PATCH /api/me/calls/{id}/end — akhiri / batalkan panggilan.
  static Future<CallSession> endCall(int callId) async {
    final json = await _send('PATCH', '/me/calls/$callId/end');
    return CallSession.fromJson(json['data'] as Map<String, dynamic>);
  }
}


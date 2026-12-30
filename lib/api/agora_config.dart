/// [UAS - feature(video-call)] Konfigurasi Agora RTC untuk Voice & Video Call in-app.
///
/// Mode Testing Agora hanya membutuhkan App ID (gratis 10.000 menit/bulan).
/// Bisa diganti saat build lewat: --dart-define=AGORA_APP_ID=...
class AgoraConfig {
  AgoraConfig._();

  static const String appId = String.fromEnvironment(
    'AGORA_APP_ID',
    defaultValue: '9c255aeb6ddd47a6ab3cf1c5c5a5668f',
  );
}

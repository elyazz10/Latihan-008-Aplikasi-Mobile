# Tugas Aplikasi Mobile 
 **Firebase Authentication** dan **Firebase Cloud Messaging (FCM)**.


- **Nama:** Ahmad Ilyas
- **NIM:** 1125170130
- **Kelas:** TI25KS
- **Prodi:** Teknik Informatika

---

## Akun Demo Pengujian
Untuk mencoba login ke dalam aplikasi:
- **Email:** `user@test.com`
- **Password:** `usertest`

---

## Alur Pengujian & Bukti Screenshot

### 1. Dashboard User & Pengambilan Token FCM
Setelah berhasil login, aplikasi langsung masuk ke halaman Dashboard. Di sini muncul data user (UID, email, status verifikasi) dan **card FCM Token**. Token perangkat ini tinggal disalin pakai tombol "Salin Token" buat ditempel ke web pengirim notifikasi.

<p align="center">
  <img src="screenshots/dashboard_user.jpg" width="300" alt="Dashboard User">
</p>

---

### 2. Kirim Notifikasi via Web PHP (FCM Sender)
Pengujian pengiriman notifikasi dilakukan menggunakan backend client berbasis PHP yang dijalankan secara lokal di `http://localhost:8000/`.

Di form ini diisi:
- **Token Tujuan:** Menempelkan token FCM dari HP yang disalin di Dashboard.
- **Judul:** Diskon
- **Isi Pesan:** BELI SKRG DISKON 50%
- **URL Gambar:** Link gambar promo banner diskon
- **Data Tambahan:** `kategori=promo` dan `id_pesan=001` (dikirim sebagai payload data untuk menguji logika Tugas 1).

![FCM Sender Web](screenshots/fcm_sender_web.png)

---

### 3. Notifikasi Berhasil Diterima di HP (Status Bar)
Begitu tombol kirim ditekan di web PHP, notifikasi langsung masuk secara real-time ke notification tray / status bar HP lengkap dengan judul, isi teks, dan banner gambar promonya.

<p align="center">
  <img src="screenshots/notif_status_bar.jpg" width="300" alt="Notifikasi Status Bar">
</p>

---

### 4. Halaman Detail Notifikasi & Pengerjaan Tugas 1 (Icon Promo)
Saat banner notifikasi di status bar di-klik, aplikasi otomatis membuka halaman **Detail Notifikasi**:
- **Logika Tugas 1 Terpenuhi:** Karena pada payload data dikirim `"kategori": "promo"`, ikon di bagian atas otomatis berubah menjadi **keranjang belanja warna oranye** (`Icons.shopping_cart`), bukan ikon lonceng default.
- Data payload tambahan (`id_pesan: 001` dan `kategori: promo`) juga sukses ditampilkan di card data.

<p align="center">
  <img src="screenshots/detail_notif_promo.png" width="300" alt="Detail Notifikasi Promo">
</p>

---

### 5. Catatan Perbaikan Bug Gambar (Fix Layar Merah)
pas tahap awal pengerjaan, aplikasi sempat mengalami error layar merah,dengan pesan error:
```
type 'Null' is not a subtype of type 'String'
```

pas saya cari tau penyebabnya adalah pemanggilan langsung `Image.network(data["image"])` jadi pas nerima notifi teks/promo biasa yang gak menyertakan link gambar.

<p align="center">
  <img src="screenshots/error_layar_merah.png" width="300" alt="Error Layar Merah">
</p>

**Solusi:**  
ditambahkan kondisi pengaman null check `if (data['image'] != null)` sebelum widget image dirender. Dengan begitu, aplikasi tetap berjalan lancar dan aman baik saat notifikasi memiliki gambar maupun tidak.

---

### 6. Pengerjaan Tugas 2 (Subscribe & Unsubscribe Topic "kelas")
Menambahkan tombol **Subscribe** dan **Unsubscribe** untuk topic broadcast `"kelas"` pada Dashboard User:
- **Subscribe Topic:** Saat tombol hijau ditekan, perangkat berlangganan ke topic `"kelas"` dan muncul notifikasi SnackBar hijau *"Berhasil Subscribe ke topic 'kelas'"*. Ketika ada notifikasi broadcast dikirim ke topic kelas, pesan akan diterima oleh HP.
- **Unsubscribe Topic:** Saat tombol merah ditekan, perangkat berhenti berlangganan dari topic `"kelas"` dan muncul SnackBar merah *"Berhasil Unsubscribe dari topic 'kelas'"*. Setelah di-unsubscribe, pesan yang dikirim ke topic kelas terbukti tidak akan masuk lagi ke HP.

<p align="center">
  <img src="screenshots/topic_subscribe.jpg" width="300" alt="Subscribe Topic Kelas">
  &nbsp;&nbsp;&nbsp;&nbsp;
  <img src="screenshots/topic_unsubscribe.jpg" width="300" alt="Unsubscribe Topic Kelas">
</p>

---

## Pertemuan 11 — Integrasi REST API Flask (`v2` — Flutter + Backend + Ngrok)
Di update terbaru ini, aplikasi Flutter udah disambungin langsung ke backend **Notification API (Python Flask + MySQL)** pakai package `http` dan autentikasi `Authorization: Bearer <Firebase ID Token>`. Biar backend lokal di laptop bisa diakses dari HP mana aja (gak harus satu WiFi / kabel USB), server Flask-nya dipublish pakai **ngrok**:
- **URL Backend (ngrok):** `https://canning-sandbank-kindness.ngrok-free.dev` (API base URL: `https://canning-sandbank-kindness.ngrok-free.dev/api`)
- **Alur Login & Auto-Sync ke Database:** Karena aplikasi belum ada fitur register/daftar akun sendiri, akun login untuk teman-teman dibuatkan dulu oleh saya lewat Firebase Authentication. Setelah itu mereka cukup install APK `v2` dan login pakai akun yang udah dibuatkan. Begitu berhasil login, aplikasi otomatis manggil `POST /api/me/login` dan `POST /api/me/devices` — jadi **data user dan device (FCM token HP) langsung otomatis masuk dan auto-update ke database MySQL** tanpa perlu input atau copas token manual lagi. Saat user logout, token HP-nya juga otomatis dihapus dari database lewat `DELETE /api/me/devices/<token>`.
- **Dashboard Profil Baru:** Nampilin foto profil, nama, email, NIM, Prodi, Angkatan, No. HP, Role, badge jumlah notifikasi belum dibaca di pojok kanan atas, serta menu **Ubah profil** dan **Kotak Masuk**.
- **Halaman Ubah Profil (`PUT /api/me`):** User bisa langsung edit Nama, NIM, Prodi, Angkatan, dan No. HP dari aplikasi dan langsung ter-update ke MySQL, lengkap sama validasi form & pesan error dari server (misal NIM udah terdaftar).
- **Halaman Kotak Masuk Notifikasi (`GET /api/me/notifications`):** Nampilin riwayat notifikasi yang pernah masuk ke akun user, bisa filter belum dibaca, dan otomatis nandain sudah dibaca (`PATCH /api/me/notifications/<id>/read` atau `read-all`).

<p align="center">
  <img src="screenshots/dashboard_api_v2.jpg" width="300" alt="Dashboard Ahmad Ilyas">
</p>

**Bukti Fitur Ubah Profil (`PUT /api/me`):**  
Pas user baru pertama kali login (contohnya `rani@test.com`), data profilnya masih kosong (`-`) dan muncul peringatan kuning *"Lengkapi profil Anda"*. Begitu user klik menu **Ubah profil** dan nyimpan datanya, profil langsung ter-update di aplikasi (peringatan kuning hilang, inisial & data langsung berubah) sekaligus otomatis tersimpan ke database MySQL:

<p align="center">
  <img src="screenshots/profil_sebelum_diisi.jpg" width="260" alt="Profil Sebelum Diisi">
  &nbsp;&nbsp;&nbsp;&nbsp;
  <img src="screenshots/profil_sesudah_diisi.jpg" width="260" alt="Profil Sesudah Diisi">
</p>

Bukti tunneling **ngrok** yang aktif meneruskan URL publik `https://canning-sandbank-kindness.ngrok-free.dev` ke server Flask lokal `http://localhost:5000`, lengkap dengan log request dari Web Admin dan aplikasi HP (`200 OK` & `201 CREATED`):

![Ngrok Tunneling Backend](screenshots/ngrok_tunnel.jpg)

**Bukti Auto-Sync User & Device ke Database MySQL (HeidiSQL):**  
Setelah teman-teman install APK `v2` dan login pakai akun masing-masing (`deni@test.com`, `julay@test.com`, `mutaqqin@test.com`, `rani@test.com`, `ncek@test.com`, dll.) lalu melengkapi profil di aplikasi, semua data profil dan FCM token HP mereka langsung otomatis masuk dan ter-update di tabel `users` (total 14 user) dan tabel `devices` (7 device terdaftar):

![Tabel Users MySQL Auto Sync](screenshots/db_users_v2.jpg)

![Tabel Devices MySQL Auto Sync](screenshots/db_devices_v2.png)

Data user dan device yang masuk ke MySQL tadi juga langsung tampil otomatis di **Web Admin** lewat URL ngrok (tercatat **15 user terdaftar**, **8 device**, dan **36 notifikasi terkirim**), termasuk di halaman **Data User (`/users`)** dan **Device Terdaftar (`/devices`)**:

![Dashboard Web Admin v2](screenshots/web_admin_stats_v2.png)

![Data User di Web Admin v2](screenshots/web_users_v2.jpg)

![Device Terdaftar di Web Admin v2](screenshots/web_devices_v2.png)

**Bukti Notifikasi Berhasil Masuk ke Banyak HP Teman:**  
Pengujian kirim notifikasi ber-gambar ke masing-masing HP teman lewat Web Admin sukses masuk secara real-time di perangkat mereka:

<p align="center">
  <img src="screenshots/notif_hp_julay.jpg" width="220" alt="Notif Masuk HP Julay">
  &nbsp;&nbsp;
  <img src="screenshots/notif_hp_mutaqqin.jpg" width="220" alt="Notif Masuk HP Mutaqqin">
  &nbsp;&nbsp;
  <img src="screenshots/notif_hp_deni.jpg" width="220" alt="Notif Masuk HP Deni">
  <br><br>
  <img src="screenshots/notif_hp_rani.jpg" width="220" alt="Notif Masuk HP Rani">
  &nbsp;&nbsp;
  <img src="screenshots/notif_hp_anggara.jpg" width="220" alt="Notif Masuk HP Anggara">
</p>

**Bukti Kotak Masuk, Detail Notifikasi & Status "Sudah Dibaca" (`PATCH /api/me/notifications/<id>/read`):**  
Semua notifikasi yang masuk otomatis tersimpan di menu **Kotak Masuk** aplikasi (bisa filter *Belum dibaca saja* dan tandai semua dibaca). Begitu notifikasi diklik di HP (contohnya `rani@test.com` membuka notif `"WOI - TEST,RAN MASUK GA?"`), halaman Detail Notifikasi terbuka dan status **Dibaca** di halaman Riwayat Web Admin otomatis berubah jadi **`1 / 1`** secara real-time:

<p align="center">
  <img src="screenshots/kotak_masuk_hp.png" width="260" alt="Halaman Kotak Masuk Notifikasi">
  &nbsp;&nbsp;&nbsp;&nbsp;
  <img src="screenshots/detail_notif_rani.png" width="260" alt="Detail Notifikasi Dibuka di HP Teman">
</p>

![Riwayat Notifikasi dan Status Dibaca di Web Admin](screenshots/riwayat_dibaca_web.png)

---

## Ringkasan Fitur
- **Firebase Auth:** Login email & password, Auth Gate otomatis (`StreamBuilder`), dan logout.
- **Firebase Cloud Messaging:** Pengambilan token FCM, penerima notifikasi foreground/background/terminated, serta navigasi langsung ke halaman detail saat notif di-klik.
- **Tugas 1:** Ikon detail berubah dinamis menjadi keranjang belanja jika menerima payload kategori promo.
- **Tugas 2:** Tombol Subscribe dan Unsubscribe topic "kelas" di Dashboard lengkap dengan feedback SnackBar.
- **Integrasi REST API (`v2`):** Sinkronisasi profil & token HP otomatis ke backend Flask + MySQL, halaman edit profil, dan kotak masuk notifikasi dengan status baca.
- **Null Safety:** Proteksi rendering gambar agar halaman detail tidak crash saat data gambar null.

---

## Cara Menjalankan

### Cara 1: Langsung Install APK (Release `v2`)
Kalau mau langsung nyoba aplikasinya di HP Android tanpa perlu compile ulang:
1. Download file **`app-release.apk`** di halaman [GitHub Releases (`v2`)](https://github.com/elyazz10/Latihan-008-Aplikasi-Mobile/releases/tag/v2).
2. Install APK-nya di HP Android (aktifkan izin *Install from unknown sources* jika diminta).
3. Buka aplikasi lalu login pakai akun masing-masing yang sudah terdaftar — begitu berhasil login, data user dan FCM token HP langsung otomatis masuk ke database backend.

### Cara 2: Jalankan dari Source Code (Flutter)
1. Clone repositori:
   ```bash
   git clone https://github.com/elyazz10/Latihan-008-Aplikasi-Mobile.git
   ```
2. Ambil dependensi:
   ```bash
   flutter pub get
   ```
3. Pastikan file konfigurasi `google-services.json` sudah ada di folder `android/app/`.
4. Jalankan aplikasi (bisa langsung diarahkan ke backend ngrok):
   ```bash
   flutter run --dart-define=API_BASE_URL=https://canning-sandbank-kindness.ngrok-free.dev/api
   ```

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

## Ringkasan Fitur
- **Firebase Auth:** Login email & password, Auth Gate otomatis (`StreamBuilder`), dan logout.
- **Firebase Cloud Messaging:** Pengambilan token FCM, penerima notifikasi foreground/background/terminated, serta navigasi langsung ke halaman detail saat notif di-klik.
- **Tugas 1:** Ikon detail berubah dinamis menjadi keranjang belanja jika menerima payload kategori promo.
- **Tugas 2:** Tombol Subscribe dan Unsubscribe topic "kelas" di Dashboard lengkap dengan feedback SnackBar.
- **Null Safety:** Proteksi rendering gambar agar halaman detail tidak crash saat data gambar null.

---

## Cara Menjalankan

1. Clone repositori:
   ```bash
   git clone https://github.com/elyazz10/Latihan-008-Aplikasi-Mobile.git
   ```
2. Ambil dependensi:
   ```bash
   flutter pub get
   ```
3. Pastikan file konfigurasi `google-services.json` sudah ada di folder `android/app/`.
4. Jalankan aplikasi:
   ```bash
   flutter run
   ```

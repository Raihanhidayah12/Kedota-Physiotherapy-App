# Kedota Physiotherapy App

> **"Your Comfort, Our Care"** — Aplikasi layanan fisioterapi berbasis Flutter dan Supabase.

Kedota adalah aplikasi pasien untuk mengelola akun, membuat janji terapi, memantau progres, menerima pengingat, dan mengatur pembayaran. Aplikasi mendukung Android, iOS, dan Web melalui Flutter.

## Status Saat Ini

- Framework: Flutter dengan Dart SDK `^3.12.2` (`version: 2.0.0+2`, dual-release feature toggle via `AppFeatureFlags`)
- Backend: Supabase Auth, PostgreSQL, Storage, REST API, RPC, dan 9 Edge Functions (`update-pin`, `client-error-log`, `ai-chat`, `delete-account`, `send-otp`, `verify-otp`, `midtrans-create-transaction`, `midtrans-webhook`, `midtrans-status`)
- Bahasa UI: Bahasa Indonesia (default) dan English melalui kamus terpusat di `lib/l10n/app_language.dart`
- Peta & Geocoding: `flutter_map` (Google Maps → Geoapify → OpenStreetMap tiles & geocoding dengan fallback otomatis)
- OTP & Pembayaran: Infrastruktur server **WhatsApp OTP** (utama) + **SMS OTP resmi** (fallback) via `send-otp`/`verify-otp`, serta **Midtrans** (Core API QRIS/e-Wallet/VA & Snap) via `midtrans-*` sudah terpasang dan live; aplikasi otomatis menjaga **fallback mode demo lokal** selama API key/secret provider produksi belum diisi di Supabase Secrets
- Environment: URL dan anon key Supabase dibaca dari file `.env` (dibundel sebagai asset)
- Pengujian: unit/widget, benchmark performa, dan responsive sweep (`146` test lokal pada `28` file lulus via `flutter test -j 1`); selalu jalankan `flutter test -j 1` pada checkout terkini untuk verifikasi

---

## 📌 Status Proyek

| Fitur / Modul | Status | Keterangan |
| :--- | :---: | :--- |
| 🌐 Multi-Language (ID / EN) | 🟢 Tersedia | Bahasa Indonesia dan English tersedia melalui kamus terpusat; cakupan perlu dijaga saat menambah UI |
| 🧪 Auth Flow Tests | 🟢 Tersedia | Test auth, onboarding, sign-up, PIN, validasi nomor, dan booking code; hasil tergantung versi kode saat dijalankan |
| 🚀 Onboarding Screen | 🟢 Selesai | Tampil sekali saat pertama buka, 3 slide interaktif (`SharedPreferences`) |
| 🔑 Sign In via Nomor HP | 🟢 Selesai | OTP (Auto-copy & clipboard paste) → PIN → Home Screen |
| 📝 Registrasi via Nomor HP | 🟢 Selesai | OTP → Lengkapi Profil (Form ringkas tanpa field email + Checkbox S&K) → Buat PIN → Account Created Screen |
| 🌐 Google Sign-In | 🟢 Selesai | OAuth Google → Picker Akun → Lengkapi Profil / Direct PIN → Home (`GOOGLE_IOS_CLIENT_ID` opsional untuk native iOS, fallback web OAuth) |
| 🍎 Apple Sign-In | 🟡 Perlu konfigurasi provider | OAuth melalui Supabase; perlu credential Apple Developer untuk production |
| 📩 OTP Verifikasi | 🟡 Siap API Key (Demo Fallback Aktif) | Server-side `send-otp`/`verify-otp` (WhatsApp utama + SMS resmi fallback + demo reviewer); fallback OTP demo lokal saat secret belum diisi |
| 📡 OTP Production | 🟢 Live Edge Functions | `send-otp` & `verify-otp` live dengan hash SHA-256 (`otp_codes`), rate limit 45s / 5 req per 15m, menunggu secret provider WA/SMS |
| 🔓 Lupa PIN | 🟢 Selesai | OTP → Verifikasi Tanggal Lahir → PIN Baru → PIN Reset Success |
| 🔑 Ganti PIN (Settings) | 🟢 Selesai | Verifikasi PIN Lama → Input PIN Baru → Konfirmasi PIN Baru (Rate limit 3x) |
| 👤 Edit Profil | 🟢 Selesai | Ubah Nama, TTL, Gender, Upload/Hapus Foto Profil Supabase Storage |
| 👁️ Privasi Nomor HP | 🟢 Selesai | Default hidden (`+628••••9436`) + Eye Icon toggle di Settings & Edit Profile |
| 🔔 Preferensi & Push Notifikasi | 🟢 Selesai | 14 skenario push notifikasi komprehensif (jadwal, pembayaran, pelacakan terapis, ulasan, keamanan akun, follow-up, rotasi 7 tips edukasi) + deep-link |
| 🕒 Urutan & Waktu Notifikasi | 🟢 Selesai | Notifikasi terbaru tampil paling atas dengan waktu relatif |
| ⚙️ Settings & Akun | 🟢 Selesai | Pengaturan profil, preferensi, keamanan, dukungan, logout, dan Hapus Akun permanen |
| 🛡️ Rate Limiting | 🟢 Selesai | PIN salah 3x → kunci 5 menit + push alert keamanan, OTP salah 3x → cooldown 30 detik (server 45s / 5 req 15m) |
| 📴 Deteksi Internet & Server Down | 🟢 Selesai | Dual-probe cerdas membedakan offline jaringan (`NoInternetScreen`) vs backend mati (`ServerDownScreen`); pelaporan 5xx instan |
| 🕶️ Privasi App Switcher | 🟢 Selesai | Konten aplikasi ditutup saat masuk app switcher pada Android dan iOS |
| 💤 Dormant Account | 🟢 Selesai | Deteksi akun >60 hari tidak aktif → verifikasi via email |
| 🎨 UI & Layout Stability | 🟢 Selesai | Teruji lintas ukuran layar (`320x568`, `360x640 @ 1.3x`, `640x360` landscape, `800x1100` tablet) |
| ⚡ Edge Functions | 🟢 Selesai | 9 fungsi aktif: `update-pin`, `client-error-log`, `ai-chat`, `delete-account`, `send-otp`, `verify-otp`, `midtrans-create-transaction`, `midtrans-webhook`, `midtrans-status` |
| 📊 HTTP 5xx Error Logging | 🟢 Teruji | Log 5xx disimpan ke tabel `error_logs` pada Supabase |
| 📑 Legal Documents UI | 🟢 Selesai | Syarat & Ketentuan & Kebijakan Privasi terfinalisasi (`Kedota Physiotherapy`, `info@kedota.com`) dengan UI accordion |
| 🏠 Home & Main Navigation (`AppFeatureFlags`) | 🟢 Selesai | Bottom nav 5 tab di `v2.0.0` (default) atau 3 tab tanpa Membership/Reward di `v1.0.0` (`ENABLE_MEMBERSHIP`/`ENABLE_REWARD=false`) |
| 👑 Membership (`Kedota Care VIP`) | 🟢 Selesai | Paket 60 hari (`Rp399.000` + PPN 11%), siklus benefit bulanan otomatis & expiry voucher benefit saat masa aktif habis |
| 🎁 Reward, Voucher & Riwayat Poin | 🟢 Selesai | Tier (Bronze–Platinum), `+50` poin/sesi selesai, `+10` poin/tugas harian, **Voucher Saya** (sub-tab Membership VIP), preview katalog VIP (redirect non-member), dan Riwayat Poin |
| 💬 Dukungan & Virtual Assistant AI | 🟢 Selesai | Layar Dukungan Pelanggan + chat AI (`ai-chat`) terhubung ke riwayat chat dan pre-fill booking |
| 📅 Reservasi 4 Langkah & Voucher/Referral | 🟢 Selesai | Auto-save draft, pilih voucher milik sendiri atau kode referral teman, metode pembayaran lengkap, & `fromVoucher` pre-fill |
| 🗺️ Peta Interaktif (Home Care) | 🟢 Selesai | `flutter_map` + sistem 3 tier Google Maps → Geoapify → OpenStreetMap; Google: `region=ID`, `language=id`, `components=country:ID`; Geoapify: `filter=countrycode:id`; tile dan reverse/forward geocoding dengan fallback otomatis |
| 🔄 Ubah Kontak (HP/Email) | 🟢 Selesai | Ubah nomor HP atau email via OTP, masing-masing maks 1x/hari; tidak bisa mengubah keduanya di hari yang sama; email wajib terverifikasi sebelum bisa diubah |
| 📧 Email Verification | 🟢 Selesai | Verifikasi email ditampilkan sebagai peringatan di profil; pengiriman OTP via Gmail SMTP produksi |
| 🔄 Reschedule | 🟢 Selesai | Screen modern untuk ubah tanggal/jam, validasi slot, dan reminder baru |
| 💳 DP & Pelunasan | 🟢 Siap API Key (Demo Fallback Aktif) | Integrasi Midtrans (`midtrans-create-transaction`/`midtrans-status`/`midtrans-webhook`) + QRIS `qr_flutter`; otomatis pakai mode demo lokal bila `MIDTRANS_SERVER_KEY` belum diset |
| 🧾 Identitas Pasien & Booking | 🟢 Selesai | `medical_code` format `KDT-` + 12 karakter; `booking_code` format `EMR-` |
| ⏱️ Auto Expire | 🟢 Selesai | Janji `expired` 15 menit setelah waktu mulai |
| 🔒 Proteksi Slot | 🟢 Selesai | Unique index mencegah dua janji aktif di slot yang sama |
| 📋 Detail Riwayat Done | 🟢 Selesai | Tampilkan catatan klinis, skor progres (VAS/ROM/MMT/ODI), dan rekomendasi terapis dari DB |
| 🔐 REST Payload Encryption (AES-256-CBC + HMAC-SHA256) | 🟢 Selesai | encryptPayload/decryptPayload + enkripsi selektif field sensitif + Dio interceptor |
| 🧪 App Performance Benchmark Tests | 🟢 Selesai | `30` tests pada `6` file benchmark (`crypto`, `pin hash`, `phone validator`, `address format`, `core`, `checklist`) |
| 🚫 DP Hangus & No-Show | 🟢 Selesai | DP belum lunas hangus saat tidak hadir; pembayaran lunas dapat reschedule maks 24 jam |

---

## ✨ Fitur Utama

### 1. 🚀 Onboarding
- 3 slide interaktif dengan animasi page transition.
- Indikator halaman tetap berada di tempat saat slide berpindah dan memiliki jarak dari tombol bawah.
- Hanya muncul sekali saat pertama kali membuka aplikasi.
- Status disimpan secara lokal menggunakan `SharedPreferences`.

---

### 2. 🔑 Sign In & Registrasi via Nomor HP

**Alur nomor sudah terdaftar:**
```
Sign In → Input Nomor HP
  → OTP Verification (1234 / 5555 / 0000 / 9999 — mendukung auto-copy WhatsApp & paste clipboard)
  → PIN Verification (6-digit)
  → Home Screen
```

**Alur nomor belum terdaftar:**
```
Sign In → Input Nomor HP
  → OTP Verification
  → Lengkapi Profil (Nama Lengkap, Tanggal Lahir, Gender + Checkbox Syarat & Ketentuan)
  → Buat PIN (6-digit) → Konfirmasi PIN
  → Account Created Screen (animasi ✓ + countdown 5 detik)
  → Home Screen
```

> **Catatan Registrasi Ringkas:** Field email pada form kelengkapan profil nomor HP ditiadakan agar proses sign up cepat dan mulus. Email dapat ditambahkan dan diverifikasi kemudian melalui menu Edit Profil.

**Validasi nomor HP Indonesia:**

| Format Input | Contoh | Hasil Normalisasi |
|---|---|---|
| `08xxxxxxxxx` | `081234567890` | `+6281234567890` |
| `628xxxxxxxxx` | `6281234567890` | `+6281234567890` |
| `8xxxxxxxxx` | `81234567890` | `+6281234567890` |

---

### 3. 🌐 Google & Apple Sign-In

**Alur akun baru:**
```
Sign In → Continue with Google
  → Dialog Pilih Akun Google (always prompt)
  → Lengkapi Profil (Nama, Tanggal Lahir, Gender + Checkbox Syarat & Ketentuan — tanpa field HP)
  → Buat PIN (6-digit) → Konfirmasi PIN
  → Home Screen
```

> **Catatan Registrasi Google:** Field nomor HP tidak diwajibkan saat pendaftaran akun via Google Auth, memberikan kemudahan akses langsung ke aplikasi bagi pengguna akun Google.

**Alur akun terdaftar:**
```
Sign In → Continue with Google → PIN Verification → Home Screen
```

---

### 4. ⚙️ Pengaturan, Edit Profil & Keamanan Akun

- **Edit Profil**: Nama, TTL, Gender, Upload/Hapus Foto ke Supabase Storage.
- **Privasi Nomor HP**: Toggle hide/show nomor HP di Settings & Edit Profile.
- **Ganti PIN**: Verifikasi lama → PIN baru → Konfirmasi (Rate limit 3x).
- **Preferensi Notifikasi**: Push, reminder jadwal, dan promo penawaran.
- **Logout dan biometric**: Preferensi biometric dan PIN lokal akun yang logout dihapus dari device. Penguncian ketika aplikasi masuk background tidak menghapus preferensi.
- **Hapus akun**: Tersedia langsung pada menu **Settings** (`Hapus Akun` / `Delete Account`) dengan dialog konfirmasi permanen, pembersihan foto profil di bucket `profile-photos`, dan penghapusan user melalui Edge Function `delete-account` (`auth.admin.deleteUser` dengan cascade database).

### 4a. 🏠 Beranda & Pengingat Kelengkapan Profil

- Bagian atas Beranda mengusung desain **header seamless modern** berwarna gradasi teal alami tanpa border kartu putih yang kaku, menyatu dengan layout Beranda, dilengkapi teks diskon 30% untuk pengguna baru dan tombol lonceng notifikasi.
- Teks banner mengikuti bahasa aplikasi (Bahasa Indonesia atau English).
- Pengingat melengkapi profil muncul untuk akun yang belum memiliki NIK dan alamat lengkap.
- Tombol silang menyimpan status dismiss per akun di device, sehingga pengingat tidak muncul lagi setelah ditutup.
- Pengingat juga tidak ditampilkan lagi jika akun sudah memiliki janji temu.
- Navigasi utama pada build aktif **`v2.0.0`** menyediakan 5 tab: **Beranda**, **Membership**, **Janji Temu**, **Reward**, dan **Profil** (`MainScreen`). Melalui toggle `AppFeatureFlags` (`ENABLE_MEMBERSHIP=false`, `ENABLE_REWARD=false`), build rilis tahap 1 (**`v1.0.0`**) menyembunyikan tab Membership/Reward dan promo voucher menjadi 3 tab (**Beranda**, **Janji Temu**, **Profil**).
- NIK dan alamat tidak lagi diwajibkan untuk menyelesaikan profil; keduanya bersifat opsional.
- Pengingat profil tidak muncul jika NIK sudah terisi atau jika akun sudah memiliki janji temu.

---

### 5. 🌐 Multi-Language Support (ID / EN)

- Default **Bahasa Indonesia** untuk semua pengguna baru.
- Seluruh string UI, dialog, SnackBar, hint, nama bulan, hingga label teknis terlokalisasi — **tidak ada hardcoded text di UI**.
- Toggle bahasa di Settings tanpa restart aplikasi (`AppLanguageScope`).
- Bahasa tersimpan **per device** di `SharedPreferences` — tidak direset saat logout, sehingga preferensi bahasa tetap berlaku untuk semua akun yang login di device yang sama.

**Cakupan lokalisasi yang difix:**

| File | String yang difix |
|---|---|
| `sign_in_screen.dart` | Greeting, country code `+62`, hint nomor HP, label Google & Apple |
| `forgot_pin_screen.dart` | Country code `+62` |
| `edit_profile_screen.dart` | Gender constants (`Laki-laki`/`Perempuan`) |
| `home_screen.dart` | 4 spesialisasi terapis dummy |
| `reservation_flow_screen.dart` | Kalimat deadline pembayaran, step counter, nama kota Home Care |
| `settle_payment_screen.dart` | Prefix mata uang `Rp`, pesan error generik |
| `history_screen.dart` | Fallback nama terapis, tipe layanan, dan waktu |

---

### 6. 📅 Reservasi Jadwal, Layanan & Pembayaran

- Konten tiap tahap masuk dengan animasi fade dan geser ringan; bagian di dalam tahap muncul bertahap.
- Posisi konten tahap tetap dimulai dari atas saat berpindah tahap, termasuk ketika isi tahap pendek.
- Indikator progres tetap di luar area transisi konten sehingga tidak ikut bergeser saat tahap berubah.
- **Auto-Save Draft ke Local Storage**: Progres pembuatan janji temu disimpan secara lokal di `SharedPreferences`. Jika pengguna keluar aplikasi atau tidak sengaja berpindah halaman, isian formulir tidak hilang.
- **Navigasi Tombol Back Cerdas**: Tombol back sistem bawaan smartphone diselaraskan untuk kembali ke tahapan reservasi sebelumnya alih-alih langsung menutup layar.

Flow reservasi terdiri dari empat langkah utama (plus tampilan instruksi pembayaran / sukses):

```
1. Pilih jenis reservasi (diri sendiri atau orang lain)
2. Data pasien (NIK, kode medis, nama, tanggal lahir, nomor telepon, gender, keluhan)
3. Kota, layanan, jadwal, jam, alamat/lokasi
4. Pilih Sesi & Pembayaran (paket sesi, Lunas/DP, dialog Pilih Voucher / Kode Referral, ringkasan biaya, QRIS & metode lainnya)
   → Instruksi Pembayaran & Konfirmasi Sukses
```

Saat pengguna menekan **`Pakai`** pada voucher dari tab **Membership**, **Reward**, atau **Detail Voucher**, `ReservationFlowScreen.fromVoucher` otomatis menyesuaikan jumlah sesi (`1x` untuk *Gratis Terapi*) atau layanan (`Home Care` untuk *Gratis Ongkir*) dan tetap mempertahankan default tersebut di atas draft lama.

### 6a. 👑 Membership, 🎁 Reward & 💬 Virtual Assistant AI

- **Membership (`Kedota Care VIP`)**:
  - **Early State**: Menampilkan banner potensi hemat bulanan (`Rp400.000/bulan`), grid 4 benefit utama, tombol **Detail Benefit**, dan footer sticky **Beli Membership** (`Rp399.000` + PPN 11%, masa aktif 60 hari).
  - **Active State**: Kartu status anggota VIP, animasi progress penghematan bulan ini (dihitung dari total `discount_amount` transaksi valid bulan berjalan), serta tiket voucher benefit bulanan (**Gratis Terapi**, **Diskon 15%**, **Gratis Ongkir**) dengan indikator `Sisa Penggunaan`.
  - **Siklus & Kedaluwarsa**: Saat memasuki siklus bulan ke-2, sisa benefit siklus lama otomatis kedaluwarsa dan benefit bulan baru diterbitkan. Saat masa aktif 60 hari habis (`valid_until < current_date`), status membership menjadi `expired`, sisa voucher benefit (`source = 'membership'`) ikut `expired`, tab Membership kembali ke Early State, dan akses Reward Eksklusif VIP dinonaktifkan sementara voucher hasil tukar poin tetap mengikuti `valid_until` masing-masing.
- **Reward & Riwayat Poin**:
  - Tier dihitung dari sesi berstatus `completed` (`Bronze` → `Silver` ≥2 → `Gold` ≥5 → `Platinum` ≥8), `+50` poin per sesi selesai, serta `+10` poin per tugas harian mandiri di Beranda.
  - Penukaran poin (`redeem_reward_voucher`) atomik di database lengkap dengan katalog khusus member VIP (`KDTVIP_DISC25`, `KDTVIP_SHIP`, flag `requires_membership = true`). Katalog penukaran VIP tetap ditampilkan kepada seluruh pengguna untuk pratinjau (non-member diarahkan ke tab **Membership** sebelum menukar), sedangkan **Voucher Saya** menampilkan sub-tab **Membership** khusus bagi pengguna yang sudah memiliki VIP Membership aktif.
  - Halaman **Riwayat Poin** (`PointHistoryScreen`, via RPC `get_reward_point_history`) menampilkan saldo terkini, total poin masuk vs terpakai, serta filter mutasi poin.
- **Dukungan Pelanggan & Virtual Assistant AI**:
  - `SupportScreen` menyediakan informasi layanan, jam operasional, kontak WhatsApp/email, dan tombol **Mulai Chat** ke `AiChatScreen`.
  - `AiChatScreen` berkomunikasi dengan Edge Function `ai-chat`, menjaga idempotensi balasan melalui `reply_to_id`, dan mendukung pengisian awal alur reservasi.

Tahap pasien memvalidasi NIK 16 digit, nomor HP, serta keluhan wajib. Data identitas yang dikunci ditampilkan dengan gaya abu-abu dan ikon kunci. Tahap jadwal mengunci pilihan yang belum tersedia sampai pilihan sebelumnya diisi.

**Khusus Malang:** tersedia pilihan Klinik **dan** Home Care. Kota lain hanya Home Care.

Untuk Klinik, peta hanya menunjukkan titik tetap Klinik Kedota dan tidak menggunakan geocoding Geoapify. Home Care menggunakan peta yang dapat dipilih, pencarian alamat, dan lokasi terkini (dialog error izin/layanan GPS didesain bersih dan informatif).

Tahap pembayaran mendukung QRIS, OVO, GoPay, ShopeePay, transfer BCA/BNI/BRI/Permata/Mandiri, dan kartu kredit/debit. Harga dan nomor rekening dapat disalin; QRIS dapat diunduh. Formulir kartu memvalidasi nomor kartu berdasarkan panjang jaringan dan checksum Luhn, masa berlaku yang belum lewat, serta CVV 3 atau 4 digit sesuai jaringan. Kolom wajib ditandai saat validasi gagal.

Batas pembayaran berlaku 10 menit sejak metode dipilih atau pengguna masuk ke instruksi pembayaran. Setelah kedaluwarsa, instruksi lama dinonaktifkan dan pengguna dapat kembali memilih metode. Integrasi gateway dan konfirmasi transaksi eksternal masih demo; QRIS pada mode demo bukan QR pembayaran gateway.

#### Catatan mode pembayaran

- Rincian biaya dan instruksi transfer/wallet/QRIS adalah bagian dari alur aplikasi; membuka instruksi atau mengunduh QR tidak membuktikan pembayaran berhasil.
- Form kartu kredit/debit hanya memvalidasi input (nomor kartu memakai panjang jaringan dan checksum Luhn, masa berlaku, CVV). Ini bukan pemroses kartu bersertifikasi atau koneksi acquiring bank; jangan masukkan data kartu asli.
- Pelunasan memakai RPC `settle_appointment_payment`, tetapi verifikasi pembayaran eksternal memerlukan gateway dan webhook production.

### 7. 📴 Koneksi Internet & Layar Gangguan Server

Aplikasi memisahkan penanganan gangguan menjadi dua kondisi berbeda secara cerdas melalui `NetworkStatusGuard` dan `NetworkStatusService`:

1. **Layar Tidak Ada Koneksi Internet (`NoInternetScreen`)**
   - Menggunakan ilustrasi `assets/image/Poor Network Connection.png` dengan animasi floating.
   - Ditampilkan saat smartphone pengguna tidak memiliki koneksi data seluler / Wi-Fi (`ConnectivityResult.none`) atau saat kedua jaringan publik dan backend tidak dapat dijangkau.
   - Dilengkapi tombol coba lagi dengan animasi progress spinner.

2. **Layar Gangguan Server (`ServerDownScreen`)**
   - Menggunakan ilustrasi `assets/image/eror.png` dengan animasi floating dan tips penanganan.
   - Ditampilkan saat koneksi internet pengguna aktif (misal ping publik `clients3.google.com` berhasil) tetapi server Supabase / backend mengembalikan status HTTP $5\text{xx}$ atau tidak dapat dijangkau (maintenance/outage).
   - Dilengkapi deteksi instan: `ClientErrorLogService` langsung melaporkan status server down secara real-time saat terjadi error $5\text{xx}$ pada panggilan API/RPC tanpa perlu menunggu siklus polling.

**Mekanisme Dual-Probe:**
Pemeriksaan koneksi tidak hanya mengandalkan plugin platform connectivity, melainkan melakukan probe HTTP ke Supabase `/auth/v1/health` dan fallback ke endpoint publik 204. Koneksi diperiksa setiap perubahan status, saat app resume, dan berkala setiap 6 detik.

Screen limit OTP, PIN, dan verifikasi tanggal lahir memakai ilustrasi error bersama dan hitung mundur 30 detik. Tombol kembali dan navigasi keluar terkunci sampai waktu habis. Teks error tersedia lengkap dalam Bahasa Indonesia dan English.

### 8. 🕶️ Privasi di App Switcher

- Android memasang `FLAG_SECURE` ketika aplikasi masuk background agar snapshot di Recent Apps tidak menampilkan konten aplikasi, lalu melepasnya saat aplikasi aktif kembali.
- iOS memasang privacy cover native pada `sceneWillResignActive` dan menghapusnya saat scene aktif kembali. Cover ini mencegah konten Flutter terlihat di app switcher.
- Perilaku ini hanya menyamarkan tampilan preview; tidak mengubah status login atau preferensi biometric.

### 8a. 🍎 Dukungan iOS

- Target iOS tersedia dengan minimum deployment iOS 13.0 dan `ios/Podfile` CocoaPods (`permission_handler_apple` macros untuk `PERMISSION_CAMERA=1`, `PERMISSION_PHOTOS=1`, `PERMISSION_LOCATION_WHENINUSE=1`, `PERMISSION_NOTIFICATIONS=1`, dan `0` untuk izin yang tidak dipakai).
- `ios/Runner/PrivacyInfo.xcprivacy` (Privacy Manifest) terdaftar pada `project.pbxproj` (`NSPrivacyTracking=false`, reason code `CA92.1`, `C617.1`, `35F9.1`, `E174.1`).
- `Info.plist` menjelaskan izin kamera, galeri foto (`NSPhotoLibraryUsageDescription`), lokasi saat digunakan, Face ID, mode full-screen & portrait-only iPad (`UIRequiresFullScreen=true`).
- Google Sign-In di iOS memakai `GOOGLE_IOS_CLIENT_ID` opsional dari `.env`; jika kosong, otomatis menggunakan web OAuth Supabase agar tidak crash.
- `SceneDelegate` memasang privacy cover saat aplikasi berpindah ke app switcher.
- `file_saver` menyediakan penyimpanan file untuk iOS; aksi simpan QR menggunakan dialog/pemilih file native.
- Build dan pengujian di iPhone atau simulator belum diverifikasi di workspace Windows ini (memerlukan macOS dan Xcode).

---

### 9. 🗺️ Peta Interaktif (Home Care)

Fitur peta digunakan khusus pada alur reservasi Home Care dan menerapkan sistem **3 tier cascading fallback** untuk keandalan tinggi.

**Hierarki layanan tile peta:**
1. **Google Maps** (utama) — tile Google Maps dengan kualitas premium
2. **Geoapify** (sekunder) — tile `osm-bright` style, failover otomatis
3. **OpenStreetMap** (tersier) — tile standar OSM, selalu tersedia gratis

**Hierarki geocoding (forward & reverse):**
```
Google Maps Geocoding API (akurat, berbayar per-request)
    ↓ gagal / quota habis
Geoapify API (3000 req/hari gratis)
    ↓ gagal / quota habis
Nominatim OpenStreetMap (gratis unlimited)
```

**Fitur:**
- **Reverse geocoding** (koordinat → alamat): tap peta atau gunakan lokasi terkini → field Alamat terisi otomatis dengan format `Jalan, Kelurahan, Kecamatan, Kota, Provinsi, Kode Pos`.
- **Forward geocoding** (ketik alamat → pindah peta): debounce 900ms → peta dan marker sinkron ke lokasi.
- **Popup peta** (fullscreen): floating label alamat di atas peta, field detail di bawah, tombol ✕ untuk confirm & tutup.
- **Lokasi Terkini**: `LocationAccuracy.bestForNavigation` untuk akurasi GPS tertinggi.
- **Atribusi real-time**: label atribusi di peta berubah sesuai layanan yang aktif.
- **Debug logging**: setiap pergantian layanan dicatat untuk memudahkan troubleshooting.

**Environment:**
```dotenv
GOOGLE_MAPS_API_KEY=<google-maps-api-key>
GEOAPIFY_API_KEY=<geoapify-api-key>
```

Gunakan `GEOAPIFY_API_KEY` (bukan `GEOAPPIFY_API_KEY`) di file `.env`.

**Reliabilitas:** sistem multi-tier mencapai uptime ~99.9% — layanan premium digunakan saat tersedia, fallback gratis menjaga fungsionalitas saat terjadi gangguan.

### 9a. 📧 Email Verification & Medical Code

**Email Verification:**
- Verifikasi email ditampilkan sebagai **peringatan di screen profil** alih-alih di alur registrasi inline.
- Pengiriman OTP nyata melalui integrasi **Gmail SMTP** yang dikonfigurasi di Supabase Auth.
- Pengguna dapat menyelesaikan registrasi dan menggunakan aplikasi sebelum memverifikasi email.

**Medical Code (Kode Pasien):**
- Kode medis pasien (`medical_code`) digenerate **otomatis** saat pembuatan profil.
- Format: `KDT-` diikuti 12 karakter heksadesimal acak (contoh: `KDT-a3f8c1e20b94`).
- Unik per pasien; digunakan sebagai identitas di formulir reservasi.

**Change Contact Flow:**
- Pengguna dapat mengganti nomor HP atau email melalui alur OTP verification yang komprehensif.
- Setiap perubahan kontak memerlukan verifikasi OTP ke nomor/email baru sebelum tersimpan.
- **Pembatasan frekuensi:** Nomor HP dan email masing-masing hanya dapat diubah **1x per hari**.
- Nomor HP dan email **tidak dapat diubah pada hari yang sama** (mutual exclusion per hari).
- Pengguna hanya dapat mengubah email jika **email sudah diverifikasi** (`email_verified = true`). Jika belum, ditampilkan info bottom sheet dan navigasi ke ChangeContactScreen diblokir.
- OTP perubahan nomor HP menggunakan **4 digit** (bukan 6).
- Saat menyimpan nomor baru atau email baru, sistem memeriksa duplikat dengan multi-variant phone matching (+62, 62, 08, 8) untuk nomor HP.
- Kolom `phone_changed_at` dan `email_changed_at` (timestamptz) dicatat di tabel `profiles` saat perubahan berhasil.

---

### 10. 💳 Pembayaran DP & Pelunasan

- Card appointment menampilkan **2 tombol** saat DP belum lunas: "Lihat Detail" (outline) + "Lunaskan Pembayaran" (solid).
- Saat DP lunas atau hangus: hanya tombol "Lihat Detail".
- Metode pembayaran: QRIS, OVO, GoPay, ShopeePay, BCA, BNI, BRI, Permata, Mandiri, kartu, tunai.
- Pelunasan menggunakan RPC `settle_appointment_payment`.
- Setelah berhasil: screen sukses countdown 3 detik → tab History.
- Pembayaran masih demo sampai payment gateway/webhook diterapkan.

---

### 11. 📋 Detail Riwayat — Status Done

Appointment yang sudah selesai (`completed`) menampilkan data klinis nyata dari DB:

| Field DB | Tampilan |
|---|---|
| `clinical_note` | Catatan klinis pasca sesi (collapsible, tap untuk baca penuh) |
| `vas_score` | Skala Nyeri VAS dengan persentase perbaikan |
| `rom_score` | Range of Motion dengan persentase |
| `mmt_score` | Kekuatan Otot MMT dengan persentase |
| `odi_score` | Oswestry Disability Index dengan persentase |
| `therapist_recommendation` | Banner kuning rekomendasi terapis |
| `therapist_sipf` | Nomor lisensi terapis |
| `therapist_photo_url` | Foto avatar terapis |

Kolom-kolom di atas sudah dicantumkan pada migration baseline repository. Isinya tetap harus diberikan oleh terapis atau proses backend; migration tidak membuat data klinis dan UI dapat menampilkan placeholder jika nilainya kosong.

---

### 12. 🔔 Sistem Notifikasi (Push Notification & In-App)

Aplikasi memiliki sistem notifikasi lokal dan push yang komprehensif (`NotificationService`), dirancang untuk memberikan informasi penting secara tepat waktu dengan tautan langsung (deep-link):

#### A. Notifikasi In-App
- Tampil berurutan dari yang paling baru berdasarkan `created_at`.
- Format waktu relatif: *Baru saja*, *2 menit yang lalu*, *3 jam yang lalu*, *Kemarin*.
- Indikator unread disinkronkan otomatis dengan interaksi pengguna.
- Tersedia dalam Bahasa Indonesia dan English.

#### B. 14 Skenario Push Notification ke Smartphone Pengguna
Dikelola oleh `NotificationService` dan didukung alarm background exact/inexact serta deep-link routing langsung:

| No | Tipe Notifikasi | Kapan Dikirim | Payload / Deep-link |
|:---:|---|---|---|
| 1 | **Selamat Datang & Promo Baru** | Registrasi akun baru selesai di `AccountCreatedScreen` | `welcome_new_patient_promo` → Beranda |
| 2 | **Konfirmasi Reservasi** | Pasca pemesanan jadwal berhasil di `ReservationFlowScreen` | `appointment:<id>` → Detail Janji Temu |
| 3 | **Pengingat Jadwal Terapi** | Terjadwal otomatis **1 jam sebelum** jam janji temu dimulai | `appointment:<id>` → Detail Janji Temu |
| 4 | **Tagihan DP Tertunda** | Pemesanan dilakukan dengan opsi pembayaran DP / Deposit | `deposit:<id>` → Layar Pelunasan (`SettlePaymentScreen`) |
| 5 | **Pelunasan Berhasil** | Pelunasan tagihan selesai diproses | `appointment:<id>` → Detail Janji Temu |
| 6 | **Jadwal Diperbarui (Reschedule)** | Pengajuan ubah tanggal/jam disetujui di `RescheduleAppointmentScreen` | `appointment:<id>` → Detail Janji Temu |
| 7 | **Batas Waktu / DP Hangus** | Janji temu melewati 15 menit tanpa kehadiran pasien | `expired:<id>` atau `dp_forfeited:<id>` → Detail Janji Temu |
| 8 | **Rating & Ulasan Sesi Selesai** | Status janji temu berubah menjadi `completed` | `review:<id>` → Form Ulasan & Detail |
| 9 | **Terapis Dalam Perjalanan** | Status Home Care berubah menjadi `on_the_way` | `therapist:<id>` → Detail & Live Tracking |
| 10 | **Terapis Telah Tiba** | Status Home Care berubah menjadi `arrived` di alamat pasien | `therapist:<id>` → Detail Janji Temu |
| 11 | **Panduan Latihan Pemulihan** | Terapis mengunggah panduan latihan mandiri pasca terapi | `exercise:<id>` → Catatan Klinis |
| 12 | **Pengingat Kontrol Lanjutan** | 3–14 hari setelah sesi selesai tanpa ada jadwal aktif berikutnya | `follow_up:` → Buka Alur Reservasi |
| 13 | **Peringatan Keamanan Akun** | Terdeteksi 3x salah PIN (rate limit) atau kontak (HP/Email) diubah | `security:` → Layar Keamanan / Akun |
| 14 | **Tips Edukasi Fisioterapi Bergilir** | Terjadwal berkala jam 14.00 WIB dengan sistem rotasi dinamis 7 topik | `health_tip:` → Informasi Edukasi |

##### 🔄 Sistem Rotasi 7 Topik Edukasi Fisioterapi (`scheduleRotatingHealthTip`)
Notifikasi nomor 14 tidak lagi menggunakan satu pesan statis, melainkan berganti-ganti secara berurutan (*sequential round-robin*) melalui penyimpanan state di `SharedPreferences` (`last_health_tip_index`):
1. **Cek Postur Leher & Bahu:** Peregangan 3 menit untuk meredakan kram leher dan bahu akibat duduk lama.
2. **Redakan Pinggang Kaku:** Latihan panggul dan peregangan punggung bawah untuk mencegah saraf terjepit.
3. **Tips Posisi Tidur Sehat:** Menyelipkan bantal di antara kedua lutut saat tidur menyamping agar tulang belakang tetap sejajar.
4. **Ergonomi Kerja 20-20-20:** Istirahat 20 detik memandang objek jauh dan menarik bahu ke belakang setiap 20 menit di depan layar.
5. **Cara Aman Angkat Beban:** Menekuk lutut saat mengangkat barang dari lantai untuk melindungi tulang belakang.
6. **Pencegahan Carpal Tunnel (CTS):** Peregangan telapak dan pergelangan tangan bagi yang sering mengetik atau bermain HP.
7. **Hidrasi & Kelenturan Sendi:** Pentingnya cairan untuk menjaga bantalan sendi (kartilago) tetap elastis dan berfungsi optimal.

> **Pengaturan Pengguna:** Seluruh push notifikasi dapat diaktifkan atau dinonaktifkan sesuai preferensi pengguna melalui menu **Pengaturan Notifikasi** (`Notifikasi Push`, `Pengingat Terapi`, dan `Promo & Penawaran`).

### 13. 📑 Syarat, Ketentuan & Kebijakan Privasi

- UI accordion — setiap section buka/tutup.
- Dokumen legal terfinalisasi dengan identitas entitas **Kedota Physiotherapy**, kontak resmi **info@kedota.com**, dan tanggal pembaruan **03/12/2026** (EN/ID).

### 14. 📊 Logging Error HTTP 5xx

- Global error handler aktif sejak app dibuka.
- Mendeteksi response `500-599` dari semua jalur: Dio, Supabase Auth, DB, Storage, RPC.
- Metadata error dikirim ke Edge Function `client-error-log` secara background.
- Migration tabel `error_logs` dan Edge Function `client-error-log` sudah diterapkan ke project Supabase.
- Setelah aktif, cek data di **Supabase Dashboard → Table Editor → `error_logs`**. Log runtime Edge Function bisa dilihat di **Logs → Edge Functions → `client-error-log`**.
- Pengujian dashboard berhasil menyimpan log uji (`GET /test/error-log`, status `500`) ke tabel. Hapus baris tersebut jika tabel ingin berisi log kejadian nyata saja.
- Edge Function mengembalikan error jika penyimpanan database gagal atau konfigurasi server belum ada.
- Implementasi server & dokumentasi API: [`supabase/functions/client-error-log/index.ts`](supabase/functions/client-error-log/index.ts) & [`docs/swagger-ui.html`](docs/swagger-ui.html) (`POST /functions/v1/client-error-log`, rate limit `30/menit` & `5/menit` duplikat).

### 15. 🔓 Lupa PIN Flow

```
PIN Verification → Lupa PIN
  → Input Nomor HP → OTP Verification → Verifikasi Tanggal Lahir
  → Buat PIN Baru → Konfirmasi PIN
  → PIN Reset Success Screen (animasi ✓ + countdown 3 detik)
  → Sign In Screen
```

---

### 16. 🛡️ Keamanan & Stabilitas

| Mekanisme | Detail |
|---|---|
| PIN Hashing | SHA-256 (kolom `pin_hash`) |
| Batas Verifikasi | OTP/PIN/tanggal lahir memakai screen limit dengan hitung mundur 30 detik |
| PIN Rate Limit | Salah 3x → kunci 5 menit |
| OTP Rate Limit | Salah 3x → cooldown 30 detik |
| Layout Stability | `SingleChildScrollView` + `ConstrainedBox` mencegah overflow |
| Google Account Picker | `signOut()` sebelum `signIn()` — dialog selalu muncul |
| Biometric saat logout | Biometric aplikasi dan PIN lokal akun dinonaktifkan saat logout eksplisit; penguncian saat aplikasi berpindah/background tidak menghapus preferensi |
| Service-Role Key | Hanya di Edge Function, tidak pernah di client |
| Batas Perubahan Kontak | Nomor HP dan email masing-masing hanya bisa diubah 1x/hari; tidak bisa mengubah keduanya di hari yang sama; email wajib terverifikasi |
| Enkripsi Payload REST | AES-256-CBC; envelope `{data, iv, sig}`; diterapkan otomatis via Dio interceptor |
| Integritas Payload (HMAC) | HMAC-SHA256; perbandingan constant-time; tampered payload direjek |
| Constant-time Comparison | `_constantTimeEquals` mencegah timing attack pada verifikasi HMAC |

---

### 17. 🔐 REST Payload Encryption

Aplikasi menggunakan enkripsi AES-256-CBC + HMAC-SHA256 untuk melindungi payload REST pada endpoint sensitif. Implementasi terdiri dari dua lapisan:

**Full Envelope (`encryptPayload` / `decryptPayload`)**

Seluruh request body dienkripsi dan dikemas dalam envelope:
```json
{ "data": "<base64-ciphertext>", "iv": "<base64-iv>", "sig": "<hmac-hex>" }
```
- IV acak baru di setiap request (AES-256-CBC).
- HMAC-SHA256 dihitung atas `data + iv` menggunakan `REST_HMAC_KEY`.
- Signature diverifikasi sebelum dekripsi; jika tidak cocok, `SecurityException` dilempar.
- Interceptor memanggil `handler.reject()` — payload yang telah diubah tidak pernah diteruskan ke aplikasi.

**Enkripsi Selektif (`encryptSensitiveFields` / `decryptSensitiveFields`)**

Hanya field sensitif tertentu yang dienkripsi per-field:
- Field: `pin_hash`, `pin`, `patient_nik`, `patient_phone`, `phone`, `new_pin_hash`, `new_pin`
- Field lain tetap plaintext sehingga routing dan non-sensitive logic tidak berubah.

**Dio Interceptor (`RestCryptoInterceptor`)**

- Mendaftar di `supabase_auth_service.dart` (`apiClient` dan `_encryptedUpdatePinDio`) serta `ai_chat_service.dart` (`_encryptedDio`).
- Endpoint Edge Function yang dienkripsi otomatis (request & response):
  - `/functions/v1/update-pin`
  - `/functions/v1/ai-chat`
- Endpoint telemetri non-sensitif `/functions/v1/client-error-log` tetap mengirim JSON non-PII tanpa envelope enkripsi (diverifikasi oleh `test/performance/performance_checklist_test.dart`).
- Menambahkan header `X-Encrypted: 1` dan `X-Encryption: AES-256-CBC` pada request terenkripsi, serta menolak respons `2xx` yang tidak terenkripsi (anti-downgrade) maupun payload yang gagal verifikasi HMAC.
- Secret `REST_ENCRYPT_KEY` dan `REST_HMAC_KEY` harus terpasang baik di `.env` lokal maupun di Supabase Edge Function Secrets.

**Keamanan**

- Perbandingan HMAC menggunakan constant-time (`_constantTimeEquals`) — mencegah timing attack.
- Validasi panjang kunci: `REST_ENCRYPT_KEY` wajib 64 hex chars (32 byte), `REST_HMAC_KEY` ≥ 64 hex chars.
- Kunci test bersifat sintetis dan tidak identik dengan kunci produksi.

**Unit Test:** `test/utils/rest_crypto_test.dart` — 10 test, semua passing: round-trip, random IV, 3x tamper detection (data/iv/sig), enkripsi selektif, tamper selektif, validasi kunci x2.

---

## 🔄 Alur Routing Splash Screen

```
App dibuka
  └─ SplashScreen (animasi ~2.85 detik)
       ├─ [session aktif]
       │    ├─ phone ada && pin_hash ada  →  PinVerificationScreen
       │    └─ salah satu kosong          →  GoogleProfileCompletionScreen
       ├─ [no session] && hasSeenOnboarding  →  SignInScreen
       └─ [no session] && belum onboarding   →  OnboardingScreen
```

---

## 🖼️ Tampilan Layout Screen

| Screen | Layout Style |
|---|---|
| Splash | Background teal penuh + logo animasi zoom-out → white |
| Onboarding | Slide interaktif |
| Sign In | Header teal (logo KEDOTA) + white card bawah |
| OTP Verification | Header teal (logo KEDOTA) + white card bawah |
| PIN Verification | Putih penuh + icon gembok + numpad |
| Profil Completion | Glassmorphism card dengan gradient background |
| Create PIN | Putih penuh + icon gembok + numpad |
| Lupa PIN | Header teal (logo KEDOTA) + white card bawah |
| Edit Profil | White card layout + avatar gradient + dialogs |
| Settings | Header gradient teal + profile card + menu list |
| Beranda | Banner promo gradasi teal dengan ilustrasi fisioterapi, promo diskon 30% untuk pengguna baru, dan tombol notifikasi |
| Reservasi | 4 tahap utama dengan animasi isi, form pasien, jadwal/lokasi, serta step gabungan Sesi, Voucher/Referral & Pembayaran + instruksi bayar |
| Membership & Reward | Kartu VIP & Early State, tiket voucher notch, Detail Voucher (`Sisa Penggunaan`), Riwayat Poin berfilter |
| Dukungan & AI Chat | Halaman Dukungan Pelanggan informatif + ruang chat Virtual Assistant Kedota Care |
| Detail Riwayat Done | Card data klinis + grid progres 2×2 + banner rekomendasi |

---

## ⚡ Supabase Edge Functions

### Update PIN Function (`update-pin`)

```
Flutter App (Client)          Edge Function: update-pin (Server)
  • Tidak punya service-role  →  • Validasi JWT token
  • Kirim JWT/anon key           • Gunakan service-role key (aman)
                                 • Update profiles.pin_hash
                                 • Sync Supabase Auth password
                                 • Rollback jika gagal
```

**Deployment (9 Edge Functions Live):**
```bash
supabase login
supabase link --project-ref <project-ref>
supabase functions deploy update-pin
supabase functions deploy client-error-log
supabase functions deploy ai-chat
supabase functions deploy delete-account
supabase functions deploy send-otp
supabase functions deploy verify-otp
supabase functions deploy midtrans-create-transaction
supabase functions deploy midtrans-webhook
supabase functions deploy midtrans-status
```

- `ai-chat`: menangani percakapan Virtual Assistant Kedota Care, menyimpan riwayat ke `chat_conversations` dan `chat_messages` (dengan `reply_to_id` untuk mencegah duplikasi retry), serta meneruskan permintaan ke webhook n8n yang dikonfigurasi pada secret Supabase.
- `client-error-log`: menerima metadata error HTTP 5xx dan menyimpannya ke `public.error_logs` memakai service-role key di sisi server. Pengujian dashboard berhasil memasukkan satu baris uji (`/test/error-log`, status 500); hapus baris tersebut jika tabel hanya akan berisi kejadian operasional. Cek data melalui **Dashboard → Table Editor → `error_logs`**, dan runtime logs melalui **Edge Functions → `client-error-log` → Logs**.
- `delete-account`: memvalidasi JWT user, membersihkan file di bucket `profile-photos/{user_id}/*`, dan menghapus `auth.users` via Admin API (`cascade` ke seluruh tabel profil/janji/membership/reward/chat/pembayaran).
- `send-otp` & `verify-otp`: mengirim OTP melalui **WhatsApp** (Meta Cloud API / gateway HTTP) sebagai saluran utama dengan cadangan resmi **SMS** (Twilio / SMS gateway HTTP), rate limit `45 detik` cooldown & `5x/15 menit`, penyimpanan hash SHA-256 ke `public.otp_codes`, dukungan `OTP_DEMO_PHONE`/`OTP_DEMO_CODE` untuk reviewer, dan mengembalikan `503 otp_provider_not_configured` agar mode demo lokal tetap berjalan jika secret belum diisi.
- `midtrans-create-transaction`, `midtrans-webhook`, & `midtrans-status`: integrasi **Midtrans Core API** (QRIS `qr_string`, GoPay, ShopeePay, VA BCA/BNI/BRI/Permata/Mandiri) & **Snap API** (OVO/Kartu), verifikasi signature SHA-512 pada webhook, pelunasan/aktivasi membership otomatis (`activate_paid_membership`), dan mengembalikan `503 midtrans_not_configured` agar fallback demo lokal tetap berjalan jika `MIDTRANS_SERVER_KEY` belum diisi.

---

## 🗃️ Schema Supabase Database

Skema database saat ini tersebar pada **11 file migrasi lokal** di `supabase/migrations/` (dikecualikan dari repository publik GitHub melalui `.gitignore` untuk melindungi data/skema internal) dan diterapkan ke project live (`<project-ref>`) melalui `supabase db query --linked -f`:
- `20261013120000_complete_kedota_app_schema.sql`: `profiles`, `appointments`, `error_logs`, RLS, trigger, & RPC dasar
- `20261118140000_ai_chat.sql`: `chat_conversations` & `chat_messages`
- `20261126010000_reward_vouchers.sql`: `reward_vouchers`, `user_vouchers`, `reward_point_events`, & RPC reward/poin
- `20261126020000_membership_system.sql`: `membership_plans`, `user_memberships`, benefit bulanan VIP, & RPC membership
- `20261126030000_booking_referral_rpc.sql`: RPC `validate_booking_referral`
- `20261126040000_reward_point_history_rpc.sql`: RPC `get_reward_point_history`
- `20261126050000_expire_membership_benefit_vouchers.sql`: pembersihan otomatis benefit voucher saat membership kedaluwarsa
- `20261126060000_membership_cycle_voucher_dates.sql`: proyeksi `valid_until` voucher benefit membership sesuai batas siklus 30 hari / 60 hari membership
- `20261126070000_harden_rls_and_auth_rpcs.sql`: pengetatan RLS (menghapus akses baca publik `profiles`/`appointments`) & pemindahan lookup pra-login/slot ke RPC minimal `SECURITY DEFINER`
- `20261201010000_reward_membership_visibility.sql`: visibilitas katalog reward `requires_membership = true` bagi pratinjau non-member & pembatasan redeem khusus member VIP aktif serta proyeksi `has_active_membership` di `get_reward_summary`
- `20261203010000_otp_and_midtrans_payments.sql`: tabel `otp_codes` (`service_role` only), tabel `payment_transactions` (RLS owner `SELECT`), dan RPC `activate_paid_membership` (`service_role` only)

Daftar `12` tabel aktif pada schema `public`:
- `profiles`, `appointments`, `error_logs`
- `membership_plans`, `user_memberships`
- `reward_vouchers`, `user_vouchers`, `reward_point_events`
- `chat_conversations`, `chat_messages`
- `otp_codes` (internal `service_role` only), `payment_transactions`

**Catatan skema & gateway:** Kebijakan baca publik pada `profiles` dan `appointments` telah dihapus dan digantikan RPC `SECURITY DEFINER` pra-login/slot tanpa kebocoran PII. Backend OTP (`send-otp`/`verify-otp`) dan payment gateway Midtrans (`midtrans-*`) sudah terpasang dan live dengan tabel/RPC pendukungnya; tinggal mengisi **Supabase Secrets** untuk kredensial WhatsApp/SMS dan Midtrans dari atasan/dashboard saat siap aktif di produksi (selama secret kosong, aplikasi tetap berjalan mulus menggunakan fallback mode demo). Penugasan terapis admin (`assigned_therapist_id` / `update_appointment_status`) dikelola melalui alur operasional klinik/admin.

### Tabel `appointments`

| Kolom | Tipe | Keterangan |
|---|---|---|
| `id` | uuid | Primary key |
| `booker_id` | uuid | FK ke `auth.users` |
| `patient_is_self` | boolean | Apakah pasien adalah pemesan |
| `patient_nik` / `patient_medical_code` | text | Identitas pasien |
| `patient_full_name` | text | Nama pasien |
| `patient_birth_date` | date | Tanggal lahir pasien |
| `patient_phone` | text | Nomor telepon pasien |
| `patient_gender` | text | Gender pasien |
| `patient_complaint` | text | Keluhan pasien |
| `service_type` | text | `Klinik` atau `Home Care` |
| `clinic_name` | text | Nama klinik/lokasi |
| `address` | text | Alamat layanan |
| `therapist_name` | text | Nama terapis |
| `appointment_date` | date | Tanggal pertemuan |
| `appointment_time` | time | Jam pertemuan |
| `session_count` | integer | Jumlah sesi dalam paket |
| `appointment_status` | text | `upcoming`, `completed`, `expired`, `cancelled` |
| `payment_plan` | text | `full` atau `deposit` |
| `payment_status` | text | `paid`, `pending`, `failed`, `expired` |
| `payment_method` | text | Metode pembayaran |
| `base_price`, `travel_fee`, `discount_amount`, `total_amount`, `amount_due` | bigint | Rincian harga dan pembayaran |
| `booking_code` | text | Format `EMR-####-########` |
| `clinical_note` | text | *(opsional)* Catatan klinis terapis pasca sesi |
| `vas_score` | integer | *(opsional)* Skala nyeri VAS (0-10) |
| `rom_score` | integer | *(opsional)* Range of Motion (0-120°) |
| `mmt_score` | integer | *(opsional)* Kekuatan otot MMT (0-5) |
| `odi_score` | integer | *(opsional)* Oswestry Disability Index (0-50) |
| `therapist_recommendation` | text | *(opsional)* Rekomendasi terapis |
| `therapist_sipf` | text | *(opsional)* Nomor lisensi terapis |
| `therapist_photo_url` | text | *(opsional)* URL foto terapis |
| `created_at` / `updated_at` | timestamptz | Timestamp |

### Tabel `profiles`

| Kolom | Tipe | Keterangan |
|---|---|---|
| `id` | uuid | PK, FK ke `auth.users` |
| `phone` | text | Format `+62xxx` |
| `full_name` | text | Nama lengkap |
| `email` | text | Email display |
| `auth_email` | text | Email identitas Supabase Auth |
| `pin_hash` | text | SHA-256 dari PIN 6-digit |
| `birth_date` | date | Format `YYYY-MM-DD` |
| `gender` | text | `Laki-laki` / `Perempuan` / `Lainnya` |
| `profile_photo_url` | text | URL foto dari Supabase Storage |
| `nik` | text | NIK 16 digit |
| `address` | text | Alamat untuk reservasi |
| `signup_method` | text | `phone` / `google` / `apple` |
| `status` | text | `active` / `deactivated` / `recycled` |
| `is_profile_complete` | boolean | Flag kelengkapan profil (bukan penentu utama routing) |
| `medical_code` | text | Format `KDT-` + 12 karakter acak unik |
| `email_verified` | boolean | Default `false`; `true` setelah pengguna memverifikasi email |
| `last_login_at` | timestamptz | Deteksi akun dormant (>60 hari) |
| `created_at` / `updated_at` | timestamptz | Timestamp |
| `phone_changed_at` | timestamptz | *(nullable)* Timestamp terakhir nomor HP diubah; digunakan untuk rate-limit 1x/hari |
| `email_changed_at` | timestamptz | *(nullable)* Timestamp terakhir email diubah; digunakan untuk rate-limit 1x/hari |

---

## 🛠️ Tech Stack

| Komponen | Teknologi |
|---|---|
| Framework | Flutter 3.x (Dart SDK `^3.12.2`) |
| Backend | Supabase (PostgreSQL + Auth + Storage + Edge Functions) |
| OAuth | Google Sign-In & Apple Sign-In (OAuth) |
| HTTP Client | Dio + Retrofit (generated) |
| Peta | `flutter_map` v8 + Google Maps tiles & geocoding (utama) + Geoapify tile & geocoding (sekunder) + OpenStreetMap/Nominatim (tersier) |
| Lokasi | `geolocator` + `geocoding` (fallback) |
| Koneksi | `connectivity_plus` + probe HTTP Supabase untuk deteksi internet |
| Local Storage | `shared_preferences` |
| QR & Simpan QR | `qr_flutter` ^4.1.0 (render QRIS langsung) + `file_saver` 0.6.0 + pemilih file native pada platform yang mendukung |
| Security | SHA-256 PIN Hashing + Phone Masking |
| Enkripsi REST | `encrypt` ^5.0.3 + `crypto` (AES-256-CBC + HMAC-SHA256) |
| Server Functions | Supabase Edge Functions (Deno Runtime — 9 functions live) |
| Multi-Language | `AppLanguageScope` (Indonesia default + English) |
| Observability | Dio interceptor + Flutter error handler + `client-error-log` Edge Function |
| API Spec | OpenAPI 3.0.3 (`v2.0.0`, 48 path / 58 operasi) — [`docs/swagger-ui.html`](docs/swagger-ui.html), [`docs/swagger.yaml`](docs/swagger.yaml), [`docs/swagger.json`](docs/swagger.json) (generate ulang via `node docs/generate_swagger.js`) |

`file_saver` 0.6.0 memakai `meta ^1.19.0`. Flutter 3.44.6 mematok `meta 1.18.0` lewat `flutter_test`, sehingga `pubspec.yaml` memakai `dependency_overrides` untuk menyelesaikan dependensi. Setelah Flutter SDK diperbarui ke versi dengan pin `meta` yang sesuai, override ini dapat dievaluasi kembali.

---

## Konfigurasi dan Menjalankan Proyek

### Persyaratan

- Flutter SDK dengan Dart yang memenuhi batas `^3.12.2` di `pubspec.yaml`.
- Supabase project, URL, dan publishable/anon key.
- Untuk iOS: macOS, Xcode, CocoaPods, dan signing team Apple.
- Untuk OAuth production: provider dan callback/redirect URL dikonfigurasi di Supabase serta Google/Apple Developer Console.

### Environment

Salin `.env.example` menjadi `.env`, lalu isi:

```dotenv
SUPABASE_URL=https://<project-ref>.supabase.co
SUPABASE_ANON_KEY=<publishable-or-anon-key>
GOOGLE_MAPS_API_KEY=<google-maps-api-key>
GEOAPIFY_API_KEY=<geoapify-api-key>
REST_ENCRYPT_KEY=<64-hex-char AES-256 key>
REST_HMAC_KEY=<64+-hex-char HMAC-SHA256 key>
# GOOGLE_IOS_CLIENT_ID=<ios-oauth-client-id> # Opsional untuk native Google Sign-In iOS
```

`.env` disertakan sebagai asset Flutter sehingga nilainya dapat dibaca dari aplikasi client. Gunakan hanya publishable/anon key di sini. `GOOGLE_MAPS_API_KEY` dan `GEOAPIFY_API_KEY` adalah kunci API opsional untuk fallback peta homecare (bila kosong, fallback ke OpenStreetMap). `GOOGLE_IOS_CLIENT_ID` bersifat opsional untuk native Google Sign-In iOS (jika dikosongkan, aplikasi memakai web OAuth Supabase). **Jangan** masukkan service-role key, Server Key Midtrans, atau API key WhatsApp/SMS ke `.env` client. REST_ENCRYPT_KEY (64 hex chars, 32 byte) dan REST_HMAC_KEY (minimal 64 hex chars) digunakan untuk enkripsi AES-256-CBC dan verifikasi HMAC-SHA256 payload pada endpoint sensitif.

Untuk mengaktifkan **OTP WhatsApp/SMS** dan **Pembayaran Midtrans** di produksi (di luar fallback mode demo), set **Supabase Secrets** di sisi server via `supabase secrets set`:
- **WhatsApp OTP (Utama)**: `WHATSAPP_ACCESS_TOKEN`, `WHATSAPP_PHONE_NUMBER_ID`, `WHATSAPP_OTP_TEMPLATE_NAME` (default `otp_verification`), `WHATSAPP_OTP_TEMPLATE_LANG` (default `id`) — atau gateway HTTP `WHATSAPP_GATEWAY_URL`, `WHATSAPP_GATEWAY_TOKEN`.
- **SMS OTP (Fallback Resmi)**: `TWILIO_ACCOUNT_SID`, `TWILIO_AUTH_TOKEN`, `TWILIO_FROM_NUMBER` — atau gateway HTTP `SMS_GATEWAY_URL`, `SMS_GATEWAY_TOKEN`.
- **Akun Demo Reviewer Store (Opsional)**: `OTP_DEMO_PHONE`, `OTP_DEMO_CODE`.
- **Midtrans Payment Gateway**: `MIDTRANS_SERVER_KEY`, `MIDTRANS_IS_PRODUCTION` (`true`/`false`, default sandbox `false`).

### Menjalankan

```bash
flutter pub get
flutter run
```

Gunakan `flutter devices` untuk melihat device dan `flutter run -d <device-id>` untuk memilihnya. iOS build memerlukan macOS/Xcode. Web dapat dicoba dengan `flutter run -d chrome`, tetapi plugin dan fitur native harus diverifikasi per browser.

### OAuth callback

- Aktifkan provider yang dipakai di Supabase Auth dan daftarkan URL redirect/callback setiap platform.
- Android callback scheme tercantum di `android/app/src/main/AndroidManifest.xml`: `io.supabase.flutter://login-callback`.
- Cocokkan package/bundle identifier, client ID, URL scheme, dan callback URL dengan konfigurasi provider.
- Apple Sign-In memerlukan capability dan credential Apple Developer; credential tersebut tidak disediakan repository.

### Build dan Rilis Android (APK)

```bash
# Release 2 aktif (v2.0.0+2 — default: Membership & Reward aktif)
flutter build apk --release --obfuscate --split-debug-info=build/app/outputs/symbols
flutter build appbundle --release --obfuscate --split-debug-info=build/app/outputs/symbols

# Staged Release 1 (v1.0.0+1 — tanpa Membership & Reward via AppFeatureFlags)
flutter build apk --release --build-name=1.0.0 --build-number=1 --dart-define=ENABLE_MEMBERSHIP=false --dart-define=ENABLE_REWARD=false --obfuscate --split-debug-info=build/app/outputs/symbols-v1
flutter build appbundle --release --build-name=1.0.0 --build-number=1 --dart-define=ENABLE_MEMBERSHIP=false --dart-define=ENABLE_REWARD=false --obfuscate --split-debug-info=build/app/outputs/symbols-v1

flutter build ios --release
```

- Output APK & AAB release siap distribusi (dengan nama aplikasi & versi) otomatis diekspor ke `build/release/Kedota-Physiotherapy-v<versionName>.apk` & `.aab` (`Kedota-Physiotherapy-v2.0.0.apk`/`.aab` untuk build penuh aktif, serta `Kedota-Physiotherapy-v1.0.0.apk`/`.aab` untuk rilis tahap 1 tanpa Membership & Reward), sedangkan output internal Gradle memakai `build/app/outputs/apk/release/Kedota-Physiotherapy-release.apk` (`build/app/outputs/flutter-apk/app-release.apk` & `.sha1` tetap dipertahankan secara internal oleh Flutter CLI).
- Untuk menginstal langsung build terbaru ke perangkat Android via USB/ADB: `adb install -r build/release/Kedota-Physiotherapy-v2.0.0.apk` (atau pilih `v1.0.0.apk` untuk rilis tahap 1; aktifkan izin instalasi dari sumber tidak dikenal bila diminta).
- Menjalankan `flutter run` secara otomatis meluncurkan konfigurasi aktif **`v2.0.0+2`** (lengkap dengan Membership & Reward). Untuk menguji tampilan rilis tahap 1 secara lokal, tambahkan `--dart-define=ENABLE_MEMBERSHIP=false --dart-define=ENABLE_REWARD=false`.
- Build release sudah mengaktifkan **R8/ProGuard** (`isMinifyEnabled = true`, `isShrinkResources = true`), `android:allowBackup="false"`, `android:usesCleartextTraffic="false"`, `network_security_config.xml` (HTTPS-only dengan CA sistem), dan `data_extraction_rules.xml`. Pastikan file `.env` **tidak** memuat `SUPABASE_SERVICE_ROLE_KEY` (simpan secret backend hanya di `supabase/.env` / Supabase Secrets).
- Jika ingin mendistribusikan secara publik via GitHub, unggah file APK dari `build/release/` ke menu **GitHub Releases** (karena direktori `build/` dikecualikan di `.gitignore`).
- Untuk signing produksi Google Play Store, buat file `android/key.properties` (`storeFile`, `storePassword`, `keyAlias`, `keyPassword`) yang mengarah ke keystore `.jks`; jika `android/key.properties` belum ada, `android/app/build.gradle.kts` memakai `debug` signing sebagai fallback development (ganti dengan keystore produksi sebelum rilis atau scan akhir MobSF). Verifikasi OAuth, notifikasi, izin kamera/lokasi, penyimpanan QR, dan privacy cover di device tiap platform sebelum rilis.

---

## Peta Kode

| Lokasi | Tanggung jawab |
|---|---|
| `lib/main.dart` | Bootstrap, dotenv, Supabase, global error handler, tema, dan lock wrapper |
| `lib/screens/onboarding/` | Slide onboarding |
| `lib/screens/auth/` | Sign-in, OTP demo, PIN, pendaftaran, dan pemulihan PIN |
| `lib/screens/errors/` | Layar no-internet, server down/gangguan server, dan rate limit OTP/PIN/verifikasi |
| `lib/screens/home/` | Beranda, membership, reward, riwayat poin, reservasi 4 step, janji, riwayat, profil, dukungan/AI chat, pembayaran, notifikasi |
| `lib/config/feature_flags.dart` | Feature toggle `AppFeatureFlags` (`ENABLE_MEMBERSHIP`, `ENABLE_REWARD`) untuk dual release (`v2.0.0` vs `v1.0.0`) |
| `lib/services/membership_service.dart` | Integrasi RPC membership VIP & sinkronisasi benefit bulanan |
| `lib/services/reward_service.dart` | Poin reward, katalog/penukaran voucher, riwayat poin, referral, dan kalkulasi diskon |
| `lib/services/ai_chat_service.dart` | Komunikasi `ai-chat` Edge Function & riwayat percakapan |
| `lib/services/otp_service.dart` | Integrasi Edge Functions `send-otp` (WhatsApp utama + SMS fallback) & `verify-otp` + deteksi fallback mode demo |
| `lib/services/midtrans_service.dart` | Integrasi Edge Functions `midtrans-create-transaction` & `midtrans-status` + deteksi fallback mode demo |
| `lib/services/supabase_auth_service.dart` | Auth, `deleteAccount()` Edge Function, operasi Supabase, REST client, booking/profile logic |
| `lib/services/network_status_service.dart` | Status jaringan device dan probe koneksi Supabase |
| `lib/services/client_error_log_service.dart` | Deteksi dan pengiriman metadata HTTP 5xx |
| `lib/services/notification_service.dart` | Notifikasi lokal dan jadwal/payload appointment |
| `lib/services/app_lock_service.dart` | Preferensi app lock dan autentikasi biometrik lokal |
| `lib/services/screen_security_service.dart` | Perlindungan preview aplikasi Android/iOS |
| `lib/l10n/app_language.dart` | Kamus Bahasa Indonesia dan English |
| `lib/widgets/` | Komponen reusable (tiket voucher, payment picker, crown icon, staggered reveal, network guard, bottom sheet) |
| `lib/utils/` | Snackbar, validasi nomor telepon, dan kode booking |
| `lib/utils/rest_crypto.dart` | AES-256-CBC enkripsi/dekripsi payload REST + validasi kunci + SecurityException |
| `lib/utils/rest_crypto_interceptor.dart` | Dio interceptor otomatis enkripsi request & dekripsi response endpoint sensitif |
| `ios/` | `Podfile`, `PrivacyInfo.xcprivacy` (Privacy Manifest), `Info.plist`, dan konfigurasi Xcode Runner |
| `supabase/functions/` | 9 Edge Functions aktif (`update-pin`, `client-error-log`, `ai-chat`, `delete-account`, `send-otp`, `verify-otp`, `midtrans-create-transaction`, `midtrans-webhook`, `midtrans-status`) + `_shared/` (`otp_utils.ts`, `midtrans.ts`) |
| `test/`, `integration_test/` | Unit/widget/service/performance test (`146` test pada `28` file termasuk multi-device responsive sweep) dan integration test |
| `test/performance/` | Benchmark test `30` kasus uji (`6` file): crypto, pin hash, phone validator, address format, core utils, & checklist |
| `docs/` | OpenAPI/Swagger generator (`generate_swagger.js`) & spec UI (`swagger-ui.html`, `swagger.yaml`, `swagger.json`) |

---

## 🗂️ Struktur Folder

```
lib/
├── main.dart
├── config/
│   └── feature_flags.dart                   # AppFeatureFlags (ENABLE_MEMBERSHIP & ENABLE_REWARD)
├── l10n/
│   └── app_language.dart                    # Kamus terjemahan ID & EN
├── models/
│   └── chat_message.dart
├── screens/
│   ├── auth/                                # Sign In, OTP, PIN, Lupa PIN, Lengkapi Profil
│   ├── errors/                              # NoInternetScreen, ServerDownScreen, RateLimitScreen
│   ├── home/
│   │   ├── ai_chat_screen.dart              # Virtual Assistant Kedota Care
│   │   ├── appointment_detail_screen.dart   # Detail janji — data klinis, progres, rekomendasi
│   │   ├── change_contact_screen.dart
│   │   ├── change_pin_screen.dart
│   │   ├── edit_profile_screen.dart
│   │   ├── history_screen.dart              # AppointmentItem model + riwayat
│   │   ├── home_screen.dart
│   │   ├── main_screen.dart                 # Bottom nav 5 tab (v2.0.0) / 3 tab (v1.0.0)
│   │   ├── membership_benefit_detail_screen.dart
│   │   ├── membership_payment_screen.dart
│   │   ├── membership_payment_success_screen.dart
│   │   ├── membership_screen.dart
│   │   ├── notification_preferences_screen.dart
│   │   ├── notification_screen.dart
│   │   ├── point_history_screen.dart        # Riwayat Poin Reward
│   │   ├── reschedule_appointment_screen.dart
│   │   ├── reservation_flow_screen.dart     # Alur reservasi 4 step + voucher/referral + peta
│   │   ├── reward_screen.dart
│   │   ├── settings_screen.dart
│   │   ├── settle_payment_screen.dart
│   │   ├── support_info_screens.dart        # Dukungan Pelanggan & Dokumen Legal
│   │   ├── upcoming_appointment_card.dart
│   │   └── voucher_detail_screen.dart
│   ├── onboarding/
│   │   └── onboarding_screen.dart
│   └── splash/
│       └── splash_screen.dart
├── services/
│   ├── ai_chat_service.dart
│   ├── app_lock_service.dart
│   ├── client_error_log_service.dart
│   ├── membership_service.dart
│   ├── midtrans_service.dart
│   ├── network_status_service.dart
│   ├── notification_service.dart
│   ├── otp_service.dart
│   ├── reward_service.dart
│   ├── screen_security_service.dart
│   ├── supabase_api_client.dart
│   ├── supabase_api_client.g.dart
│   └── supabase_auth_service.dart
├── widgets/
│   ├── app_lock_overlay.dart
│   ├── custom_bottom_sheet.dart
│   ├── custom_date_picker.dart
│   ├── custom_error_screen.dart
│   ├── data_error_widget.dart
│   ├── error_state_screen.dart
│   ├── google_logo_icon.dart
│   ├── kedota_crown_icon.dart
│   ├── language_button.dart
│   ├── network_status_guard.dart
│   ├── payment_methods_picker.dart
│   ├── staggered_reveal.dart
│   └── voucher_ticket_card.dart
└── utils/
    ├── app_snackbar.dart
    ├── booking_code.dart
    ├── phone_validator.dart
    ├── rest_crypto.dart
    └── rest_crypto_interceptor.dart
test/
├── screens/
│   ├── responsive_sweep_test.dart           # Sweep responsif 27 layar × 4 viewport + centering
│   ├── auth/
│   └── home/
│       ├── account_deletion_and_legal_test.dart
│       ├── ai_chat_screen_test.dart
│       ├── appointment_detail_bottom_bar_test.dart
│       ├── daily_tasks_test.dart
│       ├── membership_reward_tabs_test.dart
│       ├── rehab_progress_test.dart
│       ├── reservation_step4_test.dart
│       └── reward_point_history_test.dart
├── services/
│   └── otp_and_midtrans_service_test.dart   # (dan service test lainnya)
├── utils/
├── performance/
│   ├── crypto_benchmark_test.dart
│   ├── pin_hash_benchmark_test.dart
│   ├── phone_validator_benchmark_test.dart
│   ├── address_format_benchmark_test.dart
│   └── app_performance_test.dart
└── widget_test.dart
```

---

Modul lintas fitur: `network_status_service.dart` memeriksa koneksi, `network_status_guard.dart` menampilkan screen offline, `error_state_screen.dart` menyediakan layout error umum, dan `rate_limit_screen.dart` menangani hitung mundur limit.

## 🧪 Testing

Test widget, unit, service, dan sweep responsivitas tersedia untuk:

- Splash dan branding aplikasi
- Validasi nomor telepon, enkripsi REST (`rest_crypto_test.dart`), dan PIN hashing
- Onboarding, sign-in phone/Google, forgot PIN, dan Lengkapi Profil
- Membership VIP, penukaran voucher Reward, dan Riwayat Poin (`membership_reward_tabs_test.dart`, `reward_point_history_test.dart`)
- Reservasi 4 langkah, pre-fill voucher (`fromVoucher`), dialog Referral, dan metode pembayaran (`reservation_step4_test.dart`)
- Virtual Assistant AI Chat (`ai_chat_screen_test.dart`, `ai_chat_service_test.dart`) dan Notifikasi (`notification_service_test.dart`)
- Multi-device responsive sweep di 4 viewport (`responsive_sweep_test.dart`)

```bash
flutter test -j 1
```

Jalankan test pada checkout terkini; README ini tidak menganggap hasil test sebelumnya sebagai hasil untuk perubahan terbaru.

Integration test di `integration_test/app_test.dart` membutuhkan device Android/iOS, `.env`, dan koneksi Supabase.

### 🏎️ App Performance Benchmark Tests

Benchmark test tersedia di folder `test/performance/` — `30` test (`6` file), semua passing (`flutter test test/performance/`). Setiap file mengukur throughput dan latensi rata-rata pada komponen inti:

| File | Apa yang diuji | Iterasi | Threshold |
|---|---|---|---|
| `crypto_benchmark_test.dart` | `encryptPayload`, `decryptPayload`, `encryptSensitiveFields`, `decryptSensitiveFields` (AES-256-CBC + HMAC-SHA256) | 1 000x | < 10 ms avg |
| `pin_hash_benchmark_test.dart` | SHA-256 `hashPin` + validasi correctness terhadap known digest | 10 000x | < 1 ms avg |
| `phone_validator_benchmark_test.dart` | `normalizePhoneNumber` + `isValidIndonesianPhone` (format +62, 08, 8, 62) | 10 000x | < 1 ms avg |
| `address_format_benchmark_test.dart` | Regex address cleaning `_formatAddressForDisplay` (East Java→Jawa Timur, strip ", Indonesia", ", JI") | 1 000x | < 0,5 ms avg |
| `app_performance_test.dart` | BookingCode gen, MedicalCode gen, DateTime formatting, JSON encode/decode (realistic appointment payload) | 10 000x / 1 000x | < 1 ms avg |

**Cara menjalankan:**

```bash
flutter test test/performance/
```

**Format output:**

```
[PERF] encryptPayload 1000x: total=450ms avg=0.4500ms
[PERF] hashPin 10000x: total=120ms avg=0.0120ms
[PERF] normalizePhone 10000x: total=85ms avg=0.0085ms
[PERF] formatAddress 1000x: total=12ms avg=0.0120ms
[PERF] bookingCode 10000x: total=95ms avg=0.0095ms
```

---

## 🚀 Cara Menjalankan

```bash
# 1. Clone repository
git clone https://github.com/Raihanhidayah12/Kedota-Physiotherapy-App.git
cd Kedota-Physiotherapy-App

# 2. Siapkan environment
Copy-Item .env.example .env   # Windows PowerShell
# Isi SUPABASE_URL dan SUPABASE_ANON_KEY

# 3. Install dependencies
flutter pub get

# 4. Jalankan aplikasi
flutter run

# 5. Test
flutter test

# 6. Build APK release Android
flutter build apk --release

# 7. Deploy Edge Functions
supabase login
supabase link --project-ref <project-ref>
supabase functions deploy client-error-log
supabase functions deploy update-pin
supabase functions deploy ai-chat
supabase functions deploy delete-account
supabase functions deploy send-otp
supabase functions deploy verify-otp
supabase functions deploy midtrans-create-transaction
supabase functions deploy midtrans-webhook
supabase functions deploy midtrans-status
```

Skema database (`11` file migrasi lokal di `supabase/migrations/`, dikecualikan dari GitHub via `.gitignore` demi keamanan skema) dikelola lewat `supabase db query --linked -f <file-migrasi>.sql` karena riwayat migration CLI jarak jauh tidak selalu ter-sinkron dengan baseline awal.

> Jangan commit `.env`. Service-role key, Server Key Midtrans, dan token WhatsApp/SMS hanya boleh disimpan sebagai Supabase Secrets.

### Supabase Lokal

```bash
supabase start
supabase functions serve update-pin
supabase functions serve client-error-log
supabase functions serve ai-chat
supabase functions serve delete-account
supabase functions serve send-otp
supabase functions serve verify-otp
supabase functions serve midtrans-create-transaction
supabase functions serve midtrans-webhook
supabase functions serve midtrans-status
```

---

## 🗒️ Catatan Migrasi DB

Migrasi schema lengkap mencakup baseline (`20261013120000`), percakapan AI (`20261118140000`), sistem poin & voucher (`20261126010000`), Membership VIP (`20261126020000`), referral booking (`20261126030000`), riwayat poin (`20261126040000`), expiry otomatis voucher benefit membership (`20261126050000`), tanggal siklus voucher benefit (`20261126060000`), hardening RLS & RPC autentikasi/slot aman (`20261126070000`), visibilitas katalog & penukaran voucher VIP (`20261201010000`), serta tabel `otp_codes` + `payment_transactions` & RPC `activate_paid_membership` (`20261203010000`) sudah diterapkan ke project live (`<project-ref>`). File SQL migrasi & state CLI lokal (`supabase/migrations/`, `supabase/.temp/`) dikecualikan dari repository publik GitHub melalui `.gitignore`.

---

*© 2026 Kedota Physiotherapy App. All Rights Reserved.*

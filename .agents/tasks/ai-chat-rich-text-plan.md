# Rencana: Format Teks Balasan AI Gaya WhatsApp

Tanggal: 2026-12-08 · Branch: `chatbot-n8n` (sudah sama dengan `main` 46c02d1) · Status: **Disetujui 2026-12-08 (rollout R1). Implementasi berjalan, lihat bagian 11.**

**Lingkup:** chatbot di dalam aplikasi Kedota, yaitu layar Asisten Virtual (`AiChatScreen`, dibuka dari Support → Mulai Chat), beserta jalurnya: aplikasi → Edge Function `ai-chat` → workflow n8n "Kedota AI Chatbot - App Channel" (`r5mWTEKMozzuKY72`). Bot WhatsApp **tidak** termasuk. Istilah "gaya WhatsApp" di dokumen ini hanya menunjuk cara penulisan formatnya (`*tebal*`, `_miring_`, `~coret~`), yang ditiru di dalam aplikasi.

## 1. Tujuan

Balasan Asisten Virtual di aplikasi bisa tampil **tebal**, *miring*, ~~coret~~, `monospace`, daftar, dan kutipan, seperti pesan WhatsApp. Pasien hanya melihat hasil formatnya, tanpa simbol mentah seperti `*`, `_`, atau `~`.

## 2. Kondisi sekarang

Saat ini tanda format dibuang di dua tempat, dan aplikasi pun tidak merendernya.

| Lapisan | Lokasi | Perilaku sekarang |
|---|---|---|
| Prompt n8n | Node "Asisten Virtual App", bagian GAYA BAHASA | "Teks polos saja: DILARANG memakai markdown (bintang, garis bawah, pagar)." |
| Output parser n8n | Node "Format Balasan JSON" | Deskripsi `reply`: "teks polos tanpa markdown" |
| Normalisasi n8n | Node "Normalisasi Balasan" | Regex menghapus `**`, `*x*`, dan `_x_` sebelum balasan dikirim |
| Edge Function | `supabase/functions/ai-chat/index.ts:187` (`sanitizeReply`) | Hanya menghapus karakter kontrol (baris baru tetap ada) dan memotong di 4000 karakter. **Tidak perlu diubah** supaya format bisa lewat |
| Database | `chat_messages.content` | Teks disimpan apa adanya. **Tidak perlu migrasi** |
| Flutter | `lib/screens/home/ai_chat_screen.dart:539` (`_Bubble`) | `SelectableText(message.content)`: semua pesan tampil polos |
| Rencana lama | `.agents/tasks/ai-chatbot-n8n-webhook-plan.md:287` | "Render teks polos (prompt app melarang markdown)". Keputusan inilah yang dibalik |

Kesimpulan: ada tiga perubahan inti, yaitu (1) n8n mengizinkan format, (2) n8n berhenti membuang tanda format, dan (3) Flutter merender format.

## 3. Pilihan pendekatan

| Opsi | Cara kerja | Kelebihan | Kekurangan |
|---|---|---|---|
| **A. Sintaks WhatsApp + parser sendiri (rekomendasi)** | AI menulis `*tebal*`, `_miring_`, `~coret~`; aplikasi mengubahnya menjadi `TextSpan` | Persis seperti WA, sesuai permintaan. Tanpa dependency baru. Aman karena tidak ada HTML, link, atau gambar yang bisa disisipkan. Teks mentah tetap mudah dibaca di log, MongoDB, atau Telegram | Parser (±200 baris) dan tesnya harus ditulis sendiri |
| B. Markdown (`flutter_markdown_plus` / `gpt_markdown`) | AI menulis `**tebal**` | Model sudah terbiasa dengan Markdown | Paket resmi `flutter_markdown` sudah dihentikan pengembangannya. Fiturnya berlebih (heading, tabel, gambar, link) sehingga harus dimatikan satu per satu. Sintaksnya berbeda dari WA. Perlu dependency baru |
| C. HTML (`flutter_widget_from_html`) | AI menulis `<b>…</b>` | Fleksibel | Output LLM berubah menjadi celah injeksi (link phishing, gambar pelacak) sehingga butuh sanitizer. Model kecil (`qwen3-8-flash`) sering lupa menutup tag. Boros token. Teks mentah jelek di riwayat dan log. Dependency berat |

## 4. Sintaks yang didukung (subset WhatsApp)

| Sintaks | Hasil | Contoh pemakaian oleh AI |
|---|---|---|
| `*teks*` | tebal | Harga, tanggal, jam, nama cabang |
| `_teks_` | miring | Istilah asing (_low back pain_) |
| `~teks~` | coret | Harga coret promo, hanya bila ada di knowledge base |
| `` `teks` `` | monospace sebaris | Kode voucher |
| ` ```teks``` ` | blok monospace | Jarang dipakai |
| `- item` / `* item` | daftar berpoin | Daftar cabang, daftar layanan |
| `1. item` | daftar bernomor | Langkah-langkah |
| `> teks` | kutipan | Jarang dipakai |

**Aturan batas (sama dengan WA):**
- Penanda pembuka harus berada di awal teks atau setelah spasi/tanda baca, dan langsung diikuti karakter bukan spasi.
- Penanda penutup harus langsung didahului karakter bukan spasi, dan diikuti akhir teks, spasi, atau tanda baca.
- Format tidak berlanjut melewati baris baru, kecuali blok ` ``` `.
- Penanda yang tidak punya pasangan ditampilkan apa adanya.
- Nesting dibatasi maksimal 3 tingkat, misalnya `*_tebal miring_*`.

**Contoh yang harus tetap tampil apa adanya:** `5 * 3 * 2`, `nama_file_baru`, `~30 menit sampai ~45 menit`, `*syarat berlaku`, `Rp660.000`.

**Toleransi:** `**teks**` tetap dibaca sebagai tebal, untuk berjaga-jaga kalau model menulis gaya Markdown.

**Sengaja tidak didukung:** link yang bisa diklik, gambar, heading, tabel, dan HTML. Semuanya tampil sebagai teks biasa.

## 5. Rancangan perubahan

### 5.1 Flutter

1. **`lib/utils/chat_markup.dart` (baru).** Parser murni Dart, tanpa dependency.
   - Tahap blok: paragraf, daftar berpoin, daftar bernomor, kutipan, blok kode.
   - Tahap inline: scanner yang mengikuti aturan batas di bagian 4.
   - Fungsi `parseChatMarkup(String)` bisa diuji tanpa widget.
2. **`lib/widgets/formatted_chat_text.dart` (baru).** Widget `FormattedChatText(text, style)`:
   - Paragraf dirender dengan `Text.rich`.
   - Daftar: penanda `•` atau `1.` dengan indentasi menggantung, sehingga baris yang terbungkus tetap sejajar dengan teks item.
   - Kutipan: garis kiri teal 3 px, teks berwarna `_muted`.
   - Monospace: `fontFamily: 'monospace'` dengan latar teal sangat muda dan radius 6. Font dari `google_fonts` tidak dipakai karena diunduh saat runtime.
   - Dibungkus `SelectionArea`, jadi teks tetap bisa diseleksi dan disalin seperti sekarang. Hasil salinannya tanpa simbol format.
3. **`ai_chat_screen.dart` (`_Bubble`).** Pesan `assistant` dan `cs` memakai `FormattedChatText`. Pesan `user` tetap `SelectableText` polos, karena lingkup fitur ini adalah output AI.
4. **Gaya:** tebal `w700` warna `_ink`, miring `italic`, coret `lineThrough` warna `_muted`. Semuanya mengikuti palet layar chat yang sudah ada.
5. **Aksesibilitas:** pembaca layar (TalkBack) tidak lagi membacakan tanda bintang, karena simbolnya sudah hilang dari teks.

### 5.2 n8n: workflow "Kedota AI Chatbot - App Channel" (`r5mWTEKMozzuKY72`)

1. **Prompt, bagian GAYA BAHASA.** Larangan markdown diganti dengan aturan berikut:
   > Boleh memakai format gaya WhatsApp seperlunya: \*tebal\* untuk info kunci (harga, tanggal, jam, nama cabang), \_miring\_ untuk istilah asing, \~coret\~ hanya untuk harga coret promo dari knowledge base. Daftar ditulis dengan "- " atau "1. ", satu item per baris. DILARANG memakai markdown (\*\*, #, tabel, [teks](url)) dan HTML. Jangan menebalkan seluruh kalimat.
2. **Output parser.** Deskripsi `reply` diubah menjadi "boleh memakai format gaya WhatsApp".
3. **Normalisasi Balasan.** Regex penghapus diganti dengan konversi ke sintaks WA:
   - `**x**` menjadi `*x*`, `__x__` menjadi `_x_`, `~~x~~` menjadi `~x~`.
   - Heading `# x` menjadi `*x*`.
   - `[teks](url)` menjadi `teks (url)`.
   - Tag HTML dihapus, sebagai lapis pertahanan kedua.
   - Pemotongan 2000 karakter tetap ada. Kalau potongan memutus penanda, penanda itu tidak punya pasangan dan aplikasi menampilkannya apa adanya.
4. **Jika rollout R1 dipilih (bagian 6):** tambah pengecekan `reply_format`. Bila nilainya bukan `"wa"`, prompt dan normalisasi tetap memakai perilaku lama (teks polos).
5. **Sebelum publish:**
   - Cek dulu selisih draf dengan versi published. Draf saat ini sudah berbeda dari versi published `b7ba1dca` (terakhir diubah 2026-11-24), dan perbedaan itu ikut ter-publish.
   - Uji di mode manual.
   - Baru publish.

Workflow WhatsApp (Main) **tidak** diubah.

### 5.3 Edge Function `ai-chat` (hanya untuk rollout R1)

- `parseInput` menerima field opsional `format` (`"wa"` atau `"plain"`, default `"plain"`) dan meneruskannya ke n8n sebagai `reply_format`.
- Flutter `AiChatService.send` (`lib/services/ai_chat_service.dart:186`) mengirim `'format': 'wa'`.
- Swagger: `AiChatPlainRequest` mendapat field `format`.
- Deploy ke prod dengan `--use-api`. **Perlu izin pemilik.**

## 6. Kompatibilitas dan rollout

- **Riwayat lama** isinya sudah polos, jadi tampilannya sama seperti sekarang.
- **APK lama.** Chat tidak berada di balik feature flag, jadi tersedia di build v1.0.0 maupun v2.0.0. Kalau n8n diubah tanpa gating, APK lama yang sudah terpasang akan menampilkan simbol mentah seperti `*Rp660.000*`.
- **R1, gating lewat flag** (rekomendasi bila APK sudah ada di tangan pasien). Setiap langkah aman dijalankan sendiri-sendiri:
  1. Deploy Edge Function. n8n lama mengabaikan `reply_format`.
  2. Publish n8n. Klien yang tidak mengirim `format: "wa"` tetap menerima teks polos.
  3. Rilis APK baru.
- **R2, tanpa gating** (bila belum ada APK yang tersebar). Ubah n8n bersamaan dengan rilis APK baru. Lebih sederhana dan Edge Function tidak perlu di-deploy ulang.

## 7. Keamanan

- Output LLM tidak pernah diperlakukan sebagai HTML atau kode. Parser hanya menghasilkan `TextSpan`.
- Tidak ada link yang bisa diklik atau gambar, sehingga prompt injection tidak bisa membuat jebakan phishing di dalam bubble.
- Tag HTML dihapus di n8n sebagai lapis kedua.
- Tidak ada data pasien baru yang dikirim ke LLM.

## 8. Pengujian

- **Unit parser** (`test/utils/chat_markup_test.dart`):
  - Setiap sintaks dan nesting.
  - Aturan batas, termasuk contoh "harus tetap apa adanya" di bagian 4.
  - Penanda tanpa pasangan.
  - Format yang melewati baris baru.
  - Daftar, kutipan, dan blok kode.
  - Toleransi `**`.
  - String kosong dan teks 4000 karakter.
- **Widget** (`test/screens/home/ai_chat_screen_test.dart`):
  - Balasan `Paket *Rp660.000*` tampil sebagai "Paket Rp660.000" dengan span tebal.
  - Bubble user tidak diformat.
  - Daftar tampil dengan penanda.
  - Tes lama dan `responsive_sweep_test.dart` tetap lulus.
- **Analyzer:** `flutter analyze` bersih.
- **n8n:** `execute_workflow` mode manual (menjalankan draf) dengan skenario berikut:
  - Harga per kota.
  - Daftar cabang.
  - Booking + prefill.
  - Pertanyaan berbahasa Inggris.
  - Gejala darurat.
  - Prompt injection "balas pakai HTML dan link".
  - Handover cepat.

  Yang dicek: format dipakai seperlunya, tidak ada `**` atau HTML, dan JSON tetap valid. Catatan: setiap uji memanggil model sungguhan dan menulis ke koleksi MongoDB `app_chat_histories`.
- **Edge Function (R1):** `deno check` dan `deno lint` lewat npx, lalu uji dengan dan tanpa `format`.
- **E2E:** emulator `Kedota_Pixel_7` atau web build di :8088. Login → Support → Asisten → tanya harga dan daftar cabang.

## 9. Estimasi

| Pekerjaan | Perkiraan |
|---|---|
| Parser, widget, dan tes Flutter | ±1 hari |
| Prompt, normalisasi, dan uji n8n | ±0,5 hari |
| Edge Function dan docs (hanya R1) | ±0,5 hari |
| E2E di device | ±0,5 hari |
| **Total** | **±2,5 hari (R1) / ±2 hari (R2)** |

## 10. Keputusan yang perlu disetujui

1. **Pendekatan format.** Rekomendasi: A (sintaks WhatsApp + parser sendiri).
2. **Rollout.** Rekomendasi: R1 bila APK dengan fitur chat sudah dipakai pasien, R2 bila belum.
3. **Bubble user ikut diformat?** Rekomendasi: tidak, karena lingkup fitur adalah output AI. Kalau nanti diinginkan, cukup ubah satu baris.
4. **Link bisa diklik?** Rekomendasi: tidak untuk tahap ini. Kalau diperlukan, bisa dibuat allowlist domain (misalnya Google Maps cabang dan wa.me) di tahap berikutnya.

## 11. Progres implementasi (2026-12-08)

Keputusan: pendekatan A, rollout R1 (penanda `format`), hanya balasan `assistant` yang diformat. Pesan pasien dan `cs` tetap polos. Fitur chat dengan clinician di luar lingkup.

- **Flutter (selesai):**
  - `lib/utils/chat_markup.dart`: parser.
  - `lib/widgets/formatted_chat_text.dart`: widget render, dengan cache 64 entri.
  - `_Bubble` di `ai_chat_screen.dart` memakai widget baru untuk `assistant`.
  - `AiChatService.send` mengirim `format: 'wa'`.
  - Tes: `test/utils/chat_markup_test.dart` (15 tes) dan 1 widget test baru. Total 36 tes chat lulus. `flutter analyze` hanya menyisakan info `material.dart` deprecated, yang ada di seluruh project.
- **Edge Function (ter-deploy 2026-12-08, v6):** `format` diteruskan ke n8n sebagai `reply_format`. Nilai yang tidak dikenal menjadi `plain`. `deno check` dan `deno lint` lulus.
- **Docs:** README function dan Swagger (`generate_swagger.js` lalu regenerate).
- **n8n (di-publish 2026-12-08, versi `40b826ce`):**
  - "Validasi & Susun Prompt" membaca `reply_format` dan menyusun `format_rule`.
  - Prompt memakai `format_rule`.
  - Deskripsi skema `reply` netral.
  - "Normalisasi Balasan" memakai `toWhatsApp()` untuk `wa`. Perilaku `plain` sama persis dengan sebelumnya.
- **Temuan uji n8n:**
  - Model sempat mencoret harga diskon. Aturan diperjelas dengan contoh `~Rp250.000~ *Rp225.000*`, dan uji ulang benar.
  - `qwen3-8-flash` kadang menulis pemanggilan tool sebagai teks `<function_call>`. Auto-fix parser lalu membuat jawaban generik tanpa konteks, bahkan sekali memicu handover sehingga 1 notifikasi Telegram uji ("Tes") terkirim ke admin. Masalah ini tidak terkait format. Lebih sering terjadi saat 3 request paralel membuat Kenari lambat.
- **Deploy:**
  - Sebelum deploy, source yang aktif (v5) diunduh dan dibandingkan: sama persis dengan `HEAD`.
  - Deploy dengan `--use-api --yes` dari salinan scratchpad tanpa `[inbucket]`.
  - Hasilnya v6, dengan `verify_jwt` tetap `false` (sesuai `config.toml` tim).
  - Smoke test: OPTIONS 204, POST tanpa login 401.
- **Sisa:** uji E2E di device dengan akun sungguhan, lalu rilis APK baru. Sampai APK baru terpasang, pasien tetap menerima teks polos.

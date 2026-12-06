# Performance Findings — Minggu 11 (Baseline Profiling)

**Perangkat:** OPPO CPH1933 (Android 11) · **Mode:** `flutter run --profile` via `flutter drive`
**Skenario (tetap, identik untuk before/after):** login → home → navigasi daftar↔detail 3× →
3 pertanyaan chat (fallback lokal) → scroll cepat bolak-balik → GC.
Artefak mentah: `before.timeline_summary.json`, `before-steps.csv`, `before-meminfo.csv`,
grafik frame `before-frames.png`, log lengkap `before-drive.log`.

## Metrik baseline

| Metrik | Nilai |
|---|---|
| Frame tercatat | 281 |
| Build rata-rata / p90 / p99 / terburuk | 1,92 / 2,21 / 7,25 / 15,87 ms |
| Build lewat budget 16,67 ms | 0 |
| Raster rata-rata / p90 / p99 / terburuk | 3,93 / 4,58 / 9,44 / 18,25 ms |
| Raster lewat budget | 1 |
| Durasi login → home | 1161 ms |
| Durasi 1 siklus navigasi (tap → detail → back → home) | 641 / 651 / 644 ms |
| Durasi kirim chat → balasan tampil | 791 / 682 / 677 ms |
| PSS idle → setelah 3× navigasi → chat → scroll → GC | 177 → 181 → 188 → 182 → 190 MB |

Catatan: frame time CPU sudah sehat (tidak ada jank build) — ini aplikasi kecil; target
optimasi minggu ini adalah **jumlah pekerjaan rebuild, latency transisi, dan pola jaringan**,
bukan mengejar angka jank yang sudah rendah.

## Temuan masalah (≥3 sesuai jobsheet)

### 1. Rebuild berlebih: `ChatPage` watch seluruh `AiChatState`
`chat_page.dart` melakukan `ref.watch(aiChatProvider)` tanpa `select`, padahal state berisi
3 bidang (`messages`, `isSending`, `apiKeyConfigured`). Setiap toggle `isSending`
(2× per pesan: saat kirim & saat balasan tiba) me-rebuild **seluruh Scaffold termasuk
`ListView.builder` dan semua bubble yang tidak berubah**. Saat `isSending` berubah,
`messages` tidak berubah — seharusnya subtree daftar tidak ikut build ulang.
Bukti kode: `chatState = ref.watch(aiChatProvider)` (satu watch untuk seluruh state).

### 2. Rebuild berlebih: `HomePage` setState di widget akar
Men-toggle switch topik memanggil `setState` di `_HomePageState` (akar halaman) sehingga
**seluruh Column — ikon 80px, kedua Card, teks — dibangun ulang**, padahal hanya
`SwitchListTile` yang berubah. Pola ini persis "penyebab rebuild berlebih" #1 di codelab
(`setState` pada widget root yang besar).

### 3. Request berulang tanpa cache: detail pengumuman
`announcementDetailProvider` (FutureProvider.family, auto-dispose di Riverpod 3)
**fetch ulang dari nol setiap kali halaman detail dibuka**. Diukur: 3 siklus navigasi
identik semuanya butuh ±645 ms (delay "jaringan" 300 ms + animasi + spinner), tanpa
memanfaatkan hasil fetch sebelumnya. Sesuai kategori jaringan codelab: *request berulang
tanpa cache* — strategi yang tepat untuk data master jarang berubah adalah **cache-first**.

### 4. Rebuild form login saat `isLoading` berubah
`LoginPage` watch seluruh `AuthState`; saat loading on/off, kedua `TextField` + seluruh
form dibangun ulang padahal hanya tombol LOGIN yang berubah. Sama seperti temuan #1,
diperbaiki dengan `select`.

### 5. Closure baru di `build` (minor)
`onSubmitted: (_) => onSend()` dan `onPressed: enabled ? onSend : null` membuat closure
baru tiap build — dampak kecil, tetapi mudah dibersihkan saat refactor.

## Hasil memory profiling (Langkah 5)

PSS naik-turun normal (177–190 MB) dan **tidak menumpuk** setelah 3× navigasi bolak-balik
maupun setelah scroll berat; `forceGC` menurunkan sementara. Tidak ditemukan indikasi
memory leak: controller (`TextEditingController`, `ScrollController`) sudah di-`dispose()`
benar di `LoginPage` dan `ChatPage`. Kesimpulan: tidak perlu perbaikan leak, hanya
verifikasi ulang di sesi after.

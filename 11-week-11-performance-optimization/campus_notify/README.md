# Laporan Jobsheet #11 — Performance Optimization (campus_notify)

> Mata kuliah: Pemrograman Mobile · Minggu 11 · Project: `campus_notify`
> (base: hasil Minggu 10 — Clean Architecture + auth/FCM + chat AI)
> Fokus: **profil → identifikasi → optimasi → verifikasi** di perangkat asli
> Perangkat uji: **OPPO CPH1933 (Android 11)** · Tanggal: 6 Desember 2026

**Daftar isi:**

1. [Apa yang dikerjakan](#apa-yang-dikerjakan)
2. [Langkah pengerjaan (rinci)](#langkah-pengerjaan-rinci)
3. [Harness profiling](#harness-profiling)
4. [Hasil & keputusan](#hasil--keputusan)
5. [Hasil screenshot di perangkat asli](#hasil-screenshot-di-perangkat-asli)
6. [Bukti mesin hijau](#bukti-mesin-hijau)
7. [Kebijakan AI & verifikasi](#kebijakan-ai--verifikasi)
8. [Refleksi](#refleksi)

---

## Apa yang dikerjakan

Optimasi performa atas project Minggu 7–10 dengan **5 teknik** dari codelab
(syarat jobsheet: minimal 3) — detail lengkap dengan angka profiling ada di
[`docs/performance-report.md`](docs/performance-report.md) dan
[`docs/performance-findings.md`](docs/performance-findings.md):

1. **Riverpod `select` + pemecahan widget** di `ChatPage` — toggle
   `isSending` tidak lagi me-rebuild banner, daftar pesan, dan input bar
   sekaligus.
2. **`RepaintBoundary`** pada `ListView` pesan — bubble statis terisolasi
   dari repaint spinner.
3. **Ekstrak widget** di `HomePage` — switch topik jadi
   `_TopicSubscriptionTile` dengan state sendiri; `setState` tidak lagi di
   akar halaman.
4. **Cache-first repository** untuk detail pengumuman — id yang sama
   dilayani dari cache tanpa delay "jaringan" (strategi data master di
   codelab).
5. **`select(isLoading)`** di `LoginPage` — form tidak rebuild saat loading
   on/off.

## Langkah pengerjaan (rinci)

Urutan kerja minggu ini mengikuti alur **profil → identifikasi → optimasi →
verifikasi**; tiap tahap tercatat sebagai commit pada branch
`feat/week11-performance-optimization`.

### 1. Persiapan basis (commit `a40b7d0`, `017864a`)

- Snapshot `campus_notify` hasil Minggu 10 (Clean Architecture + auth/FCM +
  chat AI) sebagai titik awal.
- `dart format` murni tanpa perubahan perilaku, supaya diff optimasi nanti
  bersih dan mudah dipisah dari perubahan gaya kode.

### 2. Membangun harness profiling (commit `d05a620`, `2df5067`, `ea1fe0b`)

- `test_driver/app.dart` + `test_driver/perf_scenario_test.dart`: skenario
  otomatis yang jalan dengan `flutter drive --profile` (mode profil — angka
  debug tidak bermakna untuk pengukuran frame).
- `tool/summarize_perf.mjs`: membaca timeline frame dari VM Service,
  menghitung build/raster p50/p90/p99/terburuk, jumlah frame lewat budget
  16,67 ms, dan mencetak grafik frame PNG.
- **Bug harness yang justru menemukan bug app**: skenario navigasi
  daftar↔detail hang karena kartu beranda memakai `context.go` (mengganti
  halaman, detail tidak punya tombol back). Diperbaiki ke `context.push`
  (commit `2df5067`) — ini perbaikan prasyarat harness sekaligus temuan UX.
- Ditambahkan pengukuran kedua & ketiga di luar timeline: **durasi transisi**
  (stopwatch host-side per langkah) dan **PSS memori** (`dumpsys meminfo`)
  di 5 checkpoint. Screenshot langkah lewat `adb screencap` karena API
  screenshot driver rusak di perangkat ini (`Invalid image dimensions`).

### 3. Profil baseline & identifikasi hambatan (commit `bada8e9`)

- 3 sampel `before` dengan HP pada kondisi berbeda (dingin/hangat) →
  terungkap variansi ±3× karena termal, yang mengubah seluruh strategi
  verifikasi (lihat §Harness profiling).
- Analisis kode terhadap hasil profiling → 5 temuan, ditulis di
  [`docs/performance-findings.md`](docs/performance-findings.md):
  (1) `ChatPage` watch seluruh `AiChatState`; (2) `setState` di akar
  `HomePage`; (3) detail pengumuman di-fetch ulang setiap navigasi tanpa
  cache; (4) `LoginPage` watch seluruh `AuthState`; (5) closure baru di
  `build` (minor).

### 4. Menerapkan 5 optimasi (commit `7bd40ed`)

| # | Perubahan | File | Efek yang diharapkan |
|---|---|---|---|
| 1 | `select` per bidang + pecah `ChatPage` jadi `_ApiKeyBanner`, `_MessageList`, `_InputBar` | `lib/features/ai_chat/presentation/pages/chat_page.dart` | Toggle `isSending` hanya rebuild subtree yang membutuhkannya, bukan banner + ListView + input bar sekaligus |
| 2 | `RepaintBoundary` membungkus `ListView` pesan | `chat_page.dart` | Bubble statis tidak ikut ter-repaint tiap frame spinner |
| 3 | Switch topik diekstrak jadi `_TopicSubscriptionTile` dengan state lokal | `lib/features/home/presentation/pages/home_page.dart` | `setState` pindah dari akar halaman ke tile saja |
| 4 | Repository cache-first: id yang sudah pernah diambil dilayani dari cache tanpa delay "jaringan" | `lib/features/announcements/data/repositories/announcement_repository_impl.dart` | 3× navigasi bolak-balik tidak lagi 3× fetch identik |
| 5 | `select(isLoading)` pada form login | `lib/features/auth/presentation/pages/login_page.dart` | Loading on/off tidak me-rebuild `TextField` |

### 5. Bukti deterministik + gate verifikasi (commit `e4abdf6`)

- `test/announcements/announcement_cache_test.dart` (3 test baru): fetch
  kedua id sama selesai **< 100 ms** vs ±300 ms delay "jaringan" fetch
  pertama; id tidak dikenal tetap gagal dengan benar — bukti cache bekerja
  yang tidak bergantung kondisi HP.
- `tool/verify_perf.mjs`: membaca ulang semua artefak `docs/profiling/`,
  mencetak tabel median before vs after, lalu menilai 4 gate PASS/FAIL
  (kecukupan sampel, memori tanpa tren naik, durasi langkah tanpa regresi,
  ada sampel after tanpa jank berat) dengan exit code.

### 6. Sampel after, laporan final & CI (commit `be235b0`, `96cacb3`, `7bf750e`)

- 3 sampel `after` dengan skenario identik + pendinginan antar-sampel;
  total **6 sampel** dengan artefak lengkap (`timeline_summary.json`,
  `-steps.csv`, `-meminfo.csv`, grafik frame) di `docs/profiling/`.
- Laporan [`docs/performance-report.md`](docs/performance-report.md) +
  screenshot perangkat (`screenshots/week11/`).
- CI: `flutter analyze --no-fatal-infos` (Flutter SDK 3.50.2 baru membuat
  info deprecation bersifat fatal — lihat §Hasil & keputusan), `dart format`
  pada harness, matrix CI ikut `campus_notify` minggu 11.

## Harness profiling

`flutter drive --profile` (mode profil, bukan debug) dengan skenario
**tetap dan identik** untuk semua sampel — dijalankan dari kondisi app
fresh (uninstall) setiap sampel:

```bash
PERF_LABEL=before flutter drive --profile \
  --driver test_driver/perf_scenario_test.dart \
  --target test_driver/app.dart -d <device>
node tool/summarize_perf.mjs before     # tabel metrik + grafik frame
node tool/verify_perf.mjs               # median before vs after + uji PASS/FAIL
```

Skenario: login → navigasi daftar↔detail 3× → 3 pertanyaan chat (fallback
lokal) → scroll cepat → GC. Diambil per sampel: timeline frame (VM Service),
**durasi transisi** (stopwatch host-side), dan **PSS memori** (dumpsys) di 5
checkpoint. Screenshot langkah via `adb screencap` (API screenshot driver
rusak di perangkat ini — `Invalid image dimensions`).

**Temuan metodologis:** HP kelas bawah bernois tinggi — dua run dengan kode
identik berbeda ±3× pada frame time (termal/governor). Solusi: beberapa
sampel bergantian before/after + bukti deterministik (unit test cache,
perbandingan median), bukan satu angka tunggal.

## Hasil & keputusan

- Baseline sudah sehat (0 jank build pada run dingin) → optimasi diarahkan
  ke **scope rebuild, latensi data, dan kepastian verifikasi**, bukan
  mengejar angka yang sudah baik.
- Frame time median before vs after: tidak bisa jadi pembeda di HP bernois
  ini — pairing thermal setara (dingin 1,92 ↔ 2,18 ms, hangat 6,35 ↔ 5,78 ms
  build avg). Yang dipegang sebagai bukti: 4 gate uji `tool/verify_perf.mjs`
  **semua PASS** (sampel ≥3/sisi, memori tanpa tren naik, durasi langkah tanpa
  regresi, tetap ada sampel after tanpa jank berat) + test deterministik.
- Cache-first dibuktikan **deterministik**: test stopwatch — fetch kedua id
  sama < 100 ms vs ±300 ms delay "jaringan" (`test/announcements/announcement_cache_test.dart`).
- Memory: PSS stabil 170–204 MB di semua checkpoint, **tidak ada penumpukan**
  setelah 3× navigasi bolak-balik → tidak ada leak; controller sudah
  ter-`dispose` dengan benar.
- Perbaikan prasyarat harness (bukan optimasi): navigasi kartu `context.go`
  → `context.push` agar halaman detail punya tombol back (komitmen
  `2df5067`) — tanpa ini skenario navigasi bolak-balik mustahil jalan.
- `flutter analyze`: 7 **info** berupa deprecation `package:flutter/material.dart`
  dari SDK Flutter 3.50.2 (terbit 4 Des) yang berlaku ke SEMUA file UI —
  migrasi `material_ui` sengaja tidak dilakukan di jobsheet performa ini
  karena berisiko mengubah perilaku app minggu 6–10. SDK baru ini membuat
  info bersifat fatal, sehingga CI memakai `--no-fatal-infos` (warning/error
  tetap memblokir; 0 warning/error di project ini).

## Hasil screenshot di perangkat asli

Semua dari **OPPO CPH1933 (Android 11)** via `adb screencap`, diambil
otomatis oleh harness pada tiap langkah skenario — jadi screenshot ini adalah
bukti visual bahwa skenario profiling benar-benar berjalan di perangkat,
bukan simulasi. Folder lengkap:
[`screenshots/week11/`](screenshots/week11/) — 16 gambar (4 langkah ×
sampel `before`, `after`, `after2`, `after3`). Di bawah ditampilkan pasangan
`before` vs `after3` (dua sampel HP dingin yang sebanding).

### Langkah 1 — Halaman login (awal skenario)

Aplikasi fresh (baru di-install); skenario mengetik kredensial mock lalu
menekan tombol masuk. Delay login 1 s disengaja oleh mock repository —
dioptimasi lewat `select(isLoading)` (#5) agar toggle loading tidak
me-rebuild form.

| Sebelum (`before`) | Sesudah (`after3`) |
|---|---|
| ![login before](screenshots/week11/before-01-login.png) | ![login after3](screenshots/week11/after3-01-login.png) |

### Langkah 2 — Beranda setelah login

Beranda dengan dua kartu navigasi (`Pengumuman Kampus`, `Asisten AI
Kampus`) dan switch topik. Inilah layar tempat optimasi #3 bekerja: sebelum,
men-toggle switch memanggil `setState` di akar `HomePage` sehingga ikon 80px
+ 2 Card + seluruh teks ikut rebuild; sesudah, switch menjadi widget
`_TopicSubscriptionTile` sendiri. Kartu juga sekarang `context.push` (fix
`2df5067`) sehingga detail punya tombol back — prasyarat langkah navigasi
3× berikut.

| Sebelum (`before`) | Sesudah (`after3`) |
|---|---|
| ![home before](screenshots/week11/before-02-home.png) | ![home after3](screenshots/week11/after3-02-home.png) |

### Langkah 3 — Chat AI terisi (3 pertanyaan, fallback lokal)

Skenario mengirim `jadwal uts`, `beasiswa`, `perpustakaan` tanpa API key —
jalur **fallback lokal** yang diuji (banner kuning "API key AI belum diatur"
+ badge "Mode offline" pada balasan). Daftar pesan memanjang + spinner
`isSending` berulang = tempat optimasi #1 (`select` + pemecahan widget) dan
#2 (`RepaintBoundary`) bekerja: bubble statis tidak ikut ter-rebuild/
ter-repaint oleh spinner.

| Sebelum (`before`) | Sesudah (`after3`) |
|---|---|
| ![chat before](screenshots/week11/before-03-chat-terisi.png) | ![chat after3](screenshots/week11/after3-03-chat-terisi.png) |

### Langkah 4 — Kembali ke beranda setelah `forceGC`

Checkpoint terakhir pengukuran PSS (memori). Beranda tampil normal setelah
siklus berat (3× navigasi + chat + scroll cepat + GC) — tanpa leak,
didukung angka PSS stabil 170–204 MB di semua checkpoint (§Hasil &
keputusan). Detail pengumuman yang dibuka 3× pada langkah navigasi dilayani
dari cache (optimasi #4).

| Sebelum (`before`) | Sesudah (`after3`) |
|---|---|
| ![home gc before](screenshots/week11/before-04-home-setelah-gc.png) | ![home gc after3](screenshots/week11/after3-04-home-setelah-gc.png) |

### Grafik frame per sampel (sumber: timeline resmi Flutter engine)

Pengganti Flame Chart DevTools, dihasilkan `tool/summarize_perf.mjs` dari
timeline VM Service. Kedua grafik adalah sampel HP **dingin** agar
sebanding: `before` (0 frame build lewat budget) vs `after3` (2 jank build)
— keduanya sehat; perbedaan besar antar-sampel lain disebabkan termal,
bukan kode (lihat §Harness profiling).

| `before` (baseline) | `after3` (teroptimasi) |
|---|---|
| ![frames before](docs/profiling/before-frames.png) | ![frames after3](docs/profiling/after3-frames.png) |

Artefak mentah semua 6 sampel (timeline JSON, CSV durasi & PSS, log drive):
[`docs/profiling/`](docs/profiling/).

## Bukti mesin hijau

Perintah dijalankan di root project ini, hasil 6 Desember 2026:

```
$ flutter analyze --no-fatal-infos     # seperti dijalankan CI (lihat catatan)
7 issues found.  (seluruhnya info deprecation SDK material.dart — lihat §Hasil)

$ dart format --output=none --set-exit-if-changed .
(clean — exit 0)

$ flutter test
00:03 +27: All tests passed!

$ node tool/verify_perf.mjs
PASS A (sampel 3/3) · PASS B (memori stabil) · PASS C (durasi langkah) · PASS D (after3: 2 jank)
```

**27 test lulus** (24 lama + 3 baru cache-first). CI (`.github/workflows`:
analyze + format + test) tetap hijau pada branch ini.

## Kebijakan AI & verifikasi

AI (Qoder CLI) membantu menganalisis kode, merancang optimasi, dan
menulis harness. Sesuai kebijakan minggu 11, penilaian pada **verifikasi**:

- Setiap saran optimasi diuji di perangkat (median multi-sampel), bukan
  diterima mentah — hasil jujur: frame time tidak bisa dibuktikan membaik
  di HP bernois ini; yang dibuktikan adalah **pengurangan pekerjaan rebuild
  (level kode/test), cache yang terbukti berfungsi (test deterministik),
  dan memori tanpa leak (PSS)**.
- Bug harness (skenario hang) dilacak ke penyebab sebenarnya (`go` vs
  `push`), bukan ditutupi dengan menaikkan timeout.

## Refleksi

1. **Dampak terbesar:** cache-first (menghilangkan kerja berulang) dan
   `select` (mempersempit rebuild) — keduanya terbukti di level yang bisa
   diukur deterministik; RepaintBoundary & ekstraksi widget penting secara
   arsitektur tapi efeknya di bawah noise perangkat ini.
2. **Verifikasi vs placebo:** satu screenshot DevTools bisa menipu; kuncinya
   sampel bergantian + median + test deterministik.
3. **Trade-off:** cache in-memory ⇒ perlu invalidasi/TTL di app nyata;
   banyak widget kecil ⇒ lebih banyak class demi scope rebuild sempit.
4. **Premature optimization:** dengan baseline 0 jank, yang dikejar adalah
   latensi data & kebersihan rebuild — bukan micro-optimization frame time.

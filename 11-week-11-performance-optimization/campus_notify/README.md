# Laporan Jobsheet #11 — Performance Optimization (campus_notify)

> Mata kuliah: Pemrograman Mobile · Minggu 11 · Project: `campus_notify`
> (base: hasil Minggu 10 — Clean Architecture + auth/FCM + chat AI)
> Fokus: **profil → identifikasi → optimasi → verifikasi** di perangkat asli
> Perangkat uji: **OPPO CPH1933 (Android 11)** · Tanggal: 6 Desember 2026

**Daftar isi:**

1. [Apa yang dikerjakan](#apa-yang-dikerjakan)
2. [Harness profiling](#harness-profiling)
3. [Hasil & keputusan](#hasil--keputusan)
4. [Hasil screenshot di perangkat asli](#hasil-screenshot-di-perangkat-asli)
5. [Bukti mesin hijau](#bukti-mesin-hijau)
6. [Kebijakan AI & verifikasi](#kebijakan-ai--verifikasi)
7. [Refleksi](#refleksi)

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

Semua dari **OPPO CPH1933 (Android 11)** via `adb screencap` —
folder [`screenshots/week11/`](screenshots/week11/):

| File | Membuktikan |
|---|---|
| `before-01-login.png` … `after-04-home-setelah-gc.png` | Langkah skenario profiling (login, beranda, chat terisi fallback, kembali setelah GC) — kondisi sebelum & sesudah optimasi |
| `docs/profiling/before-frames.png`, `after3-frames.png` | Grafik waktu frame per sampel (pengganti Flame Chart DevTools, sumber data: timeline resmi Flutter engine) — dipilih sampel HP dingin agar sebanding |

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

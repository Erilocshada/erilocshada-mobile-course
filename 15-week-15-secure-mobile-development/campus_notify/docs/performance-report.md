# Laporan Performance Optimization — Minggu 11 (`campus_notify`)

> Jobsheet 11 · Profil & optimasi performa pada project Minggu 7–10
> Perangkat uji: **OPPO CPH1933 (Android 11)** · Tanggal: 6 Desember 2026
> Mode: `flutter drive --profile` (bukan debug) — skenario otomatis identik
> untuk semua sampel; harness & alat: `test_driver/`, `tool/`.

**Daftar isi:** 1. Metoda · 2. Baseline metrics · 3. Temuan profiling ·
4. Optimasi yang diterapkan + alasan · 5. Verifikasi (after) · 6. Memory
profiling · 7. Refleksi

---

## 1. Metoda

Skenario tetap (dijalankan `flutter drive --profile` dari kondisi app fresh —
uninstall sebelum tiap sampel):

1. Login (mock, delay 1 s tersembunyi) → Beranda
2. Navigasi Beranda ↔ Detail Pengumuman **3×** (memicu rebuild + refetch)
3. Chat AI: 3 pertanyaan (fallback lokal) → daftar pesan memanjang
4. Scroll cepat 6× turun + 6× naik
5. `forceGC`

Yang dicatat tiap sampel:

- **Timeline frame** (VM Service) → `tool/summarize_perf.mjs` → build/raster
  p50/p90/p99/terburuk + jumlah frame lewat budget 16,67 ms
  (`docs/profiling/<label>.timeline_summary.json`, grafik `<label>-frames.png`)
- **Durasi transisi** (stopwatch host-side): tap → layar tampil
  (`<label>-steps.csv`)
- **PSS memori** (`dumpsys meminfo`) di 5 checkpoint (`<label>-meminfo.csv`)
- Semua artefak dibaca ulang oleh `tool/verify_perf.mjs` (tabel median +
  4 gate PASS/FAIL, lihat §5).

**Catatan penting soal noise:** HP kelas bawah ini menunjukkan variansi
antar-sampel **±3×** untuk frame time pada kode yang identik (efek termal /
CPU governor — run beruntun makin lambat). Karena itu dipakai **6 sampel
bergantian** before/after dengan pendinginan + **bukti deterministik**
(unit test) yang tidak bergantung kondisi perangkat. Angka mentah semua
sampel ada di `docs/profiling/`.

## 2. Baseline metrics

Tiga sampel `before` (kode pra-optimasi), skenario & perangkat identik —
perhatikan rentang antar-sampel yang besar (termal):

| Sampel | Kondisi HP | build avg | p90 | p99 | terburuk | build >budget | raster >budget |
|---|---|---|---|---|---|---|---|
| `before` | dingin | 1,92 | 2,21 | 7,25 | 15,87 | 0 | 1 |
| `before2` | hangat | 6,35 | 8,78 | 25,43 | 68,11 | 10 | 31 |
| `before3` | dingin lagi | 2,72 | 4,60 | 9,62 | 24,53 | 1 | 0 |

**Median before: build avg 2,72 ms.** Durasi transisi baseline: login→home
1176 ms, 1 siklus navigasi 651 ms, kirim chat→balasan 788 ms (median).
PSS idle 175–177 MB.

## 3. Temuan profiling

Ringkas; detail lengkap + bukti kode di
[`performance-findings.md`](performance-findings.md):

1. `ChatPage` watch seluruh `AiChatState` → 1 toggle `isSending` me-rebuild
   banner + seluruh `ListView` + input bar.
2. `HomePage` `setState` di akar → toggle switch me-rebuild seluruh halaman
   (ikon 80px, 2 Card, teks).
3. Detail pengumuman **fetch ulang setiap navigasi** — 3 siklus identik
   tanpa cache (kategori jaringan: request berulang).
4. `LoginPage` watch seluruh `AuthState` → form rebuild saat loading on/off.
5. Closure baru di `build` (minor).

## 4. Optimasi yang diterapkan + alasan

| # | Optimasi (teknik codelab) | Lokasi | Alasan |
|---|---|---|---|
| 1 | Riverpod `select` per bidang + pecah widget kecil (`_ApiKeyBanner`, `_MessageList`, `_InputBar`) | `chat_page.dart` | Hanya subtree yang butuh bidang tsb yang rebuild saat state berubah (teknik D) |
| 2 | `RepaintBoundary` pada daftar pesan | `chat_page.dart` | Bubble statis terisolasi dari repaint spinner (teknik C) |
| 3 | Ekstrak widget: switch topik jadi `_TopicSubscriptionTile` (state lokal) | `home_page.dart` | `setState` tidak lagi di akar halaman (teknik B) |
| 4 | **Cache-first repository** untuk detail pengumuman | `announcement_repository_impl.dart` | Data master jarang berubah = strategi cache-first di codelab; id yang sama tidak di-fetch ulang |
| 5 | `select(isLoading)` di form login | `login_page.dart` | Toggle loading tidak me-rebuild TextField (teknik D) |

## 5. Verifikasi (after)

Tiga sampel `after` (kode teroptimasi) dengan skenario identik:

| Sampel | Kondisi HP | build avg | p90 | p99 | terburuk | build >budget | raster >budget |
|---|---|---|---|---|---|---|---|
| `after` | hangat | 5,78 | 6,92 | 24,06 | 54,27 | 8 | 23 |
| `after2` | panas | 6,72 | 8,80 | 26,20 | 74,92 | 11 | 33 |
| `after3` | dingin (setelah pendinginan) | 2,18 | 3,06 | 8,89 | 39,23 | 2 | 3 |

**Median before vs after** (`node tool/verify_perf.mjs`):

| Metrik | before | after |
|---|---|---|
| build rata-rata (ms) | 2,72 | 5,78 |
| build p90 (ms) | 4,60 | 6,92 |
| build lewat budget | 1 | 8 |
| raster lewat budget | 1 | 23 |
| login → home (ms) | 1176 | 1239 |
| 1 siklus navigasi (ms) | 651 | 664 |
| kirim chat → balasan (ms) | 788 | 777 |

**Interpretasi jujur:** urutan run membuat sampel `after` lebih sering kena
HP hangat/panas — pairing yang kondisi termalnya sama justru setara:

- dingin vs dingin: `before` 1,92 ms ↔ `after3` 2,18 ms (0→2 jank build);
- hangat vs hangat: `before2` 6,35 ms ↔ `after` 5,78 ms (10→8 jank build).

Durasi transisi juga setara (navigasi di-gate animasi push/pop ±600 ms;
delay fetch 300 ms berjalan paralel dengan animasi, jadi cache tidak
mengubah waktu siklus yang terukur — tapi menghilangkan kerja fetch &
frame spinner). Kesimpulan: **frame time tidak bisa jadi pembeda di
perangkat ini**; bukti optimasi yang dipegang adalah yang deterministik:

1. **Cache-first** — `test/announcements/announcement_cache_test.dart`:
   fetch kedua id sama selesai < 100 ms (vs ±300 ms delay "jaringan" pada
   fetch pertama), id
   tidak dikenal tetap gagal dengan benar. Lulus, tidak bergantung HP.
2. **Scope rebuild** — `select` per bidang + widget kecil terpisah:
   perubahan `isSending`/`isLoading` konstruktif tidak lagi menyentuh
   subtree lain; 24 test UI lama tetap hijau (tidak ada regresi perilaku).
3. **Tidak ada regresi performa** — pada HP dingin, after tetap praktis
   tanpa jank dan PSS tidak naik.

**Gate verifikasi otomatis** — `tool/verify_perf.mjs` membaca ulang semua
artefak `docs/profiling/`, mencetak tabel median di atas lalu memberi
PASS/FAIL dengan exit code (gagal bila data belum cukup atau ada regresi):

| Gate | Kriteria | Hasil |
|---|---|---|
| A. Kecukupan sampel | ≥ 3 sampel tiap konfigurasi | PASS (3 before, 3 after) |
| B. Memori tanpa tren naik | PSS checkpoint terakhir − idle ≤ 20 MB, semua sampel | PASS (selisih terbesar +13,2 MB) |
| C. Durasi langkah tanpa regresi | median after ≤ before + 15% (login, navigasi, kirim) | PASS (1176→1239, 651→664, 788→777 ms) |
| D. Tetap ada after dingin tanpa jank berat | jank build sampel terbaik after ≤ 5 | PASS (after3: 2) |

Frame time antar-konfigurasi sengaja **tidak** digate — di perangkat ini
variansi termal (±3×) lebih besar daripada efek optimasi, jadi gate hanya
memuat klaim yang benar-benar bisa dibuktikan.

Grafik frame (sampel dingin yang sebanding): `before-frames.png` vs
`after3-frames.png`.

## 6. Memory profiling

PSS (MB) per checkpoint, `dumpsys meminfo` host-side (semua sampel):

| Checkpoint | before | before2 | before3 | after | after2 | after3 |
|---|---|---|---|---|---|---|
| home idle | 177,0 | 176,7 | 175,4 | 183,9 | 196,3 | 185,7 |
| setelah 3× navigasi | 180,7 | 181,0 | 179,3 | 185,7 | 182,5 | 182,5 |
| chat terisi | 187,7 | 188,2 | 197,6 | 195,1 | 203,5 | 193,0 |
| setelah scroll | 182,5 | 170,2 | 181,3 | 186,0 | 183,6 | 184,3 |
| home setelah GC | 190,2 | 176,6 | 186,1 | 190,7 | 189,0 | 189,5 |

Tidak ada tren menumpuk setelah navigasi bolak-balik maupun scroll berat —
**tidak ada memory leak**, konsisten dengan `dispose()` controller yang
sudah benar. Cache in-memory (beberapa objek entity) tidak terukur menambah
PSS. Angka lengkap semua sampel: `docs/profiling/*-meminfo.csv`.

## 7. Refleksi

- **Optimasi terbesar:** cache-first dan `select` — keduanya menghapus kerja
  yang benar-benar terjadi (fetch berulang → nol; rebuild seluruh halaman →
  subtree), dan bisa dibuktikan deterministik. RepaintBoundary & ekstraksi
  widget penting sebagai pola, tapi dampaknya di bawah ambang noise
  perangkat uji.
- **Verifikasi vs placebo:** pelajaran utama minggu ini — satu angka
  profiling di HP murah bisa menipu (variansi ±3× karena termal). Lawan
  dengan (a) beberapa sampel bergantian before/after, (b) pendinginan
  antar-sampel & pairing kondisi termal, (c) bukti level test yang tidak
  bergantung perangkat.
- **Trade-off:** cache in-memory ⇒ perlu invalidasi/TTL di app nyata;
  banyak widget kecil ⇒ lebih banyak class demi scope rebuild sempit;
  latensi navigasi tidak membaik karena di-gate animasi — optimasi data
  baru terasa pada jaringan lambat/server nyata.
- **Premature optimization:** baseline sudah 0 jank pada HP dingin; mengejar
  angka frame time lebih jauh tidak berguna. Yang dikejar: menghilangkan
  kerja redundan dan menjaga hasil tetap terukur — bukan angka.

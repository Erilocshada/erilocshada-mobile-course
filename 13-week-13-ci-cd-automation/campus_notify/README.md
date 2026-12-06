# Laporan Jobsheet #12 — Testing & Quality Assurance (campus_notify)

> Mata kuliah: Pemrograman Mobile · Minggu 12 · Project: `campus_notify`
> (base: hasil Minggu 11 — performa teroptimasi + harness profiling)
> Fokus: **unit · widget · integration · coverage** — melindungi perilaku,
> bukan mengejar angka
> Perangkat uji integrasi: **OPPO CPH1933 (Android 11)** · 6 Desember 2026

**Daftar isi:**

1. [Apa yang dikerjakan](#apa-yang-dikerjakan)
2. [Skenario yang diuji](#skenario-yang-diuji)
3. [Hasil & bukti](#hasil--bukti)
4. [Cakupan (coverage) — dibaca jujur](#cakupan-coverage--dibaca-jujur)
5. [Cara menjalankan](#cara-menjalankan)
6. [Kebijakan AI & verifikasi](#kebijakan-ai--verifikasi)
7. [Refleksi](#refleksi)

---

## Apa yang dikerjakan

Suite pengujian minggu 7–11 (27 test) diperluas **+21 test baru = 48**
dan **1 integration test di perangkat asli**, mengikuti metoda jobsheet:
Arrange-Act-Assert, `group()` per aturan, dan **fake per kontrak domain**
(`test/helpers/fakes.dart` — `FakeAuthRepository`,
`FakeAnnouncementRepository`, `FakePushRepository`, `FakeTokenStore`;
tidak ada plugin/jaringan/Firebase asli di host test):

| Lapis | Test baru | Yang dijaga |
|---|---|---|
| Unit (pure function) | `test/core/format_test.dart` — 9 | `maskToken` (kebocoran token ke log), `routeFromMessage` (deeplink FCM), `formatDate` — kasus tepi batas |
| Widget | `test/auth/login_flow_widget_test.dart` — 5 | form awal, **input tidak valid** (email, password pendek), **kesuksesan** → beranda, E2E navigasi + back |
| Widget | `test/announcements/announcement_page_widget_test.dart` — 4 | loading→data, **error→pesan Failure ramah + retry→pulih**, id tak dikenal |
| Widget | `test/home/home_page_widget_test.dart` — 3 | dua kartu fitur, toggle topik memanggil **kontrak** `PushRepository` |
| Integration | `integration_test/app_test.dart` — 1 | alur utama utuh di perangkat: login → beranda → detail → back |

Perbaikan alat: `tool/summarize_coverage.mjs` (ringkas `lcov.info`) — bug
pertamanya (indeks split salah → "0%") justru ketahuan dari divergensi
dengan test yang lulus; diperbaiki dan diverifikasi silang.

## Skenario yang diuji

Doktrin jobsheet: **pengujian yang lulus tapi tidak akan gagal ketika
fitur rusak = nol perlindungan.** 12 skenario (S1–S12) dengan minimal
satu kasus tepi dan satu kegagalan terdokumentasi penuh di
[`docs/testing-plan.md`](docs/testing-plan.md) — misalnya S6/S7 memastikan
error server **tidak diam-diam berubah jadi daftar kosong**, dan S4
menyediakan guard regresi bug minggu 11 (`context.go` tanpa tombol back
akan membuat test ini GAGAL).

## Hasil & bukti

Perintah dijalankan di root project ini, hasil 6 Desember 2026:

```
$ flutter test
00:16 +48: All tests passed!

$ flutter test integration_test/app_test.dart -d 5da204b0
00:09 +1: All tests passed!        # perangkat asli, build 866 s sekali jalan

$ flutter test --coverage
$ node tool/summarize_coverage.mjs
TOTAL baris tereksekusi: 383/651 (58.8%)

$ flutter analyze
11 issues found. (seluruhnya info deprecation material.dart SDK 3.50.2 —
lihat catatan minggu 11; 0 warning/error; CI pakai --no-fatal-infos)
```

## Cakupan (coverage) — dibaca jujur

Pola dari `docs/coverage-summary.txt`: domain & presentation **90–100%**,
sedangkan `push/data/push_service.dart` **0%** (kanal FirebaseMessaging
asli — mustahil dijalankan tanpa perangkat) dan `auth_repository_impl`
8,3% (delay mock 1 s sengaja tidak di-bypass). 58,8% BUKAN target yang
kejar: menaikkan angka dengan test tanpa assert justru dilarang jobsheet.
Yang dilaporkan: **bagian mana yang tidak ter-cover dan mengapa** —
temuan terbuka (instrumentasi platform channel FCM) dicatat di
`docs/testing-plan.md` §5.

## Cara menjalankan

```bash
flutter test                                        # unit + widget (±16 dtk)
flutter test --coverage && node tool/summarize_coverage.mjs
flutter test integration_test/app_test.dart -d <device_id>   # integrasi (build ±15 mnt sekali)
flutter analyze
```

Catatan: `flutter test integration_test` TIDAK menerima flag
`--android-skip-build-dependency-validation` (flag itu milik
`flutter drive/run`) dan ternyata tidak diperlukan — build AGP 9.1.0
lolos untuk task `assembleDebug`.

## Kebijakan AI & verifikasi

AI (Qoder CLI) membantu menyusun skenario dan menulis kerangka test —
tiap test **diverifikasi dengan mutasi manual terhadap perilaku**, bukan
diterima mentah:

- Test error-state ditulis dengan assert GANDA (pesan muncul DAN data
  tidak muncul) supaya tidak lulus pada render yang salah.
- Guard regresi S4 diverifikasi dengan menalar balik: kalau `push`
  dikembalikan ke `go`, `pageBack` hilang → test gagal.
- Angka coverage 0% hasil run pertama dilawan (dicek silang vs 48 test
  lulus) dan terbukti bug alat, bukan aplikasi — pelaporan buta angka
  = placebo.
- Bug nyata yang dicegah suite ini: tidak ada (kode sudah benar) — tapi
  S10 `maskToken` menegaskan kontrak privasi log sebelum seseorang
  "merapikan" fungsi itu tanpa test.

## Refleksi

1. **Bug yang paling mungkin terlewat tanpa test ini:** regresi navigasi
   `go` vs `push` (hilang tombol back — persis yang terjadi minggu 11),
   error yang diam-diam menjadi UI kosong di halaman detail, dan token
   panjang yang ter-log penuh kalau guard `maskToken` dihapus.
2. **Bagian yang perlu fake & manfaatnya:** semua batas sistem — auth
   (delay 1 s & aturan validasi), pengumuman (sukses/error/id asing),
   push (kontrak subscribe), secure storage. Fake membuat test: (a) tanpa
   jaringan → deterministik, (b) bisa memaksa kegagalan yang sulit
   direproduksi di server asli, (c) cepat (16 s untuk 48 test).
3. **Widget vs integration — nilai berbeda:** widget S4 dan integration
   menguji alur sama; widget memberi umpan balik <1 detik di host/CI
   dengan provider terkontrol, integration membuktikan app NYATA jalan
   (Firebase init, secure storage, animasi, 60 Hz layar HP murah). Jika
   hanya ada satu, pilih widget untuk kecepatan CI; keduanya ada karena
   integration menangkap hal yang tidak bisa dipalsukan environment test
   — dan justru integration-lah yang membuktikan `adb`/plugin tidak
   meledak di perangkat.

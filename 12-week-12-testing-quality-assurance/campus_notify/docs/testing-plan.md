# Rencana & Hasil Pengujian — Minggu 12 (`campus_notify`)

> Jobsheet 12 · Testing & Quality Assurance pada project Minggu 7–11
> Perangkat uji integrasi: **OPPO CPH1933 (Android 11)** · 6 Desember 2026

## 1. Skenario perilaku yang diuji

Sesarat jobsheet: minimal tiga skenario, termasuk **≥1 kasus tepi** dan
**≥1 skenario kegagalan**. Sumber: perilaku fitur minggu 6–11 yang
penting bagi pengguna — bukan mengejar persentase cakupan.

| # | Skenario | Jenis | Kasus tepi / gagal | File test |
|---|---|---|---|---|
| S1 | Login valid → user dialihkan ke beranda | widget (app utuh) | — | `test/auth/login_flow_widget_test.dart` |
| S2 | Email tanpa `@` → SnackBar "Email tidak valid", user tetap di login | widget | **kegagalan** | sama |
| S3 | Password < 6 karakter → ditolak dengan pesan jelas | widget | **kasus tepi (batas)** | sama |
| S4 | Alur utama penuh: login → kartu pengumuman → detail (punya back) → kembali | widget E2E + **integrasi perangkat** | sesi lama → login diskip | `login_flow_widget_test.dart`, `integration_test/app_test.dart` |
| S5 | Detail pengumuman: loading → data tampil (judul, tanggal terformat, body) | widget | — | `test/announcements/announcement_page_widget_test.dart` |
| S6 | Detail pengumuman saat server gagal → pesan Failure ramah + tombol retry | widget | **kegagalan** | sama |
| S7 | Retry setelah error pulih → data tampil (bukan diam-diam jadi daftar kosong) | widget | **kegagalan → pemulihan** | sama |
| S8 | Id pengumuman tidak dikenal → "Pengumuman tidak ditemukan", tanpa crash | widget | **kasus tepi** | sama |
| S9 | Toggle topik → kontrak `PushRepository` dipanggil (`subscribe`/`unsubscribe`), snackbar sesuai | widget | — | `test/home/home_page_widget_test.dart` |
| S10 | `maskToken`: token ≤12 karakter disamarkan penuh; >12 hanya awal+akhir tersisa | unit | **kasus tepi (batas 12/13)** | `test/core/format_test.dart` |
| S11 | `routeFromMessage`: payload kosong/null/non-string → rute absolut aman | unit | **kasus tepi** | sama |
| S12 | `formatDate`: padding nol hari/bulan, batas 31/12 | unit | **kasus tepi** | sama |

Skenario warisan minggu 7–11 yang tetap dijalan (regression suite):
validasi `SignIn` (2), `AskAi` batas panjang & trim (3), fallback & error
Gemini (7), cache-first repo (3), `GetAnnouncement` (3), smoke app (1),
chat page widget (2), auth/push unit (4).

## 2. Prinsip yang dipakai

- **Arrange–Act–Assert** di semua test; `group()` per aturan bisnis.
- **Fake per kontrak domain** (`test/helpers/fakes.dart` mengimplementasi
  `AuthRepository`, `AnnouncementRepository`, `PushRepository`; `FakeTokenStore`
  mengganti FlutterSecureStorage) — tidak ada jaringan/Firebase/plugin
  asli di unit & widget test, hasil deterministik.
- **Tanpa `Future.delayed` buatan** untuk meluluskan test; pakai
  `pump`/`pumpAndSettle` (widget) dan `waitUntil` berbasis pump (integrasi).
- **Test regresi**: S4 asserting `pageBack` tersedia — akan GAGAL bila
  bug minggu 11 (`context.go` tanpa back) kembali masuk.

## 3. Cara menjalankan

```bash
flutter test                                        # unit + widget (host)
flutter test --coverage && node tool/summarize_coverage.mjs
flutter test integration_test/app_test.dart -d <device_id>   # integrasi perangkat
```

## 4. Hasil (diverifikasi 6 Des 2026)

```
$ flutter test
00:16 +48: All tests passed!

$ flutter test integration_test/app_test.dart -d 5da204b0   # OPPO CPH1933
Running Gradle task 'assembleDebug'... 865.7s
Installing ... app-debug.apk... 10.9s
00:09 +1: All tests passed!          ← S4 jalan di perangkat asli

$ flutter test --coverage && node tool/summarize_coverage.mjs
TOTAL baris tereksekusi: 383/651 (58.8%)     ← angka petunjuk, bukan target

$ flutter analyze
11 issues found. (seluruhnya info deprecation material.dart SDK 3.50.2 —
0 warning/error; sama seperti minggu 11, kini ikut menimpa file test baru)
```

Cakupan per area (dari `docs/coverage-summary.txt`): domain & presentation
menyisih 90–100% (login, beranda, detail, chat, usecase, pure function);
titik buta jujur: `push/data/push_service.dart` **0%** (125 baris — kanal
FirebaseMessaging asli, mustahil di host test; hanya sebagian tercover
integration test di perangkat), `ai_settings_page.dart` 2,6%,
`auth/data/repositories/auth_repository_impl.dart` 8,3% (jalur mock delay
sengaja tidak di-bypass).

### Kendala yang ditemui

- `flutter test integration_test` **tidak** menerima flag
  `--android-skip-build-dependency-validation` (flag itu milik
  `flutter drive/run`); ternyata tidak diperlukan — build lolos.
- `flutter test --coverage` awalnya menampilkan 0% karena bug parsing di
  skrip ringkas sendiri (`line.split(",")[2]` padahal hits ada di index 1)
  — ditemukan justru karena angkanya tidak masuk akal vs test yang lulus.
  Pelajaran jobsheet: **cakupan buta pun harus diverifikasi silang.**
- `tester.pumpAndSettle()` tidak dipakai buta untuk async 1 s mock login;
  helper `waitUntil` mem-pomp 100 ms per tick sampai finder muncul
  (mekanisme pump resmi, bukan `Future.delayed` buatan).

## 5. Temuan yang belum terselesaikan

- `push_service.dart` (FCM handler, token refresh) belum ter-cover — butuh
  instrumented test dengan Firebase Test Harness / emulator + mocking
  platform channel (`TestDefaultBinaryMessenger`), di luar lingkup minggu ini.
- `ai_settings_page` & `auth_repository_impl` mock delay rendah cakupannya;
  bila backend auth jadi nyata (minggu depan), fake-nya wajib menyusul test.
- Widget test E2E S4 dan integration test menguji alur yang sama — ini
  disengaja (fast feedback di host vs kebenaran di perangkat), lihat refleksi.

## Lampiran — bukti mentah run perangkat

```
√ Built build\app\outputs\flutter-apk\app-debug.apk
Installing build\app\outputs\flutter-apk\app-debug.apk...          10.9s
00:00 +0: alur utama: login → beranda → detail pengumuman → kembali
00:08 +1: (tearDownAll)
00:09 +1: All tests passed!
exit=0```

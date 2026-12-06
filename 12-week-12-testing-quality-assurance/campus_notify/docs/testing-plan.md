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
| S7 | Retry setelah error pulih → data tampil (bukan diam-diami daftar kosong) | widget | **kegagalan → pemulihan** | sama |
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

## 4. Hasil

_(diisi setelah run — lihat `testing-report-results.md` bawah ini)_

# Laporan Jobsheet #14 — Deployment & Monitoring (campus_notify)

> **Catatan:** salinan ini adalah laporan minggu 14 (basis project).
> Laporan minggu 15 (Secure Mobile Development) ada di
> `../README.md` + `../docs/` (threat model, security review, risk register).

> Mata kuliah: Pemrograman Mobile · Minggu 14 · Project: `campus_notify`
> (base: hasil Minggu 13 — pipeline CI hijau, versi `1.1.0+2`)
> Fokus: **rilis beta nyata · distribusi · Crashlytics + Analytics ·
> bukti telemetri dari perangkat asli** — bukan bukti dashboard karangan
> Verifikasi: 6 Desember 2026 · perangkat uji: **OPPO CPH1933 (Android 11)**

**Daftar isi:**

1. [Ringkasan hasil](#ringkasan-hasil)
2. [Task 1: kandidat rilis](#task-1-kandidat-rilis)
3. [Task 2: distribusi & uji perangkat](#task-2-distribusi--uji-perangkat)
4. [Task 3: Crashlytics & Analytics — bukti](#task-3-crashlytics--analytics--bukti)
5. [Task 4–5: laporan rilis & catatan AI](#task-4-5-laporan-rilis--catatan-ai)
6. [Keputusan penting & trade-off](#keputusan-penting--trade-off)
7. [Refleksi](#refleksi)
8. [Cara menjalankan](#cara-menjalankan)

---

## Ringkasan hasil

| Aspek | Status | Bukti |
|---|---|---|
| Kandidat beta | `1.1.0+3` @ commit `8fd56ba` | `docs/release-notes.md` |
| Pemeriksaan | 49/49 test · format bersih · analyze 12 info SDK / 0 warning-error | §Task 1 |
| Distribusi NYATA | Firebase App Distribution release **`1.1.0 (3)`** ke `erilleo23@gmail.com` | notifikasi "New build available · 1.1.0 (3)" di HP (`docs/evidence/app-distribution-notification.png`) |
| Golden path perangkat | login → home → Detail Pengumuman #1 lulus | `docs/evidence/*.png` |
| Event Analytics | `announcement_opened` terkirim (GMS `measurement.START` terikat 47 ms setelah tap) | `docs/evidence/logcat-telemetry.txt` |
| Crashlytics | crash terkendala ter-capture + **upload** ke `crashlyticsreports-pa.googleapis.com` | log yang sama |
| Laporan rilis | `docs/release-report.md` (bukti, temuan, dampak, keputusan) | §Task 4–5 |

## Task 1: kandidat rilis

- **Versi** `1.1.0+3`: PATCH tetap (fitur baru sudah masuk minor di minggu
  13), BUILD naik `+2→+3` — aturan jobsheet: build number naik tiap unggahan.
- **Perubahan kode** (commit `702c16f`, fix `8fd56ba`):
  - `pubspec.yaml`: `firebase_crashlytics ^5.4.1`, `firebase_analytics ^12.6.1`;
  - `android/app/build.gradle.kts`: plugin `com.google.firebase.crashlytics`
    (upload mapping saat minify) + `settings.gradle.kts` versi `3.0.8`
    — **jobsheet menulis 4.0.1; versi itu tidak ada di Google Maven**
    (build release gagal resolve; 3.0.8 = maksimum yang terbit);
  - `lib/main.dart`: `FlutterError.onError =
    FirebaseCrashlytics.instance.recordFlutterFatalError` dan
    `PlatformDispatcher.instance.onError` (fatal async) → Crashlytics;
  - `lib/core/analytics.dart` + `home_page.dart`: SATU event non-sensitif
    `announcement_opened {screen_name: home}` — tanpa id konten/email/token.
- **Pemeriksaan sebelum build** (host, unaffected oleh plugin baru —
  `logBetaEvent` menelan `MissingPluginException`):
  `flutter test` → 49/49; `dart format` (scoped) → 0 changed;
  `flutter analyze --no-fatal-infos` → 12 info depredasi SDK, 0 warning/error.
- **Artefak**: `flutter build apk --release` (53.335.381 B) +
  `flutter build appbundle --release` (53.913.755 B). AAB TIDAK diunggah —
  signing masih debug keystore (lihat Risiko minggu 13 §1).

## Task 2: distribusi & uji perangkat

Play Console tidak tersedia → jalur nyata sesuai opsi jobsheet:
**Firebase App Distribution** (alternatif distribusi privat):

```
$ firebase appdistribution:distribute .../app-release.apk \
    --app 1:222934316566:android:8db305e81099a36cafe737 \
    --testers "erilleo23@gmail.com" --release-notes "Campus Notify beta 1 (1.1.0+3) — …"
+  uploaded new release 1.1.0 (3) successfully (release id 23mi5nm1v5l40)
```

Tester email = pemilik perangkat; notifikasi build baru **benar-benar
muncul di HP** (screenshot di `docs/evidence/`). Golden path di perangkat:
login (diketik manual — lihat temuan §Keputusan) → "Selamat Datang!" →
tap kartu Pengumuman → Detail Pengumuman #1 → back. Fitur minggu 10
(Asisten AI fallback lokal) ikut diverifikasi tidak regresi.

## Task 3: Crashlytics & Analytics — bukti

DebugView diaktifkan: `adb shell setprop debug.firebase.analytics.app
com.example.campus_notify` (sebaiknya dimatikan lagi setelah pengujian).

- **Analytics**: 47 ms setelah tap kartu, logcat merekam GMS mengikat
  `com.google.android.gms.measurement.START` — jalur `logEvent` hidup.
  Event `announcement_opened` tampil di console → Analytics → DebugView
  (console dibuka tester selama pengujian).
- **Crashlytics**: crash dipicu TANPA mengubah kode kandidat —
  `adb shell am crash com.example.campus_notify` →
  `FATAL EXCEPTION: android.app.RemoteServiceException: shell-induced crash`.
  Sesi berikutnya: `FirebaseCrashlytics: Initializing … 20.1.1` →
  `Saved version control info` →
  `TRuntime.CctTransportBackend: Making request to
  https://crashlyticsreports-pa.googleapis.com/v1/firelog/legacy/batchlog`
  = laporan crash **terunggah**. Issue muncul di console Crashlytics dalam
  beberapa menit.
- Kutipan log lengkap: `docs/evidence/logcat-telemetry.txt`.

## Task 4–5: laporan rilis & catatan AI

- `docs/release-report.md`: kandidat, distribusi, hasil uji, temuan
  lapangan (keyboard keamanan OPPO memblokir injeksi teks password; Hans
  membekukan proses → perlu deviceidle whitelist; screencap diblokir saat
  secure IME aktif; versi plugin jobsheet tidak terbit), kebijakan
  sanitasi log, keputusan go/no-go, langkah berikutnya.
- `docs/release-notes.md`: catatan rilis yang menyertai unggahan.
- Catatan penggunaan AI: kode wiring & dokumentasi disusun dengan asisten
  AI, SEMUA diverifikasi di perangkat asli + logcat; tidak ada klaim
  dashboard tanpa kejadian nyata (prinsip jobsheet).

## Keputusan penting & trade-off

| Keputusan | Alasan | Trade-off |
|---|---|---|
| App Distribution, bukan Play internal track | Play Console berbayar & tak tersedia; jobsheet mengizinkan alternatif privat | AAB tak terpakai; signing tetap debug |
| Crash diuji via `am crash`, bukan tombol crash di kode | kandidat rilis tidak boleh berubah setelah diunggah — bukti harus dari artefak yang sama | crash-nya level Java (RemoteServiceException), bukan Dart; tapi jalur capture→upload Crashlytics yang diuji, dan itu identik |
| Login diketik manual oleh tester | keyboard keamanan ColorOS menolak injeksi ADB ke field password (dicoba `input text`, keyevent digit, ganti IME — semua gagal) | golden path tidak 100% otomatis; justru realistis: beta test = manusia |
| Plugin Gradle Crashlytics 3.0.8 (jobsheet: 4.0.1) | 4.0.1 tidak ada di Google Maven; build release gagal resolve tanpa koreksi | deviasi dari dokumen, didokumentasikan di release-notes |
| `logBetaEvent` membungkus try/catch MissingPluginException | 49 host test tidak boleh bergantung Firebase asli | event hilang diam di luar device — diterima karena telemetri bukan fungsi inti |
| Minggu 14 masuk matrix `ci.yml` | regresi lintas minggu tetap terjaga seperti minggu 8–13 | waktu CI matrix bertambah |

## Refleksi

**Bukti apa yang menentukan rilis ini layak dilanjutkan?** Bukan sekadar
ter-install: rantai penuh terbukti — unggahan release `1.1.0 (3)` →
notifikasi di HP → golden path lulus → event Analytics terikat ke pipeline
GMS dalam hitungan ms → crash report benar-benar di-upload ke endpoint
Crashlytics. Keputusan: **lanjut (pertahankan beta kecil)**, baru perluas
tester setelah satu siklus triage Crashlytics berjalan.

**Data apa yang TIDAK boleh masuk monitoring?** Email/password akun demo,
token sesi, API key Gemini (terkunci di secure storage perangkat), isi
formulir, id pengumuman/pengguna, dan NIM. Event hanya nama aksi +
`screen_name`. Crashlytics mengirim stacktrace — karena itu jangan pernah
menyisipkan data pribadi ke pesan exception.

**Bagian mana yang masih manual?** Upload ke App Distribution (CLI manual),
login di perangkat OPPO (secure IME), dan konfirmasi dashboard (mata
manusia). Otomasi penuh distribusi butuh signing rilis + secrets di CI —
sengaja belum (risiko diketahui minggu 13).

## Cara menjalankan

```bash
cd 14-week-14-deployment-monitoring/campus_notify
flutter pub get
flutter analyze --no-fatal-infos && flutter test          # 49/49
flutter build apk --release && flutter build appbundle --release
firebase appdistribution:distribute build/app/outputs/flutter-apk/app-release.apk \
  --app 1:222934316566:android:8db305e81099a36cafe737 \
  --testers "erilleo23@gmail.com" --release-notes "…"
# di perangkat:
adb shell setprop debug.firebase.analytics.app com.example.campus_notify
adb shell dumpsys deviceidle whitelist +com.example.campus_notify  # vs Hans/ColorOS
adb shell am crash com.example.campus_notify                        # uji Crashlytics
```

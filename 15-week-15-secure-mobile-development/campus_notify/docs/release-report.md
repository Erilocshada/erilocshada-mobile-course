# Laporan Rilis Beta — Jobsheet 14 (Deployment & Monitoring)

> Project: `campus_notify` · Versi beta: `1.1.0+3` · Tanggal: 6 Desember 2026
> Track: **beta/internal** (tester tunggal = pemilik perangkat) — bukan publik
> Perangkat uji nyata: OPPO CPH1933 (Android 11/API 30, serial `5da204b0`)

## 1. Kandidat rilis

| Aspek | Nilai |
|---|---|
| Commit kandidat | `8fd56ba` (= `702c16f` + fix versi plugin Gradle Crashlytics 4.0.1→3.0.8) |
| Versi/build | `1.1.0+3` — build number naik dari `+2` (minggu 13) sesuai aturan "naikkan build number tiap unggahan" |
| Perubahan inti | Crashlytics + Analytics (`firebase_crashlytics ^5.4.1`, `firebase_analytics ^12.6.1`), handler error global di `main()`, 1 event non-sensitif `announcement_opened` |
| Pemeriksaan pra-build | `flutter test` 49/49 · `dart format` 0 changed · `flutter analyze --no-fatal-infos` 12 info SDK / 0 warning-error |
| Artefak | `app-release.apk` 53.335.381 B (didistribusikan) · `app-release.aab` 53.913.755 B (dibangun, TIDAK di-upload — signing masih debug) |

## 2. Distribusi yang benar-benar terjadi

Play Console tidak tersedia (butuh akun developer berbayar), maka jalur nyata
sesuai opsi jobsheet: **Firebase App Distribution**.

```
$ firebase appdistribution:distribute build/app/outputs/flutter-apk/app-release.apk \
    --app 1:222934316566:android:8db305e81099a36cafe737 \
    --testers "erilleo23@gmail.com" \
    --release-notes "Campus Notify beta 1 (1.1.0+3) — jobsheet 14: Crashlytics + Analytics"
+  uploaded release successfully
!  release 1.1.0 (3) distributed to testers (release id 23mi5nm1v5l40)
```

Bukti sisi perangkat: notifikasi **"New build available · 1.1.0 (3)"**
tampil di HP uji — screenshot `evidence/app-distribution-notification.png`.

## 3. Hasil uji golden path di perangkat

| Langkah | Hasil | Bukti |
|---|---|---|
| Install build beta via notifikasi App Distribution | OK | notifikasi di HP (atas) |
| Login (akun demo) | OK — **diketik manual oleh tester**, bukan otomasi ADB | `evidence/beta-home.png` |
| Home "Selamat Datang!" | OK | `evidence/beta-home.png` |
| Tap kartu Pengumuman → Detail Pengumuman #1 | OK | `evidence/announcement-detail.png` |
| Fitur minggu 10 (Asisten AI) masih berfungsi | OK — fallback lokal aktif | `evidence/ai-chat-fallback.png` |

## 4. Verifikasi telemetri (monitoring benar-benar mengalir)

### Analytics — event `announcement_opened`
47 ms setelah tap kartu (logcat, 17:56:21): Google Play Services mengikat
`com.google.android.gms.measurement.START` — jalur `FirebaseAnalytics.logEvent`.
DebugView diaktifkan via `setprop debug.firebase.analytics.app
com.example.campus_notify`; event dapat dilihat real-time di console
Firebase → Analytics → DebugView (dibuka tester saat pengujian).
Log lengkap: `evidence/logcat-telemetry.txt`.

### Crashlytics — crash terkendala
`adb shell am crash com.example.campus_notify` (tanpa mengubah kode kandidat)
menyebabkan `FATAL EXCEPTION: android.app.RemoteServiceException:
shell-induced crash`. Pada sesi berikutnya Crashlytics terekam aktif dan
**mengunggah laporan**:

```
FirebaseCrashlytics: Initializing Firebase Crashlytics 20.1.1 for com.example.campus_notify
FirebaseCrashlytics: Saved version control info
TRuntime.CctTransportBackend: Making request to:
  https://crashlyticsreports-pa.googleapis.com/v1/firelog/legacy/batchlog
```

Issue muncul di console Firebase → Crashlytics dalam beberapa menit
(setelah upload batchlog di atas; dikonfirmasi tester lewat console yang dibuka).

## 5. Temuan lapangan (dampak nyata pada rencana monitoring)

1. **Keyboard keamanan ColorOS menolak injeksi teks ke field password.**
   `adb input text`/keyevent ditolak (hanya field non-password yang bisa
   diotomasi) → langkah login golden path WAJIB manusia. Dampak: skrip UI
   automation di perangkat OPPO perlu menyisakan langkah manual; bukti
   golden path tidak bisa 100% headless di device ini.
2. **Hans (battery optimizer ColorOS) membekukan proses app** bahkan saat
   `top` (`ColorHansManager stateRToFFreeze`), membuat tap & upload telemetri
   menggantung. Mitigasi yang terbukti: `dumpsys deviceidle whitelist
   +com.example.campus_notify` sebelum pengujian.
3. **Screencap diblokir (0 byte) saat secure IME tampil** — batasan
   anti-malware; screenshot harus diambil setelah field non-password tidak
   fokus.
4. Versi plugin Gradle Crashlytics `4.0.1` (ditulis di jobsheet) **tidak ada**
   di Google Maven; `3.0.8` adalah maksimum yang tersedia — build release
   gagal resolve sampai dikoreksi (`8fd56ba`). Pelajaran: kunci versi
   dependency monitoring ke yang benar-benar terbit, bukan ke contoh dokumen.

## 6. Kebijakan privasi & sanitasi log (Tugas 5)

- Event Analytics hanya `announcement_opened` dengan parameter
  `screen_name: home` — **tanpa** id konten, email, token, isi formulir,
  atau identitas pengguna (`lib/core/analytics.dart`).
- Handler error global mengirim stacktrace ke Crashlytics; tidak ada
  `print()`/log berisi kredensial atau data pribadi di kode yang diunggah.
- API key Gemini pengguna disimpan di `flutter_secure_storage` perangkat,
  tidak pernah masuk event/log.
- `debug.firebase.analytics.app` hanya untuk sesi pengujian; perangkat
  tester internal, bukan pengguna umum.

## 7. Keputusan & langkah berikutnya

- **Keputusan:** lanjut ke perbaikan, bukan perluas tester dulu — lapisan
  monitoring baru aktif satu rilis; tunggu 1 siklus crash/event sebelum
  menambah tester.
- **Langkah berikutnya:** (1) signing rilis asli via GitHub Secrets bila
  distribusi diperluas; (2) migrasi deprecation `material_ui` agar
  `--no-fatal-infos` bisa diturunkan; (3) tambahkan event kedua
  (`topic_subscribed`) setelah struktur parameter disepakati; (4) matikan
  flag DebugView pada perangkat produksi; (5) pantau Crashlytics triage
  mingguan selama masa beta.

# Catatan Rilis — Campus Notify Beta 1

| Field | Nilai |
|---|---|
| Versi / build | `1.1.0+3` (build bump dari `+2` minggu 13 — aturan jobsheet: naikkan build number tiap unggahan) |
| Commit kandidat | `8fd56ba` (branch `feat/week14-deployment-monitoring`; final — koreksi versi plugin Gradle Crashlytics di atas `702c16f`) |
| Artefak | `app-release.apk` (App Distribution) + `app-release.aab` (kandidat Play, TIDAK di-upload — lihat §Batasan) |
| Pemeriksaan | `flutter test` 49/49 · `dart format` bersih · `flutter analyze --no-fatal-infos` 12 info SDK / 0 warning-error (hasil dicatat sebelum build, lihat README §Pemeriksaan) |
| Distribusi | Firebase App Distribution, project `campusnotify-32b76`, tester: `erilleo23@gmail.com` (internal). Release terunggah: **`1.1.0 (3)`**, release id `23mi5nm1v5l40`; notifikasi "New build available · 1.1.0 (3)" diterima di HP uji (bukti: `docs/evidence/app-distribution-notification.png`) |
| Perangkat uji | OPPO CPH1933 · Android 11 (API 30) |

## Isi rilis (perubahan vs `1.1.0+2`)

- `firebase_crashlytics 5.4.1` + `firebase_analytics 12.6.1`; plugin Gradle
  `com.google.firebase.crashlytics 3.0.8` (mapping upload saat minify;
  4.0.1 tidak ada di Google Maven — build release gagal resolve sebelum
  koreksi `8fd56ba`).
- Handler error global di `main()`: `FlutterError.onError` (fatal framework)
  + `PlatformDispatcher.onError` (async fatal) → Crashlytics.
- Satu event Analytics non-sensitif: `announcement_opened`
  (`screen_name: home`) — TANPA id konten, email, token, atau identitas.

## Batasan yang jujur

- Signing = debug keystore bawaan template (masih sama seperti minggu 13);
  build ini TIDAK sah untuk Play Store. AAB dihasilkan untuk membuktikan
  pipeline, bukan untuk diunggah.
- Play Console tidak tersedia (akun developer $25) → jalur distribusi
  nyata yang dipakai adalah Firebase App Distribution sesuai opsi
  jobsheet "alternatif distribusi privat".
- Data analytics/crash mengalir ke project Firebase kuliah — tidak ada
  data pribadi pengguna yang dimasukkan ke log maupun event.

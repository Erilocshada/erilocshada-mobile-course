# Security Review — campus_notify (Jobsheet 15)

> Tanggal review: 6 Desember 2026 · Reviewer: mahasiswa + asisten AI (terverifikasi manual)
> Basis: `14-week-14` @ `ff63c9e` → hardened di branch `feat/week15-secure-mobile-development`
> Ruang lingkup: kode lib/, konfigurasi Android, dependensi, log, build artefak.
> Etika: semua pengujian pada aplikasi & perangkat milik sendiri.

## Alur yang dijalankan (jobsheet §Workflow review)

1. **Inventaris**: aset (threat-model.md), endpoint (Firebase, Google AI Studio,
   api mock `https://example.com/api` — tidak pernah dipanggil), permission
   (INTERNET, POST_NOTIFICATIONS, VIBRATE, RECEIVE_BOOT_COMPLETED), storage
   (flutter_secure_storage saja; tidak ada SharedPreferences).
2. **Review statis**: `flutter analyze --fatal-infos` (12 info SDK, 0 warning/error),
   grep kredensial, pembacaan manifest & build.gradle.
3. **Uji dinamis**: build release debuggable-check (`run-as`), logcat release,
   instalasi & golden path di OPPO CPH1933.
4. **Pencatatan temuan** (di bawah) → 5. **Hardening** (4 perbaikan) →
   6. **Uji ulang** (50/50 test + perangkat) → 7. **Risk register** diperbarui.

---

## Temuan

### SEC-001 — API key Gemini dikirim lewat query string (M1, M5) — DIPERBAIKI
- **Temuan**: `gemini_api.dart` memanggil `_dio.post(_baseUrl, queryParameters: {'key': apiKey})`. URL lengkap (termasuk kunci) dapat tertinggal di log server intermediary, proxy, dan crash log Dio.
- **Bukti (sebelum)**: `lib/features/ai_chat/data/gemini_api.dart:48` — `queryParameters: {'key': apiKey}`.
- **Dampak**: pencurian kunci AI milik pengguna; penyalahgunaan tagihan/kuota.
- **Kemungkinan**: Sedang · **Severity**: Tinggi.
- **Mitigasi**: header `x-goog-api-key` (didukung REST Gemini). Commit `8fcdaf4`.
- **Verifikasi**: uji negatif baru di `test/ai_chat/ai_chat_repository_test.dart`
  — StubAdapter merekam `RequestOptions`: key ada di header, TIDAK ada di
  path/query/URL. `flutter test test/ai_chat` 13/13 lulus; suite penuh 50/50.
- **Status**: **Diperbaiki & teruji.**

### SEC-002 — Konfigurasi platform Android default yang longgar (M8, M5) — DIPERBAIKI
- **Temuan**: manifest tidak men-set `allowBackup` (default **true** → data app
  bisa diekstrak via `adb backup` pada beberapa kondisi), tidak men-set
  `usesCleartextTraffic` (default bergantung targetSdk — implisit, tidak
  terdokumentasi), tidak ada network security config.
- **Bukti (sebelum)**: `git show main~:15-week.../AndroidManifest.xml` — atribut
  absent; `grep -rn network_security_config` kosong.
- **Dampak**: salinan cadangan data aplikasi; potensi downgrade ke HTTP tanpa
  terdeteksi reviewer.
- **Kemungkinan**: Rendah–Sedang · **Severity**: Sedang.
- **Mitigasi**: `allowBackup="false"`, `usesCleartextTraffic="false"`,
  `res/xml/network_security_config.xml` (base-config cleartext false, trust
  anchor = CA sistem saja).
- **Verifikasi (sesudah)** — `aapt2 dump` pada APK release terpasang:
  ```
  A: ...allowBackup=false
  A: ...usesCleartextTraffic=false
  A: ...networkSecurityConfig=@0x7f100000
  resource 0x7f100000 xml/network_security_config (res/8G.xml)
  ```
- **Status**: **Diperbaiki & terverifikasi di artefak.**

### SEC-003 — Log diagnostik FCM tercetak di build release (M6) — DIPERBAIKI
- **Temuan**: 26 `debugPrint` di `push_service.dart`; `debugPrint` **tetap
  berjalan di release** (hanya di-throttle), termasuk `Data: ${message.data}`
  (payload notifikasi) dan judul/isi pesan.
- **Bukti (sebelum)**: `grep -c debugPrint lib/features/push/data/push_service.dart` = 26.
- **Dampak**: konten kampus & identifier bocor ke logcat siapa pun dengan adb.
- **Kemungkinan**: Sedang · **Severity**: Sedang.
- **Mitigasi**: `lib/core/log.dart::safeLog()` — keluar hanya saat `kDebugMode`
  (`dart:developer.log`); semua call dialihkan; token tetap lewat `maskToken()`.
- **Verifikasi (sesudah)**: pada build release ter-obfuscasi di HP, setelah tap
  pengumuman & upload analytics, `logcat` proses aplikasi HANYA berisi event
  sistem (ViewRootImpl) — nol baris log aplikasi; upload telemetri justru
  terlihat sebagai request `firebaselogging-pa.googleapis.com` Status 200
  (bukan log kita). Kutipan: `../screenshots/logcat-release-clean.txt`.
- **Status**: **Diperbaiki & dibuktikan di perangkat.**

### SEC-004 — Binary release tanpa obfuscation (M7) — DIPERBAIKI
- **Temuan**: build minggu 14 memakai `flutter build apk --release` tanpa
  `--obfuscate`; nama kelas/field terbaca di `libapp.so`.
- **Bukti (sebelum/sesudah)**: grep biner `lib/arm64-v8a/libapp.so`:
  | Simbol | Sebelum (14) | Sesudah (15, obfuscated) |
  |---|---|---|
  | `TokenStore` | 1 | **0** |
  | `GeminiApi` | 2 | **0** |
  | `PushService` | 2 | **0** |
  | `AiKeyStore` | 1 | **0** |
  | `announcement_opened` (literal string) | 1 | 1 (lihat catatan) |
- **Catatan jujur**: obfuscation mengacak SIMBOL, bukan string literal — event
  name & pesan masih terbaca; itu memang bukan fungsi obfuscation.
- **Dampak**: reverse engineering lebih murah; logika & endpoint terlihat.
- **Kemungkinan**: Tinggi · **Severity**: Rendah–Sedang (aplikasi kuliah).
- **Mitigasi**: `flutter build apk --release --obfuscate --split-debug-info=build/symbols`
  (APK 47.8MB, simbol 3 arsitektur tersimpan di `build/symbols/`).
- **Verifikasi**: golden path tetap lulus DI PERANGKAT pada build ter-obfuscasi
  (login sesi lama terbaca → home → detail pengumuman; Analytics tetap
  ter-upload HTTP 200; Crashlytics inisialisasi normal). Regresi host 50/50.
- **Status**: **Diperbaiki & teruji regresi di perangkat.**

### SEC-005 — Build release di-sign debug keystore (M8, supply chain) — DITERIMA
- **Temuan**: `build.gradle.kts` release `signingConfig getByName("debug")`.
- **Dampak**: siapa pun dapat membangun APK "dengan identitas sama"; tidak sah
  untuk Play Store.
- **Keputusan**: DITERIMA terdokumentasi — distribusi nyata hanya App
  Distribution internal (tester = pemilik); signing rilis butuh keystore asli
  via GitHub Secrets, disengaja belum (berasan minggu 13 Risiko #1). Lihat risk-register R1.

### SEC-006 — `google-services.json` ter-commit (M2/M8) — DITERIMA
- Nilai `apiKey` di dalamnya adalah **API key klien publik** Firebase (model
  ancaman resmi Google): dilindungi package name + SHA-1 bila restriction
  diaktifkan di console. Menghapusnya memecahkan build FCM seluruh kursus.
  Tindakan pendamping: aktifkan API restrictions (manual, console). risk-register R2.

### SEC-007 — Dependensi satu major di belakang (M2) — DITERIMA (dijadwalkan)
- `flutter pub outdated`: 6 direct deps (firebase_core/messaging/analytics/
  crashlytics, flutter_local_notifications, cupertino_icons) punya versi mayor
  lebih baru; semua terkunci & konsisten (BoM). Upgrade mayor menyentuh plugin
  Firebase yang baru saja di-hardening → ditunda dengan alasan regresi;
  dicatat di risk-register R3.

### SEC-008 — Auth & otorisasi murni di klien (M3) — CATATAN DESAIN
- Login demo memvalidasi email/password di klien; tidak ada server. Untuk
  produksi, otorisasi WAJIB di server (jobsheet §Otorisasi). Mock sengaja;
  dokumentasi batasan di threat-model A/M3. risk-register R4.

### SEC-009 — Tidak ada certificate pinning (M5) — DITERIMA (konteks)
- Pinning tidak dipasang: backend nyata belum ada; pin CA pihak ketiga
  (Google) berisiko operasional (jobsheet: jangan pin domain yang tidak
  dikendalikan; rotasi tanpa rencana = semua user terkunci). when-to-revisit
  dicatat di risk-register R5.

---

## Bukti pengujian negatif & demo

### Release build menolak akses debug (M8 OK)
```
$ adb shell run-as com.example.campus_notify ls
run-as: package not debuggable: com.example.campus_notify
```

### Storage: token TIDAK ada dalam plaintext (M9)
Demo `run-as` pada build debug (satu-satunya build yang boleh di-run-as,
aplikasi sendiri): ketiga rahasia (`access_token`, `refresh_token`,
`fcm_device_token`) hanya ada sebagai **ciphertext** di
`shared_prefs/FlutterSecureStorage.xml` (EncryptedSharedPreferences), dan
`grep -rl 'access-token-'` di SELURUH direktori data (shared_prefs, files,
app_flutter, no_backup, databases) mengembalikan **rc=1 — nol file**.
Tidak ada `FlutterSharedPreferences.xml` biasa karena aplikasi tidak memakai
SharedPreferences untuk apa pun. Output lengkap:
`screenshots/run-as-secure-storage.txt`.
Catatan temuan baru dari demo: token mock berisi email
(`access-token-<email>`) — di produksi token harus opaque (dicatat di
risk-register R4, bukan celah storage melainkan desain data).

### Log release senyap (M6) — kutipan logcat setelah golden path di build obfuscated
```
$ adb logcat -d | grep " <pid> "
... D ViewRootImpl[MainActivity]: dispatchPointerEvent handled=true ...   ← hanya sistem
... I TRuntime.CctTransportBackend: Making request to: https://firebaselogging-pa.googleapis.com...
... I TRuntime.CctTransportBackend: Status Code: 200
(tidak ada satu pun baris log aplikasi)
```

### Regresi
- `flutter test`: **50/50** (termasuk uji negatif SEC-001 baru).
- `dart format --set-exit-if-changed`: bersih.
- `flutter analyze --no-fatal-infos`: 12 info SDK, 0 warning/error.
- Golden path di OPPO CPH1933 pada build obfuscated: home → detail lulus
  (`screenshots/obfuscated-build-home.png`, `obfuscated-build-detail.png` —
  foto profil sudah disamarkan).

## Penggunaan AI untuk review (Prompt Challenge)

- **Prompt** (potongan `gemini_api.dart` yang sudah disamarkan — tanpa nilai
  kunci nyata): "Peran: reviewer keamanan mobile. Petakan ke OWASP Mobile Top
  10 2024; untuk tiap temuan: kategori, alasan, dampak, bukti, langkah
  verifikasi. Tandai ketidakpastian."
- **Temuan AI**: (1) kredensial di query string → M1/M5 [VALID — jadi
  SEC-001, diperbaiki]; (2) tidak ada pinning → M5 [SEBAGIAN — rekomendasi
  pin CA Google DITOLAK: risiko operasional rotasi + jobsheet melarang pin
  domain pihak ketiga → SEC-009 diterima]; (3) hapus `google-services.json`
  dari repo [DITOLAK — memecahkan build FCM; API key klien memang publik →
  SEC-006]; (4) `debugPrint` payload → M6 [VALID — SEC-003].
- **Verifikasi manual**: setiap temuan dicek di kode nyata + diuji (unit test
  / aapt / logcat) sebelum masuk laporan; dua rekomendasi AI ditolak dengan
  alasan. Sesuai checklist verifikasi AI jobsheet.

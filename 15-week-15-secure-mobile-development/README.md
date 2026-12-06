# Laporan Jobsheet #15 — Secure Mobile Development (campus_notify)

> Mata kuliah: Pemrograman Mobile · Minggu 15 · Project: `campus_notify`
> (base: hasil Minggu 14 — beta 1.1.0+3 terpantau Crashlytics/Analytics)
> Fokus: **keamanan sebagai properti sistem** — OWASP Mobile Top 10 (2024),
> threat model, hardening NYATA (bukan daftar wishes), bukti sebelum/sesudah,
> dan risiko sisa yang diterima secara sadar
> Verifikasi: 6 Desember 2026 · perangkat uji: **OPPO CPH1933 (Android 11)**

**Daftar isi:**

1. [Ringkasan hasil](#ringkasan-hasil)
2. [Threat modeling](#threat-modeling)
3. [Empat hardening nyata](#empat-hardening-nyata)
4. [Bukti pengujian](#bukti-pengujian)
5. [Risiko yang diterima](#risiko-yang-diterima)
6. [Penggunaan AI & verifikasinya](#penggunaan-ai--verifikasinya)
7. [Refleksi](#refleksi)
8. [Struktur deliverable & cara menjalankan](#struktur-deliverable--cara-menjalankan)

---

## Ringkasan hasil

| Aspek | Status | Bukti |
|---|---|---|
| Threat model | 7 aset, pemetaan M1–M10, prioritas likelihood×impact | `docs/threat-model.md` |
| Temuan review | 9 temuan SEC-001..009 — 4 diperbaiki, 5 diterima/dicatat | `docs/security-review.md` |
| Hardening kode | API key → header; safeLog redaksi; manifest TLS/backup; obfuscation | commit `8fcdaf4`, `+SEC-002/003`, build flags |
| Uji | **50/50** host test (1 uji negatif baru), golden path lulus DI PERANGKAT pada build ter-obfuscasi | `screenshots/`, §Bukti |
| Risk register | 8 risiko sisa dengan status, justifikasi, kondisi tinjau ulang | `docs/risk-register.md` |
| Regresi CI | minggu 15 masuk matrix `ci.yml` (minggu 8–14 tetap terjaga) | `.github/workflows/ci.yml` |

## Threat modeling

Aset yang dilindungi: token sesi (A1), API key Gemini milik pengguna (A2),
FCM token + payload notifikasi (A3), binary/aplikasi (A4), key signing (A5),
config Firebase publik (A6), data pribadi di telemetri (A7). Jalur serangan
yang dianalisis: storage lokal, jaringan, log, build artefak, backup, rantai
pasok. Tabel lengkap + pemetaan OWASP M1–M10 ada di `docs/threat-model.md`.

## Empat hardening nyata

1. **SEC-001 (M1/M5) — API key tidak lagi di URL.** `gemini_api.dart`
   mengirim `x-goog-api-key` header, bukan `?key=`. Verifikasi: uji negatif
   yang memeriksa `RequestOptions` (header ya; path/query/URL tidak).
2. **SEC-002 (M8/M5) — konfigurasi platform eksplisit.** Manifest:
   `allowBackup=false`, `usesCleartextTraffic=false`,
   `network_security_config.xml` (TLS wajib, trust anchor = CA sistem).
   Verifikasi: `aapt2 dump` pada APK rilis menunjukkan ketiga atribut +
   resource `xml/network_security_config` (0x7f100000).
3. **SEC-003 (M6) — log release senyap.** 26 `debugPrint` (termasuk payload
   notifikasi) → `safeLog()` yang hanya aktif `kDebugMode`. Verifikasi:
   logcat proses aplikasi pada build rilis = nol baris log aplikasi
   (`screenshots/logcat-release-clean.txt`).
4. **SEC-004 (M7) — binary di-obfuscasi.** `--obfuscate
   --split-debug-info=build/symbols`. Verifikasi: grep biner `libapp.so` —
   `TokenStore/GeminiApi/PushService/AiKeyStore` hilang (sebelum 1–2 hit,
   sesudah 0); APK 47.8MB; simbol 3 arsitektur tersimpan untuk de-obfuscasi
   stack trace produksi.

## Bukti pengujian

- **Negatif build**: `run-as` pada rilis → `package not debuggable` (OK).
- **Storage (M9)**: demo `run-as` pada build debug — token & API key hanya
  ada sebagai ciphertext di `FlutterSecureStorage.xml`; `grep` token
  plaintext di SELURUH data dir = nol hasil (rc=1). Output:
  `screenshots/run-as-secure-storage.txt`.
- **Perangkat nyata (regresi hardening)**: build ter-obfuscasi dipasang di
  OPPO CPH1933; sesi lama tetap terbaca dari secure storage (storage tidak
  terpengaruh renaming simbol), golden path home → Detail Pengumuman lulus,
  event Analytics tetap ter-upload (`firebaselogging … Status 200`).
  Foto profil pada screenshot sudah disamarkan (jobsheet: jangan sertakan
  data pribadi di bukti).
- **Host**: `flutter test` 50/50 · `dart format` bersih ·
  `flutter analyze --no-fatal-infos` 12 info SDK / 0 warning-error.

## Risiko yang diterima

Lima risiko tidak "diperbaiki" dan itu keputusan sadar (alasan lengkap +
kondisi tinjau ulang di `docs/risk-register.md`): signing debug (R1 —
distribusi hanya internal), `google-services.json` publik by design (R2),
dependensi 1 major di belakang (R3 — dijadwalkan, bukan diabaikan), otorisasi
klien karena backend mock (R4 — dokumentasi kewajiban server), tanpa pinning
(R5 — pin CA pihak ketiga justru risiko operasional lebih besar).

## Penggunaan AI & verifikasinya

AI dipakai sebagai reviewer awal atas potongan kode yang DISAMARKAN (tanpa
nilai kunci, tanpa URL privat). Dari 4 hipotesis AI: 2 valid dan diperbaiki
(SEC-001, SEC-003), 2 **ditolak** setelah verifikasi manual — hapus
`google-services.json` (memecahkan build; key klien memang publik) dan
pasang pin CA Google (melarang pin domain pihak ketiga + risiko rotasi).
Checklist verifikasi jobsheet (kode benar-benar ada? false positive?
rekomendasi berlaku utk versi paket kita? risiko baru?) diisi per temuan —
lihat `docs/security-review.md` §Penggunaan AI.

## Refleksi

**Risiko paling berdampak?** Bagi saya: SEC-001 (kredensial di URL) — karena
kunci itu milik pribadi pengguna, bocor sekali = disalahgunakan terus sampai
dirotasi; dan ia diam-diam (tidak muncul sebagai error). Risiko sistemik
berikutnya: R1 signing debug, yang membatasi seluruh rencana distribusi.

**Kontrol yang gagal/belum ada?** Pinning belum (diterima), otorisasi server
mustahil di mock, upgrade mayor Firebase tertunda. Prioritas perbaikan saya
urutkan likelihood×impact, bukan kemudahan: yang murah-dan-kritis dulu
(manifest, log), baru yang butuh siklus uji panjang (obfuscation), sisanya
sengaja tidak dipaksakan dalam satu minggu.

**Bagian AI yang saya tolak?** Dua (lihat §AI di atas) — keduanya karena AI
tidak tahu konteks: bahwa repo ini adalah kursus dengan distribusi internal
dan bahwa pin CA pihak ketiga punya risiko operasional. Pelajaran: hasil AI
harus melewati pertanyaan "berlaku di VERSI & LINGKUNGAN kita tidak?"

**Risiko sisa yang diterima?** R1–R8 di risk register, masing-masing dengan
justifikasi eksplisit dan kondisi tinjau ulang — bukan daftar kosong.

## Struktur deliverable & cara menjalankan

```
15-week-15-secure-mobile-development/
├── README.md                  ← file ini
├── docs/
│   ├── threat-model.md
│   ├── security-review.md
│   └── risk-register.md
├── screenshots/               ← bukti (sudah disamarkan)
└── campus_notify/             ← project ter-hardening (base minggu 14)
```

```bash
cd 15-week-15-secure-mobile-development/campus_notify
flutter test                                   # 50/50
flutter analyze --no-fatal-infos
flutter build apk --release --obfuscate --split-debug-info=build/symbols
# bukti konfigurasi terpasang di artefak:
"$LOCALAPPDATA/Android/Sdk/build-tools/36.0.0/aapt2.exe" dump xmltree \
  --file AndroidManifest.xml build/app/outputs/flutter-apk/app-release.apk | grep -E "allowBackup|Cleartext|networkSecurity"
```

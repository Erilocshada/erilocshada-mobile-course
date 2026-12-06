# Threat Model — campus_notify (Jobsheet 15)

> Metode: 4 pertanyaan jobsheet (aset → pelaku → jalur serangan → kontrol),
> diprioritaskan likelihood × impact. Konteks: aplikasi kuliah Flutter dengan
> **backend mock** (auth & pengumuman fiktif, tidak ada server produksi),
> satu-satunya layanan eksternal nyata = Firebase (FCM/Crashlytics/Analytics)
> dan Google AI Studio (Gemini, kunci milik pengguna).

## Tabel aset & risiko awal

| # | Aset | Pelaku yang relevan | Jalur serangan | Kontrol yang sudah ada | Likelihood | Impact | Risiko awal |
|---|---|---|---|---|---|---|---|
| A1 | Access/refresh token sesi | Pemilik perangkat fisik; attacker dgn akses adb ke build debug | Baca storage lokal (SharedPreferences/cache/backup) | `flutter_secure_storage` (Keystore-backed, v11 default encrypted) | Sedang | Tinggi | **Tinggi** |
| A2 | API key Gemini milik pengguna | Sama seperti A1; juga pihak ketiga di jalur jaringan | Baca storage; sniff query string `?key=` di log/proxy/riwayat | Secure storage, TAPI dikirim via query string (SEC-001) | Sedang | Tinggi | **Tinggi** |
| A3 | FCM registration token + payload notifikasi (isi pengumuman) | Attacker jaringan; pembaca log | Logcat release (debugPrint tidak ter-gate); transport HTTP | `maskToken()` utk log token; belum ada jaminan cleartext mati (SEC-002/003) | Sedang | Sedang | **Sedang** |
| A4 | Logika & simbol aplikasi (binary) | Reverse engineer; modifikator APK | Bongkar `libapp.so` / DEX | Build release TANPA obfuscation (SEC-004) | Tinggi | Rendah–Sedang | **Sedang** |
| A5 | Key signing rilis | Penyerang supply chain | APK ber-signing debug = siapa pun bisa rebuild "sah" | Debug keystore template (dipakai karena CI/tanpa Play — SEC-005) | Rendah (konteks kuliah) | Tinggi | **Sedang** |
| A6 | Konfigurasi Firebase (`google-services.json`) | Publik (repo) | Ekstraksi API key klien | API key klien Firebase memang publik + restriction package/SHA-1 direkomendasikan (SEC-006) | Rendah | Rendah | **Rendah** |
| A7 | Data pribadi penguji/pengguna (email demo, riwayat chat) | Operator analytics | Event/telemetri berisi PII | Event hanya `announcement_opened{screen_name}`; payload chat tidak dikirim ke analytics | Rendah | Sedang | **Rendah** |

## Pemetaan OWASP Mobile Top 10 (2024) → aplikasi

| Kode | Risiko | Status di campus_notify sebelum review |
|---|---|---|
| M1 | Improper Credential Usage | **ADA** — API key di query string (SEC-001); token sudah di secure storage |
| M2 | Inadequate Supply Chain Security | SEBAGIAN — versi terkunci, tapi 17 dependensi 1 major di belakang (SEC-007) |
| M3 | Insecure Authentication/Authorization | N/A by design — auth mock kuliah; didokumentasikan bahwa otorisasi wajib di server saat backend nyata (SEC-008) |
| M4 | Insufficient I/O Validation | Ditangani: parsing respons AI null-safe, validasi form login, input chat dibatasi |
| M5 | Insecure Communication | **ADA** — belum ada jaminan konfigurasi: cleartext & backup tidak eksplisit ditutup (SEC-002); TLS aktif via HTTPS default |
| M6 | Inadequate Privacy Controls | **ADA** — `debugPrint` payload notifikasi tetap tercetak di release (SEC-003) |
| M7 | Insufficient Binary Protections | **ADA** — tanpa obfuscation & split-debug-info (SEC-004) |
| M8 | Security Misconfiguration | **ADA** — `allowBackup` default true, tidak ada network security config (SEC-002); signing debug (SEC-005) |
| M9 | Insecure Data Storage | MITIGATED — token & API key di secure storage (dibuktikan `run-as` di build debug, lihat security-review §Bukti) |
| M10 | Insufficient Cryptography | MITIGATED — tidak ada krypto buatan sendiri; mengandalkan Keystore (secure storage) + TLS |

## Prioritas penanganan (sebelum review)
1. A2/SEC-001 (M1) — kredensial di URL → header. **Segera.**
2. SEC-002 (M5/M8) — konfigurasi platform eksplisit. **Segera, murah.**
3. A3/SEC-003 (M6) — redaksi log. **Segera.**
4. A4/SEC-004 (M7) — obfuscation. **Rilis berikutnya.**
5. A5/SEC-005 (M8) — signing rilis. **Diterima terdokumentasi** (butuh secrets + Play; di luar lingkup kursus).

Detail temuan, bukti, dan status: lihat `docs/security-review.md`.
Risiko sisa & keputusan menerima: `docs/risk-register.md`.
